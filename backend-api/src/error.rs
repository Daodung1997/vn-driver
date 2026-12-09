use axum::{
    http::StatusCode,
    response::{IntoResponse, Response},
    Json,
};
use serde_json::json;

#[derive(Debug)]
pub enum AppError {
    Unauthorized(String),
    Forbidden(String),
    NotFound(String),
    Conflict(String),
    BadRequest(String),
    Localized {
        status: StatusCode,
        code: &'static str,
        vi: String,
        en: String,
        ja: String,
    },
    Database(sqlx::Error),
    Internal(String),
}

impl AppError {
    pub fn bad_request_i18n(vi: impl Into<String>, en: impl Into<String>, ja: impl Into<String>) -> Self {
        Self::Localized {
            status: StatusCode::BAD_REQUEST,
            code: "BAD_REQUEST",
            vi: vi.into(),
            en: en.into(),
            ja: ja.into(),
        }
    }

    pub fn conflict_i18n(vi: impl Into<String>, en: impl Into<String>, ja: impl Into<String>) -> Self {
        Self::Localized {
            status: StatusCode::CONFLICT,
            code: "CONFLICT",
            vi: vi.into(),
            en: en.into(),
            ja: ja.into(),
        }
    }

    pub fn forbidden_i18n(vi: impl Into<String>, en: impl Into<String>, ja: impl Into<String>) -> Self {
        Self::Localized {
            status: StatusCode::FORBIDDEN,
            code: "WEB_PORTAL_FORBIDDEN",
            vi: vi.into(),
            en: en.into(),
            ja: ja.into(),
        }
    }
}

impl From<sqlx::Error> for AppError {
    fn from(err: sqlx::Error) -> Self {
        match &err {
            sqlx::Error::RowNotFound => AppError::NotFound("Resource not found".to_string()),
            sqlx::Error::Database(db_err) if db_err.is_unique_violation() => {
                AppError::Conflict(format!("Duplicate record conflict: {}", db_err.message()))
            }
            _ => AppError::Database(err),
        }
    }
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let (status, code, msg_en, msg_vi, msg_ja) = match self {
            AppError::Unauthorized(m) => (
                StatusCode::UNAUTHORIZED,
                "UNAUTHORIZED",
                m.clone(),
                format!("Chưa xác thực hoặc phiên đăng nhập hết hạn: {}", m),
                format!("認証エラーまたはセッション期限切れ: {}", m),
            ),
            AppError::Forbidden(m) => (
                StatusCode::FORBIDDEN,
                "FORBIDDEN",
                m.clone(),
                format!("Bạn không có quyền thực hiện thao tác này: {}", m),
                format!("この操作を実行する権限がありません: {}", m),
            ),
            AppError::NotFound(m) => (
                StatusCode::NOT_FOUND,
                "NOT_FOUND",
                m.clone(),
                format!("Không tìm thấy dữ liệu: {}", m),
                format!("データが見つかりません: {}", m),
            ),
            AppError::Conflict(m) => (
                StatusCode::CONFLICT,
                "CONFLICT",
                m.clone(),
                format!("Xung đột dữ liệu hoặc lịch trình: {}", m),
                format!("データまたはスケジュールの競合が発生しました: {}", m),
            ),
            AppError::BadRequest(m) => (
                StatusCode::BAD_REQUEST,
                "BAD_REQUEST",
                m.clone(),
                format!("Dữ liệu đầu vào không hợp lệ: {}", m),
                format!("入力内容が正しくありません: {}", m),
            ),
            AppError::Localized {
                status,
                code,
                vi,
                en,
                ja,
            } => (status, code, en, vi, ja),
            AppError::Database(e) => {
                tracing::error!("Database error: {:?}", e);
                (
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "DATABASE_ERROR",
                    "Database operation failed".to_string(),
                    "Lỗi truy vấn cơ sở dữ liệu".to_string(),
                    "データベース処理中にエラーが発生しました".to_string(),
                )
            }
            AppError::Internal(m) => {
                tracing::error!("Internal error: {}", m);
                (
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "INTERNAL_ERROR",
                    m.clone(),
                    format!("Lỗi hệ thống: {}", m),
                    format!("システムエラーが発生しました: {}", m),
                )
            }
        };

        let body = Json(json!({
            "success": false,
            "code": code,
            "message": msg_vi,
            "i18n": {
                "vi": msg_vi,
                "en": msg_en,
                "ja": msg_ja
            }
        }));

        (status, body).into_response()
    }
}

pub type AppResult<T> = Result<T, AppError>;
