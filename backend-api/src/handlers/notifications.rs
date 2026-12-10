use axum::{
    extract::{Path, Query, State},
    Json,
};
use chrono::{DateTime, Utc};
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

#[derive(Deserialize)]
pub struct ListNotificationsQuery {
    pub limit: Option<i64>,
    pub unread_only: Option<bool>,
    pub category: Option<String>,
}

pub async fn list_notifications(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<ListNotificationsQuery>,
) -> AppResult<Json<Value>> {
    let limit = q.limit.unwrap_or(40).clamp(1, 100);
    let unread_only = q.unread_only.unwrap_or(false);
    let cat = q
        .category
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_uppercase);

    let rows = sqlx::query_as::<_, NotificationDto>(
        r#"
        SELECT
            n.id,
            n.company_id,
            n.recipient_user_id,
            n.sender_user_id,
            u.full_name AS sender_name,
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
        LEFT JOIN users u ON u.id = n.sender_user_id
        WHERE n.recipient_user_id = $1
          AND ($2::bool = FALSE OR n.is_read = FALSE)
          AND ($3::text IS NULL OR n.category = $3)
        ORDER BY n.created_at DESC
        LIMIT $4
        "#,
    )
    .bind(auth.user_id)
    .bind(unread_only)
    .bind(cat)
    .bind(limit)
    .fetch_all(&state.db)
    .await?;

    let unread_count: i64 = sqlx::query_scalar(
        "SELECT COUNT(*) FROM notifications WHERE recipient_user_id = $1 AND is_read = FALSE",
    )
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "unread_count": unread_count,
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

#[derive(Deserialize)]
pub struct SendCustomNotificationReq {
    /// TRIP_DRIVER | TRIP_CUSTOMER | TRIP_BOTH | MANAGERS | USER
    pub target_mode: String,
    pub trip_id: Option<Uuid>,
    pub recipient_user_id: Option<Uuid>,
    pub title: Option<String>,
    pub message: String,
    pub severity: Option<String>,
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

    if mode == "MANAGERS" {
        notify_mgrs = true;
    } else if mode == "USER" {
        if let Some(uid) = req.recipient_user_id {
            recipients.push(uid);
        }
    }

    let payload = NotificationPayload {
        company_id,
        sender_user_id: Some(auth.user_id),
        sender_role: Some(auth.role.clone()),
        category: if auth.role == "CUSTOMER" {
            "CUSTOMER_REQUEST".to_string()
        } else if auth.role == "DRIVER" {
            "DRIVER_STATUS".to_string()
        } else {
            "DISPATCH".to_string()
        },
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
