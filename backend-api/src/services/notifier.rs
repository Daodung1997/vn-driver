use std::collections::HashSet;

use chrono::Utc;
use serde_json::{json, Value};
use uuid::Uuid;

use crate::state::{AppState, RealtimeEvent};

#[derive(Clone, Debug)]
pub struct NotificationPayload {
    pub company_id: Option<Uuid>,
    pub sender_user_id: Option<Uuid>,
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
    pub exclude_sender: bool,
}

impl Default for NotificationPayload {
    fn default() -> Self {
        Self {
            company_id: None,
            sender_user_id: None,
            sender_role: None,
            category: "DISPATCH".to_string(),
            severity: "INFO".to_string(),
            title_vi: String::new(),
            title_en: String::new(),
            title_ja: String::new(),
            body_vi: String::new(),
            body_en: String::new(),
            body_ja: String::new(),
            entity_type: None,
            entity_id: None,
            action_url: None,
            meta_json: json!({}),
            exclude_sender: true,
        }
    }
}

pub async fn resolve_manager_ids(state: &AppState, company_id: Option<Uuid>) -> Vec<Uuid> {
    sqlx::query_scalar::<_, Uuid>(
        r#"
        SELECT id FROM users
        WHERE is_active = TRUE
          AND (
            role IN ('SUPER_ADMIN', 'DISPATCHER')
            OR (role = 'COMPANY_ADMIN' AND ($1::uuid IS NULL OR company_id = $1))
          )
        "#,
    )
    .bind(company_id)
    .fetch_all(&state.db)
    .await
    .unwrap_or_default()
}

pub async fn notify_users(
    state: &AppState,
    recipient_ids: Vec<Uuid>,
    payload: NotificationPayload,
) {
    let mut seen = HashSet::new();
    let mut final_ids = Vec::new();
    for uid in recipient_ids {
        if payload.exclude_sender && payload.sender_user_id == Some(uid) {
            continue;
        }
        if seen.insert(uid) {
            final_ids.push(uid);
        }
    }
    if final_ids.is_empty() {
        return;
    }

    let mut inserted_ids: Vec<(Uuid, Uuid)> = Vec::with_capacity(final_ids.len());
    for uid in &final_ids {
        if let Ok(nid) = sqlx::query_scalar::<_, Uuid>(
            r#"
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity,
                title_vi, title_en, title_ja,
                body_vi, body_en, body_ja,
                entity_type, entity_id, action_url, meta_json
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
            RETURNING id
            "#,
        )
        .bind(payload.company_id)
        .bind(uid)
        .bind(payload.sender_user_id)
        .bind(&payload.sender_role)
        .bind(&payload.category)
        .bind(&payload.severity)
        .bind(&payload.title_vi)
        .bind(&payload.title_en)
        .bind(&payload.title_ja)
        .bind(&payload.body_vi)
        .bind(&payload.body_en)
        .bind(&payload.body_ja)
        .bind(&payload.entity_type)
        .bind(payload.entity_id)
        .bind(&payload.action_url)
        .bind(&payload.meta_json)
        .fetch_one(&state.db)
        .await
        {
            inserted_ids.push((*uid, nid));
        }
    }

    if inserted_ids.is_empty() {
        return;
    }

    let primary_id = inserted_ids[0].1;
    let id_by_user: serde_json::Map<String, Value> = inserted_ids
        .iter()
        .map(|(u, nid)| (u.to_string(), json!(nid)))
        .collect();

    state.broadcast(RealtimeEvent::NotificationCreated(json!({
        "id": primary_id,
        "id_by_user": id_by_user,
        "recipient_user_ids": final_ids,
        "sender_user_id": payload.sender_user_id,
        "sender_role": payload.sender_role,
        "category": payload.category,
        "severity": payload.severity,
        "title_vi": payload.title_vi,
        "title_en": payload.title_en,
        "title_ja": payload.title_ja,
        "body_vi": payload.body_vi,
        "body_en": payload.body_en,
        "body_ja": payload.body_ja,
        "entity_type": payload.entity_type,
        "entity_id": payload.entity_id,
        "action_url": payload.action_url,
        "meta_json": payload.meta_json,
        "created_at": Utc::now(),
    })));
}

pub async fn notify_managers(
    state: &AppState,
    company_id: Option<Uuid>,
    payload: NotificationPayload,
) {
    let mgrs = resolve_manager_ids(state, company_id).await;
    notify_users(state, mgrs, payload).await;
}

pub async fn notify_users_and_managers(
    state: &AppState,
    explicit_users: Vec<Uuid>,
    company_id: Option<Uuid>,
    payload: NotificationPayload,
) {
    let mut all = explicit_users;
    all.extend(resolve_manager_ids(state, company_id).await);
    notify_users(state, all, payload).await;
}

/// Deduplicated proximity alert (fires once per `(trip_id, stage)` within 45 minutes).
pub async fn notify_proximity_once(
    state: &AppState,
    trip_id: Uuid,
    stage: &str,
    explicit_users: Vec<Uuid>,
    company_id: Option<Uuid>,
    mut payload: NotificationPayload,
) {
    let already_sent: bool = sqlx::query_scalar(
        r#"
        SELECT EXISTS(
            SELECT 1 FROM notifications
            WHERE entity_id = $1
              AND category = 'PROXIMITY'
              AND meta_json->>'stage' = $2
              AND created_at > NOW() - INTERVAL '45 minutes'
        )
        "#,
    )
    .bind(trip_id)
    .bind(stage)
    .fetch_one(&state.db)
    .await
    .unwrap_or(false);

    if already_sent {
        return;
    }

    if let Some(obj) = payload.meta_json.as_object_mut() {
        obj.insert("stage".to_string(), json!(stage));
    } else {
        payload.meta_json = json!({ "stage": stage });
    }
    payload.category = "PROXIMITY".to_string();
    payload.entity_type = Some("dispatch_trip".to_string());
    payload.entity_id = Some(trip_id);
    payload.exclude_sender = false;

    notify_users_and_managers(state, explicit_users, company_id, payload).await;
}
