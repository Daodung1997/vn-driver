use axum::{
    body::Body,
    extract::{Multipart, Path, Query, State},
    http::{header, HeaderMap, HeaderValue, StatusCode},
    response::{IntoResponse, Response},
    Json,
};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use serde_json::json;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::AuthUser,
    state::AppState,
};

const MAX_UPLOAD_BYTES: usize = 120 * 1024 * 1024; // 120 MB (supports Android .apk & iOS .ipa builds)

#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct MediaAssetRow {
    pub id: Uuid,
    pub company_id: Option<Uuid>,
    pub uploaded_by: Option<Uuid>,
    pub uploader_name: Option<String>,
    pub s3_bucket: String,
    pub s3_key: String,
    pub file_url: String,
    pub original_filename: String,
    pub content_type: String,
    pub size_bytes: i64,
    pub is_image: bool,
    pub category: String,
    pub entity_type: Option<String>,
    pub entity_id: Option<Uuid>,
    pub created_at: DateTime<Utc>,
}

fn sanitize_filename(name: &str) -> String {
    let base = name
        .rsplit(['/', '\\'])
        .next()
        .unwrap_or("file.bin")
        .trim();
    let mut cleaned = String::with_capacity(base.len());
    for ch in base.chars() {
        if ch.is_ascii_alphanumeric() || matches!(ch, '.' | '-' | '_') {
            cleaned.push(ch);
        } else if ch.is_whitespace() {
            cleaned.push('_');
        }
    }
    let trimmed = cleaned.trim_matches('_');
    if trimmed.is_empty() {
        "upload.bin".to_string()
    } else if trimmed.len() > 100 {
        trimmed[trimmed.len() - 100..].to_string()
    } else {
        trimmed.to_string()
    }
}

fn infer_content_type(filename: &str, provided: Option<&str>) -> String {
    if let Some(ct) = provided {
        let c = ct.trim().to_lowercase();
        if !c.is_empty() && c != "application/octet-stream" {
            return c;
        }
    }
    let ext = filename
        .rsplit('.')
        .next()
        .unwrap_or("")
        .to_ascii_lowercase();
    match ext.as_str() {
        "jpg" | "jpeg" => "image/jpeg",
        "png" => "image/png",
        "webp" => "image/webp",
        "gif" => "image/gif",
        "svg" => "image/svg+xml",
        "heic" => "image/heic",
        "pdf" => "application/pdf",
        "doc" => "application/msword",
        "docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xls" => "application/vnd.ms-excel",
        "xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "csv" => "text/csv; charset=utf-8",
        "txt" => "text/plain; charset=utf-8",
        "json" => "application/json",
        "zip" => "application/zip",
        "apk" => "application/vnd.android.package-archive",
        "aab" | "ipa" => "application/octet-stream",
        _ => "application/octet-stream",
    }
    .to_string()
}

/// `POST /api/v1/storage/upload`
/// Multipart upload storing any image or business document directly into S3 bucket
/// and registering its metadata in `media_assets`.
pub async fn upload_to_s3(
    State(state): State<AppState>,
    auth: AuthUser,
    mut multipart: Multipart,
) -> AppResult<Json<serde_json::Value>> {
    let mut file_bytes: Option<Vec<u8>> = None;
    let mut orig_filename = "upload.bin".to_string();
    let mut raw_content_type: Option<String> = None;
    let mut category = "GENERAL".to_string();
    let mut entity_type: Option<String> = None;
    let mut entity_id: Option<Uuid> = None;

    while let Some(field) = multipart
        .next_field()
        .await
        .map_err(|e| AppError::BadRequest(format!("Invalid multipart payload: {}", e)))?
    {
        let field_name = field.name().unwrap_or("").to_string();
        match field_name.as_str() {
            "file" => {
                if let Some(fname) = field.file_name() {
                    if !fname.trim().is_empty() {
                        orig_filename = fname.trim().to_string();
                    }
                }
                if let Some(ct) = field.content_type() {
                    raw_content_type = Some(ct.to_string());
                }
                let bytes = field.bytes().await.map_err(|e| {
                    AppError::bad_request_i18n(
                        format!("Không thể đọc tệp tải lên (tối đa 120MB): {}", e),
                        format!("Failed to read uploaded file (max 120MB): {}", e),
                        format!("アップロードファイルの読み取りに失敗しました（最大120MB）: {}", e),
                    )
                })?;
                if bytes.len() > MAX_UPLOAD_BYTES {
                    return Err(AppError::bad_request_i18n(
                        "Dung lượng tệp vượt quá giới hạn 120MB!",
                        "File size exceeds the 120MB maximum limit!",
                        "ファイルサイズが上限（120MB）を超えています！",
                    ));
                }
                file_bytes = Some(bytes.to_vec());
            }
            "category" => {
                if let Ok(txt) = field.text().await {
                    let t = txt.trim().to_uppercase();
                    if !t.is_empty() {
                        category = t;
                    }
                }
            }
            "entity_type" => {
                if let Ok(txt) = field.text().await {
                    let t = txt.trim().to_lowercase();
                    if !t.is_empty() {
                        entity_type = Some(t);
                    }
                }
            }
            "entity_id" => {
                if let Ok(txt) = field.text().await {
                    if let Ok(uid) = Uuid::parse_str(txt.trim()) {
                        entity_id = Some(uid);
                    }
                }
            }
            _ => {}
        }
    }

    let data = file_bytes.ok_or_else(|| {
        AppError::bad_request_i18n(
            "Chưa chọn tệp hình ảnh hoặc tài liệu để tải lên S3!",
            "No image or file field provided for S3 upload!",
            "S3へアップロードする画像またはファイルが選択されていません！",
        )
    })?;

    if data.is_empty() {
        return Err(AppError::bad_request_i18n(
            "Tệp tải lên đang rỗng (0 bytes)!",
            "Uploaded file is empty (0 bytes)!",
            "空のファイル（0バイト）はアップロードできません！",
        ));
    }

    let safe_name = sanitize_filename(&orig_filename);
    let content_type = infer_content_type(&safe_name, raw_content_type.as_deref());
    let is_image = content_type.starts_with("image/");
    let size_bytes = data.len() as i64;

    let folder = match category.as_str() {
        "CHAT_ATTACHMENT" => "chat",
        "ATTENDANCE_SELFIE" => "attendance",
        "EXPENSE_RECEIPT" => "expenses",
        "APP_RELEASE" => "app-releases",
        c if c.starts_with("MASTER_") => "masters",
        _ => entity_type.as_deref().unwrap_or("general"),
    };
    let ym = Utc::now().format("%Y-%m").to_string();
    let short_uid = &Uuid::new_v4().simple().to_string()[..12];
    let s3_key = format!("{}/{}/{}_{}", folder, ym, short_uid, safe_name);

    // Ensure target S3 bucket exists and PUT object directly to S3!
    state.s3.ensure_bucket_exists().await?;
    state.s3.put_object(&s3_key, &content_type, data).await?;

    let file_url = state.s3.canonical_file_url(&s3_key);
    let presigned_s3_url = state.s3.presign_get_url(&s3_key, 86_400);

    let asset_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO media_assets (
            company_id, uploaded_by, s3_bucket, s3_key, file_url,
            original_filename, content_type, size_bytes, is_image,
            category, entity_type, entity_id
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
        RETURNING id
        "#,
    )
    .bind(auth.company_id)
    .bind(auth.user_id)
    .bind(&state.s3.bucket)
    .bind(&s3_key)
    .bind(&file_url)
    .bind(&orig_filename)
    .bind(&content_type)
    .bind(size_bytes)
    .bind(is_image)
    .bind(&category)
    .bind(&entity_type)
    .bind(entity_id)
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "id": asset_id,
            "s3_bucket": state.s3.bucket,
            "s3_key": s3_key,
            "url": file_url,
            "presigned_s3_url": presigned_s3_url,
            "name": orig_filename,
            "original_filename": orig_filename,
            "content_type": content_type,
            "size_bytes": size_bytes,
            "is_image": is_image,
            "category": category,
            "entity_type": entity_type,
            "entity_id": entity_id,
            "created_at": Utc::now()
        }
    })))
}

#[derive(Deserialize)]
pub struct StreamFileQuery {
    pub download: Option<bool>,
}

/// `GET /api/v1/storage/files/*s3_key`
/// Streams the requested image or document directly from S3 with proper MIME & caching headers.
pub async fn stream_from_s3(
    State(state): State<AppState>,
    Path(s3_key): Path<String>,
    Query(q): Query<StreamFileQuery>,
) -> Result<Response, AppError> {
    let clean_key = s3_key.trim_start_matches('/').to_string();
    if clean_key.is_empty() || clean_key.contains("..") {
        return Err(AppError::BadRequest("Invalid storage key".to_string()));
    }
    let (bytes, s3_ct) = state.s3.get_object(&clean_key).await?;

    // Look up original filename & recorded MIME from media_assets if available
    let meta: Option<(String, String)> = sqlx::query_as(
        "SELECT original_filename, content_type FROM media_assets WHERE s3_key = $1 LIMIT 1",
    )
    .bind(&clean_key)
    .fetch_optional(&state.db)
    .await?;

    let (orig_name, content_type) = match meta {
        Some((n, ct)) => (n, ct),
        None => {
            let fallback_name = clean_key
                .rsplit('/')
                .next()
                .unwrap_or("file")
                .to_string();
            let inferred = infer_content_type(&fallback_name, Some(&s3_ct));
            (fallback_name, inferred)
        }
    };

    let lower_ct = content_type.to_ascii_lowercase();
    let scriptable = lower_ct.contains("svg")
        || lower_ct.contains("html")
        || lower_ct.contains("xml")
        || lower_ct.contains("javascript");

    let disposition_mode = if q.download == Some(true) || scriptable {
        "attachment"
    } else {
        "inline"
    };
    let safe_disp_name = sanitize_filename(&orig_name);

    let mut headers = HeaderMap::new();
    if let Ok(ct_val) = HeaderValue::from_str(&content_type) {
        headers.insert(header::CONTENT_TYPE, ct_val);
    }
    headers.insert(
        header::X_CONTENT_TYPE_OPTIONS,
        HeaderValue::from_static("nosniff"),
    );
    headers.insert(
        header::CACHE_CONTROL,
        HeaderValue::from_static("public, max-age=31536000, immutable"),
    );
    if let Ok(disp_val) =
        HeaderValue::from_str(&format!("{}; filename=\"{}\"", disposition_mode, safe_disp_name))
    {
        headers.insert(header::CONTENT_DISPOSITION, disp_val);
    }

    Ok((StatusCode::OK, headers, Body::from(bytes)).into_response())
}

#[derive(Deserialize)]
pub struct ListAssetsQuery {
    pub category: Option<String>,
    pub entity_type: Option<String>,
    pub entity_id: Option<Uuid>,
    pub limit: Option<i64>,
}

/// `GET /api/v1/storage/assets`
pub async fn list_s3_assets(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<ListAssetsQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let lim = q.limit.unwrap_or(50).clamp(1, 200);
    let is_global_admin = matches!(auth.role.as_str(), "SUPER_ADMIN" | "DISPATCHER");

    let rows = sqlx::query_as::<_, MediaAssetRow>(
        r#"
        SELECT
            m.id, m.company_id, m.uploaded_by, u.full_name AS uploader_name,
            m.s3_bucket, m.s3_key, m.file_url, m.original_filename,
            m.content_type, m.size_bytes, m.is_image, m.category,
            m.entity_type, m.entity_id, m.created_at
        FROM media_assets m
        LEFT JOIN users u ON u.id = m.uploaded_by
        WHERE ($1 = TRUE OR m.company_id = $2 OR m.uploaded_by = $3)
          AND ($4::text IS NULL OR m.category = UPPER($4))
          AND ($5::text IS NULL OR m.entity_type = LOWER($5))
          AND ($6::uuid IS NULL OR m.entity_id = $6)
        ORDER BY m.created_at DESC
        LIMIT $7
        "#,
    )
    .bind(is_global_admin)
    .bind(auth.company_id)
    .bind(auth.user_id)
    .bind(&q.category)
    .bind(&q.entity_type)
    .bind(q.entity_id)
    .bind(lim)
    .fetch_all(&state.db)
    .await?;

    let enriched: Vec<serde_json::Value> = rows
        .into_iter()
        .map(|r| {
            let presigned = state.s3.presign_get_url(&r.s3_key, 86_400);
            json!({
                "id": r.id,
                "company_id": r.company_id,
                "uploaded_by": r.uploaded_by,
                "uploader_name": r.uploader_name,
                "s3_bucket": r.s3_bucket,
                "s3_key": r.s3_key,
                "url": r.file_url,
                "presigned_s3_url": presigned,
                "name": r.original_filename,
                "original_filename": r.original_filename,
                "content_type": r.content_type,
                "size_bytes": r.size_bytes,
                "is_image": r.is_image,
                "category": r.category,
                "entity_type": r.entity_type,
                "entity_id": r.entity_id,
                "created_at": r.created_at,
            })
        })
        .collect();

    Ok(Json(json!({ "success": true, "data": enriched })))
}

/// `DELETE /api/v1/storage/assets/:id`
pub async fn delete_s3_asset(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let row: Option<(String, Option<Uuid>)> =
        sqlx::query_as("SELECT s3_key, uploaded_by FROM media_assets WHERE id = $1")
            .bind(id)
            .fetch_optional(&state.db)
            .await?;

    let (s3_key, uploaded_by) =
        row.ok_or_else(|| AppError::NotFound("Media asset not found".to_string()))?;

    let is_manager = matches!(
        auth.role.as_str(),
        "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN"
    );
    if !is_manager && uploaded_by != Some(auth.user_id) {
        return Err(AppError::Forbidden(
            "Only the uploader or an administrator can delete this S3 file".to_string(),
        ));
    }

    state.s3.delete_object(&s3_key).await?;
    sqlx::query("DELETE FROM media_assets WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;

    Ok(Json(json!({ "success": true, "deleted_s3_key": s3_key })))
}
