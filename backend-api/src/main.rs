mod config;
mod error;
mod handlers;
mod middleware;
mod services;
mod state;

use axum::{
    extract::DefaultBodyLimit,
    http::{header, HeaderValue, Method},
    routing::{delete, get, patch, post},
    Json, Router,
};
use serde_json::json;
use sqlx::postgres::{PgConnectOptions, PgPoolOptions};
use std::{net::SocketAddr, str::FromStr};
use tower_http::{
    cors::{AllowOrigin, CorsLayer},
    trace::TraceLayer,
};
use tracing_subscriber::{layer::SubscriberExt, util::SubscriberInitExt};

use crate::{config::AppConfig, state::AppState};

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    // Load .env.local (written by `neon deploy` / `neon env pull`) with higher precedence than .env
    let _ = dotenvy::from_filename("../.env.local")
        .or_else(|_| dotenvy::from_filename(".env.local"));
    let _ = dotenvy::from_filename("../.env").or_else(|_| dotenvy::dotenv());

    tracing_subscriber::registry()
        .with(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "vndrivez_api=info,tower_http=info".into()),
        )
        .with(tracing_subscriber::fmt::layer())
        .init();

    let config = AppConfig::from_env();
    let cli_migrate_only = std::env::args().any(|a| a == "--migrate-seed");
    if config.auto_migrate_seed || cli_migrate_only {
        // Per neon-postgres skill: always run DDL migrations & seeds over direct DATABASE_URL_UNPOOLED
        let direct_opts = PgConnectOptions::from_str(&config.database_url_unpooled)?;
        let direct_pool = PgPoolOptions::new()
            .max_connections(2)
            .connect_with(direct_opts)
            .await?;
        run_migrations_and_seed(&direct_pool).await?;
        direct_pool.close().await;
        if cli_migrate_only {
            tracing::info!("All SQL migrations and demo seed data applied via direct connection (--migrate-seed). Exiting.");
            return Ok(());
        }
    }

    // Per neon-postgres skill: use pooled DATABASE_URL for runtime traffic; disable prepared-statement cache on PgBouncer (-pooler)
    let is_pooled = config.database_url.contains("-pooler.");
    let mut app_connect_opts = PgConnectOptions::from_str(&config.database_url)?;
    if is_pooled {
        app_connect_opts = app_connect_opts.statement_cache_capacity(0);
    }
    let pool = PgPoolOptions::new()
        .max_connections(20)
        .connect_with(app_connect_opts)
        .await?;

    tracing::info!(
        "Connected to Lakebase/PostgreSQL 16 (branch={}, pooled={}, neon_auth={})",
        config.neon_branch.as_deref().unwrap_or("local"),
        is_pooled,
        config.neon_auth_base_url.is_some()
    );

    let app_state = AppState::new(pool, config.clone());
    if let Err(e) = app_state.s3.ensure_bucket_exists().await {
        tracing::warn!("S3 startup bucket check warning: {:?}", e);
    }
    services::hazard_sync::spawn_background_hazard_sync(app_state.clone());
    services::daily_reconcile::spawn_background_daily_reconcile(app_state.clone());

    let extra_origins: Vec<String> = std::env::var("CORS_ALLOWED_ORIGINS")
        .unwrap_or_default()
        .split(',')
        .map(|s| s.trim().trim_end_matches('/').to_string())
        .filter(|s| !s.is_empty())
        .collect();

    let cors = CorsLayer::new()
        .allow_origin(AllowOrigin::predicate(move |origin: &HeaderValue, _| {
            let raw = origin.to_str().unwrap_or("").trim_end_matches('/');
            if raw == "https://vndrivez-admin.vercel.app"
                || (raw.starts_with("https://vndrivez-admin-") && raw.ends_with(".vercel.app"))
                || raw.starts_with("http://localhost:")
                || raw == "http://localhost"
                || raw.starts_with("http://127.0.0.1:")
                || raw == "http://127.0.0.1"
            {
                return true;
            }
            extra_origins.iter().any(|allowed| allowed == raw)
        }))
        .allow_methods([
            Method::GET,
            Method::POST,
            Method::PUT,
            Method::PATCH,
            Method::DELETE,
            Method::OPTIONS,
        ])
        .allow_headers([
            header::AUTHORIZATION,
            header::CONTENT_TYPE,
            header::ACCEPT,
            header::ACCEPT_LANGUAGE,
        ]);

    let health_branch = config.neon_branch.clone();
    let health_branch_id = config.neon_branch_id.clone();
    let health_neon_auth = config.neon_auth_base_url.is_some();
    let health_s3_provider = if config.s3_endpoint.contains("neon.tech") || std::env::var("AWS_ENDPOINT_URL_S3").is_ok() {
        "neon-object-storage"
    } else {
        "s3-compatible"
    };
    let health_s3_bucket = config.s3_bucket.clone();

    let api_v1 = Router::new()
        // Health
        .route(
            "/health",
            get(move || {
                let branch = health_branch.clone();
                let branch_id = health_branch_id.clone();
                let s3_bucket = health_s3_bucket.clone();
                async move {
                    Json(json!({
                        "success": true,
                        "service": "vndrivez-rust-api",
                        "status": "healthy",
                        "database": if branch.is_some() { "neon-lakebase-postgres" } else { "postgresql-16" },
                        "neon_branch": branch,
                        "neon_branch_id": branch_id,
                        "neon_auth_enabled": health_neon_auth,
                        "object_storage": health_s3_provider,
                        "s3_bucket": s3_bucket,
                        "locales": ["vi", "en", "ja"]
                    }))
                }
            }),
        )
        // Auth & Biometrics (Fingerprint / FaceID), Neon Managed Better Auth & Password Recovery
        .route("/auth/login", post(handlers::auth::login))
        .route("/auth/neon/exchange", post(handlers::auth::neon_auth_exchange))
        .route("/auth/register", post(handlers::auth::register))
        .route("/auth/refresh", post(handlers::auth::refresh_token))
        .route("/auth/logout", post(handlers::auth::logout))
        .route("/auth/forgot-password", post(handlers::auth::forgot_password))
        .route("/auth/reset-password", post(handlers::auth::reset_password))
        .route(
            "/auth/change-password/send-otp",
            post(handlers::auth::send_change_password_otp),
        )
        .route(
            "/auth/change-password",
            post(handlers::auth::change_password_with_otp),
        )
        .route("/auth/biometric/enroll", post(handlers::auth::biometric_enroll))
        .route("/auth/biometric/login", post(handlers::auth::biometric_login))
        .route("/auth/me", get(handlers::auth::me))
        .route(
            "/auth/profile",
            get(handlers::auth::me)
                .patch(handlers::auth::update_preferences)
                .put(handlers::auth::update_preferences),
        )
        .route("/auth/preferences", patch(handlers::auth::update_preferences))
        // Dashboard Overview & Global Quick Search (Ctrl+K)
        .route("/dashboard/summary", get(handlers::masters::dashboard_summary))
        .route("/search/quick", get(handlers::masters::quick_global_search))
        .route("/app-versions/latest", get(handlers::masters::get_latest_app_versions))
        .route("/app-versions/:id/public", get(handlers::masters::get_public_app_version))
        .route(
            "/app-versions/:id/ios-webclip.mobileconfig",
            get(handlers::masters::download_ios_webclip_profile),
        )
        .route(
            "/app-versions/:id/ios-manifest.plist",
            get(handlers::masters::download_ios_ota_manifest),
        )
        // Master Management (Full separated List + Filter + Detail + Create + Edit + Delete)
        .route(
            "/masters/app-versions",
            get(handlers::masters::list_app_versions).post(handlers::masters::create_app_version),
        )
        .route(
            "/masters/app-versions/:id",
            get(handlers::masters::get_app_version)
                .put(handlers::masters::update_app_version)
                .delete(handlers::masters::delete_app_version),
        )
        .route(
            "/masters/app-versions/:id/status",
            patch(handlers::masters::switch_app_version_status),
        )
        .route(
            "/masters/app-versions/:id/download",
            post(handlers::masters::track_app_version_download),
        )
        .route(
            "/masters/users",
            get(handlers::masters::list_users).post(handlers::masters::create_user),
        )
        .route(
            "/masters/users/:id",
            get(handlers::masters::get_user)
                .put(handlers::masters::update_user)
                .delete(handlers::masters::delete_user),
        )
        .route(
            "/masters/users/:id/revoke-sessions",
            post(handlers::masters::revoke_user_sessions),
        )
        .route(
            "/masters/companies",
            get(handlers::masters::list_companies).post(handlers::masters::create_company),
        )
        .route(
            "/masters/companies/:id",
            get(handlers::masters::get_company)
                .put(handlers::masters::update_company)
                .delete(handlers::masters::delete_company),
        )
        .route(
            "/masters/vehicles",
            get(handlers::masters::list_vehicles).post(handlers::masters::create_vehicle),
        )
        .route(
            "/masters/vehicles/:id",
            get(handlers::masters::get_vehicle)
                .put(handlers::masters::update_vehicle)
                .delete(handlers::masters::delete_vehicle),
        )
        .route(
            "/masters/drivers",
            get(handlers::masters::list_drivers).post(handlers::masters::create_driver),
        )
        .route(
            "/masters/drivers/:id",
            get(handlers::masters::get_driver)
                .put(handlers::masters::update_driver)
                .delete(handlers::masters::delete_driver),
        )
        .route(
            "/masters/customers",
            get(handlers::masters::list_customers).post(handlers::masters::create_customer),
        )
        .route(
            "/masters/customers/:id",
            get(handlers::masters::get_customer)
                .put(handlers::masters::update_customer)
                .delete(handlers::masters::delete_customer),
        )
        .route(
            "/masters/locations",
            get(handlers::masters::list_locations).post(handlers::masters::create_location),
        )
        .route(
            "/masters/locations/:id",
            get(handlers::masters::get_location)
                .put(handlers::masters::update_location)
                .delete(handlers::masters::delete_location),
        )
        .route(
            "/masters/holidays",
            get(handlers::masters::list_holidays).post(handlers::masters::create_holiday),
        )
        .route(
            "/masters/holidays/:id",
            delete(handlers::masters::delete_holiday),
        )
        .route(
            "/masters/branches",
            get(handlers::masters::list_branches).post(handlers::masters::create_branch),
        )
        .route(
            "/masters/branches/:id",
            get(handlers::masters::get_branch)
                .put(handlers::masters::update_branch)
                .delete(handlers::masters::delete_branch),
        )
        .route(
            "/masters/branches/:id/status",
            patch(handlers::masters::toggle_branch_status),
        )
        .route("/masters/email-logs", get(handlers::masters::list_email_logs))
        .route(
            "/masters/housekeeping",
            get(services::daily_reconcile::get_housekeeping_overview)
                .put(services::daily_reconcile::update_housekeeping_settings),
        )
        .route(
            "/masters/housekeeping/run",
            post(services::daily_reconcile::trigger_housekeeping_now),
        )
        // Google-Calendar Dispatch, Recurrence, Backup Swap & Sequential Shared Pool Slots
        .route("/dispatch/calendar", get(handlers::dispatch::get_calendar))
        .route(
            "/dispatch/recommendations",
            get(handlers::dispatch::get_dispatch_recommendations),
        )
        .route("/dispatch/trips", post(handlers::dispatch::create_trip))
        .route(
            "/dispatch/trips/:id",
            patch(handlers::dispatch::update_trip).delete(handlers::dispatch::delete_trip),
        )
        .route(
            "/dispatch/trips/:id/tracking",
            get(handlers::dispatch::get_trip_live_tracking),
        )
        .route(
            "/dispatch/trips/:id/repeat",
            post(handlers::dispatch::repeat_existing_trip),
        )
        .route(
            "/dispatch/trips/:id/stops/progress",
            post(handlers::dispatch::update_trip_stop_progress),
        )
        .route(
            "/dispatch/trips/:id/swap-backup",
            post(handlers::dispatch::swap_backup),
        )
        .route(
            "/dispatch/trips/:id/notify-customer",
            post(handlers::dispatch::notify_customer_m),
        )
        .route(
            "/dispatch/blocks",
            get(handlers::dispatch::list_resource_blocks)
                .post(handlers::dispatch::create_resource_block),
        )
        .route(
            "/dispatch/blocks/:id",
            delete(handlers::dispatch::delete_resource_block),
        )
        .route(
            "/dispatch/shared-slots",
            get(handlers::dispatch::get_shared_vehicle_slots),
        )
        .route(
            "/dispatch/reset-standard-dataset",
            post(handlers::dispatch::reset_standard_dispatch_dataset),
        )
        // Live Fleet Map, Daily Km Reconciliation, Parked Watch, Alerts & Attendance
        .route("/fleet/live", get(handlers::fleet::get_live_fleet))
        .route("/fleet/telemetry", post(handlers::fleet::ingest_telemetry))
        .route(
            "/fleet/vehicles/:id/history",
            get(handlers::fleet::get_vehicle_history),
        )
        .route(
            "/fleet/vehicles/:id/parked-watch",
            post(handlers::fleet::toggle_parked_watch),
        )
        .route("/fleet/alerts", get(handlers::fleet::list_alerts))
        .route(
            "/fleet/alerts/acknowledge-all",
            post(handlers::fleet::acknowledge_all_alerts),
        )
        .route(
            "/fleet/alerts/:id/acknowledge",
            patch(handlers::fleet::acknowledge_alert),
        )
        .route("/fleet/alerts/sos", post(handlers::fleet::trigger_sos))
        .route(
            "/fleet/alerts/route-deviation",
            post(handlers::fleet::report_route_deviation),
        )
        .route(
            "/fleet/road-hazards",
            get(handlers::fleet::list_road_hazards).post(handlers::fleet::report_road_hazard),
        )
        .route(
            "/fleet/road-hazards/analytics",
            get(handlers::fleet::get_road_hazard_analytics),
        )
        .route(
            "/fleet/road-hazards/sync",
            post(handlers::fleet::trigger_hazard_sync),
        )
        .route(
            "/fleet/road-hazards/providers",
             axum::routing::put(handlers::fleet::update_hazard_provider_config),
        )
        .route(
            "/fleet/road-hazards/:id/resolve",
            patch(handlers::fleet::resolve_road_hazard),
        )
        .route(
            "/fleet/compliance-summary",
            get(handlers::fleet::get_compliance_and_quota_summary),
        )
        .route(
            "/expenses",
            get(handlers::fleet::list_trip_expenses).post(handlers::fleet::create_trip_expense),
        )
        .route(
            "/expenses/approve-all",
            post(handlers::fleet::approve_all_pending_expenses),
        )
        .route(
            "/expenses/:id/approve",
            post(handlers::fleet::approve_trip_expense),
        )
        .route("/attendance", get(handlers::fleet::list_attendance))
        .route(
            "/attendance/active-shift",
            get(handlers::fleet::get_active_shift),
        )
        .route(
            "/attendance/approve-all",
            post(handlers::fleet::approve_all_pending_attendance),
        )
        .route(
            "/attendance/check-in",
            post(handlers::fleet::attendance_check_in),
        )
        .route(
            "/attendance/check-out",
            post(handlers::fleet::attendance_check_out),
        )
        .route(
            "/attendance/:id/approve",
            post(handlers::fleet::approve_attendance),
        )
        // Multilingual Real-Time Chat (VI / EN / JA)
        .route(
            "/chat/rooms",
            get(handlers::chat::list_rooms).post(handlers::chat::create_room),
        )
        .route(
            "/chat/rooms/ensure-trip/:trip_id",
            post(handlers::chat::ensure_trip_room),
        )
        .route(
            "/chat/rooms/:id/messages",
            get(handlers::chat::list_messages).post(handlers::chat::send_message),
        )
        // Unified Bidirectional Real-Time & Persistent Notifications Inbox
        .route("/notifications", get(handlers::notifications::list_notifications))
        .route(
            "/notifications/manage",
            get(handlers::notifications::manage_notifications),
        )
        .route(
            "/notifications/read-all",
            post(handlers::notifications::mark_all_notifications_read),
        )
        .route(
            "/notifications/:id/read",
            post(handlers::notifications::mark_notification_read),
        )
        .route(
            "/notifications/:id",
            delete(handlers::notifications::delete_notification),
        )
        .route(
            "/notifications/send",
            post(handlers::notifications::send_custom_notification),
        )
        // Enterprise S3 Object Storage (Images, Avatars, Vehicles, Contracts, APK/IPA Releases & Chat Files)
        .route(
            "/storage/upload",
            post(handlers::storage::upload_to_s3)
                .layer(DefaultBodyLimit::max(125 * 1024 * 1024)),
        )
        .route("/storage/files/*s3_key", get(handlers::storage::stream_from_s3))
        .route("/storage/assets", get(handlers::storage::list_s3_assets))
        .route(
            "/storage/assets/:id",
            delete(handlers::storage::delete_s3_asset),
        );

    let app = Router::new()
        .nest("/api/v1", api_v1)
        .route("/ws", get(handlers::ws::ws_handler))
        .layer(cors)
        .layer(TraceLayer::new_for_http())
        .with_state(app_state);

    let addr: SocketAddr = format!("{}:{}", config.host, config.port).parse()?;
    tracing::info!("VnDriveZ Rust API & WS Hub listening on http://{}", addr);

    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app).await?;
    Ok(())
}

/// Idempotently executes `migrations/*.sql` (001..011 schema + demo seed data) in alphabetical order.
async fn run_migrations_and_seed(pool: &sqlx::PgPool) -> Result<(), Box<dyn std::error::Error>> {
    sqlx::raw_sql(
        r#"
        CREATE TABLE IF NOT EXISTS _vndrivez_migrations (
            filename TEXT PRIMARY KEY,
            applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
        "#,
    )
    .execute(pool)
    .await?;

    // Check if initial schema was already applied manually before _vndrivez_migrations existed
    let existing_users_table: bool = sqlx::query_scalar(
        "SELECT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users')",
    )
    .fetch_one(pool)
    .await
    .unwrap_or(false);

    let tracked_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM _vndrivez_migrations")
        .fetch_one(pool)
        .await
        .unwrap_or(0);

    let mig_dir = if std::path::Path::new("./migrations").is_dir() {
        std::path::PathBuf::from("./migrations")
    } else {
        std::path::PathBuf::from("./backend-api/migrations")
    };

    let mut files: Vec<std::path::PathBuf> = std::fs::read_dir(&mig_dir)?
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| p.extension().and_then(|s| s.to_str()) == Some("sql"))
        .collect();
    files.sort();

    if existing_users_table && tracked_count == 0 {
        tracing::info!("Existing VnDriveZ database detected; marking current migrations as baseline.");
        for path in &files {
            if let Some(fname) = path.file_name().and_then(|s| s.to_str()) {
                sqlx::query("INSERT INTO _vndrivez_migrations (filename) VALUES ($1) ON CONFLICT DO NOTHING")
                    .bind(fname)
                    .execute(pool)
                    .await?;
            }
        }
        return Ok(());
    }

    for path in files {
        let Some(fname) = path.file_name().and_then(|s| s.to_str()) else {
            continue;
        };
        let already: bool = sqlx::query_scalar(
            "SELECT EXISTS (SELECT 1 FROM _vndrivez_migrations WHERE filename = $1)",
        )
        .bind(fname)
        .fetch_one(pool)
        .await?;

        if already {
            continue;
        }

        tracing::info!("Applying SQL migration/seed: {} ...", fname);
        let sql = std::fs::read_to_string(&path)?;
        sqlx::raw_sql(&sql).execute(pool).await?;
        sqlx::query("INSERT INTO _vndrivez_migrations (filename) VALUES ($1) ON CONFLICT DO NOTHING")
            .bind(fname)
            .execute(pool)
            .await?;
        tracing::info!("Applied {} successfully.", fname);
    }

    Ok(())
}
