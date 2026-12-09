use chrono::Utc;
use hmac::{Hmac, Mac};
use reqwest::Client;
use sha2::{Digest, Sha256};
use std::time::Duration;

use crate::{
    config::AppConfig,
    error::{AppError, AppResult},
};

type HmacSha256 = Hmac<Sha256>;

/// Enterprise AWS S3 Signature Version 4 (SigV4) Object Storage Client.
/// Works seamlessly with Amazon S3, SeaweedFS S3, MinIO, Cloudflare R2, and DigitalOcean Spaces.
#[derive(Clone)]
pub struct S3StorageClient {
    http: Client,
    endpoint: String,
    host_header: String,
    region: String,
    pub bucket: String,
    access_key: String,
    secret_key: String,
    public_cdn_url: Option<String>,
}

impl S3StorageClient {
    pub fn from_config(cfg: &AppConfig) -> Self {
        let endpoint = cfg.s3_endpoint.trim().trim_end_matches('/').to_string();
        let host_header = endpoint
            .trim_start_matches("https://")
            .trim_start_matches("http://")
            .split('/')
            .next()
            .unwrap_or("127.0.0.1:9008")
            .to_string();

        let http = Client::builder()
            .timeout(Duration::from_secs(30))
            .build()
            .unwrap_or_else(|_| Client::new());

        Self {
            http,
            endpoint,
            host_header,
            region: cfg.s3_region.clone(),
            bucket: cfg.s3_bucket.clone(),
            access_key: cfg.s3_access_key.clone(),
            secret_key: cfg.s3_secret_key.clone(),
            public_cdn_url: cfg.s3_public_cdn_url.clone(),
        }
    }

    pub fn canonical_file_url(&self, s3_key: &str) -> String {
        if let Some(cdn) = &self.public_cdn_url {
            format!("{}/{}", cdn, s3_key.trim_start_matches('/'))
        } else {
            format!("/api/v1/storage/files/{}", s3_key.trim_start_matches('/'))
        }
    }

    fn hmac_sha256(key: &[u8], data: &[u8]) -> Vec<u8> {
        let mut mac = HmacSha256::new_from_slice(key).expect("HMAC accepts any key length");
        mac.update(data);
        mac.finalize().into_bytes().to_vec()
    }

    fn signing_key(&self, date_stamp: &str) -> Vec<u8> {
        let k_secret = format!("AWS4{}", self.secret_key);
        let k_date = Self::hmac_sha256(k_secret.as_bytes(), date_stamp.as_bytes());
        let k_region = Self::hmac_sha256(&k_date, self.region.as_bytes());
        let k_service = Self::hmac_sha256(&k_region, b"s3");
        Self::hmac_sha256(&k_service, b"aws4_request")
    }

    fn sha256_hex(bytes: &[u8]) -> String {
        let mut hasher = Sha256::new();
        hasher.update(bytes);
        hex::encode(hasher.finalize())
    }

    fn encode_uri_path(path: &str) -> String {
        path.split('/')
            .map(|seg| {
                let mut out = String::with_capacity(seg.len());
                for b in seg.bytes() {
                    if b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.' | b'~') {
                        out.push(b as char);
                    } else {
                        out.push_str(&format!("%{:02X}", b));
                    }
                }
                out
            })
            .collect::<Vec<_>>()
            .join("/")
    }

    fn sign_headers(
        &self,
        method: &str,
        canonical_uri: &str,
        payload_hash: &str,
        content_type: Option<&str>,
    ) -> (String, String) {
        let now = Utc::now();
        let amz_date = now.format("%Y%m%dT%H%M%SZ").to_string();
        let date_stamp = now.format("%Y%m%d").to_string();

        let (canonical_headers, signed_headers) = if let Some(ct) = content_type {
            (
                format!(
                    "content-type:{}\nhost:{}\nx-amz-content-sha256:{}\nx-amz-date:{}\n",
                    ct.trim(),
                    self.host_header,
                    payload_hash,
                    amz_date
                ),
                "content-type;host;x-amz-content-sha256;x-amz-date",
            )
        } else {
            (
                format!(
                    "host:{}\nx-amz-content-sha256:{}\nx-amz-date:{}\n",
                    self.host_header, payload_hash, amz_date
                ),
                "host;x-amz-content-sha256;x-amz-date",
            )
        };

        let canonical_request = format!(
            "{}\n{}\n\n{}\n{}\n{}",
            method, canonical_uri, canonical_headers, signed_headers, payload_hash
        );
        let canonical_request_hash = Self::sha256_hex(canonical_request.as_bytes());
        let credential_scope = format!("{}/{}/s3/aws4_request", date_stamp, self.region);
        let string_to_sign = format!(
            "AWS4-HMAC-SHA256\n{}\n{}\n{}",
            amz_date, credential_scope, canonical_request_hash
        );

        let k_sign = self.signing_key(&date_stamp);
        let signature = hex::encode(Self::hmac_sha256(&k_sign, string_to_sign.as_bytes()));
        let authorization = format!(
            "AWS4-HMAC-SHA256 Credential={}/{}, SignedHeaders={}, Signature={}",
            self.access_key, credential_scope, signed_headers, signature
        );
        (amz_date, authorization)
    }

    /// Automatically creates the S3 bucket on startup if it does not exist yet.
    pub async fn ensure_bucket_exists(&self) -> AppResult<()> {
        let uri_path = format!("/{}", Self::encode_uri_path(&self.bucket));
        let empty_hash = Self::sha256_hex(b"");
        let (amz_date, auth) = self.sign_headers("HEAD", &uri_path, &empty_hash, None);
        let url = format!("{}{}", self.endpoint, uri_path);

        let head_res = self
            .http
            .head(&url)
            .header("Host", &self.host_header)
            .header("x-amz-content-sha256", &empty_hash)
            .header("x-amz-date", &amz_date)
            .header("Authorization", &auth)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("S3 connection failed ({}): {}", url, e)))?;

        if head_res.status().is_success() {
            tracing::info!(
                "S3 Object Storage bucket '{}' verified ready (region={})",
                self.bucket,
                self.region
            );
            return Ok(());
        }

        let (put_date, put_auth) = self.sign_headers("PUT", &uri_path, &empty_hash, None);
        let put_res = self
            .http
            .put(&url)
            .header("Host", &self.host_header)
            .header("x-amz-content-sha256", &empty_hash)
            .header("x-amz-date", &put_date)
            .header("Authorization", &put_auth)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("S3 create bucket failed: {}", e)))?;

        if put_res.status().is_success() || put_res.status().as_u16() == 409 {
            tracing::info!("S3 Bucket '{}' verified/created on {}", self.bucket, self.endpoint);
            Ok(())
        } else {
            let status = put_res.status();
            let txt = put_res.text().await.unwrap_or_default();
            Err(AppError::Internal(format!(
                "S3 bucket '{}' creation returned {}: {}",
                self.bucket, status, txt
            )))
        }
    }

    /// Uploads raw file bytes into S3 bucket under `s3_key` via AWS SigV4 `PUT Object`.
    pub async fn put_object(
        &self,
        s3_key: &str,
        content_type: &str,
        body: Vec<u8>,
    ) -> AppResult<()> {
        let clean_key = s3_key.trim_start_matches('/');
        let uri_path = Self::encode_uri_path(&format!("/{}/{}", self.bucket, clean_key));
        let payload_hash = Self::sha256_hex(&body);
        let (amz_date, auth) =
            self.sign_headers("PUT", &uri_path, &payload_hash, Some(content_type));
        let url = format!("{}{}", self.endpoint, uri_path);

        let res = self
            .http
            .put(&url)
            .header("Host", &self.host_header)
            .header("Content-Type", content_type)
            .header("x-amz-content-sha256", &payload_hash)
            .header("x-amz-date", &amz_date)
            .header("Authorization", &auth)
            .body(body)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("S3 upload error: {}", e)))?;

        if res.status().is_success() {
            Ok(())
        } else {
            let status = res.status();
            let err_txt = res.text().await.unwrap_or_default();
            Err(AppError::Internal(format!(
                "S3 PUT object failed ({}): {}",
                status, err_txt
            )))
        }
    }

    /// Streams/reads an object from S3 bucket via AWS SigV4 `GET Object`.
    pub async fn get_object(&self, s3_key: &str) -> AppResult<(Vec<u8>, String)> {
        let clean_key = s3_key.trim_start_matches('/');
        let uri_path = Self::encode_uri_path(&format!("/{}/{}", self.bucket, clean_key));
        let empty_hash = Self::sha256_hex(b"");
        let (amz_date, auth) = self.sign_headers("GET", &uri_path, &empty_hash, None);
        let url = format!("{}{}", self.endpoint, uri_path);

        let res = self
            .http
            .get(&url)
            .header("Host", &self.host_header)
            .header("x-amz-content-sha256", &empty_hash)
            .header("x-amz-date", &amz_date)
            .header("Authorization", &auth)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("S3 read error: {}", e)))?;

        if res.status().as_u16() == 404 {
            return Err(AppError::NotFound(format!("S3 object not found: {}", clean_key)));
        }
        if !res.status().is_success() {
            let status = res.status();
            let txt = res.text().await.unwrap_or_default();
            return Err(AppError::Internal(format!("S3 GET failed ({}): {}", status, txt)));
        }

        let ct = res
            .headers()
            .get(reqwest::header::CONTENT_TYPE)
            .and_then(|v| v.to_str().ok())
            .unwrap_or("application/octet-stream")
            .to_string();
        let bytes = res
            .bytes()
            .await
            .map_err(|e| AppError::Internal(format!("S3 body stream failed: {}", e)))?
            .to_vec();
        Ok((bytes, ct))
    }

    /// Deletes an object from S3 bucket via AWS SigV4 `DELETE Object`.
    pub async fn delete_object(&self, s3_key: &str) -> AppResult<()> {
        let clean_key = s3_key.trim_start_matches('/');
        let uri_path = Self::encode_uri_path(&format!("/{}/{}", self.bucket, clean_key));
        let empty_hash = Self::sha256_hex(b"");
        let (amz_date, auth) = self.sign_headers("DELETE", &uri_path, &empty_hash, None);
        let url = format!("{}{}", self.endpoint, uri_path);

        let res = self
            .http
            .delete(&url)
            .header("Host", &self.host_header)
            .header("x-amz-content-sha256", &empty_hash)
            .header("x-amz-date", &amz_date)
            .header("Authorization", &auth)
            .send()
            .await
            .map_err(|e| AppError::Internal(format!("S3 delete error: {}", e)))?;

        if res.status().is_success() || res.status().as_u16() == 404 {
            Ok(())
        } else {
            let status = res.status();
            let txt = res.text().await.unwrap_or_default();
            Err(AppError::Internal(format!("S3 DELETE failed ({}): {}", status, txt)))
        }
    }

    /// Generates a standard AWS SigV4 Presigned GET URL pointing directly to S3.
    pub fn presign_get_url(&self, s3_key: &str, expires_secs: u64) -> String {
        let clean_key = s3_key.trim_start_matches('/');
        let uri_path = Self::encode_uri_path(&format!("/{}/{}", self.bucket, clean_key));
        let now = Utc::now();
        let amz_date = now.format("%Y%m%dT%H%M%SZ").to_string();
        let date_stamp = now.format("%Y%m%d").to_string();
        let scope = format!("{}/{}/s3/aws4_request", date_stamp, self.region);
        let cred = Self::encode_uri_path(&format!("{}/{}", self.access_key, scope))
            .replace('/', "%2F");

        let canonical_qs = format!(
            "X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential={}&X-Amz-Date={}&X-Amz-Expires={}&X-Amz-SignedHeaders=host",
            cred,
            amz_date,
            expires_secs.clamp(60, 604800)
        );
        let canonical_headers = format!("host:{}\n", self.host_header);
        let canonical_req = format!(
            "GET\n{}\n{}\n{}\nhost\nUNSIGNED-PAYLOAD",
            uri_path, canonical_qs, canonical_headers
        );
        let sts = format!(
            "AWS4-HMAC-SHA256\n{}\n{}\n{}",
            amz_date,
            scope,
            Self::sha256_hex(canonical_req.as_bytes())
        );
        let sig = hex::encode(Self::hmac_sha256(
            &self.signing_key(&date_stamp),
            sts.as_bytes(),
        ));
        format!("{}{}?{}&X-Amz-Signature={}", self.endpoint, uri_path, canonical_qs, sig)
    }
}
