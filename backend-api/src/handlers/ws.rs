use std::time::Duration;

use axum::{
    extract::{
        ws::{Message, WebSocket, WebSocketUpgrade},
        Query, State,
    },
    http::StatusCode,
    response::{IntoResponse, Response},
};
use futures_util::{SinkExt, StreamExt};
use serde::Deserialize;
use tokio::time::{interval, MissedTickBehavior};
use uuid::Uuid;

use crate::{
    middleware::auth::{decode_access_token, Claims},
    state::{AppState, RealtimeEvent},
};

#[derive(Deserialize)]
pub struct WsAuthQuery {
    pub token: Option<String>,
}

pub async fn ws_handler(
    ws: WebSocketUpgrade,
    Query(q): Query<WsAuthQuery>,
    State(state): State<AppState>,
) -> Response {
    let raw_tok = q.token.as_deref().map(str::trim).unwrap_or("");
    if raw_tok.is_empty() {
        return (StatusCode::UNAUTHORIZED, "Missing WebSocket access token").into_response();
    }

    let claims = match decode_access_token(&state.config.jwt_secret, raw_tok) {
        Ok(c) => c,
        Err(_) => {
            return (StatusCode::UNAUTHORIZED, "Invalid or expired WebSocket token")
                .into_response();
        }
    };

    // Ensure user account is still active in DB before upgrading socket
    let is_active: Option<bool> =
        sqlx::query_scalar("SELECT is_active FROM users WHERE id = $1 LIMIT 1")
            .bind(claims.sub)
            .fetch_optional(&state.db)
            .await
            .unwrap_or(None);

    if is_active != Some(true) {
        return (StatusCode::FORBIDDEN, "User account is inactive").into_response();
    }

    ws.on_upgrade(move |socket| handle_socket(socket, state, claims))
}

async fn should_deliver_event(state: &AppState, claims: &Claims, evt: &RealtimeEvent) -> bool {
    let user_id_str = claims.sub.to_string();
    let is_global_mgr = matches!(claims.role.as_str(), "SUPER_ADMIN" | "DISPATCHER");

    match evt {
        RealtimeEvent::NotificationCreated(val) => {
            val.get("recipient_user_ids")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    arr.iter()
                        .any(|item| item.as_str() == Some(user_id_str.as_str()))
                })
                .unwrap_or(false)
        }
        RealtimeEvent::ChatMessageCreated(val) => {
            if is_global_mgr {
                return true;
            }
            if val.get("sender_id").and_then(|v| v.as_str()) == Some(user_id_str.as_str()) {
                return true;
            }
            let Some(room_id) = val
                .get("room_id")
                .and_then(|v| v.as_str())
                .and_then(|s| Uuid::parse_str(s).ok())
            else {
                return false;
            };
            sqlx::query_scalar::<_, bool>(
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
            .bind(claims.sub)
            .bind(&claims.role)
            .bind(claims.company_id)
            .fetch_one(&state.db)
            .await
            .unwrap_or(false)
        }
        RealtimeEvent::AlertTriggered(_)
        | RealtimeEvent::VehicleLocationUpdated(_)
        | RealtimeEvent::DispatchUpdated(_) => true,
    }
}

async fn handle_socket(socket: WebSocket, state: AppState, claims: Claims) {
    let (mut sender, mut receiver) = socket.split();
    let mut rx = state.ws_tx.subscribe();

    let send_task = tokio::spawn(async move {
        let mut heartbeat = interval(Duration::from_secs(25));
        heartbeat.set_missed_tick_behavior(MissedTickBehavior::Delay);
        heartbeat.tick().await;
        loop {
            tokio::select! {
                _ = heartbeat.tick() => {
                    if sender.send(Message::Ping(vec![])).await.is_err() {
                        break;
                    }
                }
                res = rx.recv() => {
                    match res {
                        Ok(evt) => {
                            if !should_deliver_event(&state, &claims, &evt).await {
                                continue;
                            }
                            if let Ok(payload) = serde_json::to_string(&evt) {
                                if sender.send(Message::Text(payload)).await.is_err() {
                                    break;
                                }
                            }
                        }
                        Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                        Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
                    }
                }
            }
        }
    });

    let recv_task = tokio::spawn(async move {
        while let Some(Ok(msg)) = receiver.next().await {
            if matches!(msg, Message::Close(_)) {
                break;
            }
        }
    });

    tokio::select! {
        _ = send_task => {},
        _ = recv_task => {},
    }
}
