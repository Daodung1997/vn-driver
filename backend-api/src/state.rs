use std::{
    collections::HashMap,
    sync::Arc,
    time::{Duration as StdDuration, Instant},
};

use serde::{Deserialize, Serialize};
use sqlx::PgPool;
use tokio::sync::{broadcast, Mutex};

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

#[derive(Clone, Debug)]
struct RateBucket {
    count: u32,
    reset_at: Instant,
}

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: AppConfig,
    pub s3: S3StorageClient,
    pub ws_tx: broadcast::Sender<RealtimeEvent>,
    rate_limits: Arc<Mutex<HashMap<String, RateBucket>>>,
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
            rate_limits: Arc::new(Mutex::new(HashMap::new())),
        }
    }

    pub fn broadcast(&self, evt: RealtimeEvent) {
        let _ = self.ws_tx.send(evt);
    }

    /// Sliding/fixed window rate limiter returning `true` if the action is allowed, `false` if exceeded.
    pub async fn check_rate_limit(&self, key: &str, max_hits: u32, window_secs: u64) -> bool {
        let now = Instant::now();
        let mut map = self.rate_limits.lock().await;
        if map.len() > 1000 {
            map.retain(|_, b| b.reset_at > now);
        }
        let entry = map.entry(key.to_string()).or_insert(RateBucket {
            count: 0,
            reset_at: now + StdDuration::from_secs(window_secs),
        });
        if now >= entry.reset_at {
            entry.count = 0;
            entry.reset_at = now + StdDuration::from_secs(window_secs);
        }
        if entry.count >= max_hits {
            return false;
        }
        entry.count += 1;
        true
    }

    pub async fn reset_rate_limit(&self, key: &str) {
        let mut map = self.rate_limits.lock().await;
        map.remove(key);
    }
}
