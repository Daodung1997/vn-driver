use tokio::{
    io::{AsyncBufReadExt, AsyncWriteExt, BufReader},
    net::TcpStream,
    time::{timeout, Duration},
};

/// Lightweight RFC-5321 async SMTP dispatcher tailored for Mailpit / internal relays.
/// Delivers multilingual Password Reset OTP emails (`vi`, `en`, `ja`).
pub async fn send_password_reset_email(
    smtp_host: &str,
    smtp_port: u16,
    from: &str,
    to: &str,
    full_name: &str,
    reset_code: &str,
    lang: &str,
) {
    let (subject, body) = match lang {
        "ja" => (
            "【VnDriveZ】パスワード再設定認証コードのご案内",
            format!(
                "{} 様\r\n\r\nVnDriveZをご利用いただきありがとうございます。\r\nパスワード再設定用の6桁認証コードは以下の通りです（有効期限：15分）：\r\n\r\n認証コード: {}\r\n\r\nお心当たりがない場合は、このメールを破棄してください。\r\n-- VnDriveZ Fleet Platform",
                full_name, reset_code
            ),
        ),
        "en" => (
            "[VnDriveZ] Your Password Reset Verification Code",
            format!(
                "Hello {},\r\n\r\nYour 6-digit password reset verification code for VnDriveZ is (valid for 15 minutes):\r\n\r\nReset Code: {}\r\n\r\nIf you did not request this, please ignore this email.\r\n-- VnDriveZ Fleet Platform",
                full_name, reset_code
            ),
        ),
        _ => (
            "[VnDriveZ] Mã xác thực đặt lại mật khẩu của bạn",
            format!(
                "Xin chào {},\r\n\r\nMã OTP 6 chữ số để đặt lại mật khẩu tài khoản VnDriveZ của bạn là (hiệu lực 15 phút):\r\n\r\nMã khôi phục: {}\r\n\r\nNếu bạn không yêu cầu thao tác này, vui lòng bỏ qua email này.\r\n-- Hệ thống Điều phối Xe VnDriveZ",
                full_name, reset_code
            ),
        ),
    };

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
            "From: VnDriveZ <{}>\r\nTo: <{}>\r\nSubject: {}\r\nContent-Type: text/plain; charset=UTF-8\r\n\r\n{}\r\n.\r\n",
            from, to, subject, body
        );
        write_half.write_all(msg.as_bytes()).await?;
        line.clear();
        let _ = reader.read_line(&mut line).await?;
        write_half.write_all(b"QUIT\r\n").await?;
        Ok::<(), std::io::Error>(())
    };

    if let Err(err) = timeout(Duration::from_secs(4), send_fut).await {
        tracing::warn!("SMTP send timeout for {}: {}", to, err);
    }
}
