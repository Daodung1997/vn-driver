# VnDriveZ — Hệ Thống Biểu Đồ Kiến Trúc, Chức Năng, Hoạt Động & Thực Thể Dữ Liệu (Mermaid Diagrams)

---

## 1. Biểu Đồ Kiến Trúc Tổng Thể Hệ Thống (System Architecture)

```mermaid
flowchart TB
    subgraph Clients["Tầng Ứng Dụng Người Dùng (VI / EN / JA)"]
        WebAdmin["Web Quản Lý & Điều Phối<br/>(Nuxt 3 + TypeScript + Tailwind + i18n)"]
        DriverApp["Ứng Dụng Lái Xe<br/>(Flutter + Riverpod + LocalAuth + FlutterMap)"]
        CustomerApp["Ứng Dụng Khách Hàng<br/>(Flutter + Riverpod + LocalAuth + FlutterMap)"]
    end

    subgraph Backend["Tầng Backend Hiệu Năng Cao (Rust Workspace)"]
        Gateway["Axum HTTP & Auth Middleware<br/>(JWT + RBAC + Locale Resolver)"]
        WSHub["Tokio Realtime WebSocket Hub<br/>(Live GPS + Multilingual Chat + Alerts)"]
        DispatchSvc["Dispatch & Recurrence Engine<br/>(Google Calendar + RRULE + Backup Swap)"]
        FleetSvc["Fleet Telemetry & Km Engine<br/>(Haversine GPS + Odometer + Parked Watch)"]
        ChatSvc["Chat & Auto-Translate Service<br/>(VI <-> EN <-> JA)"]
        AuthSvc["Auth & Security Service<br/>(Argon2id + Biometric Token + Password Reset)"]
    end

    subgraph DataInfra["Tầng Dữ Liệu & Hạ Tầng"]
        PG[("PostgreSQL 16<br/>(Core DB, Master, Schedules, Telemetry, Chat)")]
        Redis[("Redis 7<br/>(Live Vehicle State & Pub/Sub Cache)")]
        SMTP["SMTP / Mailpit<br/>(Forgot & Reset Password Emails)"]
        MapTiles["OSM / VietMap / Carto Tiles<br/>(Map Rendering)"]
    end

    WebAdmin <-->|"REST JSON + WSS"| Gateway
    DriverApp <-->|"REST JSON + WSS"| Gateway
    CustomerApp <-->|"REST JSON + WSS"| Gateway

    WebAdmin <-->|"Realtime Events"| WSHub
    DriverApp <-->|"GPS Stream + Chat"| WSHub
    CustomerApp <-->|"Live Tracking + Alerts"| WSHub

    Gateway --> AuthSvc
    Gateway --> DispatchSvc
    Gateway --> FleetSvc
    Gateway --> ChatSvc

    WSHub <--> FleetSvc
    WSHub <--> ChatSvc

    AuthSvc --> PG
    AuthSvc --> SMTP
    DispatchSvc --> PG
    FleetSvc --> PG
    FleetSvc --> Redis
    ChatSvc --> PG

    WebAdmin -.->|"Map Tiles"| MapTiles
    DriverApp -.->|"Map Tiles"| MapTiles
    CustomerApp -.->|"Map Tiles"| MapTiles
```

---

## 2. Biểu Đồ Phân Rã Chức Năng (Functional Decomposition Diagram)

```mermaid
flowchart LR
    Root["Hệ Thống VnDriveZ"]

    Root --> ModAuth["1. Xác Thực & Bảo Mật"]
    ModAuth --> A1["Đăng nhập Email/SĐT + JWT Refresh"]
    ModAuth --> A2["Quên mật khẩu & Đặt lại mật khẩu (OTP/Token)"]
    ModAuth --> A3["Đăng nhập Vân tay / FaceID (Mobile Biometrics)"]
    ModAuth --> A4["Phân quyền RBAC & Đa ngôn ngữ (VI/EN/JA)"]

    Root --> ModMaster["2. Quản Lý Dữ Liệu Master"]
    ModMaster --> M1["Công ty nội bộ / Khách thuê & Phòng ban"]
    ModMaster --> M2["Xe (Cố định FIXED / Dự phòng BACKUP / Xe chung POOL)"]
    ModMaster --> M3["Lái xe & Gắn kết Xe cố định 1-1"]
    ModMaster --> M4["Khách hàng (Giám đốc / Nhân viên / Ghép xe / Khách ngoài)"]
    ModMaster --> M5["Địa điểm Geofence, Lịch làm việc & Ngày lễ"]

    Root --> ModDispatch["3. Điều Phối Dạng Google Calendar"]
    ModDispatch --> D1["Lịch Ngày / Tuần / Tháng / Timeline theo Xe"]
    ModDispatch --> D2["Tạo lịch lặp lại (Hàng ngày, T2-T6, Hàng tuần, Trừ lễ)"]
    ModDispatch --> D3["Kiểm tra xung đột lịch & Xếp ca nối tiếp Xe dùng chung (8-9h, 9-10h...)"]
    ModDispatch --> D4["Đổi nhanh Xe dự phòng / Lái xe dự phòng"]

    Root --> ModFleet["4. Giám Sát Bản Đồ, Số Km & Cảnh Báo"]
    ModFleet --> F1["Bản đồ vị trí xe trực tuyến & Lịch sử lộ trình"]
    ModFleet --> F2["Chấm công GPS + Selfie + Odometer đầu/cuối ca"]
    ModFleet --> F3["Tổng hợp Km xe đi trong ngày (GPS vs Odometer)"]
    ModFleet --> F4["Chế độ Đỗ chờ (Parked Watch) & Cảnh báo ngoài giờ"]
    ModFleet --> F5["Duyệt giờ làm / OT 1 chạm & Chi phí cầu đường"]

    Root --> ModChat["5. Chat Đa Ngôn Ngữ & Thông Báo"]
    ModChat --> C1["Chat 1-1 Khách hàng <-> Lái xe theo từng khung giờ chuyến đi"]
    ModChat --> C2["Dịch tự động song ngữ Việt - Anh - Nhật"]
    ModChat --> C3["Tin nhắn mẫu 1 chạm & Chia sẻ vị trí đón"]
```

---

## 3. Biểu Đồ Hoạt Động: Điều Phối Lịch Lặp Lại & Xử Lý Xe Dự Phòng (Dispatch & Backup Swap Activity)

```mermaid
flowchart TD
    Start(["Bắt đầu Điều phối trên Web Calendar"]) --> SelectType{"Loại nhu cầu đặt xe?"}

    SelectType -->|"Giám đốc 1-1 định kỳ"| ExecFlow["Chọn Khách EXECUTIVE_DEDICATED<br/>Tự động nạp cặp Xe FIXED + Lái xe cố định"]
    SelectType -->|"Nhân viên dùng chung 1 xe theo khung giờ"| PoolFlow["Chọn chế độ SHARED_POOL trên Xe dùng chung<br/>Xếp các khung giờ nối tiếp (VD: A 08-09h, B 09-10h, C 10-11h)"]
    SelectType -->|"Nhân viên lẻ / Tiếp khách ngoài"| SpotFlow["Chọn INTERNAL_STAFF hoặc EXTERNAL_GUEST<br/>Nhập thông tin chuyến / Mã chuyến bay"]

    ExecFlow --> SetRecurrence["Thiết lập Khung giờ & Quy tắc lặp lại<br/>(NONE / DAILY / WEEKDAYS / WEEKLY + Bỏ qua Ngày lễ)"]
    PoolFlow --> SetRecurrence
    SpotFlow --> SetRecurrence

    SetRecurrence --> CheckAvail{"Kiểm tra trạng thái Xe & Xung đột lịch?"}

    CheckAvail -->|"Xe FIXED bảo dưỡng hoặc Trùng lịch"| SuggestBackup["Hệ thống cảnh báo xung đột &<br/>Đề xuất danh sách Xe BACKUP / Tài xế dự phòng rảnh"]
    SuggestBackup --> ConfirmSwap["Điều phối viên chọn Xe/Tài xế dự phòng thay thế"]
    ConfirmSwap --> SaveTrips["Sinh chuỗi chuyến đi vào PostgreSQL"]

    CheckAvail -->|"Hợp lệ & Xe sẵn sàng"| SaveTrips

    SaveTrips --> NotifyAll["Phát sự kiện Realtime WebSocket & Thông báo<br/>tới App Lái xe + App Khách hàng (theo ngôn ngữ VI/EN/JA)"]
    NotifyAll --> End(["Hoàn tất Điều phối"])
```

---

## 4. Biểu Đồ Hoạt Động: Nhiều Nhân Viên Đăng Ký Dùng Chung 1 Xe Theo Khung Giờ (`SHARED_POOL` Sequential Time-Slot Flow)

```mermaid
flowchart TD
    Start(["Nhân viên (A, B, C) mở App Khách Hàng / Web"]) --> SelectSharedCar["Xem lịch Timeline của Xe Dùng Chung được phân bổ<br/>(VD: Xe 30H-777.55 hôm nay)"]
    SelectSharedCar --> InspectSlots["Hiển thị trực quan các khung giờ trên xe:<br/>• 08:00 - 09:00: Nhân viên A (Đã đặt)<br/>• 09:00 - 10:00: Nhân viên B (Đã đặt)<br/>• 10:00 - 11:00: ĐANG TRỐNG"]
    InspectSlots --> PickSlot["Nhân viên C chọn khung giờ mong muốn (VD: 10:00 - 11:00)<br/>Nhập Điểm đón & Điểm đến"]
    PickSlot --> CheckOverlap{"Kiểm tra trùng giờ trên xe<br/>(start < existing_end && end > existing_start)?"}

    CheckOverlap -->|"Bị chồng lấn giờ"| SuggestNext["Chặn đặt trùng! Gợi ý khung giờ trống kế tiếp<br/>hoặc đề xuất chuyển sang Xe dự phòng BACKUP"]
    SuggestNext --> PickSlot

    CheckOverlap -->|"Hợp lệ (Nối tiếp 10:00 - 11:00)"| CreateBooking["Transaction DB: Khóa khung giờ 10:00 - 11:00 cho Nhân viên C"]
    CreateBooking --> NotifyDriver["Cập nhật Timeline Lái xe:<br/>Trả B lúc 10:00 -> Đón C lúc 10:00 -> Trả C lúc 11:00"]
    NotifyDriver --> TrackTurn["Đến khung giờ của C: Mở theo dõi vị trí xe realtime &<br/>Chat trực tiếp 1-1 giữa C và Lái xe"]
    TrackTurn --> End(["Hoàn thành chuyến của C, giải phóng xe cho ca tiếp theo"])
```

---

## 5. Biểu Đồ Tuần Tự: Ca Chạy Xe, Đo Km Ngày, Giám Sát Đỗ Chờ & Chat Đa Ngôn Ngữ

```mermaid
sequenceDiagram
    autonumber
    actor Driver as "Lái Xe (Driver App)"
    participant API as "Rust API & WS Hub"
    participant DB as "PostgreSQL / Redis"
    actor Customer as "Khách Hàng (Customer App)"
    actor Admin as "Điều Phối (Web Nuxt)"

    Note over Driver,DB: 1. Bắt đầu ca & Ghi nhận Odometer đầu ngày
    Driver->>API: POST /api/v1/attendance/check-in (lat, lng, selfie_url, odo_start_km)
    API->>DB: Lưu ca làm việc & Khởi tạo vehicle_daily_metrics
    API-->>Admin: WS Event: DRIVER_CHECKED_IN

    Note over Driver,Customer: 2. Di chuyển đón khách, Tính Km GPS & Chat đa ngôn ngữ
    Driver->>API: POST /api/v1/chat/rooms/{id}/messages ("Em đã tới cổng chính ạ" [vi])
    API->>API: Tự động dịch sang EN & JA ("正門に到着しました")
    API-->>Customer: WS Event: CHAT_MESSAGE (Hiển thị JA chính + VI phụ)

    loop Mỗi 5-10 giây khi đang chạy chuyến
        Driver->>API: WS / POST GPS Telemetry (lat, lng, speed, heading)
        API->>DB: Tính khoảng cách Haversine cộng dồn daily_gps_km
        API-->>Customer: WS Event: VEHICLE_LOCATION_UPDATED (Vị trí + Tổng Km hôm nay)
        API-->>Admin: WS Event: VEHICLE_LOCATION_UPDATED
    end

    Note over Customer,Admin: 3. Chế độ Đỗ Chờ (Parked Watch Mode) chống dùng xe riêng
    Customer->>API: POST /api/v1/vehicles/{id}/parked-watch (enabled: true)
    API->>DB: Khóa tọa độ neo (anchor_lat, anchor_lng)
    Driver->>API: GPS Telemetry mới dịch chuyển > 50m khi chưa tắt Parked Watch!
    API->>DB: Ghi nhận Alert mức CRITICAL (PARKED_MOVEMENT)
    API-->>Customer: WS Alert: "Cảnh báo! Xe 30K-888.99 vừa di chuyển khỏi vị trí đỗ chờ"
    API-->>Admin: WS Alert: "Cảnh báo di chuyển trái phép (Parked Watch)"

    Note over Driver,Customer: 4. Kết thúc ca, Đối soát Km & Duyệt OT 1 chạm
    Driver->>API: POST /api/v1/attendance/check-out (odo_end_km, selfie_url)
    API->>DB: Tính odo_driven_km, so sánh gps_driven_km & tính giờ OT
    API-->>Customer: Thông báo yêu cầu xác nhận giờ làm / OT
    Customer->>API: POST /api/v1/attendance/{id}/approve (1-Tap Approve)
    API->>DB: Cập nhật trạng thái APPROVED
```

---

## 6. Biểu Đồ Tuần Tự: Đăng Nhập, Quên Mật Khẩu & Sinh Trắc Học Vân Tay / FaceID

```mermaid
sequenceDiagram
    autonumber
    actor User as "Người Dùng (App / Web)"
    participant App as "Flutter SecureStorage & LocalAuth"
    participant API as "Rust Auth Service"
    participant Mail as "SMTP / Mailpit"

    Note over User,API: Luồng 1: Đăng nhập & Kích hoạt Vân tay / FaceID
    User->>API: POST /api/v1/auth/login (email, password)
    API-->>User: Trả về access_token, refresh_token, user_profile (preferred_lang)
    User->>App: Bật "Đăng nhập bằng Vân tay / FaceID"
    App->>App: local_auth.authenticate() xác thực khuôn mặt/vân tay trên thiết bị
    App->>API: POST /api/v1/auth/biometric/enroll (device_id, device_name)
    API-->>App: Cấp biometric_token bảo mật riêng cho thiết bị
    App->>App: Mã hóa lưu biometric_token vào Keychain / Keystore

    Note over User,API: Luồng 2: Mở khóa 1 chạm lần sau bằng Vân tay / FaceID
    User->>App: Chạm nút Vân tay / FaceID ngoài màn hình Login
    App->>App: local_auth xác thực sinh trắc học thành công -> Đọc biometric_token
    App->>API: POST /api/v1/auth/biometric/login (device_id, biometric_token)
    API-->>User: Cấp cặp access_token & refresh_token mới

    Note over User,Mail: Luồng 3: Quên mật khẩu & Đặt lại mật khẩu
    User->>API: POST /api/v1/auth/forgot-password (email)
    API->>Mail: Gửi Email mã khôi phục 6 chữ số (OTP/Reset Token) đa ngôn ngữ
    User->>API: POST /api/v1/auth/reset-password (email, reset_code, new_password)
    API-->>User: Đổi mật khẩu Argon2id thành công & Thu hồi các phiên cũ
```

---

## 7. Sơ Đồ Quan Hệ Thực Thể Cơ Sở Dữ Liệu (Database ERD)

```mermaid
erDiagram
    COMPANIES ||--o{ DEPARTMENTS : "has"
    COMPANIES ||--o{ USERS : "belongs_to"
    COMPANIES ||--o{ VEHICLES : "allocates"
    COMPANIES ||--o{ WORK_SCHEDULES : "configures"
    COMPANIES ||--o{ HOLIDAYS : "defines"

    USERS ||--o| DRIVER_PROFILES : "has_driver_info"
    USERS ||--o| PASSENGER_PROFILES : "has_passenger_info"
    USERS ||--o{ AUTH_SESSIONS : "maintains"
    USERS ||--o{ PASSWORD_RESETS : "requests"

    DRIVER_PROFILES |o--o| VEHICLES : "fixed_driver_of"
    VEHICLES ||--o{ VEHICLE_DAILY_METRICS : "tracks_daily_km"
    VEHICLES ||--o{ VEHICLE_TELEMETRY_LOGS : "streams_gps"
    VEHICLES ||--o{ ALERTS : "triggers"

    VEHICLES ||--o{ DISPATCH_TRIPS : "assigned_to"
    DRIVER_PROFILES ||--o{ DISPATCH_TRIPS : "drives"
    RECURRENCE_RULES |o--o{ DISPATCH_TRIPS : "generates"

    VEHICLES ||--o{ VEHICLE_SHARED_MEMBERS : "shared_by_staff_pool"
    USERS ||--o{ VEHICLE_SHARED_MEMBERS : "authorized_for_shared_car"
    DISPATCH_TRIPS ||--o{ TRIP_EXPENSES : "incurs"

    DRIVER_PROFILES ||--o{ ATTENDANCE_LOGS : "clocks_in_out"
    DISPATCH_TRIPS |o--o| CHAT_ROOMS : "links_chat"
    CHAT_ROOMS ||--o{ CHAT_ROOM_MEMBERS : "includes"
    CHAT_ROOMS ||--o{ CHAT_MESSAGES : "contains"

    COMPANIES {
        uuid id PK
        string code UK
        string name
        string company_type "INTERNAL | RENTAL_CLIENT"
        string default_lang "vi | en | ja"
        numeric monthly_km_quota
    }
    VEHICLES {
        uuid id PK
        uuid company_id FK
        uuid fixed_driver_id FK
        string code UK
        string plate_number UK
        string brand_model
        string vehicle_category "FIXED | BACKUP | POOL | OUTSOURCED"
        int seat_capacity
        string status "AVAILABLE | ON_TRIP | PARKED_WATCH | MAINTENANCE"
        numeric current_odometer_km
        boolean parked_watch_enabled
        float last_lat
        float last_lng
    }
    PASSENGER_PROFILES {
        uuid user_id PK
        string customer_tier "EXECUTIVE_DEDICATED | INTERNAL_STAFF | SHARED_POOL | EXTERNAL_GUEST"
        uuid dedicated_vehicle_id FK "Xe cố định 1-1 hoặc Xe dùng chung mặc định"
        boolean can_approve_ot
    }
    DISPATCH_TRIPS {
        uuid id PK
        uuid company_id FK
        uuid recurrence_rule_id FK
        uuid vehicle_id FK
        uuid driver_id FK
        uuid primary_passenger_id FK
        boolean is_backup_vehicle
        string trip_category "EXECUTIVE_DEDICATED | INTERNAL_STAFF | SHARED_POOL | EXTERNAL_GUEST"
        timestamptz scheduled_start "VD: A 08-09h, B 09-10h, C 10-11h"
        timestamptz scheduled_end
        string pickup_address
        string dropoff_address
        string status "SCHEDULED | DEPARTED | ARRIVED_PICKUP | IN_PROGRESS | COMPLETED | CANCELLED"
    }
    VEHICLE_DAILY_METRICS {
        uuid id PK
        uuid vehicle_id FK
        date metric_date
        numeric odometer_start_km
        numeric odometer_end_km
        numeric gps_distance_km
        int total_trips
    }
```
