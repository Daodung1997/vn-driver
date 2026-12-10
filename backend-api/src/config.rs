use std::env;

#[derive(Clone, Debug)]
pub struct AppConfig {
    pub host: String,
    pub port: u16,
    pub database_url: String,
    pub database_url_unpooled: String,
    pub neon_branch: Option<String>,
    pub neon_branch_id: Option<String>,
    pub neon_auth_base_url: Option<String>,
    pub neon_auth_jwks_url: Option<String>,
    pub jwt_secret: String,
    pub jwt_access_expires_minutes: i64,
    pub jwt_refresh_expires_days: i64,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub smtp_from: String,
    pub resend_api_key: Option<String>,
    pub otp_expire_minutes: i64,
    pub otp_resend_cooldown_secs: i64,
    pub s3_endpoint: String,
    pub s3_region: String,
    pub s3_bucket: String,
    pub s3_access_key: String,
    pub s3_secret_key: String,
    pub s3_public_cdn_url: Option<String>,
    pub tomtom_api_key: Option<String>,
    pub here_api_key: Option<String>,
    pub auto_migrate_seed: bool,
}

impl AppConfig {
    pub fn from_env() -> Self {
        let non_empty = |key: &str| -> Option<String> {
            env::var(key)
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty())
        };

        let database_url = non_empty("DATABASE_URL").unwrap_or_else(|| {
            "postgres://vndrivez:vndrivez_secret@127.0.0.1:5438/vndrivez_db".to_string()
        });
        let database_url_unpooled =
            non_empty("DATABASE_URL_UNPOOLED").unwrap_or_else(|| database_url.clone());

        Self {
            host: env::var("API_HOST").unwrap_or_else(|_| "0.0.0.0".to_string()),
            port: env::var("API_PORT")
                .or_else(|_| env::var("PORT"))
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(8088),
            database_url,
            database_url_unpooled,
            neon_branch: env::var("NEON_BRANCH")
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty()),
            neon_branch_id: env::var("NEON_BRANCH_ID")
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty()),
            neon_auth_base_url: env::var("NEON_AUTH_BASE_URL")
                .ok()
                .map(|s| s.trim().trim_end_matches('/').to_string())
                .filter(|s| !s.is_empty()),
            neon_auth_jwks_url: env::var("NEON_AUTH_JWKS_URL")
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty()),
            jwt_secret: non_empty("JWT_SECRET").unwrap_or_else(|| {
                if cfg!(not(debug_assertions)) {
                    eprintln!("SECURITY WARNING: JWT_SECRET not set in release mode; generating ephemeral random secret.");
                    format!("{}{}", uuid::Uuid::new_v4().simple(), uuid::Uuid::new_v4().simple())
                } else {
                    "vndrivez_super_secure_jwt_secret_key_2026_enterprise".to_string()
                }
            }),
            jwt_access_expires_minutes: env::var("JWT_ACCESS_EXPIRES_MINUTES")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(120),
            jwt_refresh_expires_days: env::var("JWT_REFRESH_EXPIRES_DAYS")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(30),
            smtp_host: env::var("SMTP_HOST").unwrap_or_else(|_| "127.0.0.1".to_string()),
            smtp_port: env::var("SMTP_PORT")
                .ok()
                .and_then(|v| v.parse().ok())
                .unwrap_or(1028),
            smtp_from: env::var("SMTP_FROM")
                .unwrap_or_else(|_| "no-reply@vndrivez.com".to_string()),
            resend_api_key: non_empty("RESEND_API_KEY"),
            otp_expire_minutes: env::var("OTP_EXPIRE_MINUTES")
                .ok()
                .and_then(|v| v.parse::<i64>().ok())
                .filter(|&m| m >= 1 && m <= 60)
                .unwrap_or(5),
            otp_resend_cooldown_secs: env::var("OTP_RESEND_COOLDOWN_SECS")
                .ok()
                .and_then(|v| v.parse::<i64>().ok())
                .filter(|&s| s >= 10 && s <= 300)
                .unwrap_or(60),
            // Prefer Neon Object Storage / AWS-standard S3 variables (`AWS_*`), falling back to `S3_*`
            s3_endpoint: non_empty("AWS_ENDPOINT_URL_S3")
                .or_else(|| non_empty("S3_ENDPOINT"))
                .unwrap_or_else(|| "http://127.0.0.1:9008".to_string()),
            s3_region: non_empty("AWS_REGION")
                .or_else(|| non_empty("S3_REGION"))
                .unwrap_or_else(|| "ap-southeast-1".to_string()),
            s3_bucket: non_empty("S3_BUCKET")
                .unwrap_or_else(|| "vndrivez-media".to_string()),
            s3_access_key: non_empty("AWS_ACCESS_KEY_ID")
                .or_else(|| non_empty("S3_ACCESS_KEY"))
                .unwrap_or_else(|| "vndrivez_s3_admin".to_string()),
            s3_secret_key: non_empty("AWS_SECRET_ACCESS_KEY")
                .or_else(|| non_empty("S3_SECRET_KEY"))
                .unwrap_or_else(|| "vndrivez_s3_secret_2026".to_string()),
            s3_public_cdn_url: env::var("S3_PUBLIC_CDN_URL")
                .ok()
                .map(|s| s.trim().trim_end_matches('/').to_string())
                .filter(|s| !s.is_empty()),
            tomtom_api_key: env::var("TOMTOM_API_KEY")
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty()),
            here_api_key: env::var("HERE_API_KEY")
                .ok()
                .map(|s| s.trim().to_string())
                .filter(|s| !s.is_empty()),
            auto_migrate_seed: env::var("AUTO_MIGRATE_SEED")
                .map(|v| matches!(v.trim().to_lowercase().as_str(), "1" | "true" | "yes"))
                .unwrap_or(false),
        }
    }
}
