# VnDriveZ — Kiến Trúc Base Project Chuẩn Enterprise & Đặc Tả API / Realtime

> Thiết kế theo tư duy **Clean / Modular Architecture** của đội ngũ Senior BA & Principal Dev nhằm đảm bảo **tốc độ truy vấn dưới 15ms, tái sử dụng code tối đa giữa 2 App Flutter, dễ bảo trì và mở rộng quy mô hàng nghìn xe**.

---

## 1. Cấu Trúc Thư Mục Monorepo (`VnDriveZ/`)

```text
VnDriveZ/
├── docker-compose.yml              # PostgreSQL 16, Redis 7, Mailpit (cổng độc lập không xung đột)
├── Makefile                        # Tập lệnh chuẩn hóa cho Dev (db, api, web, driver-app, passenger-app)
├── .env.example                    # Biến môi trường mẫu toàn hệ thống
├── docs/                           # Tài liệu đặc tả BA, Kiến trúc, ERD & Biểu đồ Mermaid
│   ├── 01-ba-analysis-and-gap-proposal.md
│   ├── 02-functional-spec-and-business-rules.md
│   ├── 03-system-diagrams-and-erd.md
│   └── 04-api-and-project-architecture.md
├── backend-api/                    # Rust API Server (Axum 0.7 + SQLx + Tokio WebSocket)
│   ├── Cargo.toml
│   ├── migrations/                 # SQL Migrations & Seed Data chuẩn hóa
│   └── src/
│       ├── main.rs                 # Khởi tạo Telemetry, Pool, Router, CORS, Graceful Shutdown
│       ├── config.rs               # Cấu hình kiểu tĩnh (Typed Config)
│       ├── error.rs                # Xử lý lỗi chuẩn hóa đa ngôn ngữ (VI / EN / JA)
│       ├── state.rs                # Shared AppState (PgPool + WebSocket Broadcast Hub)
│       ├── middleware/             # Auth JWT Extractor, RBAC Guard, Accept-Language Locale
│       ├── models/                 # Domain DTOs, Entities & Request Validation
│       ├── services/               # Recurrence Generator, Conflict Checker, GPS Km Haversine, Translator
│       └── handlers/               # Auth, Masters, Dispatch Calendar, Fleet/Km/Alerts, Attendance, Chat, WS
├── web-admin/                      # Nuxt 3 Web Quản Lý & Điều Phối (Vue 3 + TS + Tailwind + Pinia + i18n)
│   ├── nuxt.config.ts
│   ├── i18n/locales/               # Từ điển đa ngôn ngữ vi.json, en.json, ja.json
│   ├── composables/                # useApi, useAuth, useRealtimeSocket
│   ├── layouts/                    # Auth layout & Enterprise Sidebar Dashboard layout
│   ├── components/                 # Calendar Dispatch Grid, Resource Timeline, Live Map, Modals
│   └── pages/
│       ├── auth/                   # login, forgot-password, reset-password
│       ├── index.vue               # Dashboard KPI tổng quan đội xe & cảnh báo
│       ├── dispatch/index.vue      # Bảng điều phối Google Calendar + Lặp lại + Đổi xe dự phòng
│       ├── fleet/index.vue         # Bản đồ trực tuyến + Theo dõi Km ngày + Chế độ Đỗ chờ
│       ├── masters/                # vehicles, drivers, customers, companies, schedules
│       ├── approvals/index.vue     # Duyệt chấm công / OT 1 chạm & Chi phí chuyến đi
│       └── chat/index.vue          # Trung tâm Chat đa ngôn ngữ & Cảnh báo
└── mobile/                         # Không gian làm việc Flutter (Shared Core + 2 Ứng dụng độc lập)
    ├── packages/
    │   └── vndrivez_core/          # Shared Core Package: Theme VN-JP, i18n (VI/EN/JA), Dio Auth Client,
    │                               # Biometric Service (Fingerprint/FaceID), WebSocket Client, Map & Chat Widgets
    └── apps/
        ├── driver_app/             # App 1: Dành cho Lái xe (Auth+Biometrics, Check-in Odo/Selfie, Lịch chạy, Map GPS, Chat)
        └── passenger_app/          # App 2: Dành cho Khách hàng (Auth+Biometrics, Đặt xe/Ghép xe, Live Map + Km ngày, Parked Watch, Duyệt OT, Chat)
```

---

## 2. Đặc Tả Hợp Đồng REST API (`/api/v1`) & WebSocket (`/ws`)

### 2.1. Nhóm API Xác thực & Sinh trắc học (`/api/v1/auth`)
- `POST /api/v1/auth/login` — Đăng nhập Email/SĐT + Password -> Trả về `{ access_token, refresh_token, user }`.
- `POST /api/v1/auth/refresh` — Làm mới phiên bằng `refresh_token`.
- `POST /api/v1/auth/forgot-password` — Sinh mã OTP 6 số khôi phục mật khẩu và gửi qua Email (Mailpit/SMTP) theo ngôn ngữ người dùng.
- `POST /api/v1/auth/reset-password` — Đặt lại mật khẩu mới bằng mã khôi phục.
- `POST /api/v1/auth/biometric/enroll` — Đăng ký khóa sinh trắc học Vân tay / FaceID cho thiết bị di động.
- `POST /api/v1/auth/biometric/login` — Đăng nhập nhanh bằng `device_id` + `biometric_token` sau khi xác thực sinh trắc học cục bộ.
- `GET  /api/v1/auth/me` & `PATCH /api/v1/auth/preferences` — Xem hồ sơ & đổi ngôn ngữ ưu tiên (`vi` | `en` | `ja`).

### 2.2. Nhóm API Master Data (`/api/v1/masters`)
- `GET / POST / PUT / DELETE /api/v1/masters/companies` — Quản lý Công ty nội bộ & Công ty khách thuê, phòng ban, hạn mức Km.
- `GET / POST / PUT / DELETE /api/v1/masters/vehicles` — Quản lý Xe (`FIXED`, `BACKUP`, `POOL`, `OUTSOURCED`), gắn `fixed_driver_id`, hạn đăng kiểm/bảo hiểm, Odometer.
- `GET / POST / PUT / DELETE /api/v1/masters/drivers` — Quản lý Lái xe, hạng bằng lái, điểm an toàn, trạng thái ca trực.
- `GET / POST / PUT / DELETE /api/v1/masters/customers` — Quản lý Khách hàng theo 4 nhóm (`EXECUTIVE_DEDICATED`, `INTERNAL_STAFF`, `SHARED_POOL`, `EXTERNAL_GUEST`).
- `GET / POST / PUT / DELETE /api/v1/masters/locations` — Quản lý Địa điểm mẫu & bán kính Geofence.
- `GET / POST / PUT / DELETE /api/v1/masters/schedules` & `/holidays` — Quản lý Lịch làm việc chuẩn & Ngày nghỉ lễ công ty.

### 2.3. Nhóm API Điều phối Google Calendar & Ghép xe (`/api/v1/dispatch`)
- `GET  /api/v1/dispatch/calendar?from=...&to=...&vehicle_category=...&customer_tier=...` — Truy vấn lịch điều phối theo khoảng thời gian cho Day/Week/Month/Resource Timeline.
- `POST /api/v1/dispatch/trips` — Tạo chuyến đi đơn hoặc **Chuỗi lặp lại (`recurrence: { frequency, days_of_week, until_date, skip_holidays }`)**, tự động kiểm tra xung đột lịch!
- `PATCH /api/v1/dispatch/trips/:id` — Kéo-thả đổi giờ / cập nhật trạng thái chuyến đi (`DEPARTED`, `ARRIVED_PICKUP`, `IN_PROGRESS`, `COMPLETED`, `CANCELLED`).
- `POST /api/v1/dispatch/trips/:id/swap-backup` — Đổi nhanh sang **Xe dự phòng (`BACKUP`)** và/hoặc **Lái xe dự phòng**, lưu lịch sử lý do thay thế và thông báo cho khách.
- `GET  /api/v1/dispatch/shared-slots?vehicle_id=...&date=...` — Xem Timeline khung giờ Đã đặt / Còn trống trong ngày của Xe dùng chung (`SHARED_POOL`: VD `08:00-09:00` A, `09:00-10:00` B, `10:00-11:00` C) để nhân viên chọn khung giờ trống không chồng lấn.

### 2.4. Nhóm API Bản đồ Fleet, Đo Km Ngày, Chấm công & Cảnh báo (`/api/v1/fleet` & `/attendance`)
- `GET  /api/v1/fleet/live` — Trạng thái vị trí hiện tại của toàn bộ đội xe + thông tin tài xế + **số Km đã đi trong ngày hôm nay (`today_km`)** + trạng thái `parked_watch`.
- `POST /api/v1/fleet/telemetry` — Nhận tọa độ GPS từ Driver App, cộng dồn quãng đường Haversine vào `vehicle_daily_metrics`, kiểm tra vi phạm tốc độ & vi phạm `Parked Watch` / `Off-Duty`.
- `GET  /api/v1/fleet/vehicles/:id/daily-km?from=...&to=...` — Thống kê chi tiết số Km đi từng ngày (đối chiếu `gps_distance_km` vs `odometer_km`) và danh sách tọa độ lộ trình (`route_points`).
- `POST /api/v1/fleet/vehicles/:id/parked-watch` — Khách hàng hoặc Điều phối bật/tắt chế độ Giám sát Đỗ chờ.
- `GET  /api/v1/fleet/alerts` & `PATCH /api/v1/fleet/alerts/:id/acknowledge` — Danh sách cảnh báo & xác nhận đã xử lý.
- `POST /api/v1/attendance/check-in` & `/check-out` — Tài xế chấm công vào/ra ca kèm GPS, Selfie và số Odometer đầu/cuối ngày.
- `GET  /api/v1/attendance` & `POST /api/v1/attendance/:id/approve` — Danh sách bảng công/OT & Duyệt 1 chạm.

### 2.5. Nhóm API Chat Đa Ngôn Ngữ (`/api/v1/chat`) & Sự kiện WebSocket (`/ws`)
- `GET  /api/v1/chat/rooms` — Danh sách phòng hội thoại của người dùng hiện tại (kèm tin nhắn cuối & số tin chưa đọc).
- `GET  /api/v1/chat/rooms/:id/messages` & `POST /api/v1/chat/rooms/:id/messages` — Lịch sử & gửi tin nhắn mới (tự động đính kèm bản dịch `translations: { vi, en, ja }`, hỗ trợ tin nhắn văn bản, vị trí GPS, sticker/stamp).
- **WebSocket `/ws?token=<jwt>` Events:**
  - `VEHICLE_LOCATION_UPDATED` — Cập nhật mượt vị trí xe, góc quay `heading`, tốc độ & `today_km` trên bản đồ Web + App.
  - `CHAT_MESSAGE_CREATED` — Đẩy tin nhắn đa ngôn ngữ tức thời < 50ms.
  - `ALERT_TRIGGERED` — Bật chuông/banner cảnh báo ngay lập tức khi xe đỗ chờ tự ý di chuyển hoặc quá tốc độ.
  - `DISPATCH_UPDATED` — Đồng bộ lịch Google Calendar & thông báo đổi xe dự phòng tức thời.
