use axum::{
    async_trait,
    extract::FromRequestParts,
    http::{header, request::Parts},
};
use chrono::{Duration, Utc};
use jsonwebtoken::{decode, encode, DecodingKey, EncodingKey, Header, Validation};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    state::AppState,
};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Claims {
    pub sub: Uuid,
    pub email: String,
    pub role: String,
    pub company_id: Option<Uuid>,
    pub lang: String,
    pub exp: usize,
    pub iat: usize,
}

#[derive(Debug, Clone)]
#[allow(dead_code)]
pub struct AuthUser {
    pub user_id: Uuid,
    pub email: String,
    pub role: String,
    pub company_id: Option<Uuid>,
    pub lang: String,
}

impl AuthUser {
    pub fn require_manager(&self) -> AppResult<()> {
        match self.role.as_str() {
            "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN" => Ok(()),
            _ => Err(AppError::Forbidden(
                "Requires manager or dispatcher role".to_string(),
            )),
        }
    }
}

pub fn create_access_token(
    secret: &str,
    expires_minutes: i64,
    user_id: Uuid,
    email: &str,
    role: &str,
    company_id: Option<Uuid>,
    lang: &str,
) -> AppResult<String> {
    let now = Utc::now();
    let exp = (now + Duration::minutes(expires_minutes)).timestamp() as usize;
    let claims = Claims {
        sub: user_id,
        email: email.to_string(),
        role: role.to_string(),
        company_id,
        lang: lang.to_string(),
        exp,
        iat: now.timestamp() as usize,
    };

    encode(
        &Header::default(),
        &claims,
        &EncodingKey::from_secret(secret.as_bytes()),
    )
    .map_err(|e| AppError::Internal(format!("JWT encode failed: {}", e)))
}

pub fn decode_access_token(secret: &str, token: &str) -> AppResult<Claims> {
    decode::<Claims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()),
        &Validation::default(),
    )
    .map(|d| d.claims)
    .map_err(|_| AppError::Unauthorized("Invalid or expired token".to_string()))
}

#[async_trait]
impl FromRequestParts<AppState> for AuthUser {
    type Rejection = AppError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let auth_header = parts
            .headers
            .get(header::AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .ok_or_else(|| AppError::Unauthorized("Missing Authorization header".to_string()))?;

        let token = auth_header
            .strip_prefix("Bearer ")
            .ok_or_else(|| AppError::Unauthorized("Malformed Bearer token".to_string()))?;

        let claims = decode_access_token(&state.config.jwt_secret, token)?;

        let accept_lang = parts
            .headers
            .get(header::ACCEPT_LANGUAGE)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.split(',').next())
            .map(|v| {
                let l = v.trim().to_lowercase();
                if l.starts_with("ja") {
                    "ja".to_string()
                } else if l.starts_with("en") {
                    "en".to_string()
                } else {
                    "vi".to_string()
                }
            })
            .unwrap_or(claims.lang);

        Ok(AuthUser {
            user_id: claims.sub,
            email: claims.email,
            role: claims.role,
            company_id: claims.company_id,
            lang: accept_lang,
        })
    }
}
