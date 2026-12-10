use serde::{Deserialize, Serialize};
use sqlx::PgPool;
use tokio::sync::broadcast;

use crate::{config::AppConfig, services::s3_storage::S3StorageClient};

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(tag = "event", content = "payload")]
pub enum RealtimeEvent {
    #[serde(rename = "VEHICLE_LOCATION_UPDATED")]
    VehicleLocationUpdated(serde_json::Value),
    #[serde(rename = "CHAT_MESSAGE_CREATED")]
    ChatMessageCreated(serde_json::Value),
    #[serde(rename = "ALERT_TRIGGERED")]
    AlertTriggered(serde_json::Value),
    #[serde(rename = "DISPATCH_UPDATED")]
    DispatchUpdated(serde_json::Value),
    #[serde(rename = "NOTIFICATION_CREATED")]
    NotificationCreated(serde_json::Value),
}

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: AppConfig,
    pub s3: S3StorageClient,
    pub ws_tx: broadcast::Sender<RealtimeEvent>,
}

impl AppState {
    pub fn new(db: PgPool, config: AppConfig) -> Self {
        let (ws_tx, _) = broadcast::channel(1024);
        let s3 = S3StorageClient::from_config(&config);
        Self {
            db,
            config,
            s3,
            ws_tx,
        }
    }

    pub fn broadcast(&self, evt: RealtimeEvent) {
        let _ = self.ws_tx.send(evt);
    }
}
