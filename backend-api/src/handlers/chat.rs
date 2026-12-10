use axum::{
    extract::{Path, State},
    Json,
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::json;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::AuthUser,
    services::{
        notifier::{self, NotificationPayload},
        translator::auto_translate,
    },
    state::{AppState, RealtimeEvent},
};

#[derive(sqlx::FromRow, Serialize)]
pub struct ChatRoomDto {
    pub id: Uuid,
    pub trip_id: Option<Uuid>,
    pub vehicle_id: Option<Uuid>,
    pub vehicle_plate: Option<String>,
    pub room_type: String,
    pub name: String,
    pub last_message_vi: Option<String>,
    pub last_message_en: Option<String>,
    pub last_message_ja: Option<String>,
    pub last_message_at: Option<DateTime<Utc>>,
    pub trip_code: Option<String>,
    pub trip_title: Option<String>,
    pub trip_status: Option<String>,
    pub scheduled_start: Option<DateTime<Utc>>,
    pub scheduled_end: Option<DateTime<Utc>>,
    pub pickup_address: Option<String>,
    pub dropoff_address: Option<String>,
    pub pickup_lat: Option<f64>,
    pub pickup_lng: Option<f64>,
    pub driver_name: Option<String>,
    pub driver_phone: Option<String>,
    pub passenger_name: Option<String>,
    pub passenger_phone: Option<String>,
}

const CHAT_ROOM_SELECT_SQL: &str = r#"
    SELECT
        r.id,
        r.trip_id,
        COALESCE(r.vehicle_id, t.vehicle_id) AS vehicle_id,
        v.plate_number AS vehicle_plate,
        r.room_type,
        r.name,
        lm.text_vi AS last_message_vi,
        lm.text_en AS last_message_en,
        lm.text_ja AS last_message_ja,
        lm.created_at AS last_message_at,
        COALESCE(t.booking_code, t.trip_code) AS trip_code,
        t.title AS trip_title,
        t.status AS trip_status,
        t.scheduled_start,
        t.scheduled_end,
        t.pickup_address,
        t.dropoff_address,
        t.pickup_lat,
        t.pickup_lng,
        du.full_name AS driver_name,
        du.phone AS driver_phone,
        COALESCE(pu.full_name, t.guest_name) AS passenger_name,
        COALESCE(NULLIF(t.passenger_contact_phone, ''), pu.phone, t.guest_phone) AS passenger_phone
    FROM chat_rooms r
    LEFT JOIN dispatch_trips t ON t.id = r.trip_id
    LEFT JOIN vehicles v ON v.id = COALESCE(r.vehicle_id, t.vehicle_id)
    LEFT JOIN users du ON du.id = COALESCE(t.driver_id, v.fixed_driver_id)
    LEFT JOIN users pu ON pu.id = t.primary_passenger_id
    LEFT JOIN LATERAL (
        SELECT text_vi, text_en, text_ja, created_at
        FROM chat_messages m
        WHERE m.room_id = r.id
        ORDER BY m.created_at DESC
        LIMIT 1
    ) lm ON TRUE
"#;

pub async fn list_rooms(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let is_manager = matches!(
        auth.role.as_str(),
        "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN"
    );

    let sql = format!(
        r#"
        {}
        WHERE $1 = TRUE
           OR EXISTS (SELECT 1 FROM chat_room_members cm WHERE cm.room_id = r.id AND cm.user_id = $2)
           OR t.driver_id = $2
           OR t.primary_passenger_id = $2
        ORDER BY COALESCE(lm.created_at, r.created_at) DESC
        "#,
        CHAT_ROOM_SELECT_SQL
    );

    let rooms = sqlx::query_as::<_, ChatRoomDto>(&sql)
        .bind(is_manager)
        .bind(auth.user_id)
        .fetch_all(&state.db)
        .await?;

    Ok(Json(json!({ "success": true, "data": rooms })))
}

#[derive(Deserialize)]
pub struct CreateRoomReq {
    pub peer_user_id: Option<Uuid>,
    pub trip_id: Option<Uuid>,
    pub vehicle_id: Option<Uuid>,
    pub name: String,
}

pub async fn create_room(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateRoomReq>,
) -> AppResult<Json<serde_json::Value>> {
    // Deduplicate room if trip_id is already bound to an existing chat room
    let existing_id: Option<Uuid> = if let Some(tid) = req.trip_id {
        sqlx::query_scalar(
            "SELECT id FROM chat_rooms WHERE trip_id = $1 ORDER BY created_at DESC LIMIT 1",
        )
        .bind(tid)
        .fetch_optional(&state.db)
        .await?
    } else {
        None
    };

    let room_id: Uuid = match existing_id {
        Some(id) => id,
        None => {
            sqlx::query_scalar(
                r#"
                INSERT INTO chat_rooms (company_id, trip_id, vehicle_id, room_type, name)
                VALUES ($1, $2, $3, 'DIRECT_DRIVER_PASSENGER', $4)
                RETURNING id
                "#,
            )
            .bind(auth.company_id)
            .bind(req.trip_id)
            .bind(req.vehicle_id)
            .bind(req.name.trim())
            .fetch_one(&state.db)
            .await?
        }
    };

    sqlx::query("INSERT INTO chat_room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING")
        .bind(room_id)
        .bind(auth.user_id)
        .execute(&state.db)
        .await?;

    if let Some(peer) = req.peer_user_id {
        sqlx::query("INSERT INTO chat_room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING")
            .bind(room_id)
            .bind(peer)
            .execute(&state.db)
            .await?;
    }

    Ok(Json(json!({ "success": true, "data": { "id": room_id } })))
}

/// Auto-provisions or fetches the dedicated private chat room for a specific trip (`BR-CHAT-01`).
pub async fn ensure_trip_room(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(trip_id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let trip: Option<(
        Option<Uuid>,
        Option<Uuid>,
        Option<Uuid>,
        Option<Uuid>,
        String,
        String,
    )> = sqlx::query_as(
        r#"
        SELECT
            company_id, vehicle_id, driver_id, primary_passenger_id,
            COALESCE(booking_code, trip_code), title
        FROM dispatch_trips
        WHERE id = $1
        "#,
    )
    .bind(trip_id)
    .fetch_optional(&state.db)
    .await?;

    let (comp_id, veh_id, drv_id, pass_id, code, title) =
        trip.ok_or_else(|| AppError::NotFound("Trip not found".to_string()))?;

    let is_manager = matches!(
        auth.role.as_str(),
        "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN"
    );
    if !is_manager && drv_id != Some(auth.user_id) && pass_id != Some(auth.user_id) {
        return Err(AppError::Forbidden(
            "You do not belong to this trip chat room".to_string(),
        ));
    }

    let existing_id: Option<Uuid> = sqlx::query_scalar(
        "SELECT id FROM chat_rooms WHERE trip_id = $1 ORDER BY created_at DESC LIMIT 1",
    )
    .bind(trip_id)
    .fetch_optional(&state.db)
    .await?;

    let room_id = match existing_id {
        Some(id) => id,
        None => {
            let room_name = format!("[{}] {}", code, title);
            let truncated = room_name.chars().take(175).collect::<String>();
            sqlx::query_scalar(
                r#"
                INSERT INTO chat_rooms (company_id, trip_id, vehicle_id, room_type, name)
                VALUES ($1, $2, $3, 'DIRECT_DRIVER_PASSENGER', $4)
                RETURNING id
                "#,
            )
            .bind(comp_id.or(auth.company_id))
            .bind(trip_id)
            .bind(veh_id)
            .bind(truncated)
            .fetch_one(&state.db)
            .await?
        }
    };

    for uid_opt in [Some(auth.user_id), drv_id, pass_id] {
        if let Some(uid) = uid_opt {
            let _ = sqlx::query(
                "INSERT INTO chat_room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING",
            )
            .bind(room_id)
            .bind(uid)
            .execute(&state.db)
            .await;
        }
    }

    let sql = format!("{} WHERE r.id = $1 LIMIT 1", CHAT_ROOM_SELECT_SQL);
    let dto = sqlx::query_as::<_, ChatRoomDto>(&sql)
        .bind(room_id)
        .fetch_one(&state.db)
        .await?;

    Ok(Json(json!({ "success": true, "data": dto })))
}

#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct ChatMessageDto {
    pub id: Uuid,
    pub room_id: Uuid,
    pub sender_id: Uuid,
    pub sender_name: String,
    pub sender_role: String,
    pub message_type: String,
    pub original_lang: String,
    pub original_text: String,
    pub text_vi: String,
    pub text_en: String,
    pub text_ja: String,
    pub stamp_code: Option<String>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub attachment_url: Option<String>,
    pub attachment_name: Option<String>,
    pub attachment_mime: Option<String>,
    pub attachment_size: Option<i64>,
    pub created_at: DateTime<Utc>,
}

async fn ensure_room_access(
    db: &sqlx::PgPool,
    auth: &AuthUser,
    room_id: Uuid,
) -> AppResult<()> {
    let is_global_mgr = matches!(auth.role.as_str(), "SUPER_ADMIN" | "DISPATCHER");
    if is_global_mgr {
        return Ok(());
    }
    let has_access: bool = sqlx::query_scalar(
        r#"
        SELECT (
            EXISTS (SELECT 1 FROM chat_room_members WHERE room_id = $1 AND user_id = $2)
            OR EXISTS (
                SELECT 1 FROM chat_rooms r
                LEFT JOIN dispatch_trips t ON t.id = r.trip_id
                WHERE r.id = $1
                  AND (
                    t.driver_id = $2
                    OR t.primary_passenger_id = $2
                    OR ($3 = 'COMPANY_ADMIN' AND $4::uuid IS NOT NULL AND r.company_id = $4)
                  )
            )
        )
        "#,
    )
    .bind(room_id)
    .bind(auth.user_id)
    .bind(&auth.role)
    .bind(auth.company_id)
    .fetch_one(db)
    .await?;

    if !has_access {
        return Err(AppError::Forbidden(
            "You do not have access to this chat room".to_string(),
        ));
    }
    Ok(())
}

pub async fn list_messages(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(room_id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    ensure_room_access(&state.db, &auth, room_id).await?;
    let rows = sqlx::query_as::<_, ChatMessageDto>(
        r#"
        SELECT
            m.id, m.room_id, m.sender_id,
            u.full_name AS sender_name, u.role AS sender_role,
            m.message_type, m.original_lang, m.original_text,
            m.text_vi, m.text_en, m.text_ja,
            m.stamp_code, m.lat, m.lng,
            m.attachment_url, m.attachment_name, m.attachment_mime, m.attachment_size,
            m.created_at
        FROM chat_messages m
        INNER JOIN users u ON u.id = m.sender_id
        WHERE m.room_id = $1
        ORDER BY m.created_at ASC
        LIMIT 200
        "#,
    )
    .bind(room_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize)]
pub struct SendMessageReq {
    pub text: Option<String>,
    pub message_type: Option<String>, // TEXT | STAMP | LOCATION | IMAGE | FILE
    pub stamp_code: Option<String>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub attachment_url: Option<String>,
    pub attachment_name: Option<String>,
    pub attachment_mime: Option<String>,
    pub attachment_size: Option<i64>,
}

pub async fn send_message(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(room_id): Path<Uuid>,
    Json(req): Json<SendMessageReq>,
) -> AppResult<Json<serde_json::Value>> {
    ensure_room_access(&state.db, &auth, room_id).await?;
    let raw_text = req.text.unwrap_or_default();
    let trimmed_text = raw_text.trim();
    let has_attachment = req
        .attachment_url
        .as_deref()
        .map(|s| !s.trim().is_empty())
        .unwrap_or(false);
    let is_img_mime = req
        .attachment_mime
        .as_deref()
        .map(|m| m.starts_with("image/"))
        .unwrap_or(false);

    let msg_type = match req.message_type {
        Some(t) if !t.trim().is_empty() => t.trim().to_uppercase(),
        _ if has_attachment && is_img_mime => "IMAGE".to_string(),
        _ if has_attachment => "FILE".to_string(),
        _ => "TEXT".to_string(),
    };

    let (orig_lang, orig_txt, vi_txt, en_txt, ja_txt) = if !trimmed_text.is_empty() {
        let tr = auto_translate(trimmed_text, Some(&auth.lang));
        (
            tr.detected_lang,
            trimmed_text.to_string(),
            tr.vi,
            tr.en,
            tr.ja,
        )
    } else if has_attachment && msg_type == "IMAGE" {
        let name = req.attachment_name.clone().unwrap_or_else(|| "image".to_string());
        (
            auth.lang.clone(),
            format!("📷 {}", name),
            format!("📷 [Hình ảnh] {}", name),
            format!("📷 [Photo] {}", name),
            format!("📷 [画像] {}", name),
        )
    } else if has_attachment {
        let name = req.attachment_name.clone().unwrap_or_else(|| "file".to_string());
        (
            auth.lang.clone(),
            format!("📎 {}", name),
            format!("📎 [Tệp đính kèm] {}", name),
            format!("📎 [Attachment] {}", name),
            format!("📎 [添付ファイル] {}", name),
        )
    } else {
        let tr = auto_translate("", Some(&auth.lang));
        (tr.detected_lang, String::new(), tr.vi, tr.en, tr.ja)
    };

    let msg_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO chat_messages (
            room_id, sender_id, message_type, original_lang, original_text,
            text_vi, text_en, text_ja, stamp_code, lat, lng,
            attachment_url, attachment_name, attachment_mime, attachment_size
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15)
        RETURNING id
        "#,
    )
    .bind(room_id)
    .bind(auth.user_id)
    .bind(&msg_type)
    .bind(&orig_lang)
    .bind(&orig_txt)
    .bind(&vi_txt)
    .bind(&en_txt)
    .bind(&ja_txt)
    .bind(&req.stamp_code)
    .bind(req.lat)
    .bind(req.lng)
    .bind(&req.attachment_url)
    .bind(&req.attachment_name)
    .bind(&req.attachment_mime)
    .bind(req.attachment_size)
    .fetch_one(&state.db)
    .await?;

    let msg_dto = sqlx::query_as::<_, ChatMessageDto>(
        r#"
        SELECT
            m.id, m.room_id, m.sender_id,
            u.full_name AS sender_name, u.role AS sender_role,
            m.message_type, m.original_lang, m.original_text,
            m.text_vi, m.text_en, m.text_ja,
            m.stamp_code, m.lat, m.lng,
            m.attachment_url, m.attachment_name, m.attachment_mime, m.attachment_size,
            m.created_at
        FROM chat_messages m
        INNER JOIN users u ON u.id = m.sender_id
        WHERE m.id = $1
        "#,
    )
    .bind(msg_id)
    .fetch_one(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::ChatMessageCreated(
        serde_json::to_value(&msg_dto).unwrap_or_else(|_| json!({})),
    ));

    // Push persistent & live notifications to other chat participants + managers (when Driver/Customer sends)
    if let Ok(Some((room_name, room_comp, trip_id))) = sqlx::query_as::<_, (String, Option<Uuid>, Option<Uuid>)>(
        "SELECT name, company_id, trip_id FROM chat_rooms WHERE id = $1",
    )
    .bind(room_id)
    .fetch_optional(&state.db)
    .await
    {
        let mut members: Vec<Uuid> = sqlx::query_scalar(
            "SELECT user_id FROM chat_room_members WHERE room_id = $1",
        )
        .bind(room_id)
        .fetch_all(&state.db)
        .await
        .unwrap_or_default();

        if let Some(tid) = trip_id {
            if let Ok(Some((drv, pax))) = sqlx::query_as::<_, (Option<Uuid>, Option<Uuid>)>(
                "SELECT driver_id, primary_passenger_id FROM dispatch_trips WHERE id = $1",
            )
            .bind(tid)
            .fetch_optional(&state.db)
            .await
            {
                if let Some(d) = drv {
                    members.push(d);
                }
                if let Some(p) = pax {
                    members.push(p);
                }
            }
        }

        let preview_vi = if msg_dto.text_vi.trim().is_empty() {
            format!("[{}]", msg_dto.message_type)
        } else {
            msg_dto.text_vi.clone()
        };
        let preview_en = if msg_dto.text_en.trim().is_empty() {
            format!("[{}]", msg_dto.message_type)
        } else {
            msg_dto.text_en.clone()
        };
        let preview_ja = if msg_dto.text_ja.trim().is_empty() {
            format!("[{}]", msg_dto.message_type)
        } else {
            msg_dto.text_ja.clone()
        };

        let payload = NotificationPayload {
            company_id: room_comp.or(auth.company_id),
            sender_user_id: Some(auth.user_id),
            sender_role: Some(auth.role.clone()),
            category: "CHAT".to_string(),
            severity: "INFO".to_string(),
            title_vi: format!("💬 Tin nhắn từ {} ({})", msg_dto.sender_name, room_name),
            title_en: format!("💬 Message from {} ({})", msg_dto.sender_name, room_name),
            title_ja: format!("💬 {} からのメッセージ ({})", msg_dto.sender_name, room_name),
            body_vi: preview_vi,
            body_en: preview_en,
            body_ja: preview_ja,
            entity_type: Some("chat_room".to_string()),
            entity_id: Some(room_id),
            action_url: Some("/chat".to_string()),
            meta_json: json!({ "room_id": room_id, "trip_id": trip_id }),
            exclude_sender: true,
        };

        let sender_is_field = matches!(auth.role.as_str(), "DRIVER" | "CUSTOMER" | "PASSENGER");
        if sender_is_field {
            notifier::notify_users_and_managers(&state, members, room_comp.or(auth.company_id), payload).await;
        } else {
            notifier::notify_users(&state, members, payload).await;
        }
    }

    Ok(Json(json!({ "success": true, "data": msg_dto })))
}
