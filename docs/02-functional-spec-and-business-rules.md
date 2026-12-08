# VnDriveZ — Đặc Tả Chức Năng Chi Tiết (SRS) & Quy Tắc Nghiệp Vụ (Business Rules)

---

## 1. Phân Quyền Người Dùng & Ma Trận Vai Trò (Actors & RBAC)

Hệ thống hỗ trợ mô hình **Multi-Company (Công ty vận hành đội xe + Nhiều công ty khách thuê / Các phòng ban nội bộ)**:

| Vai trò (`Role`) | Nền tảng sử dụng | Mô tả & Phạm vi quyền hạn |
|---|---|---|
| **`SUPER_ADMIN`** (Quản trị hệ thống) | Web Nuxt | Toàn quyền cấu hình hệ thống, quản lý danh sách Công ty/Khách thuê, Hợp đồng, Master toàn cục, phân quyền tài khoản, báo cáo tổng hợp toàn đội xe. |
| **`DISPATCHER`** (Điều phối viên) | Web Nuxt | Quản lý bảng Điều phối Calendar (tạo lịch đơn/lặp lại, gán xe cố định/dự phòng, xếp khung giờ nối tiếp trên xe dùng chung), giám sát Live Map, xử lý Cảnh báo (`Alerts`), chat hỗ trợ Tài xế & Khách hàng, duyệt chấm công/OT/chi phí. |
| **`COMPANY_ADMIN`** (Quản lý phía Công ty khách thuê / Trưởng phòng HCNS) | Web Nuxt | Xem bảng lịch xe & bản đồ trực tuyến của riêng công ty mình, đăng ký lịch xe cho Giám đốc/Nhân viên/Khách VIP của công ty, duyệt OT & xem báo cáo tổng Km/chi phí hàng tháng của đơn vị mình. |
| **`DRIVER`** (Lái xe) | Flutter Driver App | Đăng nhập (Mật khẩu / Vân tay / FaceID), Check-in/out ca làm việc (GPS + Selfie + Odometer), nhận lịch điều phối, cập nhật trạng thái chuyến đi, phát GPS realtime, ghi nhận Km & chi phí xăng/cầu đường, nhận cảnh báo, chat đa ngôn ngữ với khách & điều phối. |
| **`PASSENGER`** (Khách hàng / Hành khách) | Flutter Customer App | Đăng nhập (Mật khẩu / Vân tay / FaceID), xem lịch đón, đặt chuyến mới / đăng ký khung giờ trống trên xe dùng chung (`8h-9h`, `9h-10h`...) / đặt xe đón khách ngoài, theo dõi xe trực tiếp trên Map + xem tổng Km xe chạy trong ngày, bật/tắt **Chế độ Đỗ chờ (`Parked Watch`)**, duyệt giờ làm/OT của tài xế (nếu được cấp quyền như Giám đốc), chat đa ngôn ngữ với tài xế. |

---

## 2. Đặc Tả Phân Loại Đặc Thù (Core Domain Classifications)

### 2.1. Phân loại Xe (`Vehicle Category` & Gắn kết Lái xe)

1. **`FIXED` (Xe cố định):**
   - Được gắn mặc định với **1 Lái xe cố định (`fixed_driver_id`)** (ràng buộc `1-1` đối với xe đang hoạt động).
   - Thường phục vụ chuyên biệt cho 1 Giám đốc/Chuyên gia hoặc 1 hợp đồng thuê dài hạn theo tháng.
   - Khi tạo lịch điều phối cho xe `FIXED`, hệ thống **tự động điền sẵn lái xe cố định** tương ứng.
2. **`BACKUP` (Xe dự phòng / Spare):**
   - Sẵn sàng tại bãi công ty để thay thế tức thì khi xe `FIXED` vào xưởng bảo dưỡng, đăng kiểm, gặp sự cố hoặc khi phát sinh nhu cầu đột xuất (tiếp khách VIP sân bay).
   - Có thể gắn lái xe dự phòng thường trực hoặc gán linh hoạt theo ca.
3. **`POOL` (Xe dùng chung theo khung giờ cho nhiều nhân viên):**
   - Một xe được phân bổ cho nhiều nhân viên / một phòng ban đăng ký sử dụng luân phiên theo từng khung giờ trong ngày (mỗi thời điểm 1 người sử dụng: VD `A: 08:00–09:00`, `B: 09:00–10:00`, `C: 10:00–11:00`).
4. **`OUTSOURCED` (Xe thuê ngoài liên kết):**
   - Mở rộng khi nhu cầu tăng đột biến vượt quá số xe sở hữu của công ty (vẫn theo dõi được lịch điều phối, tài xế và chi phí trên cùng 1 màn hình).

**Trạng thái vận hành xe (`Vehicle Operational Status`):**
- `AVAILABLE` (Sẵn sàng) • `ON_TRIP` (Đang chạy chuyến) • `PARKED_WATCH` (Đang đỗ chờ có giám sát chống di chuyển trái phép) • `MAINTENANCE` (Đang bảo dưỡng/sửa chữa) • `INACTIVE` (Ngưng hoạt động).

---

### 2.2. Phân loại Khách hàng / Hành khách (`Customer Tier`)

1. **`EXECUTIVE_DEDICATED` (Giám đốc / Chuyên gia — 1 mình 1 xe định kỳ):**
   - Gắn ưu tiên với 1 cặp `Xe FIXED + Tài xế cố định`.
   - Lịch trình mặc định lặp lại định kỳ (VD: Thứ 2 – Thứ 6 đón tại nhà riêng Ciputra/Thảo Điền 07:30 -> Nhà máy 08:30; chiều 17:30 về; cuối tuần đi đánh Golf theo yêu cầu).
   - Có quyền bật **Parked Watch Mode** khi xe đỗ chờ ngoài nhà hàng/sân golf và quyền **Duyệt chấm công/OT 1 chạm** ngay trên App Khách hàng.
2. **`INTERNAL_STAFF` (Nhân viên công ty — Đặt chuyến công tác cá nhân):**
   - Đặt xe đi gặp khách hàng, cơ quan nhà nước, công tác liên tỉnh.
   - Hệ thống gán xe `POOL` hoặc xe `BACKUP` đang trống lịch.
3. **`SHARED_POOL` (Nhiều nhân viên đăng ký dùng chung 1 xe theo khung giờ nối tiếp):**
   - Nhiều nhân viên được gán quyền cùng khai thác 1 xe (`vehicle_shared_members` hoặc nhóm xe `POOL`), nhưng **tại mỗi thời điểm xe chỉ phục vụ duy nhất 1 người/lịch trình**.
   - Ví dụ thực tế: 3 nhân viên A, B, C cùng được sắp dùng chung Xe `30H-777.55`:
     - Nhân viên **A** đi từ **`08:00 → 09:00`**
     - Nhân viên **B** đi từ **`09:00 → 10:00`**
     - Nhân viên **C** đi từ **`10:00 → 11:00`**
   - Khi mở App Khách hàng hoặc Web Calendar, các nhân viên trong nhóm nhìn thấy rõ các khung giờ đã có người đặt trên xe đó để chủ động đăng ký vào khung giờ trống tiếp theo; hệ thống kiểm soát chặt chẽ chống đặt chồng giờ (`Conflict Lock`) và nhắc tài xế điểm trả của người trước / điểm đón của người kế tiếp.
4. **`EXTERNAL_GUEST` (Khách ngoài / Tiếp khách hàng đối tác):**
   - Dành cho trường hợp đón tiễn đối tác/khách VIP tại sân bay Nội Bài/Tân Sơn Nhất, khách sang thăm nhà máy hoặc khách ngoài thuê xe trọn gói.
   - Lưu đầy đủ: `guest_name`, `guest_company`, `guest_phone`, `flight_code` (mã chuyến bay để canh giờ hạ cánh), `welcome_sign_text` (nội dung bảng tên đón khách tại sảnh sân bay), và `host_user_id` (người phụ trách trong công ty nhận thông báo song song).

---

## 3. Danh Mục Master Data Cần Thiết (Master Management)

Hệ thống Web Nuxt cung cấp đầy đủ giao diện tìm kiếm, lọc, thêm/sửa/vô hiệu hóa cho **7 phân hệ Master**:

1. **Master Công ty & Phòng ban (`Companies & Departments`):**
   - Phân biệt `INTERNAL` (Nội bộ tập đoàn) và `RENTAL_CLIENT` (Khách hàng doanh nghiệp thuê xe), mã số thuế, địa chỉ, ngôn ngữ mặc định (`vi`/`en`/`ja`), hạn mức Km hợp đồng/tháng, đơn giá vượt Km & đơn giá OT.
2. **Master Xe (`Vehicles Master`):**
   - Mã xe (`CAR-0001`), Biển số (`30K-888.99`), Hãng/Dòng xe (`Toyota Camry 2.5Q`, `Toyota Alphard`, `Ford Transit`), Màu sắc, Số ghế, Phân loại (`FIXED`, `BACKUP`, `POOL`, `OUTSOURCED`), **Lái xe cố định (`fixed_driver_id`)**, Công ty được phân bổ, Số Odometer hiện tại (`current_odometer_km`), Định mức nhiên liệu (`L/100km`), Hạn đăng kiểm, Hạn bảo hiểm, Mốc Km bảo dưỡng tiếp theo.
3. **Master Lái xe (`Drivers Master`):**
   - Mã nhân viên, Họ tên, SĐT, Email, Ngôn ngữ giao tiếp (`vi`/`en`/`ja`), Hạng bằng lái (`B2`, `D`, `E`), Ngày hết hạn bằng lái, Loại hình (`FULL_TIME`, `SPARE_DRIVER`), Điểm an toàn (`safety_score`), Xe cố định đang phụ trách.
4. **Master Khách hàng / Hành khách (`Customers / Passengers Master`):**
   - Mã KH, Họ tên, Công ty, Phòng ban, Phân nhóm (`EXECUTIVE_DEDICATED`, `INTERNAL_STAFF`, `SHARED_POOL`, `EXTERNAL_GUEST`), Xe cố định (nếu là Giám đốc) hoặc Xe dùng chung được phân bổ (nếu thuộc nhóm `SHARED_POOL`), Địa chỉ mặc định, Quyền tự duyệt OT.
5. **Master Địa điểm & Vùng an toàn (`Saved Locations & Geofences`):**
   - Văn phòng trụ sở, Nhà máy KCN, Sân bay, Khách sạn đối tác, Nhà riêng chuyên gia (tọa độ `lat`, `lng`, bán kính `radius_m` phục vụ tự động phát hiện tài xế "Đã tới điểm đón").
6. **Master Lịch làm việc & Ngày lễ (`Work Schedules & Holidays`):**
   - Khung giờ chuẩn theo thứ (VD: `08:00 - 17:00`), hệ số OT ngày thường / cuối tuần / ngày lễ (`OT1 = 1.5x`, `OT2 = 2.0x`, `OT3 = 3.0x`), danh sách Ngày nghỉ lễ Việt Nam & lịch nghỉ riêng của doanh nghiệp Nhật (Obon, Golden Week, Tết Nguyên Đán) để bộ lặp lịch tự động bỏ qua.
7. **Master Chi phí & Cảnh báo (`Expense Types & Alert Rules`):**
   - Ngưỡng cảnh báo tốc độ (VD: `> 90 km/h` nội đô / `> 120 km/h` cao tốc), ngưỡng cảnh báo di chuyển khi Đỗ chờ (`> 50m`), ngưỡng lệch Km GPS vs Odometer (`> 8%`).

---

## 4. Đặc Tả Các Chức Năng Chính & Quy Tắc Nghiệp Vụ (`Business Rules`)

### 4.1. Xác thực, Bảo mật & Sinh trắc học (`Authentication & Security`)
- **`BR-AUTH-01` (Đăng nhập đa phương thức):** Hỗ trợ đăng nhập bằng Email/Số điện thoại + Mật khẩu (băm `Argon2id`). Cấp cặp `access_token` (JWT ngắn hạn) + `refresh_token` (lưu phiên trong DB có thể thu hồi từ xa khi tài xế nghỉ việc).
- **`BR-AUTH-02` (Quên & Đặt lại mật khẩu):** Màn hình `Forgot Password` sinh mã khôi phục 6 số / Token có hiệu lực 15 phút, gửi qua SMTP (tích hợp Mailpit khi dev / SMTP doanh nghiệp khi prod). Màn hình `Reset Password` kiểm tra độ mạnh mật khẩu và thu hồi toàn bộ phiên cũ.
- **`BR-AUTH-03` (Vân tay / FaceID trên Flutter):** Sau lần đăng nhập đầu tiên thành công trên thiết bị di động, người dùng bật "Đăng nhập bằng Sinh trắc học (Vân tay / FaceID)". App đăng ký `device_biometric_token` gắn với `device_id`, lưu trong vùng phần cứng an toàn (`Keychain` / `Keystore`) và chỉ giải khóa khi `local_auth` xác thực sinh trắc học thành công trên máy.

### 4.2. Bảng Điều phối Google Calendar & Lịch Lặp Lại (`Dispatch Calendar & Recurrence`)
- **`BR-DISP-01` (4 chế độ hiển thị chuẩn Google Calendar):**
  - **Day View (Theo ngày):** Cột giờ từ `05:00` – `23:00` để điều phối chi tiết từng khung 15/30 phút.
  - **Week View (Theo tuần):** Nhìn toàn cảnh 7 ngày với các thẻ chuyến đi mã màu trực quan.
  - **Month View (Theo tháng):** Tổng quan mật độ chuyến đi và lịch lặp định kỳ trong tháng.
  - **Vehicle-Driver Timeline View (Theo tài nguyên Xe/Lái xe):** Mỗi hàng là `1 Xe + Tài xế cố định`, hiển thị rõ khoảng trống thời gian trong ngày để gán chuyến mới chỉ bằng 1 cú click!
- **`BR-DISP-02` (Thiết lập Lặp lại - Recurrence Engine):**
  - Cho phép chọn: `NONE` (Chuyến đơn), `DAILY` (Hàng ngày), `WEEKDAYS` (Thứ 2 – Thứ 6), `WEEKLY` (Chọn các thứ cụ thể như T2, T4, T6), `MONTHLY`.
  - Tùy chọn `skip_holidays = true`: tự động không sinh chuyến vào ngày nghỉ lễ đã khai báo trong Master Ngày lễ.
  - Mọi chuyến con sinh ra cùng chia sẻ `recurrence_group_id`, cho phép **sửa/hủy riêng 1 ngày** (VD: thứ Tư tuần này Giám đốc đi công tác nước ngoài) hoặc **cập nhật từ ngày này trở về sau**.
- **`BR-DISP-03` (Kiểm tra Xung đột Khung giờ Tuyệt đối - Strict Time-Slot Exclusivity):**
  - Mọi xe và lái xe tại một thời điểm chỉ phục vụ **1 chuyến đi duy nhất**. Hệ thống chặn tuyệt đối mọi lịch giao nhau (`new_start < existing_end && new_end > existing_start`), nhưng **cho phép nối tiếp sát giờ (`new_start == existing_end`, VD: `08:00–09:00` rồi `09:00–10:00` rồi `10:00–11:00`)** để tối ưu công suất khai thác xe dùng chung `SHARED_POOL`! Khi bị trùng giờ, API trả về danh sách khung giờ trống kế tiếp của xe đó hoặc gợi ý Xe dự phòng `BACKUP`.
- **`BR-DISP-04` (Đổi nhanh Xe dự phòng / Lái xe dự phòng):**
  - Khi xe `FIXED` chuyển trạng thái `MAINTENANCE` hoặc tài xế báo nghỉ phép, hệ thống lọc danh sách các xe `BACKUP` / tài xế dự phòng đang rảnh trong đúng khung giờ đó để Điều phối viên bấm **1 chạm đổi xe/tài xế**, đồng thời bắn thông báo Push/Alert tự động cho Khách hàng ("Hôm nay xe 30K-888.99 bảo dưỡng định kỳ, xe dự phòng 30K-999.66 và tài xế Minh sẽ phục vụ Quý khách").

### 4.3. Theo dõi Vị trí, Quãng đường Km trong ngày & Cảnh báo thông minh (`Fleet, Km & Alerts`)
- **`BR-FLEET-01` (Tính toán & Minh bạch số Km trong ngày):**
  - Mỗi xe có bảng tổng hợp ngày `vehicle_daily_metrics`: ghi nhận `odometer_start_km`, `odometer_end_km`, `odometer_driven_km`, `gps_driven_km`, `trip_count`, `driving_minutes`.
  - Trên **Customer App**, khách hàng nhìn thấy ngay: Vị trí xe hiện tại trên bản đồ, tốc độ, trạng thái (`Đang di chuyển đón khách` / `Đang đỗ chờ` / `Hoàn thành`), và **Tổng số Km xe đã đi hôm nay** kèm danh sách từng chặng giờ đi – giờ đến!
- **`BR-FLEET-02` (Cảnh báo Chế độ Đỗ chờ - `Parked Watch Mode`):**
  - Khi khách xuống xe vào họp/ăn tối, khách bấm nút **"Bật Giám sát Đỗ chờ" (`Parked Watch`)** trên App. Hệ thống khóa tọa độ neo `(anchor_lat, anchor_lng)`. Nếu GPS xe dịch chuyển `> 50m` khi chưa tắt chế độ này, hệ thống lập tức phát cảnh báo đỏ `PARKED_MOVEMENT` tới cả Khách hàng và Điều phối viên!
- **`BR-FLEET-03` (Cảnh báo Sử dụng xe ngoài giờ - `Off-Duty Movement`):**
  - Nếu xe di chuyển khi tài xế đã `Check-out` kết thúc ca và không có lịch điều phối hợp lệ, hệ thống tự động tạo Alert `OFF_DUTY_MOVEMENT`.

### 4.4. Chat Trao đổi Đa Ngôn Ngữ (`Multilingual Real-time Chat`)
- **`BR-CHAT-01`:** Tự động mở phòng chat riêng biệt theo từng chuyến đi / từng khách hàng (`Khách A <-> Tài xế` cho ca `08:00–09:00`, `Khách B <-> Tài xế` cho ca `09:00–10:00`, `Giám đốc <-> Tài xế riêng`) đảm bảo tính riêng tư lịch trình cho từng người dùng xe.
- **`BR-CHAT-02`:** Mỗi tin nhắn lưu `original_text`, `original_lang` và bản dịch tự động sang `translations: { vi, en, ja }`. Người dùng Nhật đọc giao diện tiếng Nhật sẽ thấy câu tiếng Nhật ở dòng chính và câu tiếng Việt gốc của tài xế ở dòng phụ bên dưới (và ngược lại!). Hỗ trợ tin nhắn mẫu 1 chạm (Quick Phrases) an toàn khi tài xế đang chuẩn bị lăn bánh.

---

## 5. Tiêu Chuẩn Thiết Kế Giao Diện Thân Thiện Người Dùng Việt – Nhật (`VN-JP UX Principles`)

1. **Ngôn ngữ thị giác tinh gọn, độ tin cậy cao (Japanese Enterprise Precision + Modern Vietnamese Speed):**
   - Nền sáng sạch (`#F8FAFC` / `#FFFFFF`), màu chủ đạo **Deep Royal Blue (`#1D4ED8` / `#0F172A`)** tạo cảm giác an toàn - chuyên nghiệp của ngành vận tải doanh nghiệp Nhật, kết hợp màu nhấn hành động rõ ràng (`Emerald #10B981` cho Sẵn sàng/Hoạt động, `Amber #F59E0B` cho Dự phòng/Đỗ chờ, `Rose #EF4444` cho Cảnh báo/Xung đột, `Violet #7C3AED` cho Xe ghép Carpool).
   - Bộ font hỗ trợ hiển thị hoàn hảo dấu tiếng Việt và chữ Kanji/Kana tiếng Nhật: **`Inter` / `Be Vietnam Pro` + `Noto Sans JP`**.
2. **Nguyên tắc "3 giây nắm bắt tình hình" trên Mobile:**
   - **Driver App:** Nút bấm lớn (`min-height: 52px`), tương phản cao để tài xế nhìn rõ ngoài trời nắng, luồng thao tác tuyến tính 1 nút chính theo ngữ cảnh (`Bắt đầu ca` -> `Xuất phát đón khách` -> `Đã tới điểm đón` -> `Khách đã lên xe` -> `Hoàn thành chuyến`).
   - **Customer App:** Mở app thấy ngay **Thẻ Chuyến Đi Tiếp Theo + Bản đồ vị trí xe trực tiếp + Nút Chat/Gọi tài xế + Số Km hôm nay** ngay trên màn hình chính mà không phải bấm qua nhiều tầng menu như bản cũ của DriveZ!
