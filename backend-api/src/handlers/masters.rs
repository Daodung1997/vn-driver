use axum::{
    extract::{Path, Query, State},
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
        "SELECT COUNT(*) FROM dispatch_trips WHERE scheduled_start::date = CURRENT_DATE AND status <> 'CANCELLED'",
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
        "SELECT COUNT(*) FROM dispatch_trips WHERE status <> 'CANCELLED' AND (vehicle_id IS NULL OR dispatch_color_status = 'ALERT_RED')",
    )
    .fetch_one(&state.db)
    .await?;

    let hold_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status <> 'CANCELLED' AND dispatch_color_status = 'HOLD_ORANGE'",
    )
    .fetch_one(&state.db)
    .await?;

    let missing_info_trips: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM dispatch_trips WHERE status <> 'CANCELLED' AND dispatch_color_status = 'MISSING_YELLOW'",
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
    pub page: Option<i64>,
    pub limit: Option<i64>,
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

    let total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM users u
        LEFT JOIN companies c ON c.id = u.company_id
        WHERE ($1::uuid IS NULL OR u.id = $1)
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
        WHERE u.id = $1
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
    .bind(&req.role)
    .bind(&lang)
    .bind(active)
    .fetch_one(&mut *tx)
    .await?;

    let suffix = &user_id.to_string()[..6].to_uppercase();
    if req.role == "DRIVER" {
        sqlx::query(
            r#"
            INSERT INTO driver_profiles (user_id, employee_code, license_number, license_class, license_expiry, driver_type, branch_code)
            VALUES ($1, $2, $3, 'B2', CURRENT_DATE + INTERVAL '3 years', 'FULL_TIME', 'HANOI')
            ON CONFLICT (user_id) DO NOTHING
            "#,
        )
        .bind(user_id)
        .bind(format!("DRV-{}", suffix))
        .bind(format!("GPLX-{}", suffix))
        .execute(&mut *tx)
        .await?;
    } else if req.role == "PASSENGER" {
        sqlx::query(
            r#"
            INSERT INTO passenger_profiles (user_id, customer_code, customer_tier)
            VALUES ($1, $2, 'INTERNAL_STAFF')
            ON CONFLICT (user_id) DO NOTHING
            "#,
        )
        .bind(user_id)
        .bind(format!("CUS-{}", suffix))
        .execute(&mut *tx)
        .await?;
    }

    tx.commit().await?;
    Ok(Json(json!({ "success": true, "data": { "id": user_id } })))
}

pub async fn update_user(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpsertUserAccountReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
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
    .bind(&req.role)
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
    sqlx::query("DELETE FROM users WHERE id = $1")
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

pub async fn create_vehicle(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpsertVehicleReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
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
    .bind(req.fixed_driver_id)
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
    .bind(req.fixed_driver_id)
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
