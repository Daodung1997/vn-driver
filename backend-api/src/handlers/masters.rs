use axum::{
    extract::{Path, Query, State},
    http::{header, HeaderMap, HeaderValue, StatusCode},
    response::{IntoResponse, Response},
    Json,
};
use chrono::{DateTime, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use serde_json::json;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    handlers::auth::hash_password_for_master,
    middleware::auth::AuthUser,
    services::mailer,
    state::AppState,
};

fn normalize_page_limit(page: Option<i64>, limit: Option<i64>) -> (i64, i64, i64) {
    let p = page.unwrap_or(1).max(1);
    let l = limit.unwrap_or(30).clamp(1, 100);
    let offset = (p - 1) * l;
    (p, l, offset)
}

fn like_pattern(q: &Option<String>) -> Option<String> {
    q.as_ref()
        .map(|s| s.trim())
        .filter(|s| !s.is_empty())
        .map(|s| format!("%{}%", s.to_lowercase()))
}

fn clean_opt_str(s: &Option<String>) -> Option<String> {
    s.as_ref()
        .map(|x| x.trim().to_string())
        .filter(|x| !x.is_empty())
}

// ============================================================================
// 0. Dashboard Overview Summary
// ============================================================================
pub async fn dashboard_summary(
    State(state): State<AppState>,
    _auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let total_vehicles: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM vehicles")
        .fetch_one(&state.db)
        .await?;
    let fixed_vehicles: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM vehicles WHERE vehicle_category = 'FIXED'")
            .fetch_one(&state.db)
            .await?;
    let backup_vehicles: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM vehicles WHERE vehicle_category = 'BACKUP'")
            .fetch_one(&state.db)
            .await?;
    let pool_vehicles: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM vehicles WHERE vehicle_category = 'POOL'")
            .fetch_one(&state.db)
            .await?;

    let today_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE scheduled_start::date = CURRENT_DATE AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')",
    )
    .fetch_one(&state.db)
    .await?;

    let active_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status IN ('DEPARTED', 'ARRIVED_PICKUP', 'IN_PROGRESS')",
    )
    .fetch_one(&state.db)
    .await?;

    let today_km: f64 = sqlx::query_scalar(
        "SELECT COALESCE(SUM(GREATEST(gps_driven_km, odometer_driven_km)), 0.0) FROM vehicle_daily_metrics WHERE metric_date = CURRENT_DATE",
    )
    .fetch_one(&state.db)
    .await?;

    let pending_approvals: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM attendance_logs WHERE approval_status = 'PENDING'",
    )
    .fetch_one(&state.db)
    .await?;

    let unack_alerts: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM alerts WHERE is_acknowledged = FALSE")
            .fetch_one(&state.db)
            .await?;

    let unassigned_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status NOT IN ('CANCELLED', 'NOT_EXECUTED') AND (vehicle_id IS NULL OR dispatch_color_status = 'ALERT_RED')",
    )
    .fetch_one(&state.db)
    .await?;

    let hold_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status NOT IN ('CANCELLED', 'NOT_EXECUTED') AND dispatch_color_status = 'HOLD_ORANGE'",
    )
    .fetch_one(&state.db)
    .await?;

    let missing_info_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status NOT IN ('CANCELLED', 'NOT_EXECUTED') AND dispatch_color_status = 'MISSING_YELLOW'",
    )
    .fetch_one(&state.db)
    .await?;

    let total_drivers: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM users WHERE role = 'DRIVER' AND is_active = TRUE")
            .fetch_one(&state.db)
            .await?;

    let total_customers: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM users WHERE role = 'PASSENGER' AND is_active = TRUE",
    )
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "total_vehicles": total_vehicles,
            "fixed_vehicles": fixed_vehicles,
            "backup_vehicles": backup_vehicles,
            "pool_vehicles": pool_vehicles,
            "today_trips": today_trips,
            "active_trips": active_trips,
            "today_km": (today_km * 10.0).round() / 10.0,
            "pending_approvals": pending_approvals,
            "unack_alerts": unack_alerts,
            "unassigned_trips": unassigned_trips,
            "hold_trips": hold_trips,
            "missing_info_trips": missing_info_trips,
            "total_drivers": total_drivers,
            "total_customers": total_customers
        }
    })))
}

// ============================================================================
// 1. System Login Accounts / Users Master (/masters/users)
//    Manages SUPER_ADMIN, DISPATCHER, COMPANY_ADMIN, DRIVER, PASSENGER accounts
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct UserAccountDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub phone_history: serde_json::Value,
    pub full_name: String,
    pub avatar_url: Option<String>,
    pub attachments: serde_json::Value,
    pub role: String,
    pub preferred_lang: String,
    pub is_active: bool,
    pub created_at: DateTime<Utc>,
    pub employee_code: Option<String>,
    pub customer_code: Option<String>,
    pub customer_tier: Option<String>,
    pub active_sessions_count: i64,
    pub biometric_devices_count: i64,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct ActiveSessionDto {
    pub id: Uuid,
    pub device_info: Option<String>,
    pub created_at: DateTime<Utc>,
    pub expires_at: DateTime<Utc>,
}

#[derive(Deserialize)]
pub struct UserAccountFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub role: Option<String>,
    pub is_active: Option<bool>,
    pub company_id: Option<Uuid>,
    pub lang: Option<String>,
    pub scope: Option<String>, // default: web-only ('SUPER_ADMIN','DISPATCHER','COMPANY_ADMIN'); 'all' includes mobile roles for chat peer lookup
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

fn require_web_admin_account_role(role: &str) -> AppResult<()> {
    if !crate::handlers::auth::is_web_admin_role(role) {
        return Err(AppError::bad_request_i18n(
            "Màn Tài khoản chỉ quản lý các tài khoản đăng nhập Web Quản trị (SUPER_ADMIN, DISPATCHER, COMPANY_ADMIN). Lái xe và Khách hàng được cấp quyền đăng nhập App ngầm định tại mục Lái xe và Khách hàng.",
            "Accounts master only manages Web Admin accounts (SUPER_ADMIN, DISPATCHER, COMPANY_ADMIN). Drivers and Customers receive implicit Mobile App access under Drivers and Customers masters.",
            "アカウント管理ではWeb管理画面用ロールのみを管理します。運転手・顧客のアプリ権限は各マスタで自動付与されます。",
        ));
    }
    Ok(())
}

pub async fn list_users(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(filter): Query<UserAccountFilter>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let role_f = clean_opt_str(&filter.role);
    let lang_f = clean_opt_str(&filter.lang);
    let web_only = !matches!(
        filter.scope.as_deref().map(str::trim),
        Some(s) if s.eq_ignore_ascii_case("all")
    );

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM users u
        LEFT JOIN companies c ON c.id = u.company_id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND (NOT $7::bool OR u.role IN ('SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN'))
          AND ($2::text IS NULL OR u.role = $2)
          AND ($3::bool IS NULL OR u.is_active = $3)
          AND ($4::uuid IS NULL OR u.company_id = $4)
          AND ($5::text IS NULL OR u.preferred_lang = $5)
          AND ($6::text IS NULL OR LOWER(
                u.full_name || ' ' || u.email || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                u.role || ' ' || COALESCE(c.name, '')
              ) LIKE $6)
        "#,
    )
    .bind(filter.id)
    .bind(&role_f)
    .bind(filter.is_active)
    .bind(filter.company_id)
    .bind(&lang_f)
    .bind(&pat)
    .bind(web_only)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, UserAccountDto>(
        r#"
        SELECT
            u.id, u.company_id, c.name AS company_name,
            u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history,
            u.full_name, u.avatar_url, u.attachments,
            u.role, u.preferred_lang, u.is_active, u.created_at,
            dp.employee_code,
            pp.customer_code, pp.customer_tier,
            (SELECT COUNT(*) FROM auth_sessions s WHERE s.user_id = u.id AND s.revoked_at IS NULL AND s.expires_at > NOW()) AS active_sessions_count,
            (SELECT COUNT(*) FROM biometric_devices b WHERE b.user_id = u.id) AS biometric_devices_count
        FROM users u
        LEFT JOIN companies c ON c.id = u.company_id
        LEFT JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN passenger_profiles pp ON pp.user_id = u.id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND (NOT $9::bool OR u.role IN ('SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN'))
          AND ($2::text IS NULL OR u.role = $2)
          AND ($3::bool IS NULL OR u.is_active = $3)
          AND ($4::uuid IS NULL OR u.company_id = $4)
          AND ($5::text IS NULL OR u.preferred_lang = $5)
          AND ($6::text IS NULL OR LOWER(
                u.full_name || ' ' || u.email || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                u.role || ' ' || COALESCE(c.name, '')
              ) LIKE $6)
        ORDER BY
            CASE u.role
                WHEN 'SUPER_ADMIN' THEN 1
                WHEN 'DISPATCHER' THEN 2
                WHEN 'COMPANY_ADMIN' THEN 3
                WHEN 'DRIVER' THEN 4
                ELSE 5
            END ASC,
            u.created_at DESC
        LIMIT $7 OFFSET $8
        "#,
    )
    .bind(filter.id)
    .bind(&role_f)
    .bind(filter.is_active)
    .bind(filter.company_id)
    .bind(&lang_f)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .bind(web_only)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let account = sqlx::query_as::<_, UserAccountDto>(
        r#"
        SELECT
            u.id, u.company_id, c.name AS company_name,
            u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history,
            u.full_name, u.avatar_url, u.attachments,
            u.role, u.preferred_lang, u.is_active, u.created_at,
            dp.employee_code,
            pp.customer_code, pp.customer_tier,
            (SELECT COUNT(*) FROM auth_sessions s WHERE s.user_id = u.id AND s.revoked_at IS NULL AND s.expires_at > NOW()) AS active_sessions_count,
            (SELECT COUNT(*) FROM biometric_devices b WHERE b.user_id = u.id) AS biometric_devices_count
        FROM users u
        LEFT JOIN companies c ON c.id = u.company_id
        LEFT JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN passenger_profiles pp ON pp.user_id = u.id
        WHERE u.id = $1 AND u.role IN ('SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN')
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("User account not found".to_string()))?;

    let sessions = sqlx::query_as::<_, ActiveSessionDto>(
        r#"
        SELECT id, device_info, created_at, expires_at
        FROM auth_sessions
        WHERE user_id = $1 AND revoked_at IS NULL AND expires_at > NOW()
        ORDER BY created_at DESC
        LIMIT 10
        "#,
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "account": account,
            "active_sessions": sessions
        }
    })))
}

#[derive(Deserialize)]
pub struct UpsertUserAccountReq {
    pub company_id: Option<Uuid>,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub full_name: String,
    pub avatar_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
    pub role: String,
    pub preferred_lang: Option<String>,
    pub is_active: Option<bool>,
    pub password: Option<String>,
}

pub async fn create_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertUserAccountReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let clean_role = req.role.trim().to_uppercase();
    require_web_admin_account_role(&clean_role)?;
    let pw = req
        .password
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Password@123");
    if pw.len() < 6 {
        return Err(AppError::BadRequest(
            "Password must be at least 6 characters".to_string(),
        ));
    }
    let pw_hash = hash_password_for_master(pw)?;
    let lang = req.preferred_lang.unwrap_or_else(|| "vi".to_string());
    let active = req.is_active.unwrap_or(true);

    let mut tx = state.db.begin().await?;
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let user_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO users (company_id, email, phone, password_hash, full_name, avatar_url, attachments, role, preferred_lang, is_active)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
        RETURNING id
        "#,
    )
    .bind(req.company_id)
    .bind(req.email.trim().to_lowercase())
    .bind(&req.phone)
    .bind(&pw_hash)
    .bind(req.full_name.trim())
    .bind(&req.avatar_url)
    .bind(&att_json)
    .bind(&clean_role)
    .bind(&lang)
    .bind(active)
    .fetch_one(&mut *tx)
    .await?;

    tx.commit().await?;

    let db = state.db.clone();
    let cfg = state.config.clone();
    let recip_email = req.email.trim().to_lowercase();
    let recip_name = req.full_name.trim().to_string();
    let pw_plain = pw.to_string();
    let lang_clone = lang.clone();
    tokio::spawn(async move {
        mailer::send_welcome_credentials_email(
            Some(&db),
            &cfg,
            user_id,
            &recip_email,
            &recip_name,
            "Web Admin Console",
            &recip_email,
            &pw_plain,
            &lang_clone,
        )
        .await;
    });

    Ok(Json(json!({ "success": true, "data": { "id": user_id } })))
}

pub async fn update_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertUserAccountReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let clean_role = req.role.trim().to_uppercase();
    require_web_admin_account_role(&clean_role)?;
    let active = req.is_active.unwrap_or(true);
    if id == auth.user_id && !active {
        return Err(AppError::BadRequest(
            "Cannot deactivate your own active session account".to_string(),
        ));
    }

    let mut tx = state.db.begin().await?;
    let actor_label = format!("ADMIN ({})", auth.email);
    let phone_upd = crate::handlers::auth::resolve_user_phone_update(
        &mut *tx,
        id,
        Some(req.phone.as_deref().unwrap_or("")),
        req.previous_phone.as_deref(),
        req.phone_note.as_deref(),
        &actor_label,
    )
    .await?;

    sqlx::query(
        r#"
        UPDATE users
        SET company_id = $1,
            email = $2,
            phone = $3,
            previous_phone = $4,
            phone_note = $5,
            phone_history = $6,
            full_name = $7,
            role = $8,
            preferred_lang = COALESCE($9, preferred_lang),
            is_active = $10,
            avatar_url = $11,
            attachments = COALESCE($12, attachments)
        WHERE id = $13
        "#,
    )
    .bind(req.company_id)
    .bind(req.email.trim().to_lowercase())
    .bind(&phone_upd.phone)
    .bind(&phone_upd.previous_phone)
    .bind(&phone_upd.phone_note)
    .bind(&phone_upd.phone_history)
    .bind(req.full_name.trim())
    .bind(&clean_role)
    .bind(&req.preferred_lang)
    .bind(active)
    .bind(&req.avatar_url)
    .bind(&req.attachments)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    if let Some(new_pw) = req.password.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        if new_pw.len() < 6 {
            return Err(AppError::BadRequest(
                "Password must be at least 6 characters".to_string(),
            ));
        }
        let pw_hash = hash_password_for_master(new_pw)?;
        sqlx::query("UPDATE users SET password_hash = $1 WHERE id = $2")
            .bind(&pw_hash)
            .bind(id)
            .execute(&mut *tx)
            .await?;
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    if !active {
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    tx.commit().await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn delete_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    if id == auth.user_id {
        return Err(AppError::BadRequest(
            "Cannot delete your own logged-in account".to_string(),
        ));
    }
    sqlx::query("DELETE FROM users WHERE id = $1 AND role IN ('SUPER_ADMIN', 'DISPATCHER', 'COMPANY_ADMIN')")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn revoke_user_sessions(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// 2. Companies Master (/masters/companies)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct CompanyRow {
    pub id: Uuid,
    pub code: String,
    pub name: String,
    pub company_type: String,
    pub tax_code: Option<String>,
    pub contact_person: Option<String>,
    pub contact_phone: Option<String>,
    pub address: Option<String>,
    pub default_lang: String,
    pub monthly_km_quota: f64,
    pub over_km_rate_vnd: f64,
    pub ot_hourly_rate_vnd: f64,
    pub logo_url: Option<String>,
    pub attachments: serde_json::Value,
    pub is_active: bool,
}

#[derive(Deserialize)]
pub struct CompanyFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub company_type: Option<String>,
    pub is_active: Option<bool>,
    pub lang: Option<String>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

pub async fn list_companies(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<CompanyFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let ctype = clean_opt_str(&filter.company_type);
    let lang = clean_opt_str(&filter.lang);

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM companies c
        WHERE ($1::uuid IS NULL OR c.id = $1)
          AND ($2::text IS NULL OR c.company_type = $2)
          AND ($3::bool IS NULL OR c.is_active = $3)
          AND ($4::text IS NULL OR c.default_lang = $4)
          AND ($5::text IS NULL OR LOWER(
                c.name || ' ' || c.code || ' ' || COALESCE(c.address, '') || ' ' || COALESCE(c.contact_person, '')
              ) LIKE $5)
        "#,
    )
    .bind(filter.id)
    .bind(&ctype)
    .bind(filter.is_active)
    .bind(&lang)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, CompanyRow>(
        r#"
        SELECT id, code, name, company_type, tax_code, contact_person, contact_phone,
               address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd,
               logo_url, attachments, is_active
        FROM companies c
        WHERE ($1::uuid IS NULL OR c.id = $1)
          AND ($2::text IS NULL OR c.company_type = $2)
          AND ($3::bool IS NULL OR c.is_active = $3)
          AND ($4::text IS NULL OR c.default_lang = $4)
          AND ($5::text IS NULL OR LOWER(
                c.name || ' ' || c.code || ' ' || COALESCE(c.address, '') || ' ' || COALESCE(c.contact_person, '')
              ) LIKE $5)
        ORDER BY company_type ASC, name ASC
        LIMIT $6 OFFSET $7
        "#,
    )
    .bind(filter.id)
    .bind(&ctype)
    .bind(filter.is_active)
    .bind(&lang)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_company(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let company = sqlx::query_as::<_, CompanyRow>(
        r#"
        SELECT id, code, name, company_type, tax_code, contact_person, contact_phone,
               address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd,
               logo_url, attachments, is_active
        FROM companies
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Company not found".to_string()))?;

    let vehicles_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM vehicles WHERE company_id = $1")
        .bind(id)
        .fetch_one(&state.db)
        .await?;
    let users_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM users WHERE company_id = $1")
        .bind(id)
        .fetch_one(&state.db)
        .await?;
    let trips_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM dispatch_trips WHERE company_id = $1")
        .bind(id)
        .fetch_one(&state.db)
        .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "company": company,
            "stats": {
                "vehicles_count": vehicles_count,
                "users_count": users_count,
                "trips_count": trips_count
            }
        }
    })))
}

#[derive(Deserialize)]
pub struct UpsertCompanyReq {
    pub code: String,
    pub name: String,
    pub company_type: String,
    pub tax_code: Option<String>,
    pub contact_person: Option<String>,
    pub contact_phone: Option<String>,
    pub address: Option<String>,
    pub default_lang: Option<String>,
    pub monthly_km_quota: Option<f64>,
    pub over_km_rate_vnd: Option<f64>,
    pub ot_hourly_rate_vnd: Option<f64>,
    pub logo_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
    pub is_active: Option<bool>,
}

pub async fn create_company(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertCompanyReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let row = sqlx::query_as::<_, CompanyRow>(
        r#"
        INSERT INTO companies (
            code, name, company_type, tax_code, contact_person, contact_phone, address,
            default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd,
            logo_url, attachments, is_active
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8, 'vi'), COALESCE($9, 2500), COALESCE($10, 8500), COALESCE($11, 95000), $12, $13, COALESCE($14, TRUE))
        RETURNING id, code, name, company_type, tax_code, contact_person, contact_phone, address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd, logo_url, attachments, is_active
        "#,
    )
    .bind(req.code.trim().to_uppercase())
    .bind(req.name.trim())
    .bind(&req.company_type)
    .bind(&req.tax_code)
    .bind(&req.contact_person)
    .bind(&req.contact_phone)
    .bind(&req.address)
    .bind(&req.default_lang)
    .bind(req.monthly_km_quota)
    .bind(req.over_km_rate_vnd)
    .bind(req.ot_hourly_rate_vnd)
    .bind(&req.logo_url)
    .bind(&att_json)
    .bind(req.is_active)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": row })))
}

pub async fn update_company(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertCompanyReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let row = sqlx::query_as::<_, CompanyRow>(
        r#"
        UPDATE companies
        SET code = $1, name = $2, company_type = $3, tax_code = $4, contact_person = $5,
            contact_phone = $6, address = $7, default_lang = COALESCE($8, default_lang),
            monthly_km_quota = COALESCE($9, monthly_km_quota),
            over_km_rate_vnd = COALESCE($10, over_km_rate_vnd),
            ot_hourly_rate_vnd = COALESCE($11, ot_hourly_rate_vnd),
            is_active = COALESCE($12, is_active),
            logo_url = $13,
            attachments = COALESCE($14, attachments)
        WHERE id = $15
        RETURNING id, code, name, company_type, tax_code, contact_person, contact_phone, address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd, logo_url, attachments, is_active
        "#,
    )
    .bind(req.code.trim().to_uppercase())
    .bind(req.name.trim())
    .bind(&req.company_type)
    .bind(&req.tax_code)
    .bind(&req.contact_person)
    .bind(&req.contact_phone)
    .bind(&req.address)
    .bind(&req.default_lang)
    .bind(req.monthly_km_quota)
    .bind(req.over_km_rate_vnd)
    .bind(req.ot_hourly_rate_vnd)
    .bind(req.is_active)
    .bind(&req.logo_url)
    .bind(&req.attachments)
    .bind(id)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": row })))
}

pub async fn delete_company(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM companies WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// 3. Vehicles Master (/masters/vehicles)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct VehicleMasterDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub fixed_driver_id: Option<Uuid>,
    pub fixed_driver_name: Option<String>,
    pub fixed_driver_phone: Option<String>,
    pub code: String,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub color: String,
    pub seat_capacity: i32,
    pub manufacture_year: i32,
    pub branch_code: String,
    pub equipments: Vec<String>,
    pub old_plate_number: Option<String>,
    pub fixed_route_code: Option<String>,
    pub vehicle_category: String,
    pub status: String,
    pub current_odometer_km: f64,
    pub fuel_norm_l_per_100km: f64,
    pub inspection_expiry: Option<NaiveDate>,
    pub insurance_expiry: Option<NaiveDate>,
    pub next_maintenance_km: f64,
    pub parked_watch_enabled: bool,
    pub last_lat: Option<f64>,
    pub last_lng: Option<f64>,
    pub last_speed_kmh: f64,
    pub today_km: f64,
    pub image_url: Option<String>,
    pub attachments: serde_json::Value,
}

#[derive(Deserialize)]
pub struct VehicleFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub category: Option<String>,
    pub status: Option<String>,
    pub company_id: Option<Uuid>,
    pub branch: Option<String>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

pub async fn list_vehicles(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<VehicleFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let cat = clean_opt_str(&filter.category);
    let st = clean_opt_str(&filter.status);
    let br = clean_opt_str(&filter.branch);

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM vehicles v
        LEFT JOIN users u ON u.id = v.fixed_driver_id
        LEFT JOIN companies c ON c.id = v.company_id
        WHERE ($1::uuid IS NULL OR v.id = $1)
          AND ($2::text IS NULL OR v.vehicle_category = $2)
          AND ($3::text IS NULL OR v.status = $3)
          AND ($4::uuid IS NULL OR v.company_id = $4)
          AND ($5::text IS NULL OR v.branch_code = $5)
          AND ($6::text IS NULL OR LOWER(
                v.plate_number || ' ' || v.code || ' ' || v.brand || ' ' || v.model || ' ' ||
                COALESCE(u.full_name, '') || ' ' || COALESCE(c.name, '')
              ) LIKE $6)
        "#,
    )
    .bind(filter.id)
    .bind(&cat)
    .bind(&st)
    .bind(filter.company_id)
    .bind(&br)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, VehicleMasterDto>(
        r#"
        SELECT
            v.id, v.company_id, c.name AS company_name,
            v.fixed_driver_id, u.full_name AS fixed_driver_name, u.phone AS fixed_driver_phone,
            v.code, v.plate_number, v.brand, v.model, v.color,
            v.seat_capacity, v.manufacture_year, v.branch_code, v.equipments,
            v.old_plate_number, v.fixed_route_code,
            v.vehicle_category, v.status,
            v.current_odometer_km, v.fuel_norm_l_per_100km,
            v.inspection_expiry, v.insurance_expiry, v.next_maintenance_km,
            v.parked_watch_enabled, v.last_lat, v.last_lng, v.last_speed_kmh,
            COALESCE(dm.gps_driven_km, 0.0) AS today_km,
            v.image_url, v.attachments
        FROM vehicles v
        LEFT JOIN companies c ON c.id = v.company_id
        LEFT JOIN users u ON u.id = v.fixed_driver_id
        LEFT JOIN vehicle_daily_metrics dm ON dm.vehicle_id = v.id AND dm.metric_date = CURRENT_DATE
        WHERE ($1::uuid IS NULL OR v.id = $1)
          AND ($2::text IS NULL OR v.vehicle_category = $2)
          AND ($3::text IS NULL OR v.status = $3)
          AND ($4::uuid IS NULL OR v.company_id = $4)
          AND ($5::text IS NULL OR v.branch_code = $5)
          AND ($6::text IS NULL OR LOWER(
                v.plate_number || ' ' || v.code || ' ' || v.brand || ' ' || v.model || ' ' ||
                COALESCE(u.full_name, '') || ' ' || COALESCE(c.name, '')
              ) LIKE $6)
        ORDER BY v.branch_code ASC, v.code ASC
        LIMIT $7 OFFSET $8
        "#,
    )
    .bind(filter.id)
    .bind(&cat)
    .bind(&st)
    .bind(filter.company_id)
    .bind(&br)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_vehicle(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let vehicle = sqlx::query_as::<_, VehicleMasterDto>(
        r#"
        SELECT
            v.id, v.company_id, c.name AS company_name,
            v.fixed_driver_id, u.full_name AS fixed_driver_name, u.phone AS fixed_driver_phone,
            v.code, v.plate_number, v.brand, v.model, v.color,
            v.seat_capacity, v.manufacture_year, v.branch_code, v.equipments,
            v.old_plate_number, v.fixed_route_code,
            v.vehicle_category, v.status,
            v.current_odometer_km, v.fuel_norm_l_per_100km,
            v.inspection_expiry, v.insurance_expiry, v.next_maintenance_km,
            v.parked_watch_enabled, v.last_lat, v.last_lng, v.last_speed_kmh,
            COALESCE(dm.gps_driven_km, 0.0) AS today_km,
            v.image_url, v.attachments
        FROM vehicles v
        LEFT JOIN companies c ON c.id = v.company_id
        LEFT JOIN users u ON u.id = v.fixed_driver_id
        LEFT JOIN vehicle_daily_metrics dm ON dm.vehicle_id = v.id AND dm.metric_date = CURRENT_DATE
        WHERE v.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Vehicle not found".to_string()))?;

    let total_trips: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM dispatch_trips WHERE vehicle_id = $1")
            .bind(id)
            .fetch_one(&state.db)
            .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "vehicle": vehicle,
            "total_trips": total_trips
        }
    })))
}

#[derive(Deserialize)]
pub struct UpsertVehicleReq {
    pub company_id: Option<Uuid>,
    pub fixed_driver_id: Option<Uuid>,
    pub code: String,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub color: Option<String>,
    pub seat_capacity: i32,
    pub manufacture_year: Option<i32>,
    pub branch_code: Option<String>,
    pub old_plate_number: Option<String>,
    pub equipments: Option<Vec<String>>,
    pub vehicle_category: String,
    pub status: Option<String>,
    pub current_odometer_km: Option<f64>,
    pub fuel_norm_l_per_100km: Option<f64>,
    pub inspection_expiry: Option<NaiveDate>,
    pub insurance_expiry: Option<NaiveDate>,
    pub next_maintenance_km: Option<f64>,
    pub image_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
}

pub async fn ensure_vehicle_fixed_driver(pool: &sqlx::PgPool, driver_id: Option<Uuid>) -> AppResult<Uuid> {
    let did = driver_id.ok_or_else(|| {
        AppError::bad_request_i18n(
            "Mỗi phương tiện phải được gán 1 Lái xe cố định (mặc định)",
            "Each vehicle must be assigned a fixed default driver",
            "各車両には専属ドライバーを1名割り当てる必要があります",
        )
    })?;
    let valid: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM users WHERE id = $1 AND role = 'DRIVER')",
    )
    .bind(did)
    .fetch_one(pool)
    .await?;
    if !valid {
        return Err(AppError::bad_request_i18n(
            "Lái xe cố định được chọn không hợp lệ hoặc không thuộc vai trò Tài xế",
            "Selected fixed driver is invalid or does not have DRIVER role",
            "選択された専属ドライバーが無効です",
        ));
    }
    Ok(did)
}

pub async fn create_vehicle(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertVehicleReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let fixed_driver_id = ensure_vehicle_fixed_driver(&state.db, req.fixed_driver_id).await?;
    let eq = req.equipments.unwrap_or_default();
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO vehicles (
            company_id, fixed_driver_id, code, plate_number, brand, model, color,
            seat_capacity, manufacture_year, branch_code, old_plate_number, equipments,
            vehicle_category, status,
            current_odometer_km, fuel_norm_l_per_100km, inspection_expiry, insurance_expiry, next_maintenance_km,
            image_url, attachments,
            last_lat, last_lng, last_seen_at
        )
        VALUES ($1, $2, $3, $4, $5, $6, COALESCE($7, 'Black'),
                $8, COALESCE($9, 2024), COALESCE($10, 'HANOI'), $11, $12,
                $13, COALESCE($14, 'AVAILABLE'),
                COALESCE($15, 0), COALESCE($16, 8.5), $17, $18, COALESCE($19, 50000),
                $20, $21,
                21.0285, 105.8542, NOW())
        RETURNING id
        "#,
    )
    .bind(req.company_id)
    .bind(fixed_driver_id)
    .bind(req.code.trim().to_uppercase())
    .bind(req.plate_number.trim().to_uppercase())
    .bind(req.brand.trim())
    .bind(req.model.trim())
    .bind(req.color)
    .bind(req.seat_capacity)
    .bind(req.manufacture_year)
    .bind(req.branch_code)
    .bind(req.old_plate_number)
    .bind(eq)
    .bind(&req.vehicle_category)
    .bind(req.status)
    .bind(req.current_odometer_km)
    .bind(req.fuel_norm_l_per_100km)
    .bind(req.inspection_expiry)
    .bind(req.insurance_expiry)
    .bind(req.next_maintenance_km)
    .bind(&req.image_url)
    .bind(&att_json)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": { "id": id } })))
}

pub async fn update_vehicle(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertVehicleReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let fixed_driver_id = ensure_vehicle_fixed_driver(&state.db, req.fixed_driver_id).await?;
    sqlx::query(
        r#"
        UPDATE vehicles
        SET company_id = $1,
            fixed_driver_id = $2,
            code = $3,
            plate_number = $4,
            brand = $5,
            model = $6,
            color = COALESCE($7, color),
            seat_capacity = $8,
            manufacture_year = COALESCE($9, manufacture_year),
            branch_code = COALESCE($10, branch_code),
            old_plate_number = $11,
            equipments = COALESCE($12, equipments),
            vehicle_category = $13,
            status = COALESCE($14, status),
            current_odometer_km = COALESCE($15, current_odometer_km),
            fuel_norm_l_per_100km = COALESCE($16, fuel_norm_l_per_100km),
            inspection_expiry = $17,
            insurance_expiry = $18,
            next_maintenance_km = COALESCE($19, next_maintenance_km),
            image_url = $20,
            attachments = COALESCE($21, attachments)
        WHERE id = $22
        "#,
    )
    .bind(req.company_id)
    .bind(fixed_driver_id)
    .bind(req.code.trim().to_uppercase())
    .bind(req.plate_number.trim().to_uppercase())
    .bind(req.brand.trim())
    .bind(req.model.trim())
    .bind(req.color)
    .bind(req.seat_capacity)
    .bind(req.manufacture_year)
    .bind(req.branch_code)
    .bind(req.old_plate_number)
    .bind(req.equipments)
    .bind(&req.vehicle_category)
    .bind(req.status)
    .bind(req.current_odometer_km)
    .bind(req.fuel_norm_l_per_100km)
    .bind(req.inspection_expiry)
    .bind(req.insurance_expiry)
    .bind(req.next_maintenance_km)
    .bind(&req.image_url)
    .bind(&req.attachments)
    .bind(id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({ "success": true })))
}

pub async fn delete_vehicle(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM vehicles WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// 4. Drivers Master (/masters/drivers)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct DriverMasterDto {
    pub user_id: Uuid,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub phone_history: serde_json::Value,
    pub full_name: String,
    pub avatar_url: Option<String>,
    pub license_image_url: Option<String>,
    pub attachments: serde_json::Value,
    pub preferred_lang: String,
    pub is_active: bool,
    pub employee_code: String,
    pub license_number: String,
    pub license_class: String,
    pub license_expiry: NaiveDate,
    pub driver_type: String,
    pub spoken_languages: Vec<String>,
    pub safety_score: i32,
    pub shift_status: String,
    pub branch_code: String,
    pub personal_constraint_note: Option<String>,
    pub restricted_client_note: Option<String>,
    pub notes: Option<String>,
    pub fixed_vehicle_id: Option<Uuid>,
    pub fixed_vehicle_plate: Option<String>,
    pub fixed_vehicle_model: Option<String>,
}

#[derive(Deserialize)]
pub struct DriverFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub branch: Option<String>,
    pub license_class: Option<String>,
    pub driver_type: Option<String>,
    pub shift_status: Option<String>,
    pub spoken_lang: Option<String>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

pub async fn list_drivers(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<DriverFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let br = clean_opt_str(&filter.branch);
    let lic = clean_opt_str(&filter.license_class);
    let dtype = clean_opt_str(&filter.driver_type);
    let sstatus = clean_opt_str(&filter.shift_status);
    let slang = clean_opt_str(&filter.spoken_lang).map(|s| s.to_lowercase());

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM users u
        INNER JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN vehicles v ON v.fixed_driver_id = u.id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND ($2::text IS NULL OR dp.branch_code = $2)
          AND ($3::text IS NULL OR dp.license_class = $3)
          AND ($4::text IS NULL OR dp.driver_type = $4)
          AND ($5::text IS NULL OR dp.shift_status = $5)
          AND ($7::text IS NULL OR $7 = ANY(dp.spoken_languages))
          AND ($6::text IS NULL OR LOWER(
                u.full_name || ' ' || dp.employee_code || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                u.email || ' ' || dp.license_class || ' ' || COALESCE(v.plate_number, '')
              ) LIKE $6)
        "#,
    )
    .bind(filter.id)
    .bind(&br)
    .bind(&lic)
    .bind(&dtype)
    .bind(&sstatus)
    .bind(&pat)
    .bind(&slang)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, DriverMasterDto>(
        r#"
        SELECT
            u.id AS user_id, u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history, u.full_name,
            u.avatar_url, dp.license_image_url, dp.attachments,
            u.preferred_lang, u.is_active,
            dp.employee_code, dp.license_number, dp.license_class, dp.license_expiry,
            dp.driver_type, dp.spoken_languages, dp.safety_score, dp.shift_status,
            dp.branch_code, dp.personal_constraint_note, dp.restricted_client_note, dp.notes,
            v.id AS fixed_vehicle_id, v.plate_number AS fixed_vehicle_plate,
            (v.brand || ' ' || v.model) AS fixed_vehicle_model
        FROM users u
        INNER JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN vehicles v ON v.fixed_driver_id = u.id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND ($2::text IS NULL OR dp.branch_code = $2)
          AND ($3::text IS NULL OR dp.license_class = $3)
          AND ($4::text IS NULL OR dp.driver_type = $4)
          AND ($5::text IS NULL OR dp.shift_status = $5)
          AND ($9::text IS NULL OR $9 = ANY(dp.spoken_languages))
          AND ($6::text IS NULL OR LOWER(
                u.full_name || ' ' || dp.employee_code || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                u.email || ' ' || dp.license_class || ' ' || COALESCE(v.plate_number, '')
              ) LIKE $6)
        ORDER BY dp.employee_code ASC
        LIMIT $7 OFFSET $8
        "#,
    )
    .bind(filter.id)
    .bind(&br)
    .bind(&lic)
    .bind(&dtype)
    .bind(&sstatus)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .bind(&slang)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_driver(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let driver = sqlx::query_as::<_, DriverMasterDto>(
        r#"
        SELECT
            u.id AS user_id, u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history, u.full_name,
            u.avatar_url, dp.license_image_url, dp.attachments,
            u.preferred_lang, u.is_active,
            dp.employee_code, dp.license_number, dp.license_class, dp.license_expiry,
            dp.driver_type, dp.spoken_languages, dp.safety_score, dp.shift_status,
            dp.branch_code, dp.personal_constraint_note, dp.restricted_client_note, dp.notes,
            v.id AS fixed_vehicle_id, v.plate_number AS fixed_vehicle_plate,
            (v.brand || ' ' || v.model) AS fixed_vehicle_model
        FROM users u
        INNER JOIN driver_profiles dp ON dp.user_id = u.id
        LEFT JOIN vehicles v ON v.fixed_driver_id = u.id
        WHERE u.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Driver not found".to_string()))?;

    let total_trips: i64 =
        sqlx::query_scalar("SELECT COUNT(*) FROM dispatch_trips WHERE driver_id = $1")
            .bind(id)
            .fetch_one(&state.db)
            .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "driver": driver,
            "total_trips": total_trips
        }
    })))
}

#[derive(Deserialize)]
pub struct UpsertDriverReq {
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub password: Option<String>,
    pub full_name: String,
    pub is_active: Option<bool>,
    pub employee_code: String,
    pub license_number: String,
    pub license_class: String,
    pub license_expiry: NaiveDate,
    pub driver_type: String,
    pub shift_status: Option<String>,
    pub safety_score: Option<i32>,
    pub branch_code: Option<String>,
    pub spoken_languages: Option<Vec<String>>,
    pub personal_constraint_note: Option<String>,
    pub restricted_client_note: Option<String>,
    pub notes: Option<String>,
    pub avatar_url: Option<String>,
    pub license_image_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
}

pub async fn create_driver(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertDriverReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let pw = req
        .password
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Password@123");
    let pw_hash = hash_password_for_master(pw)?;
    let langs = req
        .spoken_languages
        .unwrap_or_else(|| vec!["vi".to_string()]);

    let mut tx = state.db.begin().await?;
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let user_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO users (company_id, email, phone, password_hash, full_name, avatar_url, role, preferred_lang, is_active)
        VALUES ($1, $2, $3, $4, $5, $6, 'DRIVER', 'vi', COALESCE($7, TRUE))
        RETURNING id
        "#,
    )
    .bind(auth.company_id)
    .bind(req.email.trim().to_lowercase())
    .bind(&req.phone)
    .bind(&pw_hash)
    .bind(req.full_name.trim())
    .bind(&req.avatar_url)
    .bind(req.is_active)
    .fetch_one(&mut *tx)
    .await?;

    sqlx::query(
        r#"
        INSERT INTO driver_profiles (
            user_id, employee_code, license_number, license_class, license_expiry,
            driver_type, shift_status, safety_score, branch_code, spoken_languages,
            personal_constraint_note, restricted_client_note, notes,
            license_image_url, attachments
        )
        VALUES ($1, $2, $3, $4, $5, $6, COALESCE($7, 'ON_DUTY'), COALESCE($8, 95), COALESCE($9, 'HANOI'), $10, $11, $12, $13, $14, $15)
        "#,
    )
    .bind(user_id)
    .bind(req.employee_code.trim().to_uppercase())
    .bind(req.license_number.trim())
    .bind(&req.license_class)
    .bind(req.license_expiry)
    .bind(&req.driver_type)
    .bind(&req.shift_status)
    .bind(req.safety_score)
    .bind(&req.branch_code)
    .bind(&langs)
    .bind(&req.personal_constraint_note)
    .bind(&req.restricted_client_note)
    .bind(&req.notes)
    .bind(&req.license_image_url)
    .bind(&att_json)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;

    let db = state.db.clone();
    let cfg = state.config.clone();
    let recip_email = req.email.trim().to_lowercase();
    let recip_name = req.full_name.trim().to_string();
    let login_id = req.phone.as_deref().filter(|s| !s.trim().is_empty()).unwrap_or(&recip_email).to_string();
    let pw_plain = pw.to_string();
    tokio::spawn(async move {
        mailer::send_welcome_credentials_email(
            Some(&db),
            &cfg,
            user_id,
            &recip_email,
            &recip_name,
            "Driver App",
            &login_id,
            &pw_plain,
            "vi",
        )
        .await;
    });

    Ok(Json(json!({ "success": true, "data": { "user_id": user_id } })))
}

pub async fn update_driver(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertDriverReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let mut tx = state.db.begin().await?;
    let actor_label = format!("ADMIN ({})", auth.email);
    let phone_upd = crate::handlers::auth::resolve_user_phone_update(
        &mut *tx,
        id,
        Some(req.phone.as_deref().unwrap_or("")),
        req.previous_phone.as_deref(),
        req.phone_note.as_deref(),
        &actor_label,
    )
    .await?;

    sqlx::query(
        r#"
        UPDATE users
        SET email = $1,
            phone = $2,
            previous_phone = $3,
            phone_note = $4,
            phone_history = $5,
            full_name = $6,
            role = 'DRIVER',
            is_active = COALESCE($7, is_active),
            avatar_url = $8
        WHERE id = $9
        "#,
    )
    .bind(req.email.trim().to_lowercase())
    .bind(&phone_upd.phone)
    .bind(&phone_upd.previous_phone)
    .bind(&phone_upd.phone_note)
    .bind(&phone_upd.phone_history)
    .bind(req.full_name.trim())
    .bind(req.is_active)
    .bind(&req.avatar_url)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    if let Some(new_pw) = req.password.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        if new_pw.len() < 6 {
            return Err(AppError::BadRequest(
                "Password must be at least 6 characters".to_string(),
            ));
        }
        let pw_hash = hash_password_for_master(new_pw)?;
        sqlx::query("UPDATE users SET password_hash = $1 WHERE id = $2")
            .bind(&pw_hash)
            .bind(id)
            .execute(&mut *tx)
            .await?;
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    if req.is_active == Some(false) {
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    sqlx::query(
        r#"
        UPDATE driver_profiles
        SET employee_code = $1,
            license_number = $2,
            license_class = $3,
            license_expiry = $4,
            driver_type = $5,
            shift_status = COALESCE($6, shift_status),
            safety_score = COALESCE($7, safety_score),
            branch_code = COALESCE($8, branch_code),
            spoken_languages = COALESCE($9, spoken_languages),
            personal_constraint_note = $10,
            restricted_client_note = $11,
            notes = $12,
            license_image_url = $13,
            attachments = COALESCE($14, attachments)
        WHERE user_id = $15
        "#,
    )
    .bind(req.employee_code.trim().to_uppercase())
    .bind(req.license_number.trim())
    .bind(&req.license_class)
    .bind(req.license_expiry)
    .bind(&req.driver_type)
    .bind(&req.shift_status)
    .bind(req.safety_score)
    .bind(&req.branch_code)
    .bind(&req.spoken_languages)
    .bind(&req.personal_constraint_note)
    .bind(&req.restricted_client_note)
    .bind(&req.notes)
    .bind(&req.license_image_url)
    .bind(&req.attachments)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn delete_driver(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM users WHERE id = $1 AND role = 'DRIVER'")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// 5. Customers / Passengers Master (/masters/customers)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct CustomerMasterDto {
    pub user_id: Uuid,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub phone_history: serde_json::Value,
    pub full_name: String,
    pub avatar_url: Option<String>,
    pub attachments: serde_json::Value,
    pub preferred_lang: String,
    pub is_active: bool,
    pub customer_code: String,
    pub customer_tier: String,
    pub dedicated_vehicle_id: Option<Uuid>,
    pub dedicated_vehicle_plate: Option<String>,
    pub default_pickup_address: Option<String>,
    pub default_dropoff_address: Option<String>,
    pub can_approve_ot: bool,
    pub job_title: Option<String>,
}

#[derive(Deserialize)]
pub struct CustomerFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub tier: Option<String>,
    pub company_id: Option<Uuid>,
    pub lang: Option<String>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

pub async fn list_customers(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<CustomerFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let tier = clean_opt_str(&filter.tier);
    let lang = clean_opt_str(&filter.lang);

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM users u
        INNER JOIN passenger_profiles pp ON pp.user_id = u.id
        LEFT JOIN companies c ON c.id = u.company_id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND ($2::text IS NULL OR pp.customer_tier = $2)
          AND ($3::uuid IS NULL OR u.company_id = $3)
          AND ($4::text IS NULL OR u.preferred_lang = $4)
          AND ($5::text IS NULL OR LOWER(
                u.full_name || ' ' || pp.customer_code || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                COALESCE(c.name, '') || ' ' || u.email
              ) LIKE $5)
        "#,
    )
    .bind(filter.id)
    .bind(&tier)
    .bind(filter.company_id)
    .bind(&lang)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, CustomerMasterDto>(
        r#"
        SELECT
            u.id AS user_id, u.company_id, c.name AS company_name,
            u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history, u.full_name, u.avatar_url, pp.attachments,
            u.preferred_lang, u.is_active,
            pp.customer_code, pp.customer_tier,
            pp.dedicated_vehicle_id, v.plate_number AS dedicated_vehicle_plate,
            pp.default_pickup_address, pp.default_dropoff_address,
            pp.can_approve_ot, pp.job_title
        FROM users u
        INNER JOIN passenger_profiles pp ON pp.user_id = u.id
        LEFT JOIN companies c ON c.id = u.company_id
        LEFT JOIN vehicles v ON v.id = pp.dedicated_vehicle_id
        WHERE ($1::uuid IS NULL OR u.id = $1)
          AND ($2::text IS NULL OR pp.customer_tier = $2)
          AND ($3::uuid IS NULL OR u.company_id = $3)
          AND ($4::text IS NULL OR u.preferred_lang = $4)
          AND ($5::text IS NULL OR LOWER(
                u.full_name || ' ' || pp.customer_code || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(u.phone_note, '') || ' ' ||
                COALESCE(c.name, '') || ' ' || u.email
              ) LIKE $5)
        ORDER BY pp.customer_code ASC
        LIMIT $6 OFFSET $7
        "#,
    )
    .bind(filter.id)
    .bind(&tier)
    .bind(filter.company_id)
    .bind(&lang)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_customer(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let customer = sqlx::query_as::<_, CustomerMasterDto>(
        r#"
        SELECT
            u.id AS user_id, u.company_id, c.name AS company_name,
            u.email, u.phone, u.previous_phone, u.phone_note, u.phone_history, u.full_name, u.avatar_url, pp.attachments,
            u.preferred_lang, u.is_active,
            pp.customer_code, pp.customer_tier,
            pp.dedicated_vehicle_id, v.plate_number AS dedicated_vehicle_plate,
            pp.default_pickup_address, pp.default_dropoff_address,
            pp.can_approve_ot, pp.job_title
        FROM users u
        INNER JOIN passenger_profiles pp ON pp.user_id = u.id
        LEFT JOIN companies c ON c.id = u.company_id
        LEFT JOIN vehicles v ON v.id = pp.dedicated_vehicle_id
        WHERE u.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Customer not found".to_string()))?;

    let total_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE primary_passenger_id = $1",
    )
    .bind(id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "customer": customer,
            "total_trips": total_trips
        }
    })))
}

#[derive(Deserialize)]
pub struct UpsertCustomerReq {
    pub company_id: Option<Uuid>,
    pub email: String,
    pub phone: Option<String>,
    pub previous_phone: Option<String>,
    pub phone_note: Option<String>,
    pub password: Option<String>,
    pub full_name: String,
    pub preferred_lang: Option<String>,
    pub is_active: Option<bool>,
    pub customer_code: String,
    pub customer_tier: String,
    pub dedicated_vehicle_id: Option<Uuid>,
    pub default_pickup_address: Option<String>,
    pub default_dropoff_address: Option<String>,
    pub can_approve_ot: Option<bool>,
    pub job_title: Option<String>,
    pub avatar_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
}

pub async fn create_customer(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertCustomerReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let pw = req
        .password
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or("Password@123");
    let pw_hash = hash_password_for_master(pw)?;
    let lang = req.preferred_lang.unwrap_or_else(|| "vi".to_string());

    let mut tx = state.db.begin().await?;
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let user_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO users (company_id, email, phone, password_hash, full_name, avatar_url, role, preferred_lang, is_active)
        VALUES ($1, $2, $3, $4, $5, $6, 'PASSENGER', $7, COALESCE($8, TRUE))
        RETURNING id
        "#,
    )
    .bind(req.company_id)
    .bind(req.email.trim().to_lowercase())
    .bind(&req.phone)
    .bind(&pw_hash)
    .bind(req.full_name.trim())
    .bind(&req.avatar_url)
    .bind(&lang)
    .bind(req.is_active)
    .fetch_one(&mut *tx)
    .await?;

    sqlx::query(
        r#"
        INSERT INTO passenger_profiles (
            user_id, customer_code, customer_tier, dedicated_vehicle_id,
            default_pickup_address, default_dropoff_address, can_approve_ot, job_title, attachments
        )
        VALUES ($1, $2, $3, $4, $5, $6, COALESCE($7, FALSE), $8, $9)
        "#,
    )
    .bind(user_id)
    .bind(req.customer_code.trim().to_uppercase())
    .bind(&req.customer_tier)
    .bind(req.dedicated_vehicle_id)
    .bind(&req.default_pickup_address)
    .bind(&req.default_dropoff_address)
    .bind(req.can_approve_ot)
    .bind(&req.job_title)
    .bind(&att_json)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;

    let db = state.db.clone();
    let cfg = state.config.clone();
    let recip_email = req.email.trim().to_lowercase();
    let recip_name = req.full_name.trim().to_string();
    let login_id = req.phone.as_deref().filter(|s| !s.trim().is_empty()).unwrap_or(&recip_email).to_string();
    let pw_plain = pw.to_string();
    let lang_clone = lang.clone();
    tokio::spawn(async move {
        mailer::send_welcome_credentials_email(
            Some(&db),
            &cfg,
            user_id,
            &recip_email,
            &recip_name,
            "Customer App",
            &login_id,
            &pw_plain,
            &lang_clone,
        )
        .await;
    });

    Ok(Json(json!({ "success": true, "data": { "user_id": user_id } })))
}

pub async fn update_customer(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertCustomerReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let mut tx = state.db.begin().await?;
    let actor_label = format!("ADMIN ({})", auth.email);
    let phone_upd = crate::handlers::auth::resolve_user_phone_update(
        &mut *tx,
        id,
        Some(req.phone.as_deref().unwrap_or("")),
        req.previous_phone.as_deref(),
        req.phone_note.as_deref(),
        &actor_label,
    )
    .await?;

    sqlx::query(
        r#"
        UPDATE users
        SET company_id = $1,
            email = $2,
            phone = $3,
            previous_phone = $4,
            phone_note = $5,
            phone_history = $6,
            full_name = $7,
            role = 'PASSENGER',
            preferred_lang = COALESCE($8, preferred_lang),
            is_active = COALESCE($9, is_active),
            avatar_url = $10
        WHERE id = $11
        "#,
    )
    .bind(req.company_id)
    .bind(req.email.trim().to_lowercase())
    .bind(&phone_upd.phone)
    .bind(&phone_upd.previous_phone)
    .bind(&phone_upd.phone_note)
    .bind(&phone_upd.phone_history)
    .bind(req.full_name.trim())
    .bind(&req.preferred_lang)
    .bind(req.is_active)
    .bind(&req.avatar_url)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    if let Some(new_pw) = req.password.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        if new_pw.len() < 6 {
            return Err(AppError::BadRequest(
                "Password must be at least 6 characters".to_string(),
            ));
        }
        let pw_hash = hash_password_for_master(new_pw)?;
        sqlx::query("UPDATE users SET password_hash = $1 WHERE id = $2")
            .bind(&pw_hash)
            .bind(id)
            .execute(&mut *tx)
            .await?;
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    if req.is_active == Some(false) {
        sqlx::query("UPDATE auth_sessions SET revoked_at = NOW() WHERE user_id = $1 AND revoked_at IS NULL")
            .bind(id)
            .execute(&mut *tx)
            .await?;
    }

    sqlx::query(
        r#"
        UPDATE passenger_profiles
        SET customer_code = $1,
            customer_tier = $2,
            dedicated_vehicle_id = $3,
            default_pickup_address = $4,
            default_dropoff_address = $5,
            can_approve_ot = COALESCE($6, can_approve_ot),
            job_title = $7,
            attachments = COALESCE($8, attachments)
        WHERE user_id = $9
        "#,
    )
    .bind(req.customer_code.trim().to_uppercase())
    .bind(&req.customer_tier)
    .bind(req.dedicated_vehicle_id)
    .bind(&req.default_pickup_address)
    .bind(&req.default_dropoff_address)
    .bind(req.can_approve_ot)
    .bind(&req.job_title)
    .bind(&req.attachments)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn delete_customer(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM users WHERE id = $1 AND role = 'PASSENGER'")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// 6. Saved Geofence Locations & Corporate Holidays (/masters/locations, /holidays)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct LocationDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub name_vi: String,
    pub name_en: String,
    pub name_ja: String,
    pub address: String,
    pub lat: f64,
    pub lng: f64,
    pub geofence_radius_m: i32,
    pub location_type: String,
    pub image_url: Option<String>,
    pub attachments: serde_json::Value,
}

#[derive(Deserialize)]
pub struct LocationFilter {
    pub q: Option<String>,
    pub id: Option<Uuid>,
    pub location_type: Option<String>,
    pub company_id: Option<Uuid>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

pub async fn list_locations(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<LocationFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let ltype = clean_opt_str(&filter.location_type);

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM saved_locations l
        LEFT JOIN companies c ON c.id = l.company_id
        WHERE ($1::uuid IS NULL OR l.id = $1)
          AND ($2::text IS NULL OR l.location_type = $2)
          AND ($3::uuid IS NULL OR l.company_id = $3)
          AND ($4::text IS NULL OR LOWER(
                l.name_vi || ' ' || l.name_en || ' ' || l.name_ja || ' ' || l.address || ' ' || COALESCE(c.name, '')
              ) LIKE $4)
        "#,
    )
    .bind(filter.id)
    .bind(&ltype)
    .bind(filter.company_id)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, LocationDto>(
        r#"
        SELECT l.id, l.company_id, c.name AS company_name,
               l.name_vi, l.name_en, l.name_ja, l.address, l.lat, l.lng,
               l.geofence_radius_m, l.location_type, l.image_url, l.attachments
        FROM saved_locations l
        LEFT JOIN companies c ON c.id = l.company_id
        WHERE ($1::uuid IS NULL OR l.id = $1)
          AND ($2::text IS NULL OR l.location_type = $2)
          AND ($3::uuid IS NULL OR l.company_id = $3)
          AND ($4::text IS NULL OR LOWER(
                l.name_vi || ' ' || l.name_en || ' ' || l.name_ja || ' ' || l.address || ' ' || COALESCE(c.name, '')
              ) LIKE $4)
        ORDER BY l.name_vi ASC
        LIMIT $5 OFFSET $6
        "#,
    )
    .bind(filter.id)
    .bind(&ltype)
    .bind(filter.company_id)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_location(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let loc = sqlx::query_as::<_, LocationDto>(
        r#"
        SELECT l.id, l.company_id, c.name AS company_name,
               l.name_vi, l.name_en, l.name_ja, l.address, l.lat, l.lng,
               l.geofence_radius_m, l.location_type, l.image_url, l.attachments
        FROM saved_locations l
        LEFT JOIN companies c ON c.id = l.company_id
        WHERE l.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Location not found".to_string()))?;

    Ok(Json(json!({ "success": true, "data": loc })))
}

#[derive(Deserialize)]
pub struct UpsertLocationReq {
    pub company_id: Option<Uuid>,
    pub name_vi: String,
    pub name_en: Option<String>,
    pub name_ja: Option<String>,
    pub address: String,
    pub lat: f64,
    pub lng: f64,
    pub geofence_radius_m: Option<i32>,
    pub location_type: Option<String>,
    pub image_url: Option<String>,
    pub attachments: Option<serde_json::Value>,
}

pub async fn create_location(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertLocationReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let n_en = req
        .name_en
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| req.name_vi.clone());
    let n_ja = req
        .name_ja
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| req.name_vi.clone());
    let att_json = req.attachments.unwrap_or_else(|| json!([]));
    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO saved_locations (company_id, name_vi, name_en, name_ja, address, lat, lng, geofence_radius_m, location_type, image_url, attachments)
        VALUES ($1, $2, $3, $4, $5, $6, $7, COALESCE($8, 150), COALESCE($9, 'OFFICE'), $10, $11)
        RETURNING id
        "#,
    )
    .bind(req.company_id)
    .bind(req.name_vi.trim())
    .bind(n_en.trim())
    .bind(n_ja.trim())
    .bind(req.address.trim())
    .bind(req.lat)
    .bind(req.lng)
    .bind(req.geofence_radius_m)
    .bind(req.location_type)
    .bind(&req.image_url)
    .bind(&att_json)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": { "id": id } })))
}

pub async fn update_location(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertLocationReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let n_en = req
        .name_en
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| req.name_vi.clone());
    let n_ja = req
        .name_ja
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| req.name_vi.clone());
    sqlx::query(
        r#"
        UPDATE saved_locations
        SET company_id = $1,
            name_vi = $2,
            name_en = $3,
            name_ja = $4,
            address = $5,
            lat = $6,
            lng = $7,
            geofence_radius_m = COALESCE($8, geofence_radius_m),
            location_type = COALESCE($9, location_type),
            image_url = $10,
            attachments = COALESCE($11, attachments)
        WHERE id = $12
        "#,
    )
    .bind(req.company_id)
    .bind(req.name_vi.trim())
    .bind(n_en.trim())
    .bind(n_ja.trim())
    .bind(req.address.trim())
    .bind(req.lat)
    .bind(req.lng)
    .bind(req.geofence_radius_m)
    .bind(req.location_type)
    .bind(&req.image_url)
    .bind(&req.attachments)
    .bind(id)
    .execute(&state.db)
    .await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn delete_location(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM saved_locations WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

#[derive(sqlx::FromRow, Serialize)]
pub struct HolidayDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub holiday_date: NaiveDate,
    pub name_vi: String,
    pub name_en: String,
    pub name_ja: String,
}

pub async fn list_holidays(
    State(state): State<AppState>,
    _auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let rows = sqlx::query_as::<_, HolidayDto>(
        "SELECT id, company_id, holiday_date, name_vi, name_en, name_ja FROM holidays ORDER BY holiday_date ASC",
    )
    .fetch_all(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize)]
pub struct CreateHolidayReq {
    pub company_id: Option<Uuid>,
    pub holiday_date: NaiveDate,
    pub name_vi: String,
    pub name_en: Option<String>,
    pub name_ja: Option<String>,
}

pub async fn create_holiday(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateHolidayReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let row = sqlx::query_as::<_, HolidayDto>(
        r#"
        INSERT INTO holidays (company_id, holiday_date, name_vi, name_en, name_ja)
        VALUES ($1, $2, $3, COALESCE($4, $3), COALESCE($5, $3))
        RETURNING id, company_id, holiday_date, name_vi, name_en, name_ja
        "#,
    )
    .bind(req.company_id)
    .bind(req.holiday_date)
    .bind(&req.name_vi)
    .bind(&req.name_en)
    .bind(&req.name_ja)
    .fetch_one(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": row })))
}

pub async fn delete_holiday(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM holidays WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

// ============================================================================
// Global Ctrl+K Quick Command Search across Vehicles, Trips, Drivers & Customers
// ============================================================================
#[derive(Deserialize, Default)]
pub struct QuickSearchQuery {
    pub q: Option<String>,
}

pub async fn quick_global_search(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(query): Query<QuickSearchQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let raw = query.q.unwrap_or_default();
    let kw = raw.trim();
    if kw.is_empty() {
        return Ok(Json(json!({
            "success": true,
            "data": { "total": 0, "vehicles": [], "trips": [], "drivers": [], "customers": [] }
        })));
    }
    let pat = format!("%{}%", kw.to_lowercase());

    let vehicles: Vec<(Uuid, String, String, String, String, String)> = sqlx::query_as(
        r#"
        SELECT id, plate_number, brand, model, vehicle_category, status
        FROM vehicles
        WHERE LOWER(plate_number || ' ' || code || ' ' || brand || ' ' || model) LIKE $1
        ORDER BY CASE WHEN status = 'ON_TRIP' THEN 0 ELSE 1 END, plate_number ASC
        LIMIT 5
        "#,
    )
    .bind(&pat)
    .fetch_all(&state.db)
    .await?;

    let trips: Vec<(Uuid, String, String, String, Option<String>, DateTime<Utc>)> = sqlx::query_as(
        r#"
        SELECT
            t.id,
            COALESCE(t.booking_code, t.trip_code),
            t.title,
            t.status,
            v.plate_number,
            t.scheduled_start
        FROM dispatch_trips t
        LEFT JOIN vehicles v ON v.id = t.vehicle_id
        LEFT JOIN users pu ON pu.id = t.primary_passenger_id
        LEFT JOIN users du ON du.id = t.driver_id
        WHERE LOWER(
            t.trip_code || ' ' || COALESCE(t.booking_code, '') || ' ' || t.title || ' ' ||
            t.pickup_address || ' ' || t.dropoff_address || ' ' || COALESCE(v.plate_number, '') ||
            ' ' || COALESCE(t.guest_name, '') || ' ' || COALESCE(pu.full_name, '') || ' ' || COALESCE(du.full_name, '')
        ) LIKE $1
        ORDER BY t.scheduled_start DESC
        LIMIT 5
        "#,
    )
    .bind(&pat)
    .fetch_all(&state.db)
    .await?;

    let drivers: Vec<(Uuid, String, Option<String>, Option<String>, Option<String>)> =
        sqlx::query_as(
            r#"
            SELECT
                u.id,
                u.full_name,
                u.phone,
                u.previous_phone,
                v.plate_number
            FROM driver_profiles dp
            INNER JOIN users u ON u.id = dp.user_id
            LEFT JOIN vehicles v ON v.fixed_driver_id = u.id
            WHERE LOWER(
                u.full_name || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(dp.employee_code, '') ||
                ' ' || COALESCE(v.plate_number, '')
            ) LIKE $1
            ORDER BY u.full_name ASC
            LIMIT 5
            "#,
        )
        .bind(&pat)
        .fetch_all(&state.db)
        .await?;

    let customers: Vec<(Uuid, String, Option<String>, Option<String>, Option<String>, String)> =
        sqlx::query_as(
            r#"
            SELECT
                u.id,
                u.full_name,
                u.phone,
                u.previous_phone,
                c.name,
                pp.customer_tier
            FROM passenger_profiles pp
            INNER JOIN users u ON u.id = pp.user_id
            LEFT JOIN companies c ON c.id = u.company_id
            WHERE LOWER(
                u.full_name || ' ' || u.email || ' ' || COALESCE(u.phone, '') || ' ' ||
                COALESCE(u.previous_phone, '') || ' ' || COALESCE(c.name, '')
            ) LIKE $1
            ORDER BY u.full_name ASC
            LIMIT 5
            "#,
        )
        .bind(&pat)
        .fetch_all(&state.db)
        .await?;

    let total = vehicles.len() + trips.len() + drivers.len() + customers.len();
    Ok(Json(json!({
        "success": true,
        "data": {
            "total": total,
            "vehicles": vehicles.into_iter().map(|(id, plate, brand, model, cat, st)| json!({
                "id": id,
                "plate_number": plate,
                "subtitle": format!("{} {}", brand, model),
                "category": cat,
                "status": st
            })).collect::<Vec<_>>(),
            "trips": trips.into_iter().map(|(id, code, title, st, plate, start)| json!({
                "id": id,
                "code": code,
                "title": title,
                "status": st,
                "vehicle_plate": plate,
                "scheduled_start": start
            })).collect::<Vec<_>>(),
            "drivers": drivers.into_iter().map(|(id, name, phone, prev_phone, plate)| json!({
                "id": id,
                "full_name": name,
                "phone": phone,
                "previous_phone": prev_phone,
                "vehicle_plate": plate
            })).collect::<Vec<_>>(),
            "customers": customers.into_iter().map(|(id, name, phone, prev_phone, comp, tier)| json!({
                "id": id,
                "full_name": name,
                "phone": phone,
                "previous_phone": prev_phone,
                "company_name": comp,
                "customer_tier": tier
            })).collect::<Vec<_>>(),
        }
    })))
}

// ============================================================================
// 8. Mobile App Version Management (/masters/app-versions • ANDROID & IOS • DEV & PRODUCTION)
// ============================================================================
#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct AppVersionDto {
    pub id: Uuid,
    pub app_target: String, // DRIVER | CUSTOMER
    pub platform: String,   // ANDROID | IOS
    pub version_name: String,
    pub build_number: i32,
    pub env_status: String, // DEV | PRODUCTION
    pub download_url: String,
    pub file_size_mb: Option<f64>,
    pub min_os_version: Option<String>,
    pub sha256_checksum: Option<String>,
    pub is_force_update: bool,
    pub is_latest: bool,
    pub release_notes_vi: Option<String>,
    pub release_notes_en: Option<String>,
    pub release_notes_ja: Option<String>,
    pub download_count: i64,
    pub created_by: Option<Uuid>,
    pub created_by_name: Option<String>,
    pub released_at: DateTime<Utc>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Deserialize, Default)]
pub struct AppVersionFilter {
    pub q: Option<String>,
    pub app_target: Option<String>,
    pub platform: Option<String>,
    pub env_status: Option<String>,
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

fn validate_app_version_enums(app_target: &str, platform: &str, env_status: &str) -> AppResult<()> {
    if !matches!(app_target, "DRIVER" | "CUSTOMER") {
        return Err(AppError::BadRequest(
            "app_target must be DRIVER or CUSTOMER".to_string(),
        ));
    }
    if !matches!(platform, "ANDROID" | "IOS") {
        return Err(AppError::BadRequest(
            "platform must be ANDROID or IOS".to_string(),
        ));
    }
    if !matches!(env_status, "DEV" | "PRODUCTION") {
        return Err(AppError::BadRequest(
            "env_status must be DEV or PRODUCTION".to_string(),
        ));
    }
    Ok(())
}

pub async fn list_app_versions(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<AppVersionFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let target = clean_opt_str(&filter.app_target).map(|s| s.to_uppercase());
    let plat = clean_opt_str(&filter.platform).map(|s| s.to_uppercase());
    let env_st = clean_opt_str(&filter.env_status).map(|s| s.to_uppercase());

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM app_versions av
        WHERE ($1::text IS NULL OR av.app_target = $1)
          AND ($2::text IS NULL OR av.platform = $2)
          AND ($3::text IS NULL OR av.env_status = $3)
          AND ($4::text IS NULL OR LOWER(
                av.version_name || ' ' || av.build_number::text || ' ' ||
                av.platform || ' ' || av.env_status || ' ' || av.app_target || ' ' ||
                COALESCE(av.release_notes_vi, '') || ' ' || COALESCE(av.release_notes_en, '') || ' ' ||
                COALESCE(av.release_notes_ja, '') || ' ' || av.download_url
              ) LIKE $4)
        "#,
    )
    .bind(&target)
    .bind(&plat)
    .bind(&env_st)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, AppVersionDto>(
        r#"
        SELECT
            av.id, av.app_target, av.platform, av.version_name, av.build_number,
            av.env_status, av.download_url, av.file_size_mb, av.min_os_version,
            av.sha256_checksum, av.is_force_update, av.is_latest,
            av.release_notes_vi, av.release_notes_en, av.release_notes_ja,
            av.download_count, av.created_by, u.full_name AS created_by_name,
            av.released_at, av.created_at, av.updated_at
        FROM app_versions av
        LEFT JOIN users u ON u.id = av.created_by
        WHERE ($1::text IS NULL OR av.app_target = $1)
          AND ($2::text IS NULL OR av.platform = $2)
          AND ($3::text IS NULL OR av.env_status = $3)
          AND ($4::text IS NULL OR LOWER(
                av.version_name || ' ' || av.build_number::text || ' ' ||
                av.platform || ' ' || av.env_status || ' ' || av.app_target || ' ' ||
                COALESCE(av.release_notes_vi, '') || ' ' || COALESCE(av.release_notes_en, '') || ' ' ||
                COALESCE(av.release_notes_ja, '') || ' ' || av.download_url
              ) LIKE $4)
        ORDER BY
            av.is_latest DESC,
            CASE WHEN av.env_status = 'PRODUCTION' THEN 0 ELSE 1 END ASC,
            av.build_number DESC,
            av.released_at DESC
        LIMIT $5 OFFSET $6
        "#,
    )
    .bind(&target)
    .bind(&plat)
    .bind(&env_st)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    // Fetch active latest builds across all (app_target x platform x env_status) combinations for the 1-Click Quick Download Strip
    let latest_matrix = sqlx::query_as::<_, AppVersionDto>(
        r#"
        SELECT DISTINCT ON (av.app_target, av.platform, av.env_status)
            av.id, av.app_target, av.platform, av.version_name, av.build_number,
            av.env_status, av.download_url, av.file_size_mb, av.min_os_version,
            av.sha256_checksum, av.is_force_update, av.is_latest,
            av.release_notes_vi, av.release_notes_en, av.release_notes_ja,
            av.download_count, av.created_by, u.full_name AS created_by_name,
            av.released_at, av.created_at, av.updated_at
        FROM app_versions av
        LEFT JOIN users u ON u.id = av.created_by
        ORDER BY av.app_target ASC, av.platform ASC, av.env_status DESC, av.is_latest DESC, av.build_number DESC, av.released_at DESC
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "latest_matrix": latest_matrix,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total
        }
    })))
}

pub async fn get_latest_app_versions(
    State(state): State<AppState>,
) -> AppResult<Json<serde_json::Value>> {
    let latest = sqlx::query_as::<_, AppVersionDto>(
        r#"
        SELECT DISTINCT ON (av.app_target, av.platform, av.env_status)
            av.id, av.app_target, av.platform, av.version_name, av.build_number,
            av.env_status, av.download_url, av.file_size_mb, av.min_os_version,
            av.sha256_checksum, av.is_force_update, av.is_latest,
            av.release_notes_vi, av.release_notes_en, av.release_notes_ja,
            av.download_count, av.created_by, u.full_name AS created_by_name,
            av.released_at, av.created_at, av.updated_at
        FROM app_versions av
        LEFT JOIN users u ON u.id = av.created_by
        ORDER BY av.app_target ASC, av.platform ASC, av.env_status DESC, av.is_latest DESC, av.build_number DESC, av.released_at DESC
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": latest })))
}

pub async fn get_app_version(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let row = sqlx::query_as::<_, AppVersionDto>(
        r#"
        SELECT
            av.id, av.app_target, av.platform, av.version_name, av.build_number,
            av.env_status, av.download_url, av.file_size_mb, av.min_os_version,
            av.sha256_checksum, av.is_force_update, av.is_latest,
            av.release_notes_vi, av.release_notes_en, av.release_notes_ja,
            av.download_count, av.created_by, u.full_name AS created_by_name,
            av.released_at, av.created_at, av.updated_at
        FROM app_versions av
        LEFT JOIN users u ON u.id = av.created_by
        WHERE av.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("App version not found".to_string()))?;

    Ok(Json(json!({ "success": true, "data": row })))
}

#[derive(Deserialize)]
pub struct UpsertAppVersionReq {
    pub app_target: Option<String>,
    pub platform: String,
    pub version_name: String,
    pub build_number: Option<i32>,
    pub env_status: String,
    pub download_url: String,
    pub file_size_mb: Option<f64>,
    pub min_os_version: Option<String>,
    pub sha256_checksum: Option<String>,
    pub is_force_update: Option<bool>,
    pub is_latest: Option<bool>,
    pub release_notes_vi: Option<String>,
    pub release_notes_en: Option<String>,
    pub release_notes_ja: Option<String>,
}

pub async fn create_app_version(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertAppVersionReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let app_target = req
        .app_target
        .unwrap_or_else(|| "DRIVER".to_string())
        .trim()
        .to_uppercase();
    let platform = req.platform.trim().to_uppercase();
    let env_status = req.env_status.trim().to_uppercase();
    validate_app_version_enums(&app_target, &platform, &env_status)?;

    let version_name = req.version_name.trim().to_string();
    let download_url = req.download_url.trim().to_string();
    if version_name.is_empty() || download_url.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng nhập Số phiên bản và Link tải về!",
            "Version name and Download URL are required!",
            "バージョン番号とダウンロードURLは必須です！",
        ));
    }

    let is_latest = req.is_latest.unwrap_or(true);
    let is_force = req.is_force_update.unwrap_or(false);
    let build_number = req.build_number.unwrap_or(1).max(1);

    let mut tx = state.db.begin().await?;
    if is_latest {
        sqlx::query(
            "UPDATE app_versions SET is_latest = FALSE, updated_at = NOW() WHERE app_target = $1 AND platform = $2 AND env_status = $3",
        )
        .bind(&app_target)
        .bind(&platform)
        .bind(&env_status)
        .execute(&mut *tx)
        .await?;
    }

    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO app_versions (
            app_target, platform, version_name, build_number, env_status,
            download_url, file_size_mb, min_os_version, sha256_checksum,
            is_force_update, is_latest,
            release_notes_vi, release_notes_en, release_notes_ja,
            created_by, released_at
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, NOW())
        RETURNING id
        "#,
    )
    .bind(&app_target)
    .bind(&platform)
    .bind(&version_name)
    .bind(build_number)
    .bind(&env_status)
    .bind(&download_url)
    .bind(req.file_size_mb)
    .bind(clean_opt_str(&req.min_os_version))
    .bind(clean_opt_str(&req.sha256_checksum))
    .bind(is_force)
    .bind(is_latest)
    .bind(clean_opt_str(&req.release_notes_vi))
    .bind(clean_opt_str(&req.release_notes_en))
    .bind(clean_opt_str(&req.release_notes_ja))
    .bind(auth.user_id)
    .fetch_one(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(Json(json!({ "success": true, "data": { "id": id } })))
}

pub async fn update_app_version(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertAppVersionReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let app_target = req
        .app_target
        .unwrap_or_else(|| "DRIVER".to_string())
        .trim()
        .to_uppercase();
    let platform = req.platform.trim().to_uppercase();
    let env_status = req.env_status.trim().to_uppercase();
    validate_app_version_enums(&app_target, &platform, &env_status)?;

    let version_name = req.version_name.trim().to_string();
    let download_url = req.download_url.trim().to_string();
    if version_name.is_empty() || download_url.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng nhập Số phiên bản và Link tải về!",
            "Version name and Download URL are required!",
            "バージョン番号とダウンロードURLは必須です！",
        ));
    }

    let is_latest = req.is_latest.unwrap_or(false);
    let is_force = req.is_force_update.unwrap_or(false);
    let build_number = req.build_number.unwrap_or(1).max(1);

    let mut tx = state.db.begin().await?;
    if is_latest {
        sqlx::query(
            "UPDATE app_versions SET is_latest = FALSE, updated_at = NOW() WHERE app_target = $1 AND platform = $2 AND env_status = $3 AND id <> $4",
        )
        .bind(&app_target)
        .bind(&platform)
        .bind(&env_status)
        .bind(id)
        .execute(&mut *tx)
        .await?;
    }

    sqlx::query(
        r#"
        UPDATE app_versions
        SET app_target = $1,
            platform = $2,
            version_name = $3,
            build_number = $4,
            env_status = $5,
            download_url = $6,
            file_size_mb = $7,
            min_os_version = $8,
            sha256_checksum = $9,
            is_force_update = $10,
            is_latest = $11,
            release_notes_vi = $12,
            release_notes_en = $13,
            release_notes_ja = $14,
            updated_at = NOW()
        WHERE id = $15
        "#,
    )
    .bind(&app_target)
    .bind(&platform)
    .bind(&version_name)
    .bind(build_number)
    .bind(&env_status)
    .bind(&download_url)
    .bind(req.file_size_mb)
    .bind(clean_opt_str(&req.min_os_version))
    .bind(clean_opt_str(&req.sha256_checksum))
    .bind(is_force)
    .bind(is_latest)
    .bind(clean_opt_str(&req.release_notes_vi))
    .bind(clean_opt_str(&req.release_notes_en))
    .bind(clean_opt_str(&req.release_notes_ja))
    .bind(id)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(Json(json!({ "success": true })))
}

#[derive(Deserialize)]
pub struct SwitchAppVersionStatusReq {
    pub env_status: String, // DEV | PRODUCTION
    pub set_latest: Option<bool>,
}

pub async fn switch_app_version_status(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<SwitchAppVersionStatusReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let next_env = req.env_status.trim().to_uppercase();
    if !matches!(next_env.as_str(), "DEV" | "PRODUCTION") {
        return Err(AppError::BadRequest(
            "env_status must be DEV or PRODUCTION".to_string(),
        ));
    }

    let existing: (String, String) =
        sqlx::query_as("SELECT app_target, platform FROM app_versions WHERE id = $1")
            .bind(id)
            .fetch_optional(&state.db)
            .await?
            .ok_or_else(|| AppError::NotFound("App version not found".to_string()))?;

    let set_latest = req.set_latest.unwrap_or(true);
    let mut tx = state.db.begin().await?;
    if set_latest {
        sqlx::query(
            "UPDATE app_versions SET is_latest = FALSE, updated_at = NOW() WHERE app_target = $1 AND platform = $2 AND env_status = $3 AND id <> $4",
        )
        .bind(&existing.0)
        .bind(&existing.1)
        .bind(&next_env)
        .bind(id)
        .execute(&mut *tx)
        .await?;
    }

    sqlx::query(
        "UPDATE app_versions SET env_status = $1, is_latest = CASE WHEN $2 THEN TRUE ELSE is_latest END, released_at = NOW(), updated_at = NOW() WHERE id = $3",
    )
    .bind(&next_env)
    .bind(set_latest)
    .bind(id)
    .execute(&mut *tx)
    .await?;

    tx.commit().await?;
    Ok(Json(json!({ "success": true, "data": { "id": id, "env_status": next_env, "is_latest": set_latest } })))
}

pub async fn track_app_version_download(
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    sqlx::query("UPDATE app_versions SET download_count = download_count + 1 WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

pub async fn delete_app_version(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query("DELETE FROM app_versions WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

/// Public lookup for QR Mobile Install Portal (`/install?id=...`) without requiring Admin login on the test phone.
pub async fn get_public_app_version(
    State(state): State<AppState>,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let row = sqlx::query_as::<_, AppVersionDto>(
        r#"
        SELECT
            av.id, av.app_target, av.platform, av.version_name, av.build_number,
            av.env_status, av.download_url, av.file_size_mb, av.min_os_version,
            av.sha256_checksum, av.is_force_update, av.is_latest,
            av.release_notes_vi, av.release_notes_en, av.release_notes_ja,
            av.download_count, av.created_by, u.full_name AS created_by_name,
            av.released_at, av.created_at, av.updated_at
        FROM app_versions av
        LEFT JOIN users u ON u.id = av.created_by
        WHERE av.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("App version not found".to_string()))?;

    Ok(Json(json!({ "success": true, "data": row })))
}

fn xml_escape(input: &str) -> String {
    input
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&apos;")
}

fn encode_base64_std(bytes: &[u8]) -> String {
    const TABLE: &[u8; 64] =
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(((bytes.len() + 2) / 3) * 4);
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(TABLE[((triple >> 18) & 0x3F) as usize] as char);
        out.push(TABLE[((triple >> 12) & 0x3F) as usize] as char);
        if chunk.len() > 1 {
            out.push(TABLE[((triple >> 6) & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
        if chunk.len() > 2 {
            out.push(TABLE[(triple & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
    }
    out
}

fn load_app_icon_base64(app_target: &str) -> Option<String> {
    let candidates = if app_target == "DRIVER" {
        [
            "../mobile/apps/driver_app/web/icons/Icon-192.png",
            "./mobile/apps/driver_app/web/icons/Icon-192.png",
        ]
    } else {
        [
            "../mobile/apps/passenger_app/web/icons/Icon-192.png",
            "./mobile/apps/passenger_app/web/icons/Icon-192.png",
        ]
    };
    for p in candidates {
        if let Ok(bytes) = std::fs::read(p) {
            if !bytes.is_empty() {
                return Some(encode_base64_std(&bytes));
            }
        }
    }
    None
}

#[derive(Deserialize)]
pub struct IosInstallerQuery {
    pub web_url: Option<String>,
    pub public_origin: Option<String>,
}

/// Generates an Apple iOS Configuration Profile (`.mobileconfig`) that installs a Fullscreen
/// native-icon WebClip (`VnDriveZ Driver` or `VnDriveZ Customer`, `DEV` or `PRODUCTION`)
/// directly onto any iPhone / iPad Home Screen without requiring a $99 Apple Developer certificate or Mac.
pub async fn download_ios_webclip_profile(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(id): Path<Uuid>,
    Query(q): Query<IosInstallerQuery>,
) -> AppResult<Response> {
    let row: (String, String, String, i32, String, String) = sqlx::query_as(
        "SELECT app_target, platform, version_name, build_number, env_status, download_url FROM app_versions WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("App version not found".to_string()))?;

    let (app_target, _platform, version_name, build_number, env_status, raw_dl_url) = row;

    // Derive target Web App URL for the iOS fullscreen WebClip
    let host_only = headers
        .get("x-forwarded-host")
        .or_else(|| headers.get(header::HOST))
        .and_then(|v| v.to_str().ok())
        .map(|h| h.split(':').next().unwrap_or("192.168.100.52"))
        .filter(|h| !h.is_empty() && *h != "localhost" && *h != "127.0.0.1")
        .unwrap_or("192.168.100.52");

    let default_app_port = if app_target == "DRIVER" { 3011 } else { 3012 };
    let fallback_web_url = format!("http://{}:{}/", host_only, default_app_port);

    let target_url = q
        .web_url
        .as_deref()
        .map(str::trim)
        .filter(|u| u.starts_with("http://") || u.starts_with("https://"))
        .map(str::to_string)
        .unwrap_or_else(|| {
            let dl = raw_dl_url.trim();
            let is_store_or_binary = dl.contains("apps.apple.com")
                || dl.contains("testflight.apple.com")
                || dl.contains("play.google.com")
                || dl.to_lowercase().ends_with(".ipa")
                || dl.to_lowercase().ends_with(".apk");
            if !is_store_or_binary && (dl.starts_with("http://") || dl.starts_with("https://")) {
                dl.replace("://localhost:", &format!("://{}:", host_only))
                    .replace("://127.0.0.1:", &format!("://{}:", host_only))
            } else {
                fallback_web_url
            }
        });

    let base_label = if app_target == "DRIVER" {
        "VnDriveZ Driver"
    } else {
        "VnDriveZ Customer"
    };
    let home_label = if env_status == "DEV" {
        format!("{} DEV", base_label)
    } else {
        base_label.to_string()
    };

    let slug_target = if app_target == "DRIVER" {
        "driver"
    } else {
        "customer"
    };
    let slug_env = env_status.to_lowercase();
    let profile_id = format!("com.vndrivez.{}.{}.profile", slug_target, slug_env);
    let webclip_id = format!("com.vndrivez.{}.{}.webclip", slug_target, slug_env);
    // Deterministic UUIDs per (app_target, env_status) so installing a newer version updates the existing Home Screen icon cleanly
    let payload_uuid = if app_target == "DRIVER" && env_status == "PRODUCTION" {
        "A1111111-2222-4333-8444-555555555501"
    } else if app_target == "DRIVER" {
        "A1111111-2222-4333-8444-555555555502"
    } else if env_status == "PRODUCTION" {
        "A1111111-2222-4333-8444-555555555503"
    } else {
        "A1111111-2222-4333-8444-555555555504"
    };
    let root_uuid = if app_target == "DRIVER" && env_status == "PRODUCTION" {
        "B1111111-2222-4333-8444-555555555501"
    } else if app_target == "DRIVER" {
        "B1111111-2222-4333-8444-555555555502"
    } else if env_status == "PRODUCTION" {
        "B1111111-2222-4333-8444-555555555503"
    } else {
        "B1111111-2222-4333-8444-555555555504"
    };

    let icon_xml = if let Some(b64) = load_app_icon_base64(&app_target) {
        format!("\n\t\t\t<key>Icon</key>\n\t\t\t<data>{}</data>", b64)
    } else {
        String::new()
    };

    let desc = format!(
        "Cài đặt ứng dụng {} ({} • v{} #{}) toàn màn hình lên Màn hình chính iPhone / iPad.",
        base_label, env_status, version_name, build_number
    );

    let mobileconfig_xml = format!(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>PayloadContent</key>
	<array>
		<dict>
			<key>FullScreen</key>
			<true/>
			<key>IgnoreManifestScope</key>
			<true/>
			<key>IsRemovable</key>
			<true/>
			<key>Label</key>
			<string>{label}</string>
			<key>PayloadDescription</key>
			<string>{desc}</string>
			<key>PayloadDisplayName</key>
			<string>{label} (v{ver})</string>
			<key>PayloadIdentifier</key>
			<string>{webclip_id}</string>
			<key>PayloadType</key>
			<string>com.apple.webClip.managed</string>
			<key>PayloadUUID</key>
			<string>{payload_uuid}</string>
			<key>PayloadVersion</key>
			<integer>1</integer>
			<key>Precomposed</key>
			<true/>
			<key>URL</key>
			<string>{url}</string>{icon_xml}
		</dict>
	</array>
	<key>PayloadDescription</key>
	<string>{desc}</string>
	<key>PayloadDisplayName</key>
	<string>{label} • iOS App Installer (v{ver})</string>
	<key>PayloadIdentifier</key>
	<string>{profile_id}</string>
	<key>PayloadOrganization</key>
	<string>VnDriveZ Enterprise Fleet Platform</string>
	<key>PayloadRemovalDisallowed</key>
	<false/>
	<key>PayloadType</key>
	<string>Configuration</string>
	<key>PayloadUUID</key>
	<string>{root_uuid}</string>
	<key>PayloadVersion</key>
	<integer>1</integer>
</dict>
</plist>
"#,
        label = xml_escape(&home_label),
        desc = xml_escape(&desc),
        ver = xml_escape(&version_name),
        webclip_id = xml_escape(&webclip_id),
        payload_uuid = payload_uuid,
        url = xml_escape(&target_url),
        icon_xml = icon_xml,
        profile_id = xml_escape(&profile_id),
        root_uuid = root_uuid,
    );

    let _ = sqlx::query("UPDATE app_versions SET download_count = download_count + 1 WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await;

    let filename = format!("vndrivez-{}-ios-{}.mobileconfig", slug_target, slug_env);
    let mut res = (StatusCode::OK, mobileconfig_xml).into_response();
    res.headers_mut().insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/x-apple-aspen-config; charset=utf-8"),
    );
    if let Ok(cd) = HeaderValue::from_str(&format!("attachment; filename=\"{}\"", filename)) {
        res.headers_mut().insert(header::CONTENT_DISPOSITION, cd);
    }
    Ok(res)
}

/// Generates Apple's OTA (`itms-services://?action=download-manifest&url=...`) XML plist
/// for direct 1-tap installation of signed Ad-Hoc / Enterprise `.ipa` packages hosted on Neon S3 or HTTPS.
pub async fn download_ios_ota_manifest(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(id): Path<Uuid>,
    Query(q): Query<IosInstallerQuery>,
) -> AppResult<Response> {
    let row: (String, String, String, String) = sqlx::query_as(
        "SELECT app_target, version_name, env_status, download_url FROM app_versions WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("App version not found".to_string()))?;

    let (app_target, version_name, env_status, raw_dl_url) = row;
    let proto = headers
        .get("x-forwarded-proto")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("https");
    let host = headers
        .get("x-forwarded-host")
        .or_else(|| headers.get(header::HOST))
        .and_then(|v| v.to_str().ok())
        .unwrap_or("vndrivez-api.onrender.com");

    let origin = q
        .public_origin
        .as_deref()
        .map(str::trim)
        .filter(|s| s.starts_with("http://") || s.starts_with("https://"))
        .map(|s| s.trim_end_matches('/').to_string())
        .unwrap_or_else(|| format!("{}://{}", proto, host));

    let ipa_url = if raw_dl_url.starts_with("http://") || raw_dl_url.starts_with("https://") {
        raw_dl_url
    } else if raw_dl_url.starts_with('/') {
        let sep = if raw_dl_url.contains('?') { "&" } else { "?" };
        format!("{}{}{}download=true", origin, raw_dl_url, sep)
    } else {
        format!("{}/{}", origin, raw_dl_url)
    };

    let bundle_id = if app_target == "DRIVER" {
        "com.vndrivez.driverApp"
    } else {
        "com.vndrivez.passengerApp"
    };
    let app_title = match (app_target.as_str(), env_status.as_str()) {
        ("DRIVER", "DEV") => "VnDriveZ Driver (DEV)",
        ("DRIVER", _) => "VnDriveZ Driver",
        (_, "DEV") => "VnDriveZ Customer (DEV)",
        _ => "VnDriveZ Customer",
    };

    let plist_xml = format!(
        r#"<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>items</key>
	<array>
		<dict>
			<key>assets</key>
			<array>
				<dict>
					<key>kind</key>
					<string>software-package</string>
					<key>url</key>
					<string>{ipa_url}</string>
				</dict>
			</array>
			<key>metadata</key>
			<dict>
				<key>bundle-identifier</key>
				<string>{bundle_id}</string>
				<key>bundle-version</key>
				<string>{ver}</string>
				<key>kind</key>
				<string>software</string>
				<key>title</key>
				<string>{title}</string>
			</dict>
		</dict>
	</array>
</dict>
</plist>
"#,
        ipa_url = xml_escape(&ipa_url),
        bundle_id = bundle_id,
        ver = xml_escape(&version_name),
        title = xml_escape(app_title),
    );

    let mut res = (StatusCode::OK, plist_xml).into_response();
    res.headers_mut().insert(
        header::CONTENT_TYPE,
        HeaderValue::from_static("application/xml; charset=utf-8"),
    );
    Ok(res)
}

// ============================================================================
// 9. Dynamic Branch / Fleet Team Master (SCR_WEB_014) & Email Delivery Audit Log
// ============================================================================
#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct BranchMasterDto {
    pub id: Uuid,
    pub code: String,
    pub name_vi: String,
    pub name_ja: Option<String>,
    pub name_en: Option<String>,
    pub operating_region: Option<String>,
    pub manager_name: Option<String>,
    pub phone: Option<String>,
    pub address: Option<String>,
    pub dot_color: String,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub is_active: bool,
    pub vehicle_count: i64,
    pub driver_count: i64,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

#[derive(Deserialize, Default)]
pub struct BranchFilter {
    pub q: Option<String>,
    pub status: Option<String>, // ALL | ACTIVE | INACTIVE
    pub page: Option<i64>,
    pub limit: Option<i64>,
}

#[derive(Deserialize)]
pub struct UpsertBranchReq {
    pub code: Option<String>,
    pub name_vi: String,
    pub name_ja: Option<String>,
    pub name_en: Option<String>,
    pub operating_region: Option<String>,
    pub manager_name: Option<String>,
    pub phone: Option<String>,
    pub address: Option<String>,
    pub dot_color: Option<String>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub is_active: Option<bool>,
}

pub async fn list_branches(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(filter): Query<BranchFilter>,
) -> AppResult<Json<serde_json::Value>> {
    let (page, limit, offset) = normalize_page_limit(filter.page, filter.limit);
    let pat = like_pattern(&filter.q);
    let status_filter = clean_opt_str(&filter.status).map(|s| s.to_uppercase());
    let active_opt: Option<bool> = match status_filter.as_deref() {
        Some("ACTIVE") | Some("TRUE") => Some(true),
        Some("INACTIVE") | Some("PAUSED") | Some("FALSE") => Some(false),
        _ => None,
    };

    let (total_branches, active_branches, assigned_vehicles, assigned_drivers): (i64, i64, i64, i64) =
        sqlx::query_as(
            r#"
            SELECT
                (SELECT COUNT(*) FROM branches),
                (SELECT COUNT(*) FROM branches WHERE is_active = TRUE),
                (SELECT COUNT(*) FROM vehicles),
                (SELECT COUNT(*) FROM driver_profiles)
            "#,
        )
        .fetch_one(&state.db)
        .await?;

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM branches b
        WHERE ($1::bool IS NULL OR b.is_active = $1)
          AND ($2::text IS NULL OR LOWER(
                b.code || ' ' || b.name_vi || ' ' || COALESCE(b.name_ja, '') || ' ' ||
                COALESCE(b.name_en, '') || ' ' || COALESCE(b.operating_region, '') || ' ' ||
                COALESCE(b.manager_name, '') || ' ' || COALESCE(b.phone, '') || ' ' || COALESCE(b.address, '')
              ) LIKE $2)
        "#,
    )
    .bind(active_opt)
    .bind(&pat)
    .fetch_one(&state.db)
    .await?;

    let rows = sqlx::query_as::<_, BranchMasterDto>(
        r#"
        SELECT
            b.id, b.code, b.name_vi, b.name_ja, b.name_en,
            b.operating_region, b.manager_name, b.phone, b.address,
            b.dot_color, b.lat, b.lng, b.is_active,
            COALESCE(vc.cnt, 0) AS vehicle_count,
            COALESCE(dc.cnt, 0) AS driver_count,
            b.created_at, b.updated_at
        FROM branches b
        LEFT JOIN (SELECT branch_code, COUNT(*) AS cnt FROM vehicles GROUP BY branch_code) vc ON vc.branch_code = b.code
        LEFT JOIN (SELECT branch_code, COUNT(*) AS cnt FROM driver_profiles GROUP BY branch_code) dc ON dc.branch_code = b.code
        WHERE ($1::bool IS NULL OR b.is_active = $1)
          AND ($2::text IS NULL OR LOWER(
                b.code || ' ' || b.name_vi || ' ' || COALESCE(b.name_ja, '') || ' ' ||
                COALESCE(b.name_en, '') || ' ' || COALESCE(b.operating_region, '') || ' ' ||
                COALESCE(b.manager_name, '') || ' ' || COALESCE(b.phone, '') || ' ' || COALESCE(b.address, '')
              ) LIKE $2)
        ORDER BY b.is_active DESC, b.created_at ASC, b.code ASC
        LIMIT $3 OFFSET $4
        "#,
    )
    .bind(active_opt)
    .bind(&pat)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let count = rows.len() as i64;
    Ok(Json(json!({
        "success": true,
        "data": rows,
        "meta": {
            "page": page,
            "limit": limit,
            "total": total,
            "has_more": (offset + count) < total,
            "total_branches": total_branches,
            "active_branches": active_branches,
            "assigned_vehicles": assigned_vehicles,
            "assigned_drivers": assigned_drivers
        }
    })))
}

pub async fn get_branch(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let row = sqlx::query_as::<_, BranchMasterDto>(
        r#"
        SELECT
            b.id, b.code, b.name_vi, b.name_ja, b.name_en,
            b.operating_region, b.manager_name, b.phone, b.address,
            b.dot_color, b.lat, b.lng, b.is_active,
            COALESCE((SELECT COUNT(*) FROM vehicles v WHERE v.branch_code = b.code), 0) AS vehicle_count,
            COALESCE((SELECT COUNT(*) FROM driver_profiles dp WHERE dp.branch_code = b.code), 0) AS driver_count,
            b.created_at, b.updated_at
        FROM branches b
        WHERE b.id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Branch not found".to_string()))?;

    Ok(Json(json!({ "success": true, "data": row })))
}

pub async fn create_branch(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertBranchReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let raw_code = req.code.as_deref().unwrap_or("").trim().to_uppercase();
    let code: String = raw_code.chars().filter(|c| !c.is_whitespace()).collect();
    if code.len() < 2 || code.len() > 15 {
        return Err(AppError::bad_request_i18n(
            "Mã chi nhánh phải từ 2–15 ký tự chữ in hoa không khoảng trắng.",
            "Branch code must be 2–15 uppercase characters without spaces.",
            "拠点コードは空白なしの英数字2〜15文字で入力してください。",
        ));
    }
    let name_vi = req.name_vi.trim();
    if name_vi.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng nhập Tên chi nhánh (Tiếng Việt).",
            "Branch Name (VI) is required.",
            "拠点名（ベトナム語）を入力してください。",
        ));
    }
    let exists: bool = sqlx::query_scalar(
        "SELECT EXISTS (SELECT 1 FROM branches WHERE UPPER(code) = $1)",
    )
    .bind(&code)
    .fetch_one(&state.db)
    .await?;
    if exists {
        return Err(AppError::conflict_i18n(
            format!("Mã chi nhánh '{}' đã tồn tại trên hệ thống.", code),
            format!("Branch code '{}' already exists.", code),
            format!("拠点コード「{}」は既に登録されています。", code),
        ));
    }

    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO branches (
            code, name_vi, name_ja, name_en, operating_region,
            manager_name, phone, address, dot_color, lat, lng, is_active
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, COALESCE($9, '#2563EB'), $10, $11, COALESCE($12, TRUE))
        RETURNING id
        "#,
    )
    .bind(&code)
    .bind(name_vi)
    .bind(clean_opt_str(&req.name_ja))
    .bind(clean_opt_str(&req.name_en))
    .bind(clean_opt_str(&req.operating_region))
    .bind(clean_opt_str(&req.manager_name))
    .bind(clean_opt_str(&req.phone))
    .bind(clean_opt_str(&req.address))
    .bind(clean_opt_str(&req.dot_color))
    .bind(req.lat)
    .bind(req.lng)
    .bind(req.is_active)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": { "id": id, "code": code } })))
}

pub async fn update_branch(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertBranchReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let name_vi = req.name_vi.trim();
    if name_vi.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng nhập Tên chi nhánh (Tiếng Việt).",
            "Branch Name (VI) is required.",
            "拠点名（ベトナム語）を入力してください。",
        ));
    }
    let rows_affected = sqlx::query(
        r#"
        UPDATE branches
        SET name_vi = $1,
            name_ja = $2,
            name_en = $3,
            operating_region = $4,
            manager_name = $5,
            phone = $6,
            address = $7,
            dot_color = COALESCE($8, dot_color),
            lat = COALESCE($9, lat),
            lng = COALESCE($10, lng),
            is_active = COALESCE($11, is_active),
            updated_at = NOW()
        WHERE id = $12
        "#,
    )
    .bind(name_vi)
    .bind(clean_opt_str(&req.name_ja))
    .bind(clean_opt_str(&req.name_en))
    .bind(clean_opt_str(&req.operating_region))
    .bind(clean_opt_str(&req.manager_name))
    .bind(clean_opt_str(&req.phone))
    .bind(clean_opt_str(&req.address))
    .bind(clean_opt_str(&req.dot_color))
    .bind(req.lat)
    .bind(req.lng)
    .bind(req.is_active)
    .bind(id)
    .execute(&state.db)
    .await?
    .rows_affected();

    if rows_affected == 0 {
        return Err(AppError::NotFound("Branch not found".to_string()));
    }

    Ok(Json(json!({ "success": true })))
}

#[derive(Deserialize)]
pub struct ToggleBranchStatusReq {
    pub is_active: bool,
}

pub async fn toggle_branch_status(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<ToggleBranchStatusReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let affected = sqlx::query(
        "UPDATE branches SET is_active = $1, updated_at = NOW() WHERE id = $2",
    )
    .bind(req.is_active)
    .bind(id)
    .execute(&state.db)
    .await?
    .rows_affected();

    if affected == 0 {
        return Err(AppError::NotFound("Branch not found".to_string()));
    }
    Ok(Json(json!({ "success": true, "is_active": req.is_active })))
}

pub async fn delete_branch(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let code: Option<String> = sqlx::query_scalar("SELECT code FROM branches WHERE id = $1")
        .bind(id)
        .fetch_optional(&state.db)
        .await?;
    let Some(branch_code) = code else {
        return Err(AppError::NotFound("Branch not found".to_string()));
    };

    let (veh_cnt, drv_cnt): (i64, i64) = sqlx::query_as(
        r#"
        SELECT
            (SELECT COUNT(*) FROM vehicles WHERE branch_code = $1),
            (SELECT COUNT(*) FROM driver_profiles WHERE branch_code = $1)
        "#,
    )
    .bind(&branch_code)
    .fetch_one(&state.db)
    .await?;

    if veh_cnt > 0 || drv_cnt > 0 {
        return Err(AppError::conflict_i18n(
            format!(
                "Chi nhánh '{}' đang có {} xe và {} tài xế phân bổ. Vui lòng chuyển sang 'Tạm ngưng' thay vì xóa.",
                branch_code, veh_cnt, drv_cnt
            ),
            format!(
                "Branch '{}' still has {} vehicles and {} drivers assigned. Please Pause it instead of deleting.",
                branch_code, veh_cnt, drv_cnt
            ),
            format!(
                "拠点「{}」には{}台の車両・{}名の運転手が配属中のため削除できません。停止中へ変更してください。",
                branch_code, veh_cnt, drv_cnt
            ),
        ));
    }

    sqlx::query("DELETE FROM branches WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

#[derive(sqlx::FromRow, Serialize)]
pub struct EmailLogDto {
    pub id: Uuid,
    pub template_id: String,
    pub recipient_email: String,
    pub recipient_lang: String,
    pub subject: String,
    pub body_preview: String,
    pub status: String,
    pub provider: String,
    pub error_message: Option<String>,
    pub entity_type: Option<String>,
    pub entity_id: Option<Uuid>,
    pub created_at: DateTime<Utc>,
}

pub async fn list_email_logs(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let rows = sqlx::query_as::<_, EmailLogDto>(
        r#"
        SELECT
            id, template_id, recipient_email, recipient_lang, subject,
            body_preview, status, provider, error_message, entity_type, entity_id, created_at
        FROM email_logs
        ORDER BY created_at DESC
        LIMIT 80
        "#,
    )
    .fetch_all(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": rows })))
}
