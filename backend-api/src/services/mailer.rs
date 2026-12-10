use serde_json::json;
use sqlx::PgPool;
use tokio::{
    io::{AsyncBufReadExt, AsyncWriteExt, BufReader},
    net::TcpStream,
    time::{timeout, Duration},
};
use uuid::Uuid;

use crate::config::AppConfig;

fn normalize_lang(raw: &str) -> &'static str {
    match raw.trim().to_ascii_lowercase().as_str() {
        "ja" | "jp" => "ja",
        "en" => "en",
        _ => "vi",
    }
}

async fn send_via_resend(
    api_key: &str,
    from: &str,
    to: &str,
    subject: &str,
    body: &str,
) -> Result<(), String> {
    let client = reqwest::Client::builder()
        .timeout(Duration::from_secs(8))
        .build()
        .map_err(|e| e.to_string())?;
    let resp = client
        .post("https://api.resend.com/emails")
        .bearer_auth(api_key)
        .header("Content-Type", "application/json")
        .body(
            json!({
                "from": format!("VnDriveZ Dispatch <{}>", from),
                "to": [to],
                "subject": subject,
                "text": body,
            })
            .to_string(),
        )
        .send()
        .await
        .map_err(|e| format!("Resend HTTP error: {}", e))?;
    if !resp.status().is_success() {
        let code = resp.status();
        let txt = resp.text().await.unwrap_or_default();
        return Err(format!("Resend {} : {}", code, txt));
    }
    Ok(())
}

async fn send_via_smtp(
    smtp_host: &str,
    smtp_port: u16,
    from: &str,
    to: &str,
    subject: &str,
    body: &str,
) -> Result<(), String> {
    let addr = format!("{}:{}", smtp_host, smtp_port);
    let send_fut = async {
        let stream = TcpStream::connect(&addr).await?;
        let (read_half, mut write_half) = stream.into_split();
        let mut reader = BufReader::new(read_half);
        let mut line = String::new();

        let _ = reader.read_line(&mut line).await?;
        for cmd in [
            "EHLO vndrivez.local\r\n".to_string(),
            format!("MAIL FROM:<{}>\r\n", from),
            format!("RCPT TO:<{}>\r\n", to),
            "DATA\r\n".to_string(),
        ] {
            write_half.write_all(cmd.as_bytes()).await?;
            line.clear();
            let _ = reader.read_line(&mut line).await?;
        }

        let msg = format!(
            "From: VnDriveZ Dispatch <{}>\r\nTo: <{}>\r\nSubject: {}\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n{}\r\n.\r\n",
            from, to, subject, body
        );
        write_half.write_all(msg.as_bytes()).await?;
        line.clear();
        let _ = reader.read_line(&mut line).await?;
        write_half.write_all(b"QUIT\r\n").await?;
        Ok::<(), std::io::Error>(())
    };

    match timeout(Duration::from_secs(4), send_fut).await {
        Ok(Ok(())) => Ok(()),
        Ok(Err(e)) => Err(e.to_string()),
        Err(_) => Err("SMTP timeout (4s)".to_string()),
    }
}

/// Core single-language email dispatcher + persistent `email_logs` audit trail.
/// Uses Resend API if `RESEND_API_KEY` is configured, else attempts RFC-5321 SMTP relay.
async fn deliver_email(
    db: Option<&PgPool>,
    cfg: &AppConfig,
    template_id: &str,
    to: &str,
    lang: &str,
    subject: &str,
    body: &str,
    entity_type: Option<&str>,
    entity_id: Option<Uuid>,
) {
    let to_clean = to.trim();
    if to_clean.is_empty() || !to_clean.contains('@') {
        return;
    }
    let norm_lang = normalize_lang(lang);

    let (provider, status, err_msg) = if let Some(api_key) = cfg.resend_api_key.as_deref() {
        match send_via_resend(api_key, &cfg.smtp_from, to_clean, subject, body).await {
            Ok(()) => ("RESEND", "SENT", None),
            Err(e) => {
                tracing::warn!("[EMAIL-RESEND] {} -> {}: {}", template_id, to_clean, e);
                ("RESEND", "FAILED", Some(e))
            }
        }
    } else if cfg.smtp_host != "127.0.0.1" && !cfg.smtp_host.trim().is_empty() {
        match send_via_smtp(&cfg.smtp_host, cfg.smtp_port, &cfg.smtp_from, to_clean, subject, body).await {
            Ok(()) => ("SMTP", "SENT", None),
            Err(e) => {
                tracing::warn!("[EMAIL-SMTP] {} -> {}: {}", template_id, to_clean, e);
                ("SMTP", "LOGGED", Some(e))
            }
        }
    } else {
        match send_via_smtp(&cfg.smtp_host, cfg.smtp_port, &cfg.smtp_from, to_clean, subject, body).await {
            Ok(()) => ("SMTP", "SENT", None),
            Err(e) => {
                tracing::info!(
                    "[EMAIL-AUDIT] template={} lang={} to={} subject=\"{}\" (local relay unavailable: {})",
                    template_id, norm_lang, to_clean, subject, e
                );
                ("LOCAL_AUDIT", "LOGGED", Some(e))
            }
        }
    };

    if let Some(pool) = db {
        let preview: String = body.chars().take(600).collect();
        let _ = sqlx::query(
            r#"
            INSERT INTO email_logs (
                template_id, recipient_email, recipient_lang, subject,
                body_preview, status, provider, error_message, entity_type, entity_id
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
            "#,
        )
        .bind(template_id)
        .bind(to_clean)
        .bind(norm_lang)
        .bind(subject)
        .bind(preview)
        .bind(status)
        .bind(provider)
        .bind(err_msg)
        .bind(entity_type)
        .bind(entity_id)
        .execute(pool)
        .await;
    }
}

/// EML_AUTH_001 (Forgot Password) & EML_AUTH_002 (Change Password) — strictly single-language OTP (default 5 min).
pub async fn send_otp_email(
    db: Option<&PgPool>,
    cfg: &AppConfig,
    template_id: &str,
    to: &str,
    full_name: &str,
    otp_code: &str,
    lang: &str,
    expire_min: i64,
) {
    let norm = normalize_lang(lang);
    let is_change = template_id == "EML_AUTH_002";
    let (subject, body) = match (norm, is_change) {
        ("ja", false) => (
            "[VnDriveZ] パスワード再設定認証コード".to_string(),
            format!(
                "{} 様\r\n\r\nVnDriveZ をご利用いただきありがとうございます。\r\nパスワード再設定用の6桁認証コードは以下の通りです（有効期限：{}分）：\r\n\r\n認証コード: {}\r\n\r\nお心当たりがない場合は、このメールを破棄してください。\r\n-- VnDriveZ Fleet Platform",
                full_name, expire_min, otp_code
            ),
        ),
        ("ja", true) => (
            "[VnDriveZ] パスワード変更確認コード".to_string(),
            format!(
                "{} 様\r\n\r\nアカウントのパスワード変更用6桁認証コードは以下の通りです（有効期限：{}分）：\r\n\r\n確認コード: {}\r\n\r\n第三者に共有しないでください。\r\n-- VnDriveZ Fleet Platform",
                full_name, expire_min, otp_code
            ),
        ),
        ("en", false) => (
            "[VnDriveZ] Password Reset Verification Code".to_string(),
            format!(
                "Hello {},\r\n\r\nYour 6-digit password reset OTP code for VnDriveZ is (valid for {} minutes):\r\n\r\nOTP Code: {}\r\n\r\nDo not share this code with anyone. If you did not request this, please ignore this email.\r\n-- VnDriveZ Fleet Platform",
                full_name, expire_min, otp_code
            ),
        ),
        ("en", true) => (
            "[VnDriveZ] Password Change Verification Code".to_string(),
            format!(
                "Hello {},\r\n\r\nYour 6-digit verification code to change your account password is (valid for {} minutes):\r\n\r\nOTP Code: {}\r\n\r\n-- VnDriveZ Fleet Platform",
                full_name, expire_min, otp_code
            ),
        ),
        (_, false) => (
            "[VnDriveZ] Mã xác thực đặt lại mật khẩu".to_string(),
            format!(
                "Xin chào {},\r\n\r\nMã OTP 6 chữ số để đặt lại mật khẩu tài khoản VnDriveZ của bạn là (hiệu lực {} phút):\r\n\r\nMã OTP: {}\r\n\r\nTuyệt đối không chia sẻ mã này cho người khác. Nếu bạn không yêu cầu, vui lòng bỏ qua email này.\r\n-- Hệ thống Điều phối Xe VnDriveZ",
                full_name, expire_min, otp_code
            ),
        ),
        (_, true) => (
            "[VnDriveZ] Mã xác thực đổi mật khẩu tài khoản".to_string(),
            format!(
                "Xin chào {},\r\n\r\nMã OTP 6 chữ số để xác nhận đổi mật khẩu tài khoản VnDriveZ của bạn là (hiệu lực {} phút):\r\n\r\nMã OTP: {}\r\n\r\n-- Hệ thống Điều phối Xe VnDriveZ",
                full_name, expire_min, otp_code
            ),
        ),
    };

    deliver_email(db, cfg, template_id, to, norm, &subject, &body, Some("user_otp"), None).await;
}

/// EML_AUTH_003 — Sends initial account welcome & temporary credentials in user's preferred single language.
pub async fn send_welcome_credentials_email(
    db: Option<&PgPool>,
    cfg: &AppConfig,
    user_id: Uuid,
    to: &str,
    full_name: &str,
    platform_label: &str,
    login_id: &str,
    temp_password: &str,
    lang: &str,
) {
    let norm = normalize_lang(lang);
    let (subject, body) = match norm {
        "ja" => (
            "[VnDriveZ] アカウント発行のご案内".to_string(),
            format!(
                "{} 様\r\n\r\nVnDriveZ {} のアカウントが作成されました。\r\n\r\n・ログインID: {}\r\n・仮パスワード: {}\r\n\r\nセキュリティ保護のため、初回ログイン後にパスワードの変更をお願いいたします。\r\n-- VnDriveZ 配車管理システム",
                full_name, platform_label, login_id, temp_password
            ),
        ),
        "en" => (
            "[VnDriveZ] Welcome & New Account Credentials".to_string(),
            format!(
                "Hello {},\r\n\r\nYour account for VnDriveZ {} has been created.\r\n\r\n- Login ID: {}\r\n- Temporary Password: {}\r\n\r\nFor security, please change your password after signing in.\r\n-- VnDriveZ Fleet Platform",
                full_name, platform_label, login_id, temp_password
            ),
        ),
        _ => (
            "[VnDriveZ] Thông tin cấp tài khoản mới".to_string(),
            format!(
                "Xin chào {},\r\n\r\nTài khoản {} của bạn trên hệ thống VnDriveZ đã được khởi tạo.\r\n\r\n- Tên đăng nhập: {}\r\n- Mật khẩu tạm thời: {}\r\n\r\nVui lòng đổi mật khẩu ngay sau lần đăng nhập đầu tiên để bảo mật tài khoản.\r\n-- Hệ thống Điều phối Xe VnDriveZ",
                full_name, platform_label, login_id, temp_password
            ),
        ),
    };

    deliver_email(
        db,
        cfg,
        "EML_AUTH_003",
        to,
        norm,
        &subject,
        &body,
        Some("user"),
        Some(user_id),
    )
    .await;
}

pub struct DispatchMailMInfo {
    pub trip_id: Uuid,
    pub booking_code: String,
    pub recipient_email: String,
    pub recipient_lang: String,
    pub customer_name: String,
    pub pickup_datetime: String,
    pub pickup_location: String,
    pub dropoff_location: String,
    pub flight_info: String,
    pub vehicle_plate: String,
    pub vehicle_model: String,
    pub driver_name: String,
    pub driver_phone: String,
}

/// EML_DISP_001 — Dispatch Confirmation `[M]` sent in customer's single preferred language.
pub async fn send_dispatch_m_confirmation_email(
    db: Option<&PgPool>,
    cfg: &AppConfig,
    info: DispatchMailMInfo,
) {
    let norm = normalize_lang(&info.recipient_lang);
    let flight_line = if info.flight_info.trim().is_empty() {
        String::new()
    } else {
        match norm {
            "ja" => format!("・フライト情報: {}\r\n", info.flight_info),
            "en" => format!("- Flight Info: {}\r\n", info.flight_info),
            _ => format!("- Chuyến bay: {}\r\n", info.flight_info),
        }
    };

    let (subject, body) = match norm {
        "ja" => (
            format!("[VnDriveZ] 配車確定のご案内 [M] ({})", info.booking_code),
            format!(
                "{} 様\r\n\r\nいつもご利用ありがとうございます。下記内容にて配車が確定いたしました。\r\n\r\n・予約番号: {}\r\n・お迎え日時: {}\r\n・乗車場所: {}\r\n・降車場所: {}\r\n{}・担当車両: {} ({})\r\n・担当運転手: {} (TEL: {})\r\n\r\n当日は安全運転にてお迎えいたします。\r\n-- VnDriveZ 配車センター",
                info.customer_name,
                info.booking_code,
                info.pickup_datetime,
                info.pickup_location,
                info.dropoff_location,
                flight_line,
                info.vehicle_plate,
                info.vehicle_model,
                info.driver_name,
                info.driver_phone
            ),
        ),
        "en" => (
            format!("[VnDriveZ] Vehicle & Driver Dispatch Confirmation [M] ({})", info.booking_code),
            format!(
                "Dear {},\r\n\r\nYour trip dispatch has been confirmed with the following details:\r\n\r\n- Booking Code: {}\r\n- Pickup Time: {}\r\n- Pickup Location: {}\r\n- Dropoff Location: {}\r\n{}- Vehicle: {} ({})\r\n- Chauffeur: {} (Phone: {})\r\n\r\nThank you for choosing VnDriveZ.\r\n-- VnDriveZ Dispatch Team",
                info.customer_name,
                info.booking_code,
                info.pickup_datetime,
                info.pickup_location,
                info.dropoff_location,
                flight_line,
                info.vehicle_plate,
                info.vehicle_model,
                info.driver_name,
                info.driver_phone
            ),
        ),
        _ => (
            format!("[VnDriveZ] Xác nhận Điều phối Xe & Tài xế [M] ({})", info.booking_code),
            format!(
                "Kính gửi {},\r\n\r\nBộ phận Điều phối xin xác nhận thông tin xe và tài xế phục vụ chuyến đi của Quý khách:\r\n\r\n- Mã Booking: {}\r\n- Thời gian đón: {}\r\n- Điểm đón: {}\r\n- Điểm đến: {}\r\n{}- Xe phục vụ: {} ({})\r\n- Tài xế phụ trách: {} (SĐT: {})\r\n\r\nKính chúc Quý khách có chuyến đi an toàn và thuận lợi!\r\n-- Bộ phận Điều phối VnDriveZ",
                info.customer_name,
                info.booking_code,
                info.pickup_datetime,
                info.pickup_location,
                info.dropoff_location,
                flight_line,
                info.vehicle_plate,
                info.vehicle_model,
                info.driver_name,
                info.driver_phone
            ),
        ),
    };

    deliver_email(
        db,
        cfg,
        "EML_DISP_001",
        &info.recipient_email,
        norm,
        &subject,
        &body,
        Some("dispatch_trip"),
        Some(info.trip_id),
    )
    .await;
}

pub struct BackupMailBuInfo {
    pub trip_id: Uuid,
    pub booking_code: String,
    pub recipient_email: String,
    pub recipient_lang: String,
    pub customer_name: String,
    pub service_date: String,
    pub old_driver_name: String,
    pub old_plate: String,
    pub new_driver_name: String,
    pub new_driver_phone: String,
    pub new_plate: String,
    pub reason: String,
}

/// EML_DISP_002 — Substitute Driver & Backup Vehicle Notice (BU) sent in single preferred language.
pub async fn send_backup_bu_swap_email(
    db: Option<&PgPool>,
    cfg: &AppConfig,
    info: BackupMailBuInfo,
) {
    let norm = normalize_lang(&info.recipient_lang);
    let (subject, body) = match norm {
        "ja" => (
            format!("[VnDriveZ] 代替車両・運転手変更のご案内（BU）({})", info.booking_code),
            format!(
                "{} 様\r\n\r\n{} の運行につきまして、運用調整により代替車両・運転手（BU）を手配いたしました。\r\n\r\n・予約番号: {}\r\n・変更前: {} / 車両 {}\r\n・変更後（BU）: {} (TEL: {}) / 車両 {}\r\n・変更理由: {}\r\n\r\nサービス品質に影響が出ないよう迅速に対応いたします。\r\n-- VnDriveZ 配車センター",
                info.customer_name,
                info.service_date,
                info.booking_code,
                info.old_driver_name,
                info.old_plate,
                info.new_driver_name,
                info.new_driver_phone,
                info.new_plate,
                info.reason
            ),
        ),
        "en" => (
            format!("[VnDriveZ] Substitute Driver & Vehicle Notice (BU) ({})", info.booking_code),
            format!(
                "Dear {},\r\n\r\nPlease be informed that a substitute vehicle/chauffeur (BU) has been arranged for your trip on {}:\r\n\r\n- Booking Code: {}\r\n- Previous: {} / Vehicle {}\r\n- Substitute (BU): {} (Phone: {}) / Vehicle {}\r\n- Reason: {}\r\n\r\nThank you for your understanding.\r\n-- VnDriveZ Dispatch Team",
                info.customer_name,
                info.service_date,
                info.booking_code,
                info.old_driver_name,
                info.old_plate,
                info.new_driver_name,
                info.new_driver_phone,
                info.new_plate,
                info.reason
            ),
        ),
        _ => (
            format!("[VnDriveZ] Thông báo Đổi Tài xế / Xe thay thế (BU) ({})", info.booking_code),
            format!(
                "Kính gửi {},\r\n\r\nBộ phận Điều phối xin thông báo thay đổi tài xế / xe dự phòng (BU) phục vụ chuyến đi ngày {}:\r\n\r\n- Mã Booking: {}\r\n- Trước đó: {} / Xe {}\r\n- Thay thế (BU): {} (SĐT: {}) / Xe {}\r\n- Lý do: {}\r\n\r\nXin Quý khách yên tâm, tài xế thay thế đã nắm đầy đủ lịch trình và ghi chú phục vụ.\r\n-- Bộ phận Điều phối VnDriveZ",
                info.customer_name,
                info.service_date,
                info.booking_code,
                info.old_driver_name,
                info.old_plate,
                info.new_driver_name,
                info.new_driver_phone,
                info.new_plate,
                info.reason
            ),
        ),
    };

    deliver_email(
        db,
        cfg,
        "EML_DISP_002",
        &info.recipient_email,
        norm,
        &subject,
        &body,
        Some("dispatch_trip"),
        Some(info.trip_id),
    )
    .await;
}
