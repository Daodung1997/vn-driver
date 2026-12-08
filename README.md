# VnDriveZ — Hệ Thống Điều Phối & Quản Lý Xe - Lái Xe Doanh Nghiệp & Cho Thuê

> Nền tảng quản trị đội xe nội bộ & cho thuê chuẩn Việt – Nhật (**Việt `vi` • Anh `en` • Nhật `ja`**) được thiết kế theo kiến trúc Enterprise Monorepo.

## 1. Kiến Trúc Hệ Thống

- **[docs/](docs/)** — Tài liệu BA phân tích `drive-z.co/ja/`, đánh giá 12 khoảng trống & giải pháp, đặc tả SRS, quy tắc nghiệp vụ, ERD & biểu đồ Mermaid.
- **[backend-api/](backend-api/)** — **Rust Backend API & Realtime WebSocket Hub** (`Axum 0.7` + `SQLx` + `PostgreSQL 16` + `Argon2id/Bcrypt` + `JWT` + `SMTP Mailpit`).
- **[web-admin/](web-admin/)** — **Nuxt 3 Web Quản Lý & Điều Phối** (`Vue 3` + `TypeScript` + `TailwindCSS` + `Leaflet Live Map` + `Google-Calendar Resource Timeline`).
- **[mobile/](mobile/)** — Không gian làm việc **Flutter**:
  - `mobile/packages/vndrivez_core`: Core dùng chung (Theme Việt-Nhật, i18n `VI/EN/JA`, `Dio`, Sinh trắc học Vân tay/FaceID `local_auth`, `flutter_map`, Chat WebSocket tự động dịch).
  - `mobile/apps/driver_app`: Ứng dụng dành cho **Lái xe**.
  - `mobile/apps/passenger_app`: Ứng dụng dành cho **Khách hàng / Hành khách**.

## 2. Cổng Dịch Vụ Đang Chạy

| Dịch vụ | Địa chỉ | Ghi chú |
|---|---|---|
| **Web Quản lý & Điều phối (Nuxt 3)** | `http://localhost:3008` | Google Calendar Dispatch, Live Map, Master, Duyệt OT, Chat |
| **Backend Rust API & WebSocket** | `http://localhost:8088/api/v1` (`ws://localhost:8088/ws`) | REST JSON + Realtime WS |
| **Hộp thư Mailpit (Test Quên mật khẩu)** | `http://localhost:8028` | Nhận email OTP 6 chữ số đa ngôn ngữ |
| **PostgreSQL 16** | `127.0.0.1:5438` | `vndrivez` / `vndrivez_secret` / `vndrivez_db` |
| **Redis 7** | `127.0.0.1:6388` | Cache & Realtime state |

## 3. Tài Khoản Demo (Mật khẩu chung: `Password@123`)

| Vai trò / Mô hình | Email | Đặc thù kiểm thử |
|---|---|---|
| **Điều phối viên (Web)** | `dispatcher@vndrivez.com` | Điều phối Calendar, Lặp lại lịch, Đổi xe dự phòng |
| **Super Admin (Web)** | `admin@vndrivez.com` | Toàn quyền hệ thống & Master |
| **Quản lý Công ty Nhật (Web)** | `ga-manager@canon-vn.com` | Giao diện tiếng Nhật / Việt |
| **Giám đốc 1-1 Xe cố định (Customer App)** | `tanaka@canon-vn.com` | 1 mình 1 xe Camry cố định định kỳ, bật Parked Watch, duyệt OT |
| **Nhân viên A - Xe dùng chung ca 8→9h** | `lan.nguyen@canon-vn.com` | Chia khung giờ nối tiếp trên xe `30H-777.55` |
| **Nhân viên B - Xe dùng chung ca 9→10h** | `nam.pham@canon-vn.com` | Chia khung giờ nối tiếp trên xe `30H-777.55` |
| **Nhân viên C - Xe dùng chung ca 10→11h** | `huong.le@canon-vn.com` | Chia khung giờ nối tiếp trên xe `30H-777.55` |
| **Nhân viên lẻ & Tiếp khách VIP** | `dung.vu@sumitomo-vn.com` | Đặt chuyến công tác lẻ & đón khách sân bay JL751 |
| **Lái xe cố định (Driver App)** | `hung.driver@vndrivez.com` | Lái xe cố định gắn với Camry `30K-888.99` |
| **Lái xe xe dùng chung (Driver App)** | `tuan.shared@vndrivez.com` | Chạy các ca nối tiếp `8-9h`, `9-10h`, `10-11h` |
| **Lái xe dự phòng (Driver App)** | `minh.backup@vndrivez.com` | Sẵn sàng thay thế khi xe/tài xế chính bảo dưỡng |
