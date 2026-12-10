use argon2::{
    password_hash::{rand_core::OsRng, PasswordHash, PasswordHasher, PasswordVerifier, SaltString},
    Argon2,
};
use axum::{extract::State, Json};
use chrono::{Duration, Utc};
use rand::Rng;
use serde::{Deserialize, Serialize};
use serde_json::json;
use sha2::{Digest, Sha256};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::{create_access_token, AuthUser},
    services::mailer,
    state::AppState,
};

/// Enforces SPEC BR-AUTH-01 / MSG-AUTH-E05:
/// 8–64 characters, no whitespace, at least 1 letter and at least 1 digit.
pub fn validate_password_policy(raw: &str) -> AppResult<()> {
    let char_count = raw.chars().count();
    let has_whitespace = raw.chars().any(|c| c.is_whitespace());
    let has_letter = raw.chars().any(|c| c.is_ascii_alphabetic() || c.is_alphabetic());
    let has_digit = raw.chars().any(|c| c.is_ascii_digit());
    if char_count < 8 || char_count > 64 || has_whitespace || !has_letter || !has_digit {
        return Err(AppError::bad_request_i18n(
            "Mật khẩu phải từ 8–64 ký tự, gồm chữ cái và chữ số, không chứa khoảng trắng.",
            "Password must be 8–64 characters with letters and numbers, and no spaces.",
            "パスワードは空白なし・英数字を含む8〜64文字で入力してください。",
        ));
    }
    Ok(())
}

fn hash_password_argon2(raw: &str) -> AppResult<String> {
    let salt = SaltString::generate(&mut OsRng);
    Argon2::default()
        .hash_password(raw.as_bytes(), &salt)
        .map(|h| h.to_string())
        .map_err(|e| AppError::Internal(format!("Password hash error: {}", e)))
}

fn verify_password_any(raw: &str, stored_hash: &str) -> bool {
    if stored_hash.starts_with("$argon2") {
        if let Ok(parsed) = PasswordHash::new(stored_hash) {
            return Argon2::default()
                .verify_password(raw.as_bytes(), &parsed)
                .is_ok();
        }
        false
    } else if stored_hash.starts_with("$2a$")
        || stored_hash.starts_with("$2b$")
        || stored_hash.starts_with("$2y$")
    {
        bcrypt::verify(raw, stored_hash).unwrap_or(false)
    } else {
        false
    }
}

fn sha256_hex(input: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(input.as_bytes());
    hex::encode(hasher.finalize())
}

#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct UserProfileDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub department_id: Option<Uuid>,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub phone_history: serde_json::Value,
    pub full_name: String,
    pub avatar_url: Option<String>,
    pub role: String,
    pub preferred_lang: String,
    pub customer_tier: Option<String>,
    pub dedicated_vehicle_id: Option<Uuid>,
    pub can_approve_ot: Option<bool>,
    pub default_pickup_address: Option<String>,
    pub default_dropoff_address: Option<String>,
    pub driver_type: Option<String>,
    pub shift_status: Option<String>,
    pub fixed_vehicle_id: Option<Uuid>,
    pub fixed_vehicle_plate: Option<String>,
}

async fn fetch_user_profile(db: &sqlx::PgPool, user_id: Uuid) -> AppResult<UserProfileDto> {
    sqlx::query_as::<_, UserProfileDto>(
        r#"
        SELECT
            u.id,
            u.company_id,
            c.name AS company_name,
            u.department_id,
            u.email,
            u.phone,
            u.previous_phone,
            u.phone_note,
            u.phone_history,
            u.full_name,
            u.avatar_url,
            u.role,
            u.preferred_lang,
            pp.customer_tier,
            pp.dedicated_vehicle_id,
            pp.can_approve_ot,
            pp.default_pickup_address,
            pp.default_dropoff_address,
            dp.driver_type,
            dp.shift_status,
            fv.id AS fixed_vehicle_id,
            fv.plate_number AS fixed_vehicle_plate
        FROM users u
        LEFT JOIN companies c ON c.id = u.company_id
        LEFT JOIN passenger_profiles pp ON pp.user_id = u.id
        LEFT JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN vehicles fv ON fv.fixed_driver_id = u.id
        WHERE u.id = $1
        "#,
    )
    .bind(user_id)
    .fetch_one(db)
    .await
    .map_err(AppError::from)
}

pub struct ResolvedPhoneUpdate {
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub phone_history: serde_json::Value,
}

/// Automatically tracks `previous_phone` and appends an immutable audit record to `phone_history`
/// whenever a user's phone number changes (either self-updated in Mobile/Web or edited by Admin).
pub async fn resolve_user_phone_update(
    conn: &mut sqlx::PgConnection,
    target_user_id: Uuid,
    incoming_phone: Option<&str>,
    incoming_previous_phone_override: Option<&str>,
    incoming_phone_note: Option<&str>,
    actor_label: &str,
) -> AppResult<ResolvedPhoneUpdate> {
    let row: (Option<String>, Option<String>, Option<String>, serde_json::Value) = sqlx::query_as(
        "SELECT phone, previous_phone, phone_note, phone_history FROM users WHERE id = $1",
    )
    .bind(target_user_id)
    .fetch_optional(&mut *conn)
    .await?
    .ok_or_else(|| AppError::NotFound("User account not found".to_string()))?;

    let (cur_phone_raw, cur_prev_raw, cur_note_raw, cur_history_val) = row;
    let cur_phone = cur_phone_raw
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string);
    let cur_prev = cur_prev_raw
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string);
    let cur_note = cur_note_raw
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string);

    let next_phone = match incoming_phone {
        None => cur_phone.clone(),
        Some(raw) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                None
            } else {
                Some(trimmed.to_string())
            }
        }
    };

    if let Some(ref np) = next_phone {
        if cur_phone.as_deref() != Some(np.as_str()) {
            let dup_exists: bool = sqlx::query_scalar(
                "SELECT EXISTS(SELECT 1 FROM users WHERE id <> $1 AND phone = $2)",
            )
            .bind(target_user_id)
            .bind(np)
            .fetch_one(&mut *conn)
            .await?;
            if dup_exists {
                return Err(AppError::conflict_i18n(
                    format!("Số điện thoại {} đã được sử dụng bởi tài khoản khác.", np),
                    format!("Phone number {} is already used by another account.", np),
                    format!("電話番号 {} は既に別のアカウントで使用されています。", np),
                ));
            }
        }
    }

    let next_note = match incoming_phone_note {
        None => cur_note.clone(),
        Some(raw_note) => {
            let tn = raw_note.trim();
            if tn.is_empty() {
                None
            } else {
                Some(tn.to_string())
            }
        }
    };

    let mut hist_arr = cur_history_val.as_array().cloned().unwrap_or_default();
    let next_previous_phone = if cur_phone.is_some() && cur_phone != next_phone {
        let old_p = cur_phone.unwrap();
        hist_arr.insert(
            0,
            json!({
                "old_phone": old_p,
                "new_phone": next_phone.clone().unwrap_or_default(),
                "note": next_note.clone().unwrap_or_default(),
                "changed_by": actor_label,
                "changed_at": Utc::now().to_rfc3339(),
            }),
        );
        if hist_arr.len() > 30 {
            hist_arr.truncate(30);
        }
        Some(old_p)
    } else {
        if incoming_phone_note.is_some() {
            if let Some(first_obj) = hist_arr.first_mut().and_then(|v| v.as_object_mut()) {
                let first_new = first_obj
                    .get("new_phone")
                    .and_then(|v| v.as_str())
                    .unwrap_or("");
                if next_phone.as_deref().unwrap_or("") == first_new {
                    first_obj.insert(
                        "note".to_string(),
                        json!(next_note.clone().unwrap_or_default()),
                    );
                }
            }
        }
        match incoming_previous_phone_override {
            Some(raw_prev) => {
                let tp = raw_prev.trim();
                if tp.is_empty() {
                    None
                } else {
                    Some(tp.to_string())
                }
            }
            None => cur_prev,
        }
    };

    Ok(ResolvedPhoneUpdate {
        phone: next_phone,
        previous_phone: next_previous_phone,
        phone_note: next_note,
        phone_history: serde_json::Value::Array(hist_arr),
    })
}

async fn issue_tokens_for_user(
    state: &AppState,
    user: &UserProfileDto,
    device_info: Option<String>,
) -> AppResult<serde_json::Value> {
    let access_token = create_access_token(
        &state.config.jwt_secret,
        state.config.jwt_access_expires_minutes,
        user.id,
        &user.email,
        &user.role,
        user.company_id,
        &user.preferred_lang,
    )?;

    let refresh_token = format!("rt_{}_{}", Uuid::new_v4(), Uuid::new_v4());
    let refresh_hash = sha256_hex(&refresh_token);
    let expires_at = Utc::now() + Duration::days(state.config.jwt_refresh_expires_days);

    sqlx::query(
        r#"
        INSERT INTO auth_sessions (user_id, refresh_token_hash, device_info, expires_at)
        VALUES ($1, $2, $3, $4)
        "#,
    )
    .bind(user.id)
    .bind(refresh_hash)
    .bind(device_info)
    .bind(expires_at)
    .execute(&state.db)
    .await?;

    Ok(json!({
        "access_token": access_token,
        "refresh_token": refresh_token,
        "token_type": "Bearer",
        "access_expires_in": state.config.jwt_access_expires_minutes * 60,
        "refresh_expires_in": state.config.jwt_refresh_expires_days * 86400,
        "user": user
    }))
}

pub fn is_web_admin_role(role: &str) -> bool {
    matches!(role, "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN")
}

fn enforce_portal_role_access(
    role: &str,
    client_portal: Option<&str>,
    device_info: Option<&str>,
) -> AppResult<()> {
    let is_web_portal = client_portal
        .map(|p| p.trim().eq_ignore_ascii_case("WEB_ADMIN"))
        .unwrap_or(false)
        || device_info
            .map(|d| d.starts_with("Nuxt3-"))
            .unwrap_or(false);

    if is_web_portal && !is_web_admin_role(role) {
        return Err(AppError::forbidden_i18n(
            "Tài khoản Lái xe và Khách hàng chỉ có quyền đăng nhập trên Ứng dụng Di động (Mobile App), không có quyền truy cập Web Quản lý.",
            "Driver and Customer accounts only have Mobile App sign-in permission and cannot access the Web Admin Console.",
            "運転手および顧客アカウントはモバイルアプリ専用であり、Web管理画面へのログイン権限はありません。",
        ));
    }
    Ok(())
}

#[derive(Deserialize)]
pub struct LoginRequest {
    pub identifier: String, // email or phone
    pub password: String,
    pub device_info: Option<String>,
    pub client_portal: Option<String>,
}

#[derive(sqlx::FromRow)]
struct AuthCredentialRow {
    id: Uuid,
    password_hash: String,
    is_active: bool,
}

pub async fn login(
    State(state): State<AppState>,
    Json(req): Json<LoginRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let identifier = req.identifier.trim().to_lowercase();
    let rl_key = format!("login:{}", identifier);
    if !state.check_rate_limit(&rl_key, 25, 300).await {
        return Err(AppError::forbidden_i18n(
            "Quá nhiều lần đăng nhập thất bại. Vui lòng thử lại sau ít phút.",
            "Too many failed login attempts. Please wait a few minutes and try again.",
            "ログイン試行回数が上限を超えました。数分後に再試行してください。",
        ));
    }

    let row = sqlx::query_as::<_, AuthCredentialRow>(
        r#"
        SELECT id, password_hash, is_active
        FROM users
        WHERE LOWER(email) = $1 OR phone = $1
        LIMIT 1
        "#,
    )
    .bind(&identifier)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::Unauthorized("Invalid email/phone or password".to_string()))?;

    if !row.is_active {
        return Err(AppError::Forbidden("Account is deactivated".to_string()));
    }

    if !verify_password_any(&req.password, &row.password_hash) {
        return Err(AppError::Unauthorized(
            "Invalid email/phone or password".to_string(),
        ));
    }

    state.reset_rate_limit(&rl_key).await;
    let profile = fetch_user_profile(&state.db, row.id).await?;
    enforce_portal_role_access(
        &profile.role,
        req.client_portal.as_deref(),
        req.device_info.as_deref(),
    )?;
    let session_payload = issue_tokens_for_user(&state, &profile, req.device_info).await?;

    Ok(Json(json!({
        "success": true,
        "data": session_payload
    })))
}

#[derive(Deserialize)]
pub struct RegisterRequest {
    pub email: String,
    pub phone: Option<String>,
    pub password: String,
    pub full_name: String,
    pub preferred_lang: Option<String>,
    pub customer_tier: Option<String>,
}

pub async fn register(
    State(state): State<AppState>,
    Json(req): Json<RegisterRequest>,
) -> AppResult<Json<serde_json::Value>> {
    validate_password_policy(&req.password)?;
    let pw_hash = hash_password_argon2(&req.password)?;
    let lang = req.preferred_lang.unwrap_or_else(|| "vi".to_string());
    let email = req.email.trim().to_lowercase();

    let user_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO users (company_id, email, phone, password_hash, full_name, role, preferred_lang)
        VALUES (NULL, $1, $2, $3, $4, 'PASSENGER', $5)
        RETURNING id
        "#,
    )
    .bind(&email)
    .bind(&req.phone)
    .bind(&pw_hash)
    .bind(req.full_name.trim())
    .bind(&lang)
    .fetch_one(&state.db)
    .await?;

    let code = format!("CUS-{}", &user_id.to_string()[..8].to_uppercase());
    let tier = req
        .customer_tier
        .unwrap_or_else(|| "INTERNAL_STAFF".to_string());

    sqlx::query(
        r#"
        INSERT INTO passenger_profiles (user_id, customer_code, customer_tier)
        VALUES ($1, $2, $3)
        "#,
    )
    .bind(user_id)
    .bind(code)
    .bind(tier)
    .execute(&state.db)
    .await?;

    let profile = fetch_user_profile(&state.db, user_id).await?;
    let session_payload = issue_tokens_for_user(&state, &profile, None).await?;

    Ok(Json(json!({
        "success": true,
        "data": session_payload
    })))
}

#[derive(Deserialize)]
pub struct RefreshRequest {
    pub refresh_token: String,
    pub device_info: Option<String>,
    pub client_portal: Option<String>,
}

#[derive(Deserialize, Default)]
pub struct LogoutRequest {
    pub refresh_token: Option<String>,
}

pub async fn refresh_token(
    State(state): State<AppState>,
    Json(req): Json<RefreshRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let raw_token = req.refresh_token.trim();
    if raw_token.is_empty() {
        return Err(AppError::Unauthorized("Missing refresh token".to_string()));
    }
    let token_hash = sha256_hex(raw_token);
    let session: Option<(Uuid, Uuid, Option<String>, bool, bool)> = sqlx::query_as(
        r#"
        SELECT s.id, s.user_id, s.device_info, u.is_active, (s.revoked_at IS NOT NULL) AS was_just_rotated
        FROM auth_sessions s
        INNER JOIN users u ON u.id = s.user_id
        WHERE s.refresh_token_hash = $1
          AND (s.revoked_at IS NULL OR s.revoked_at > NOW() - INTERVAL '6 seconds')
          AND s.expires_at > NOW()
        LIMIT 1
        "#,
    )
    .bind(&token_hash)
    .fetch_optional(&state.db)
    .await?;

    let (session_id, user_id, prev_device, is_active, was_just_rotated) =
        session.ok_or_else(|| AppError::Unauthorized("Invalid or expired refresh token".to_string()))?;

    if !is_active {
        return Err(AppError::Forbidden("Account is deactivated".to_string()));
    }

    if was_just_rotated {
        // Multi-tab / concurrent-window 6s grace check: only allow if user still has an active unrevoked session (i.e. did NOT log out)
        let has_active_session: bool = sqlx::query_scalar(
            "SELECT EXISTS(SELECT 1 FROM auth_sessions WHERE user_id = $1 AND revoked_at IS NULL AND expires_at > NOW())",
        )
        .bind(user_id)
        .fetch_one(&state.db)
        .await?;
        if !has_active_session {
            return Err(AppError::Unauthorized("Session was logged out or revoked".to_string()));
        }
    } else {
        // Atomic one-time rotation: revoke the used refresh token immediately
        let _ = sqlx::query(
            "UPDATE auth_sessions SET revoked_at = NOW() WHERE id = $1 AND revoked_at IS NULL",
        )
        .bind(session_id)
        .execute(&state.db)
        .await?;
    }

    let profile = fetch_user_profile(&state.db, user_id).await?;
    enforce_portal_role_access(
        &profile.role,
        req.client_portal.as_deref(),
        req.device_info.as_deref().or(prev_device.as_deref()),
    )?;
    let session_payload =
        issue_tokens_for_user(&state, &profile, req.device_info.or(prev_device)).await?;

    Ok(Json(json!({
        "success": true,
        "data": session_payload
    })))
}

pub async fn logout(
    State(state): State<AppState>,
    Json(req): Json<LogoutRequest>,
) -> AppResult<Json<serde_json::Value>> {
    if let Some(rt) = req.refresh_token.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        let token_hash = sha256_hex(rt);
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE refresh_token_hash = $1")
            .bind(token_hash)
            .execute(&state.db)
            .await?;
    }
    Ok(Json(json!({ "success": true })))
}

#[derive(Deserialize)]
pub struct ForgotPasswordRequest {
    pub email: String,
    pub lang: Option<String>,
}

async fn issue_email_otp(
    state: &AppState,
    user_id: Uuid,
    email: &str,
    full_name: &str,
    lang: &str,
    template_id: &str,
) -> AppResult<()> {
    let cd_secs = state.config.otp_resend_cooldown_secs.max(10) as u64;
    if !state.check_rate_limit(&format!("otp_cd:{}", email), 1, cd_secs).await {
        return Err(AppError::forbidden_i18n(
            format!("Vui lòng chờ {} giây trước khi gửi lại mã OTP.", cd_secs),
            format!("Please wait {} seconds before requesting another OTP.", cd_secs),
            format!("OTPを再送信するまで{}秒お待ちください。", cd_secs),
        ));
    }

    let code: String = {
        let mut rng = rand::thread_rng();
        format!("{:06}", rng.gen_range(100000..=999999))
    };
    let expire_min = state.config.otp_expire_minutes.max(1);
    let expires_at = Utc::now() + Duration::minutes(expire_min);

    sqlx::query(
        r#"
        INSERT INTO password_resets (user_id, email, reset_code, expires_at)
        VALUES ($1, $2, $3, $4)
        "#,
    )
    .bind(user_id)
    .bind(email)
    .bind(&code)
    .bind(expires_at)
    .execute(&state.db)
    .await?;

    let db = state.db.clone();
    let cfg = state.config.clone();
    let email_clone = email.to_string();
    let name_clone = full_name.to_string();
    let code_clone = code.clone();
    let lang_clone = lang.to_string();
    let tmpl = template_id.to_string();
    tokio::spawn(async move {
        mailer::send_otp_email(
            Some(&db),
            &cfg,
            &tmpl,
            &email_clone,
            &name_clone,
            &code_clone,
            &lang_clone,
            expire_min,
        )
        .await;
    });
    Ok(())
}

async fn verify_otp_and_update_password(
    state: &AppState,
    email: &str,
    otp_code: &str,
    new_password: &str,
    expected_user_id: Option<Uuid>,
) -> AppResult<Uuid> {
    validate_password_policy(new_password)?;
    let trimmed_code = otp_code.trim();
    if trimmed_code.len() != 6 || !trimmed_code.chars().all(|c| c.is_ascii_digit()) {
        return Err(AppError::bad_request_i18n(
            "Mã OTP phải gồm đúng 6 chữ số.",
            "OTP verification code must be 6 digits.",
            "OTP認証コードは6桁の数字で入力してください。",
        ));
    }

    let otp_fail_key = format!("otp_fail:{}", email);
    let reset_row: Option<(Uuid, Uuid)> = sqlx::query_as(
        r#"
        SELECT id, user_id
        FROM password_resets
        WHERE LOWER(email) = $1
          AND reset_code = $2
          AND used_at IS NULL
          AND expires_at > NOW()
        ORDER BY created_at DESC
        LIMIT 1
        "#,
    )
    .bind(email)
    .bind(trimmed_code)
    .fetch_optional(&state.db)
    .await?;

    let Some((reset_id, user_id)) = reset_row else {
        if !state.check_rate_limit(&otp_fail_key, 5, 900).await {
            let _ = sqlx::query(
                "UPDATE password_resets SET used_at = NOW() WHERE LOWER(email) = $1 AND used_at IS NULL",
            )
            .bind(email)
            .execute(&state.db)
            .await;
            return Err(AppError::forbidden_i18n(
                "Nhập sai mã OTP quá nhiều lần. Mã khôi phục đã bị vô hiệu hóa, vui lòng yêu cầu mã mới.",
                "Too many invalid OTP attempts. Reset code invalidated; please request a new one.",
                "OTPの誤入力が上限に達したためコードは無効化されました。再発行してください。",
            ));
        }
        return Err(AppError::bad_request_i18n(
            "Mã OTP không đúng hoặc đã hết hiệu lực (5 phút).",
            "Invalid or expired OTP code (5-minute validity).",
            "認証コード（OTP）が正しくないか、有効期限（5分）が切れています。",
        ));
    };

    if let Some(exp_uid) = expected_user_id {
        if exp_uid != user_id {
            return Err(AppError::Forbidden("OTP does not match authenticated user".to_string()));
        }
    }
    state.reset_rate_limit(&otp_fail_key).await;

    let new_hash = hash_password_argon2(new_password)?;
    let mut tx = state.db.begin().await?;
    sqlx::query("UPDATE users SET password_hash = $1, force_password_change = FALSE WHERE id = $2")
        .bind(&new_hash)
        .bind(user_id)
        .execute(&mut *tx)
        .await?;

    sqlx::query("UPDATE password_resets SET used_at = NOW() WHERE id = $1")
        .bind(reset_id)
        .execute(&mut *tx)
        .await?;

    sqlx::query(
        "UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL",
    )
    .bind(user_id)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(user_id)
}

pub async fn forgot_password(
    State(state): State<AppState>,
    Json(req): Json<ForgotPasswordRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let email = req.email.trim().to_lowercase();
    if email.is_empty() {
        return Err(AppError::BadRequest("Email is required".to_string()));
    }
    if !state.check_rate_limit(&format!("forgot:{}", email), 6, 600).await {
        return Err(AppError::forbidden_i18n(
            "Bạn đã yêu cầu mã OTP quá nhiều lần. Vui lòng thử lại sau 10 phút.",
            "Too many OTP reset requests. Please try again in 10 minutes.",
            "OTP再発行回数が上限に達しました。10分後に再試行してください。",
        ));
    }

    let user_opt: Option<(Uuid, String, String)> = sqlx::query_as(
        "SELECT id, full_name, preferred_lang FROM users WHERE LOWER(email) = $1 LIMIT 1",
    )
    .bind(&email)
    .fetch_optional(&state.db)
    .await?;

    if let Some((user_id, full_name, pref_lang)) = user_opt {
        let chosen_lang = req
            .lang
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .unwrap_or(&pref_lang);
        issue_email_otp(&state, user_id, &email, &full_name, chosen_lang, "EML_AUTH_001").await?;
    }

    Ok(Json(json!({
        "success": true,
        "expire_minutes": state.config.otp_expire_minutes,
        "cooldown_seconds": state.config.otp_resend_cooldown_secs,
        "message": "If the email exists, a 6-digit OTP verification code has been sent (valid 5 min)"
    })))
}

#[derive(Deserialize)]
pub struct ResetPasswordRequest {
    pub email: String,
    pub reset_code: String,
    pub new_password: String,
}

pub async fn reset_password(
    State(state): State<AppState>,
    Json(req): Json<ResetPasswordRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let email = req.email.trim().to_lowercase();
    verify_otp_and_update_password(&state, &email, &req.reset_code, &req.new_password, None).await?;

    Ok(Json(json!({
        "success": true,
        "message": "Password has been reset successfully"
    })))
}

#[derive(Deserialize, Default)]
pub struct SendChangePwOtpRequest {
    pub lang: Option<String>,
}

/// Authenticated OTP trigger (EML_AUTH_002) for SCR_WEB_019 / SCR_CUS_010 / SCR_DRV_007.
pub async fn send_change_password_otp(
    State(state): State<AppState>,
    auth: AuthUser,
    req_opt: Option<Json<SendChangePwOtpRequest>>,
) -> AppResult<Json<serde_json::Value>> {
    let user_row: (Uuid, String, String, String) = sqlx::query_as(
        "SELECT id, LOWER(email), full_name, preferred_lang FROM users WHERE id = $1",
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    if !state.check_rate_limit(&format!("forgot:{}", user_row.1), 6, 600).await {
        return Err(AppError::forbidden_i18n(
            "Bạn đã yêu cầu mã OTP quá nhiều lần. Vui lòng thử lại sau 10 phút.",
            "Too many OTP requests. Please try again in 10 minutes.",
            "OTP送信回数が上限に達しました。10分後に再試行してください。",
        ));
    }

    let lang_override = req_opt
        .and_then(|j| j.0.lang)
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| user_row.3.clone());
    issue_email_otp(&state, user_row.0, &user_row.1, &user_row.2, &lang_override, "EML_AUTH_002")
        .await?;

    Ok(Json(json!({
        "success": true,
        "email": user_row.1,
        "expire_minutes": state.config.otp_expire_minutes,
        "cooldown_seconds": state.config.otp_resend_cooldown_secs,
    })))
}

#[derive(Deserialize)]
pub struct ChangePasswordOtpRequest {
    pub otp_code: String,
    pub new_password: String,
}

pub async fn change_password_with_otp(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<ChangePasswordOtpRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let email: String = sqlx::query_scalar("SELECT LOWER(email) FROM users WHERE id = $1")
        .bind(auth.user_id)
        .fetch_one(&state.db)
        .await?;

    verify_otp_and_update_password(
        &state,
        &email,
        &req.otp_code,
        &req.new_password,
        Some(auth.user_id),
    )
    .await?;

    Ok(Json(json!({
        "success": true,
        "message": "Password changed successfully"
    })))
}

#[derive(Deserialize)]
pub struct BiometricEnrollRequest {
    pub device_id: String,
    pub device_name: String,
    pub platform: Option<String>,
}

/// Enrolls Fingerprint / FaceID on mobile device; returns a device-scoped secret token
/// to be stored strictly inside hardware-backed Keychain / Android Keystore.
pub async fn biometric_enroll(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<BiometricEnrollRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let raw_bio_token = format!("bio_{}_{}", auth.user_id, Uuid::new_v4());
    let token_hash = sha256_hex(&raw_bio_token);
    let platform = req.platform.unwrap_or_else(|| "flutter".to_string());

    sqlx::query(
        r#"
        INSERT INTO biometric_devices (user_id, device_id, device_name, platform, biometric_token_hash, last_used_at)
        VALUES ($1, $2, $3, $4, $5, NOW())
        ON CONFLICT (user_id, device_id)
        DO UPDATE SET
            device_name = EXCLUDED.device_name,
            platform = EXCLUDED.platform,
            biometric_token_hash = EXCLUDED.biometric_token_hash,
            last_used_at = NOW()
        "#,
    )
    .bind(auth.user_id)
    .bind(req.device_id.trim())
    .bind(req.device_name.trim())
    .bind(platform)
    .bind(token_hash)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "biometric_token": raw_bio_token,
            "device_id": req.device_id
        }
    })))
}

#[derive(Deserialize)]
pub struct BiometricLoginRequest {
    pub device_id: String,
    pub biometric_token: String,
}

pub async fn biometric_login(
    State(state): State<AppState>,
    Json(req): Json<BiometricLoginRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let dev_key = format!("bio_login:{}", req.device_id.trim());
    if !state.check_rate_limit(&dev_key, 20, 300).await {
        return Err(AppError::forbidden_i18n(
            "Quá nhiều lần xác thực sinh trắc học thất bại.",
            "Too many biometric login attempts. Please wait a few minutes.",
            "生体認証ログイン試行回数が上限を超えました。",
        ));
    }

    let token_hash = sha256_hex(&req.biometric_token);
    let user_id: Option<Uuid> = sqlx::query_scalar(
        r#"
        UPDATE biometric_devices
        SET last_used_at = NOW()
        WHERE device_id = $1 AND biometric_token_hash = $2
        RETURNING user_id
        "#,
    )
    .bind(req.device_id.trim())
    .bind(token_hash)
    .fetch_optional(&state.db)
    .await?;

    let uid = user_id
        .ok_or_else(|| AppError::Unauthorized("Biometric token not recognized".to_string()))?;
    state.reset_rate_limit(&dev_key).await;
    let profile = fetch_user_profile(&state.db, uid).await?;
    let session_payload =
        issue_tokens_for_user(&state, &profile, Some(format!("biometric:{}", req.device_id)))
            .await?;

    Ok(Json(json!({
        "success": true,
        "data": session_payload
    })))
}

pub async fn me(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let profile = fetch_user_profile(&state.db, auth.user_id).await?;
    Ok(Json(json!({ "success": true, "data": profile })))
}

#[derive(Deserialize)]
pub struct UpdatePreferencesRequest {
    pub preferred_lang: Option<String>,
    pub full_name: Option<String>,
    pub phone: Option<String>,
    pub phone_note: Option<String>,
    pub avatar_url: Option<String>,
    pub default_pickup_address: Option<String>,
    pub default_dropoff_address: Option<String>,
}

pub async fn update_preferences(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpdatePreferencesRequest>,
) -> AppResult<Json<serde_json::Value>> {
    let cleaned_name = match req.full_name.as_deref() {
        None => None,
        Some(raw) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                return Err(AppError::bad_request_i18n(
                    "Họ và tên không được để trống.",
                    "Full name cannot be empty.",
                    "氏名は空欄にできません。",
                ));
            }
            Some(trimmed.to_string())
        }
    };

    let mut tx = state.db.begin().await?;
    let phone_upd = resolve_user_phone_update(
        &mut *tx,
        auth.user_id,
        req.phone.as_deref(),
        None,
        req.phone_note.as_deref(),
        "SELF",
    )
    .await?;

    let (update_avatar, next_avatar) = match req.avatar_url.as_deref() {
        None => (false, None),
        Some(raw) => {
            let trimmed = raw.trim();
            if trimmed.is_empty() {
                (true, None)
            } else {
                (true, Some(trimmed.to_string()))
            }
        }
    };

    sqlx::query(
        r#"
        UPDATE users
        SET preferred_lang = COALESCE($1, preferred_lang),
            full_name = COALESCE($2, full_name),
            phone = $3,
            previous_phone = $4,
            phone_note = $5,
            phone_history = $6,
            avatar_url = CASE WHEN $7 THEN $8 ELSE avatar_url END
        WHERE id = $9
        "#,
    )
    .bind(req.preferred_lang.as_deref().map(str::trim).filter(|s| !s.is_empty()))
    .bind(cleaned_name)
    .bind(&phone_upd.phone)
    .bind(&phone_upd.previous_phone)
    .bind(&phone_upd.phone_note)
    .bind(&phone_upd.phone_history)
    .bind(update_avatar)
    .bind(next_avatar)
    .bind(auth.user_id)
    .execute(&mut *tx)
    .await?;

    if req.default_pickup_address.is_some() || req.default_dropoff_address.is_some() {
        sqlx::query(
            r#"
            UPDATE passenger_profiles
            SET default_pickup_address = COALESCE($1, default_pickup_address),
                default_dropoff_address = COALESCE($2, default_dropoff_address)
            WHERE user_id = $3
            "#,
        )
        .bind(req.default_pickup_address.as_deref().map(str::trim))
        .bind(req.default_dropoff_address.as_deref().map(str::trim))
        .bind(auth.user_id)
        .execute(&mut *tx)
        .await?;
    }

    tx.commit().await?;

    let profile = fetch_user_profile(&state.db, auth.user_id).await?;
    Ok(Json(json!({ "success": true, "data": profile })))
}

pub fn hash_password_for_master(raw: &str) -> AppResult<String> {
    validate_password_policy(raw)?;
    hash_password_argon2(raw)
}

// ============================================================================
// Neon Auth (Managed Better Auth) EdDSA JWKS / Session Token Verification
// ============================================================================
#[derive(Deserialize)]
pub struct NeonAuthExchangeReq {
    pub neon_jwt: String,
    pub device_info: Option<String>,
    pub client_portal: Option<String>,
}

#[derive(Deserialize, Debug)]
struct NeonJwtClaims {
    pub email: Option<String>,
    pub name: Option<String>,
    pub image: Option<String>,
    pub iss: Option<String>,
}

async fn verify_neon_auth_token(
    state: &AppState,
    raw_token: &str,
) -> AppResult<(String, String, Option<String>)> {
    let token = raw_token.trim();
    if token.is_empty() {
        return Err(AppError::Unauthorized("Empty Neon Auth token".to_string()));
    }

    let jwks_url = state
        .config
        .neon_auth_jwks_url
        .as_deref()
        .ok_or_else(|| AppError::BadRequest("NEON_AUTH_JWKS_URL is not configured".to_string()))?;

    let http = reqwest::Client::builder()
        .timeout(std::time::Duration::from_secs(8))
        .build()
        .map_err(|e| AppError::Internal(format!("HTTP client error: {}", e)))?;

    // 1. Primary path: Verify EdDSA (Ed25519) / JWK signature directly against NEON_AUTH_JWKS_URL
    if token.split('.').count() == 3 {
        let header = jsonwebtoken::decode_header(token)
            .map_err(|_| AppError::Unauthorized("Invalid Neon Auth JWT header".to_string()))?;

        let jwks_res = http
            .get(jwks_url)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("Failed to fetch Neon JWKS: {}", e)))?;

        if jwks_res.status().is_success() {
            if let Ok(body_txt) = jwks_res.text().await {
                if let Ok(jwks) = serde_json::from_str::<jsonwebtoken::jwk::JwkSet>(&body_txt) {
                    let candidate_keys: Vec<&jsonwebtoken::jwk::Jwk> = if let Some(ref kid) = header.kid {
                        let matched: Vec<_> = jwks
                            .keys
                            .iter()
                            .filter(|k| k.common.key_id.as_deref() == Some(kid.as_str()))
                            .collect();
                        if matched.is_empty() {
                            jwks.keys.iter().collect()
                        } else {
                            matched
                        }
                    } else {
                        jwks.keys.iter().collect()
                    };

                    for jwk in candidate_keys {
                        if let Ok(decoding_key) = jsonwebtoken::DecodingKey::from_jwk(jwk) {
                            let mut validation = jsonwebtoken::Validation::new(header.alg);
                            validation.validate_aud = false;
                            if let Ok(decoded) =
                                jsonwebtoken::decode::<NeonJwtClaims>(token, &decoding_key, &validation)
                            {
                                if let Some(ref expected_base) = state.config.neon_auth_base_url {
                                    if let Some(ref iss) = decoded.claims.iss {
                                        let norm_iss = iss.trim_end_matches('/');
                                        let norm_base = expected_base.trim_end_matches('/');
                                        if !norm_iss.starts_with(norm_base) && !norm_base.starts_with(norm_iss) {
                                            return Err(AppError::Unauthorized(
                                                "Neon Auth JWT issuer mismatch".to_string(),
                                            ));
                                        }
                                    }
                                }
                                if let Some(email) = decoded
                                    .claims
                                    .email
                                    .map(|s| s.trim().to_lowercase())
                                    .filter(|s| !s.is_empty())
                                {
                                    let name = decoded
                                        .claims
                                        .name
                                        .map(|s| s.trim().to_string())
                                        .filter(|s| !s.is_empty())
                                        .unwrap_or_else(|| {
                                            email.split('@').next().unwrap_or("Neon User").to_string()
                                        });
                                    return Ok((email, name, decoded.claims.image));
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 2. Fallback path: Verify session via Managed Better Auth `/get-session` endpoint
    if let Some(ref base_url) = state.config.neon_auth_base_url {
        let session_url = format!("{}/get-session", base_url.trim_end_matches('/'));
        if let Ok(resp) = http.get(&session_url).bearer_auth(token).send().await {
            if resp.status().is_success() {
                if let Ok(body_txt) = resp.text().await {
                    if let Ok(val) = serde_json::from_str::<serde_json::Value>(&body_txt) {
                        let user_obj = val.get("user").or_else(|| val.pointer("/data/user"));
                        if let Some(u) = user_obj {
                            if let Some(email) = u
                                .get("email")
                                .and_then(|v| v.as_str())
                                .map(|s| s.trim().to_lowercase())
                                .filter(|s| !s.is_empty())
                            {
                                let name = u
                                    .get("name")
                                    .and_then(|v| v.as_str())
                                    .map(|s| s.trim().to_string())
                                    .filter(|s| !s.is_empty())
                                    .unwrap_or_else(|| {
                                        email.split('@').next().unwrap_or("Neon User").to_string()
                                    });
                                let image = u
                                    .get("image")
                                    .and_then(|v| v.as_str())
                                    .map(|s| s.trim().to_string())
                                    .filter(|s| !s.is_empty());
                                return Ok((email, name, image));
                            }
                        }
                    }
                }
            }
        }
    }

    Err(AppError::Unauthorized(
        "Unable to verify Neon Auth token against NEON_AUTH_JWKS_URL".to_string(),
    ))
}

/// Exchanges a verified Neon Managed Better Auth JWT/session for an RBAC-enabled VnDriveZ session.
pub async fn neon_auth_exchange(
    State(state): State<AppState>,
    Json(req): Json<NeonAuthExchangeReq>,
) -> AppResult<Json<serde_json::Value>> {
    let (email, full_name, avatar_url) = verify_neon_auth_token(&state, &req.neon_jwt).await?;

    let existing: Option<(Uuid, bool)> =
        sqlx::query_as("SELECT id, is_active FROM users WHERE LOWER(email) = $1 LIMIT 1")
            .bind(&email)
            .fetch_optional(&state.db)
            .await?;

    let user_id = if let Some((uid, is_active)) = existing {
        if !is_active {
            return Err(AppError::Forbidden(
                "Account is deactivated by administrator".to_string(),
            ));
        }
        if let Some(ref av) = avatar_url {
            let _ = sqlx::query(
                "UPDATE users SET avatar_url = COALESCE(avatar_url, $1) WHERE id = $2",
            )
            .bind(av)
            .bind(uid)
            .execute(&state.db)
            .await;
        }
        uid
    } else {
        // Auto-link newly registered Neon Auth user with least-privilege 'PASSENGER' role (never admin/dispatcher).
        let random_secret = format!("NeonManagedAuth#{}", Uuid::new_v4());
        let pw_hash = hash_password_argon2(&random_secret)?;

        let new_uid = sqlx::query_scalar::<_, Uuid>(
            r#"
            INSERT INTO users (company_id, email, password_hash, full_name, avatar_url, role, preferred_lang, is_active)
            VALUES (NULL, $1, $2, $3, $4, 'PASSENGER', 'vi', TRUE)
            RETURNING id
            "#,
        )
        .bind(&email)
        .bind(&pw_hash)
        .bind(&full_name)
        .bind(&avatar_url)
        .fetch_one(&state.db)
        .await?;

        let code = format!("CUS-{}", &new_uid.to_string()[..8].to_uppercase());
        let _ = sqlx::query(
            "INSERT INTO passenger_profiles (user_id, customer_code, customer_tier) VALUES ($1, $2, 'INTERNAL_STAFF') ON CONFLICT DO NOTHING",
        )
        .bind(new_uid)
        .bind(code)
        .execute(&state.db)
        .await;

        new_uid
    };

    let profile = fetch_user_profile(&state.db, user_id).await?;
    enforce_portal_role_access(
        &profile.role,
        req.client_portal.as_deref(),
        req.device_info.as_deref(),
    )?;
    let session = issue_tokens_for_user(
        &state,
        &profile,
        Some(
            req.device_info
                .unwrap_or_else(|| "Neon-Managed-Better-Auth".to_string()),
        ),
    )
    .await?;

    Ok(Json(json!({ "success": true, "data": session })))
}
