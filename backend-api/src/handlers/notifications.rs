use axum::{
    extract::{Path, Query, State},
    Json,
};
use chrono::{DateTime, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::AuthUser,
    services::{
        notifier::{self, NotificationPayload},
        translator::auto_translate,
    },
    state::AppState,
};

#[derive(sqlx::FromRow, Serialize)]
pub struct NotificationDto {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub recipient_user_id: Uuid,
    pub recipient_name: Option<String>,
    pub recipient_email: Option<String>,
    pub recipient_role: Option<String>,
    pub sender_user_id: Option<Uuid>,
    pub sender_name: Option<String>,
    pub sender_role: Option<String>,
    pub category: String,
    pub severity: String,
    pub title_vi: String,
    pub title_en: String,
    pub title_ja: String,
    pub body_vi: String,
    pub body_en: String,
    pub body_ja: String,
    pub entity_type: Option<String>,
    pub entity_id: Option<Uuid>,
    pub action_url: Option<String>,
    pub meta_json: Value,
    pub is_read: bool,
    pub read_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct CategoryCountDto {
    pub category: String,
    pub total: i64,
    pub unread: i64,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct SeverityCountDto {
    pub severity: String,
    pub total: i64,
    pub unread: i64,
}

#[derive(Deserialize)]
pub struct ListNotificationsQuery {
    pub limit: Option<i64>,
    pub offset: Option<i64>,
    pub unread_only: Option<bool>,
    pub read_status: Option<String>,
    pub category: Option<String>,
    pub severity: Option<String>,
    pub search: Option<String>,
    pub from_date: Option<String>,
    pub to_date: Option<String>,
}

#[derive(Deserialize)]
pub struct ManageNotificationsQuery {
    pub limit: Option<i64>,
    pub offset: Option<i64>,
    pub read_status: Option<String>,
    pub category: Option<String>,
    pub severity: Option<String>,
    pub recipient_role: Option<String>,
    pub recipient_user_id: Option<Uuid>,
    pub search: Option<String>,
    pub from_date: Option<String>,
    pub to_date: Option<String>,
}

fn parse_csv_upper(raw: Option<&str>) -> Option<Vec<String>> {
    let items: Vec<String> = raw?
        .split(',')
        .map(|s| s.trim().to_uppercase())
        .filter(|s| !s.is_empty() && s != "ALL")
        .collect();
    if items.is_empty() {
        None
    } else {
        Some(items)
    }
}

fn parse_opt_upper(raw: Option<&str>) -> Option<String> {
    raw.map(str::trim)
        .filter(|s| !s.is_empty() && !s.eq_ignore_ascii_case("ALL"))
        .map(str::to_uppercase)
}

fn parse_search_like(raw: Option<&str>) -> Option<String> {
    raw.map(str::trim)
        .filter(|s| !s.is_empty())
        .map(|s| format!("%{}%", s))
}

fn parse_opt_date(raw: Option<&str>) -> Option<NaiveDate> {
    raw.map(str::trim)
        .filter(|s| !s.is_empty())
        .and_then(|s| NaiveDate::parse_from_str(s, "%Y-%m-%d").ok())
}

fn resolve_read_filter(read_status: Option<&str>, unread_only: Option<bool>) -> Option<bool> {
    if let Some(st) = read_status.map(|s| s.trim().to_uppercase()) {
        return match st.as_str() {
            "UNREAD" => Some(false),
            "READ" => Some(true),
            _ => None,
        };
    }
    if unread_only.unwrap_or(false) {
        Some(false)
    } else {
        None
    }
}

pub async fn list_notifications(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<ListNotificationsQuery>,
) -> AppResult<Json<Value>> {
    let limit = q.limit.unwrap_or(40).clamp(1, 200);
    let offset = q.offset.unwrap_or(0).max(0);
    let is_read_filter = resolve_read_filter(q.read_status.as_deref(), q.unread_only);
    let categories = parse_csv_upper(q.category.as_deref());
    let severity = parse_opt_upper(q.severity.as_deref());
    let search_like = parse_search_like(q.search.as_deref());
    let from_date = parse_opt_date(q.from_date.as_deref());
    let to_date = parse_opt_date(q.to_date.as_deref());

    let rows = sqlx::query_as::<_, NotificationDto>(
        r#"
        SELECT
            n.id,
            n.company_id,
            n.recipient_user_id,
            ru.full_name AS recipient_name,
            ru.email AS recipient_email,
            ru.role AS recipient_role,
            n.sender_user_id,
            su.full_name AS sender_name,
            n.sender_role,
            n.category,
            n.severity,
            n.title_vi, n.title_en, n.title_ja,
            n.body_vi, n.body_en, n.body_ja,
            n.entity_type,
            n.entity_id,
            n.action_url,
            n.meta_json,
            n.is_read,
            n.read_at,
            n.created_at
        FROM notifications n
        LEFT JOIN users ru ON ru.id = n.recipient_user_id
        LEFT JOIN users su ON su.id = n.sender_user_id
        WHERE n.recipient_user_id = $1
          AND ($2::bool IS NULL OR n.is_read = $2)
          AND ($3::text[] IS NULL OR n.category = ANY($3))
          AND ($4::text IS NULL OR n.severity = $4)
          AND (
            $5::text IS NULL
            OR n.title_vi ILIKE $5 OR n.title_en ILIKE $5 OR n.title_ja ILIKE $5
            OR n.body_vi ILIKE $5 OR n.body_en ILIKE $5 OR n.body_ja ILIKE $5
            OR COALESCE(su.full_name, '') ILIKE $5
          )
          AND ($6::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date >= $6)
          AND ($7::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= $7)
        ORDER BY n.created_at DESC
        LIMIT $8 OFFSET $9
        "#,
    )
    .bind(auth.user_id)
    .bind(is_read_filter)
    .bind(&categories)
    .bind(&severity)
    .bind(&search_like)
    .bind(from_date)
    .bind(to_date)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let filtered_total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM notifications n
        LEFT JOIN users su ON su.id = n.sender_user_id
        WHERE n.recipient_user_id = $1
          AND ($2::bool IS NULL OR n.is_read = $2)
          AND ($3::text[] IS NULL OR n.category = ANY($3))
          AND ($4::text IS NULL OR n.severity = $4)
          AND (
            $5::text IS NULL
            OR n.title_vi ILIKE $5 OR n.title_en ILIKE $5 OR n.title_ja ILIKE $5
            OR n.body_vi ILIKE $5 OR n.body_en ILIKE $5 OR n.body_ja ILIKE $5
            OR COALESCE(su.full_name, '') ILIKE $5
          )
          AND ($6::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date >= $6)
          AND ($7::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= $7)
        "#,
    )
    .bind(auth.user_id)
    .bind(is_read_filter)
    .bind(&categories)
    .bind(&severity)
    .bind(&search_like)
    .bind(from_date)
    .bind(to_date)
    .fetch_one(&state.db)
    .await?;

    let (all_total, unread_count): (i64, i64) = sqlx::query_as(
        r#"
        SELECT
            COUNT(*),
            COUNT(*) FILTER (WHERE is_read = FALSE)
        FROM notifications
        WHERE recipient_user_id = $1
        "#,
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    let category_counts = sqlx::query_as::<_, CategoryCountDto>(
        r#"
        SELECT
            category,
            COUNT(*) AS total,
            COUNT(*) FILTER (WHERE is_read = FALSE) AS unread
        FROM notifications
        WHERE recipient_user_id = $1
        GROUP BY category
        ORDER BY total DESC, category ASC
        "#,
    )
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    let severity_counts = sqlx::query_as::<_, SeverityCountDto>(
        r#"
        SELECT
            severity,
            COUNT(*) AS total,
            COUNT(*) FILTER (WHERE is_read = FALSE) AS unread
        FROM notifications
        WHERE recipient_user_id = $1
        GROUP BY severity
        ORDER BY total DESC, severity ASC
        "#,
    )
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "total": filtered_total,
        "all_total": all_total,
        "unread_count": unread_count,
        "category_counts": category_counts,
        "severity_counts": severity_counts,
        "data": rows
    })))
}

/// System-wide notification history & audit endpoint for Managers / Dispatchers.
pub async fn manage_notifications(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<ManageNotificationsQuery>,
) -> AppResult<Json<Value>> {
    auth.require_manager()?;

    let limit = q.limit.unwrap_or(40).clamp(1, 200);
    let offset = q.offset.unwrap_or(0).max(0);
    let scope_company_id = if auth.role == "COMPANY_ADMIN" {
        auth.company_id
    } else {
        None
    };

    let is_read_filter = resolve_read_filter(q.read_status.as_deref(), None);
    let categories = parse_csv_upper(q.category.as_deref());
    let severity = parse_opt_upper(q.severity.as_deref());
    let role_group = parse_opt_upper(q.recipient_role.as_deref());
    let role_list: Option<Vec<String>> = role_group.as_deref().map(|r| match r {
        "ADMIN" | "MANAGER" => vec![
            "SUPER_ADMIN".to_string(),
            "DISPATCHER".to_string(),
            "COMPANY_ADMIN".to_string(),
        ],
        "CUSTOMER" | "PASSENGER" => vec!["PASSENGER".to_string(), "CUSTOMER".to_string()],
        other => vec![other.to_string()],
    });
    let search_like = parse_search_like(q.search.as_deref());
    let from_date = parse_opt_date(q.from_date.as_deref());
    let to_date = parse_opt_date(q.to_date.as_deref());

    let rows = sqlx::query_as::<_, NotificationDto>(
        r#"
        SELECT
            n.id,
            n.company_id,
            n.recipient_user_id,
            ru.full_name AS recipient_name,
            ru.email AS recipient_email,
            ru.role AS recipient_role,
            n.sender_user_id,
            su.full_name AS sender_name,
            n.sender_role,
            n.category,
            n.severity,
            n.title_vi, n.title_en, n.title_ja,
            n.body_vi, n.body_en, n.body_ja,
            n.entity_type,
            n.entity_id,
            n.action_url,
            n.meta_json,
            n.is_read,
            n.read_at,
            n.created_at
        FROM notifications n
        LEFT JOIN users ru ON ru.id = n.recipient_user_id
        LEFT JOIN users su ON su.id = n.sender_user_id
        WHERE ($1::uuid IS NULL OR n.company_id = $1)
          AND ($2::bool IS NULL OR n.is_read = $2)
          AND ($3::text[] IS NULL OR n.category = ANY($3))
          AND ($4::text IS NULL OR n.severity = $4)
          AND ($5::text[] IS NULL OR ru.role = ANY($5))
          AND ($6::uuid IS NULL OR n.recipient_user_id = $6)
          AND (
            $7::text IS NULL
            OR n.title_vi ILIKE $7 OR n.title_en ILIKE $7 OR n.title_ja ILIKE $7
            OR n.body_vi ILIKE $7 OR n.body_en ILIKE $7 OR n.body_ja ILIKE $7
            OR COALESCE(ru.full_name, '') ILIKE $7
            OR COALESCE(ru.email, '') ILIKE $7
            OR COALESCE(su.full_name, '') ILIKE $7
          )
          AND ($8::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date >= $8)
          AND ($9::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= $9)
        ORDER BY n.created_at DESC
        LIMIT $10 OFFSET $11
        "#,
    )
    .bind(scope_company_id)
    .bind(is_read_filter)
    .bind(&categories)
    .bind(&severity)
    .bind(&role_list)
    .bind(q.recipient_user_id)
    .bind(&search_like)
    .bind(from_date)
    .bind(to_date)
    .bind(limit)
    .bind(offset)
    .fetch_all(&state.db)
    .await?;

    let filtered_total: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM notifications n
        LEFT JOIN users ru ON ru.id = n.recipient_user_id
        LEFT JOIN users su ON su.id = n.sender_user_id
        WHERE ($1::uuid IS NULL OR n.company_id = $1)
          AND ($2::bool IS NULL OR n.is_read = $2)
          AND ($3::text[] IS NULL OR n.category = ANY($3))
          AND ($4::text IS NULL OR n.severity = $4)
          AND ($5::text[] IS NULL OR ru.role = ANY($5))
          AND ($6::uuid IS NULL OR n.recipient_user_id = $6)
          AND (
            $7::text IS NULL
            OR n.title_vi ILIKE $7 OR n.title_en ILIKE $7 OR n.title_ja ILIKE $7
            OR n.body_vi ILIKE $7 OR n.body_en ILIKE $7 OR n.body_ja ILIKE $7
            OR COALESCE(ru.full_name, '') ILIKE $7
            OR COALESCE(ru.email, '') ILIKE $7
            OR COALESCE(su.full_name, '') ILIKE $7
          )
          AND ($8::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date >= $8)
          AND ($9::date IS NULL OR (n.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= $9)
        "#,
    )
    .bind(scope_company_id)
    .bind(is_read_filter)
    .bind(&categories)
    .bind(&severity)
    .bind(&role_list)
    .bind(q.recipient_user_id)
    .bind(&search_like)
    .bind(from_date)
    .bind(to_date)
    .fetch_one(&state.db)
    .await?;

    let (all_total, unread_count): (i64, i64) = sqlx::query_as(
        r#"
        SELECT
            COUNT(*),
            COUNT(*) FILTER (WHERE is_read = FALSE)
        FROM notifications
        WHERE ($1::uuid IS NULL OR company_id = $1)
        "#,
    )
    .bind(scope_company_id)
    .fetch_one(&state.db)
    .await?;

    let category_counts = sqlx::query_as::<_, CategoryCountDto>(
        r#"
        SELECT
            category,
            COUNT(*) AS total,
            COUNT(*) FILTER (WHERE is_read = FALSE) AS unread
        FROM notifications
        WHERE ($1::uuid IS NULL OR company_id = $1)
        GROUP BY category
        ORDER BY total DESC, category ASC
        "#,
    )
    .bind(scope_company_id)
    .fetch_all(&state.db)
    .await?;

    let severity_counts = sqlx::query_as::<_, SeverityCountDto>(
        r#"
        SELECT
            severity,
            COUNT(*) AS total,
            COUNT(*) FILTER (WHERE is_read = FALSE) AS unread
        FROM notifications
        WHERE ($1::uuid IS NULL OR company_id = $1)
        GROUP BY severity
        ORDER BY total DESC, severity ASC
        "#,
    )
    .bind(scope_company_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "total": filtered_total,
        "all_total": all_total,
        "unread_count": unread_count,
        "category_counts": category_counts,
        "severity_counts": severity_counts,
        "data": rows
    })))
}

pub async fn mark_notification_read(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<Value>> {
    sqlx::query(
        r#"
        UPDATE notifications
        SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
        WHERE id = $1 AND recipient_user_id = $2
        "#,
    )
    .bind(id)
    .bind(auth.user_id)
    .execute(&state.db)
    .await?;

    let unread_count: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM notifications WHERE recipient_user_id = $1 AND is_read = FALSE",
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "unread_count": unread_count
    })))
}

pub async fn mark_all_notifications_read(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    let res = sqlx::query(
        r#"
        UPDATE notifications
        SET is_read = TRUE, read_at = NOW()
        WHERE recipient_user_id = $1 AND is_read = FALSE
        "#,
    )
    .bind(auth.user_id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "updated_count": res.rows_affected(),
        "unread_count": 0
    })))
}

pub async fn delete_notification(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<Value>> {
    let is_manager = auth.require_manager().is_ok();
    let res = if is_manager {
        let scope_company_id = if auth.role == "COMPANY_ADMIN" {
            auth.company_id
        } else {
            None
        };
        sqlx::query(
            r#"
            DELETE FROM notifications
            WHERE id = $1
              AND ($2::uuid IS NULL OR company_id = $2 OR recipient_user_id = $3)
            "#,
        )
        .bind(id)
        .bind(scope_company_id)
        .bind(auth.user_id)
        .execute(&state.db)
        .await?
    } else {
        sqlx::query("DELETE FROM notifications WHERE id = $1 AND recipient_user_id = $2")
            .bind(id)
            .bind(auth.user_id)
            .execute(&state.db)
            .await?
    };

    if res.rows_affected() == 0 {
        return Err(AppError::NotFound("Notification not found".to_string()));
    }

    let unread_count: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM notifications WHERE recipient_user_id = $1 AND is_read = FALSE",
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "unread_count": unread_count
    })))
}

#[derive(Deserialize)]
pub struct SendCustomNotificationReq {
    /// TRIP_DRIVER | TRIP_CUSTOMER | TRIP_BOTH | MANAGERS | USER | ALL_DRIVERS | ALL_CUSTOMERS | ALL_USERS
    pub target_mode: String,
    pub trip_id: Option<Uuid>,
    pub recipient_user_id: Option<Uuid>,
    pub title: Option<String>,
    pub message: String,
    pub severity: Option<String>,
    pub category: Option<String>,
}

/// Sends a direct, translated notification between Dispatcher/Manager, Driver, and Customer.
pub async fn send_custom_notification(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<SendCustomNotificationReq>,
) -> AppResult<Json<Value>> {
    let body_raw = req.message.trim();
    if body_raw.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng nhập nội dung thông báo",
            "Notification message cannot be empty",
            "通知メッセージを入力してください",
        ));
    }

    let sender_name: String = sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
        .bind(auth.user_id)
        .fetch_optional(&state.db)
        .await?
        .unwrap_or_else(|| "VnDriveZ".to_string());

    let tr_body = auto_translate(body_raw, Some(&auth.lang));
    let title_custom = req
        .title
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty());

    let (t_vi, t_en, t_ja) = if let Some(ct) = title_custom {
        let tr_t = auto_translate(ct, Some(&auth.lang));
        (tr_t.vi, tr_t.en, tr_t.ja)
    } else {
        (
            format!("📣 Thông báo từ {}", sender_name),
            format!("📣 Notice from {}", sender_name),
            format!("📣 {} からの通知", sender_name),
        )
    };

    let sev = match req.severity.as_deref().unwrap_or("INFO").to_uppercase().as_str() {
        "WARNING" | "CRITICAL" | "SUCCESS" => req.severity.unwrap().to_uppercase(),
        _ => "INFO".to_string(),
    };

    let mode = req.target_mode.trim().to_uppercase();
    let mut recipients = Vec::new();
    let mut company_id = auth.company_id;
    let mut notify_mgrs = false;

    if let Some(tid) = req.trip_id {
        let trip_info: Option<(Option<Uuid>, Option<Uuid>, Option<Uuid>)> = sqlx::query_as(
            "SELECT company_id, driver_id, primary_passenger_id FROM dispatch_trips WHERE id = $1",
        )
        .bind(tid)
        .fetch_optional(&state.db)
        .await?;

        if let Some((cid, drv, pax)) = trip_info {
            company_id = cid.or(company_id);
            match mode.as_str() {
                "TRIP_DRIVER" => {
                    if let Some(d) = drv {
                        recipients.push(d);
                    }
                }
                "TRIP_CUSTOMER" => {
                    if let Some(p) = pax {
                        recipients.push(p);
                    }
                }
                "TRIP_BOTH" => {
                    if let Some(d) = drv {
                        recipients.push(d);
                    }
                    if let Some(p) = pax {
                        recipients.push(p);
                    }
                }
                "MANAGERS" => {
                    notify_mgrs = true;
                }
                _ => {}
            }
        }
    }

    match mode.as_str() {
        "MANAGERS" => {
            notify_mgrs = true;
        }
        "USER" => {
            if let Some(uid) = req.recipient_user_id {
                recipients.push(uid);
            }
        }
        "ALL_DRIVERS" => {
            auth.require_manager()?;
            let scope_cid = if auth.role == "COMPANY_ADMIN" {
                auth.company_id
            } else {
                None
            };
            let ids = sqlx::query_scalar::<_, Uuid>(
                "SELECT id FROM users WHERE is_active = TRUE AND role = 'DRIVER' AND ($1::uuid IS NULL OR company_id = $1)",
            )
            .bind(scope_cid)
            .fetch_all(&state.db)
            .await?;
            recipients.extend(ids);
        }
        "ALL_CUSTOMERS" => {
            auth.require_manager()?;
            let scope_cid = if auth.role == "COMPANY_ADMIN" {
                auth.company_id
            } else {
                None
            };
            let ids = sqlx::query_scalar::<_, Uuid>(
                "SELECT id FROM users WHERE is_active = TRUE AND role IN ('PASSENGER', 'CUSTOMER') AND ($1::uuid IS NULL OR company_id = $1)",
            )
            .bind(scope_cid)
            .fetch_all(&state.db)
            .await?;
            recipients.extend(ids);
        }
        "ALL_USERS" => {
            auth.require_manager()?;
            let scope_cid = if auth.role == "COMPANY_ADMIN" {
                auth.company_id
            } else {
                None
            };
            let ids = sqlx::query_scalar::<_, Uuid>(
                "SELECT id FROM users WHERE is_active = TRUE AND ($1::uuid IS NULL OR company_id = $1)",
            )
            .bind(scope_cid)
            .fetch_all(&state.db)
            .await?;
            recipients.extend(ids);
        }
        _ => {}
    }

    let default_cat = if matches!(auth.role.as_str(), "PASSENGER" | "CUSTOMER") {
        "CUSTOMER_REQUEST".to_string()
    } else if auth.role == "DRIVER" {
        "DRIVER_STATUS".to_string()
    } else if mode.starts_with("ALL_") || mode == "USER" {
        "CUSTOM".to_string()
    } else {
        "DISPATCH".to_string()
    };
    let category = parse_opt_upper(req.category.as_deref()).unwrap_or(default_cat);

    let payload = NotificationPayload {
        company_id,
        sender_user_id: Some(auth.user_id),
        sender_role: Some(auth.role.clone()),
        category,
        severity: sev,
        title_vi: t_vi,
        title_en: t_en,
        title_ja: t_ja,
        body_vi: tr_body.vi,
        body_en: tr_body.en,
        body_ja: tr_body.ja,
        entity_type: req.trip_id.map(|_| "dispatch_trip".to_string()),
        entity_id: req.trip_id,
        action_url: req.trip_id.map(|_| "/dispatch".to_string()),
        meta_json: json!({ "manual": true, "mode": mode, "sender_name": sender_name }),
        exclude_sender: true,
    };

    if notify_mgrs {
        notifier::notify_users_and_managers(&state, recipients, company_id, payload).await;
    } else {
        notifier::notify_users(&state, recipients, payload).await;
    }

    Ok(Json(json!({ "success": true })))
}
