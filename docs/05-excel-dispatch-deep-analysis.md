# VnDriveZ — Phân Tích Chuyên Sâu File Điều Phối Thực Tế (`サンプルシート.xlsx`) & Đặc Tả Chuyển Đổi Số Từ Excel Sang Hệ Thống

> **Tài liệu tham chiếu gốc:** [Copy of サンプルシート.xlsx](file:///home/dungdao/Documents/development_ai/VnDriveZ/docs/Copy%20of%20%E3%82%B5%E3%83%B3%E3%83%97%E3%83%AB%E3%82%B7%E3%83%BC%E3%83%88.xlsx)  
> **Quy mô dữ liệu thực tế trong file:** 1 Sheet tổng hợp (`シート1`) gồm **498 dòng × 38 cột (`A` → `AL`)**, **854 vùng gộp ô (`Merged Cells`)**, **779 chuỗi văn bản đặc thù** và đặc biệt là **622 Ghi chú ẩn (`Excel Cell Comments` nặng 187 KB)** chứa toàn bộ email đặt xe của Sales, lịch trình đa chặng, tin nhắn Zalo và ghi chú sự cố của Điều hành (`ĐH`).

---

## 1. Giải Phẫu Cấu Trúc Vật Lý Của File Excel Hiện Tại

Người điều phối hiện đang vận hành một **"Siêu Ma Trận 30 Ngày Kép"** trên duy nhất 1 tab Excel để nhìn toàn cảnh đội xe hơn 70 đầu xe (từ Sedan 5 chỗ, MPV/SUV 7 chỗ, Limousine/Hiace 10–16 chỗ đến xe khách 29–34 chỗ) và hơn 60 tài xế tại 2 khu vực **Hà Nội** & **Hải Phòng**:

### 1.1. Bố cục Cột (`Columns A → AL`)
| Vùng cột | Nội dung trong Excel | Mục đích thực tế của Điều phối viên | Hạn chế kỹ thuật trên Excel |
|---|---|---|---|
| **Cột `A`** | Loại xe (`Innova`, `Camry`, `Transit VIP(10)`, `SAMCO`, `THACO 34 chỗ`) hoặc Ghi chú ràng buộc của Tài xế (`Spot only`, `Back up Canon (QV,TS)`, `Mr Hieu inf. to study at night...`) | Nhìn nhanh chủng loại xe hoặc phạm vi chuyên trách/giờ bận của lái xe. | Trộn lẫn dữ liệu danh mục (Model xe) với ghi chú tự do không có cấu trúc. |
| **Cột `B`** | Ở khu đầu ghi **Năm sản xuất (`2020`, `2025`, `2026`)**, ở khu xe tháng lại ghi **Số chỗ (`5`, `7`, `10`, `16`)**! | Khách Nhật rất quan trọng đời xe mới (VIP) và số ghế thực tế. | **Không nhất quán kiểu dữ liệu**: cùng cột B lúc là Năm SX, lúc là Số ghế! |
| **Cột `C` & `D`** | Đầu biển số (`29H`, `29LD`, `29K`, `30G`) + Đuôi biển số (`967.35`, `320.00`); ở khu Lái xe thì ghi **Họ tên + Hạng bằng (`Nguyễn Hữu Quang (D)`, `Đào Văn Quyền (E)`)**; ở khu xe tuyến `JS` thì ghi **Mã tuyến + Tên TX (`A (K Q Ngọc_E)`)**. | Định danh thực thể (Xe hoặc Tài xế). | Tách biển số làm 2 cột khiến tìm kiếm bị đứt đoạn; đổi biển số mới phải ghi chú biển cũ vào Comment (`C299: Biển cũ 29LD-016.16`). |
| **Cột `E` → `AH`** | **30 ngày trong tháng (`1` → `30`)** kèm thứ (`Sun`, `Mon`, `Tue`...). | Lưới lịch điều phối theo từng ngày trong tháng. | **Mỗi ngày chỉ có 1 cột duy nhất**: không thể biểu diễn trực quan trục giờ (`08:00–09:00`, `09:00–10:00`, `10:00–11:00`) mà phải gõ nhồi dấu `+` và nhét giờ vào Comment! |
| **Cột `AI` → `AL`** | Lặp lại lần 2 **Biển số xe / Tên Lái xe + Số điện thoại** ở mép phải cuối bảng. | Khi kéo thanh cuộn ngang sang ngày `20–30`, cột `A..D` bị trôi hoặc che khuất nên phải copy cột định danh sang tận cột `AI..AJ` để gióng dòng! | Dư thừa thủ công; thêm/bớt xe ở cột C-D nhưng quên sửa cột AI-AJ là lệch dòng ngay lập tức (thực tế tại `R090..R104`, biển số cột C-D và cột AI-AJ đã bị lệch khác nhau!). |

### 1.2. Cấu trúc "2 Dòng Gộp Ô" (`2-Row Pair Pattern`) & Nỗi Đau Nhập Tay 2 Lần (`Double-Entry`)
Mỗi chiếc Xe và mỗi Lái xe đều chiếm **2 dòng liên tiếp** (gộp ô cột `A..D`):
- **Tại Bảng XE (Dòng `3 → 129`):**
  - **Dòng trên (lẻ):** Tên Khách hàng / Mã Hợp đồng-Booking (`1532`, `JAPAN FOUNDATION - 1560`, `Canon 1446`) hoặc Mã xe mà chiếc xe này đi chạy thay (`BU 371.74 (m)`) hoặc Trạng thái kỹ thuật (`Repair`, `Nổ máy`).
  - **Dòng dưới (chẵn):** Tên **Lái xe** điều khiển chiếc xe đó trong ngày (`H Quang`, `Ph. Đ. Trung`, `Sơn B`).
- **Tại Bảng LÁI XE (Dòng `137 → 248`):**
  - **Dòng trên (lẻ):** Lặp lại Tên Khách hàng / Mã Booking / Đi thay tài xế nào (`BU Tuấn (m)`, `On Leave`).
  - **Dòng dưới (chẵn):** Lặp lại **Đuôi biển số xe** mà tài xế đó cầm lái (`320.00`, `980.47`).

> **Điểm nghẽn nghiêm trọng nhất:** Điều phối viên phải **nhập tay 2 lần ở 2 vùng cách nhau hơn 130 dòng** cho mọi sự thay đổi! Nếu đổi tài xế ở dòng Xe (dòng 8) mà quên cuộn xuống dòng Tài xế (dòng 138) cập nhật, dữ liệu lập tức mâu thuẫn, dễ dẫn tới **1 tài xế bị phân lái 2 xe cùng lúc** hoặc **xe có lịch chạy nhưng tài xế tưởng mình được nghỉ**.

---

## 2. Giải Mã 10 Phân Khu Nghiệp Vụ Đặc Thù Trong File Excel

Phân tích toàn bộ 498 dòng cho thấy hoạt động thực tế của công ty phức tạp và tinh vi hơn rất nhiều so với website giới thiệu `drive-z.co/ja/`:

| Phân khu | Dòng trong Excel | Bản chất nghiệp vụ thực tế | Bài toán Hệ thống VnDriveZ cần giải quyết |
|---|---|---|---|
| **1. Đội xe `Office / Not fix` (Xe Dự phòng & Chạy lẻ Spot)** | `Row 3 – 36` | 15 xe cơ động tại Hà Nội không gắn chết vào 1 hợp đồng tháng cố định: vừa chạy đơn thuê chuyến lẻ (`Spot` theo mã HĐ `1532`, `1560`...), vừa đi **thay thế dự phòng (`BU`)** khi xe tháng hỏng/đăng kiểm, vừa phục vụ Ban giám đốc nội bộ (`Mr. Ohno`, `Ms. Iwa`, `Training`). | Phân loại xe `BACKUP` / `POOL` linh hoạt; hỗ trợ chuyển đổi trạng thái xe sang hợp đồng dài hạn từ một mốc ngày (`E17: SMBC --> monthly`). |
| **2. Xe Hợp đồng Tháng nhưng Khách báo nghỉ (`Monthly customer not using car`)** | `Row 37 – 50` | Ví dụ xe `30F-810.56` & `29H-966.14`: Khách ký thuê nguyên tháng nhưng chuyên gia Nhật bay về nước 1–2 tuần hoặc chỉ dùng thứ Hai (`Comment D41: Use Jul 20, Not in use Jul 21~Aug 9`). **Điều hành tận dụng ngay những ngày khách tháng không dùng để điều xe này đi chạy khách lẻ `Mizuho`, `Panasonic` hoặc chạy `BU`!** | **Tính năng cực đắt giá cần có:** Trên lịch Xe cố định (`FIXED`), cho phép đánh dấu **"Khách báo không dùng xe (`Customer Released Window`)"** -> Xe tự động hiển thị trạng thái **"Tạm rảnh có thể mượn chạy Spot/Backup"** trong đúng những ngày đó mà không làm mất hợp đồng gốc! |
| **3. Lịch Bảo dưỡng / Đăng kiểm của Xe Tháng (`Monthly Cars brought to repair, registry...`)** | `Row 52 – 57` | Theo dõi ngày nào phải rút xe hợp đồng tháng (`371.74`, `133.73`, `597.74`) về đi `Repair` (Sửa chữa), `Registry` (Đăng kiểm), `Clean` (Dọn rửa), `Repaint` (Sơn gò) để điều xe dự phòng thế chỗ. | Gắn trực tiếp **Lịch Bảo dưỡng / Đăng kiểm (`Maintenance & Registry Block`)** lên Timeline của xe cố định -> Hệ thống tự động khóa xe chính và bật popup yêu cầu gán **Xe dự phòng (`BU`)**! |
| **4. Xe Tháng trưng dụng Cuối tuần / Ngoài giờ (`Monthly cars used on weekends...`)** | `Row 58 – 129` | ~35 xe hợp đồng tháng (T2–T6 chạy cố định cho khách tháng nên bảng để trống cho đỡ rối; T7–CN khách nghỉ hoặc phát sinh đoàn khách mới gán thêm). | Trên Calendar có bộ lọc **"Ẩn/Hiện các ca cố định lặp lại hàng ngày"** để điều phối dễ nhìn các khoảng trống cuối tuần của đội xe tháng. |
| **5. Hàng đợi Hợp đồng chưa xếp được xe & lái (`Contract not yet arrange`)** | `Row 130 – 134` | Danh sách các đơn đặt xe từ bộ phận Sales gửi sang nhưng Điều hành chưa chốt được xe/tài xế. | Xây dựng cột **"Hàng chờ Chưa Điều Phối (`Unassigned Booking Queue`)"** nằm ngay cạnh lịch Calendar để kéo-thả vào xe trống! |
| **6. Ma trận Lái xe Cơ động (`Spot & Backup Drivers`)** | `Row 135 – 180` | ~22 tài xế dự phòng & chạy lẻ, kèm hạng bằng `(B2, C, D, D2, E, BAT)` và ghi chú ràng buộc riêng từng người. | Hồ sơ tài xế lưu rõ **Hạng bằng** (chặn xếp tài xế bằng `B2` lái xe 16–34 chỗ yêu cầu bằng `D/E`!), **Khung giờ bận cá nhân** và **Danh sách hạn chế khách hàng**. |
| **7. Ma trận Lái xe Cố định & Danh sách Nghỉ phép/Ốm** | `Row 181 – 250` | ~32 tài xế gắn xe tháng; theo dõi ngày nghỉ định kỳ (`Monthly Off`), nghỉ phép/cưới/ốm (`Row 249: Drivers on leave, ill... not yet arrange`). | Quản lý **Đơn xin nghỉ phép của Tài xế** liên kết thẳng với Lịch Điều Phối: khi duyệt cho tài xế nghỉ, mọi chuyến của tài xế đó trong kỳ nghỉ tự động chuyển sang cảnh báo cần gán **Tài xế dự phòng (`BU Driver`)**! |
| **8. Phân đội Khu vực Hải Phòng (`HAI PHONG TEAM`)** | `Row 253 – 270` | Quản lý riêng đội xe & lái xe thường trú tại Hải Phòng (chuyên chạy Fujifilm `FJF`, `TOHO GAS`, đón/tiễn sân bay Nội Bài ↔ `AVANI Hai Phong` 2–3 chuyến/ngày/xe). | Hỗ trợ **Phân vùng Chi nhánh / Đội xe (`Branch / Team`: Hà Nội, Hải Phòng, Bắc Ninh...)** để phân quyền điều phối vùng và hỗ trợ mượn xe liên vùng khi quá tải (`Comment X233: Lên sân bay đợi dự phòng trường hợp xe HP ko kịp cuốc 20:50`). |
| **9. Đội xe Tuyến & Trường học 16–34 chỗ (`Cars of JS`)** | `Row 274 – 320` | ~23 xe lớn (`SAMCO`, `COUNTY 29c`, `FUSO 29c`, `THACO 34c`) có mã tuyến cố định `A..V` đưa đón học sinh sáng & chiều; **khung giờ trưa (`11:50–16:50`) và cuối tuần** được tận dụng nhận thêm khách đoàn/sự kiện/ngoại khóa! | Minh chứng điển hình của **Điều phối theo Khung Giờ trong ngày (`Time-Slotted Dispatch`)**: cùng 1 xe nhưng `06:30–08:30` chạy Tuyến A cố định, `11:50–16:50` chạy khách đoàn Mỹ Đình, `17:00–18:30` quay về chạy Tuyến A chiều! |
| **10. Chú giải Trạng thái Màu & Quy tắc Báo khách `(m)`** | `Row 135–136` & `Row 323–326` | Bộ quy tắc sống còn giúp nhiều điều phối viên nhìn vào bảng biết ngay đơn nào mới giữ chỗ, đơn nào thiếu thông tin, đơn nào đã chốt và đã báo khách. | Chuẩn hóa thành **State Machine 5 trạng thái có kiểm tra điều kiện tự động** (chi tiết tại Mục 3 bên dưới). |

---

## 3. Giải Mã Toàn Bộ "Ngôn Ngữ Ngầm" (Ký Hiệu & Mã Màu) Đang Dùng Trong Excel

Qua thống kê tự động toàn bộ `シート1`, đây là bảng giải mã chính xác 100% các ký hiệu nghiệp vụ mà đội Điều hành đang gõ tay hàng ngày:

| Ký hiệu / Màu trong Excel | Tần suất xuất hiện | Ý nghĩa thực tế trong vận hành | Tự động hóa trên VnDriveZ |
|---|---|---|---|
| 🟧 **Màu Cam (`#FF9900` / `#F4B084`)** | **87+ ô** | **`Keep xe chưa fix lịch trình`**: Sales nhắn *"Vui lòng keep xe 320.00 cho DNP ngày 4-5/11, lịch trình báo sau"*. Xe đã bị phong tỏa tạm nhưng chưa có giờ/điểm đón. | Trạng thái chuyến **`TENTATIVE_HOLD` (Giữ chỗ tạm)**: Khóa khung giờ trên Calendar với viền nét đứt màu cam, tự động nhắc Sales bổ sung lịch trình trước 24h! |
| 🟨 **Màu Vàng (`#FFFF00`)** | **167 ô** | **`Đã fix lịch trình nhưng CHƯA ĐỦ thông tin (giờ đón, điểm đón, SĐT khách)`** hoặc lịch nội bộ (`Office`, `Training`, `Duty`, `Nổ máy`). | Trạng thái **`CONFIRMED_MISSING_INFO` (Chờ đủ thông tin)**: Hệ thống tự kiểm tra nếu thiếu `pickup_time` / `pickup_address` / `customer_phone` hoặc `driver_id` thì tự động tô Vàng, không cho chuyển Xanh! |
| 🟩 **Màu Xanh lá (`#92D050` / `#6AA84F`)** | **1.839 ô** | **`Đã đủ thông tin: giờ đón, điểm đón, SĐT khách, lái xe`** — Sẵn sàng thực hiện. (Màu xanh đậm `#6AA84F` dùng đánh dấu các đoàn xe lớn/đối tác lữ hành). | Trạng thái **`READY_DISPATCHED` (Đã điều phối đủ TT)**: Tự động chuyển Xanh khi đủ 4 trường bắt buộc và đẩy lịch ngay sang App của Lái xe & Khách hàng! |
| 🟥 **Màu Đỏ (`#FF0000`)** | **258 ô** | **Cảnh báo Đỏ**: (1) Xe nằm xưởng `Repair` / đi `Registry` / `Repaint`, (2) Tài xế `On Leave`, hoặc (3) **Có đơn khách nhưng CHƯA XẾP ĐƯỢC XE/LÁI (`AF303: STW ko xếp đc lx`, `?`)**! | Tách bạch rõ 2 loại khối Đỏ: **`VEHICLE_MAINTENANCE` / `DRIVER_LEAVE`** (Khóa tài nguyên) và **`UNASSIGNED_URGENT`** (Đơn khẩn thiếu xe/tài xế nhấp nháy cảnh báo). |
| **`BU <Biển số / Tên TX>`** | **128 ô** | **`Back Up` (Chạy thay thế dự phòng)**: VD `BU 371.74` = Xe này hôm nay đi chạy thay cho xe cố định `371.74`; `BU Tuấn` = Tài xế này hôm nay đi lái thay cho tài xế `Tuấn` nghỉ phép. | Thao tác **1-Click Swap Backup** lưu liên kết 2 chiều (`replaced_vehicle_id`, `replaced_driver_id`), hiển thị nhãn `BU → 371.74` tự động ở cả chiều Xe và chiều Lái xe! |
| **`(m)` / `(M)` / `(m + sms)`** | **124 ô** | **Đã gửi Email / SMS báo khách** (`Row 135: When you send E-mail to customer, you must enter the letter "M"`). Cực kỳ quan trọng khi đổi xe `BU` hoặc đổi tài xế. | **Tự động hóa 100%**: Ngay khi Điều phối bấm chốt/đổi xe, hệ thống tự động gửi Email + Push App + Chat đa ngôn ngữ cho khách và tự bật huy hiệu `✉️ Notified` (có timestamp & người gửi), không bao giờ sợ quên! |
| **Dấu `+` trong 1 ô** (VD: `Mr Ohno + Ms Iwa + training`, `1516 + 1594`, `320.00 + 382.06`) | **67 ô** | **Nhiều ca/chuyến nối tiếp nhau trong cùng 1 ngày** trên cùng 1 xe (VD: sáng 8-9h đi khách A, 9-10h đi khách B, chiều đi khách C; hoặc 1 tài xế sáng lái xe này, tối lái xe kia). | Hiển thị thành **các khối khung giờ tách biệt nối tiếp nhau** trên lưới giờ Google Calendar / Vehicle Timeline (`08:00–09:00`, `09:00–10:00`, `14:00–17:00`)! |
| **`Nổ máy`** (VD: `I5`, `M5`, `T5`, `O19`) | **6+ ô** | Xe dự phòng (`Hiace 29K-098.73`, `097.77`) để bãi nhiều ngày không chạy phải nhắc tài xế văn phòng ra **nổ máy 15–20 phút sạc ắc-quy & kiểm tra kỹ thuật**! | Nghiệp vụ **Checklist Bảo dưỡng Nhẹ tại Bãi (`Depot Idle Check / Warm-up`)**: Hệ thống tự động nhắc nếu xe `BACKUP` đứng im `> 3 ngày` không phát sinh Km! |
| **Số 4 chữ số (`1532`, `1560`, `1633`, `HĐ 1658`)** | Hàng trăm ô | **Mã Booking / Mã Hợp đồng chuyến lẻ** do bộ phận Sales tạo. Có hợp đồng gồm nhiều xe (`1617 xe 1`, `1617 xe 2`, `1570 Car 2`). | Trường **`booking_code` / `contract_no`** chuẩn hóa, hỗ trợ **Đơn Đặt Đoàn Nhiều Xe (`Multi-Vehicle Group Booking`: Xe ①, Xe ②, Xe ③)**! |

---

## 4. 10 "Điểm Nghẽn Thực Tế" Phát Hiện Trực Tiếp Từ 622 Comment Trong File Excel

Đọc sâu nội dung 622 Comment thực tế trong file, chúng ta thấy rõ toàn bộ nỗi vất vả hàng ngày của đội Sales & Điều hành:

1. **Sales chốt đơn nhưng quên báo Điều hành hoặc trôi tin nhắn:**
   - *Bằng chứng trong file (`Comment Z299`):* `"2h sáng chủ nhật tuần này đón tại ngõ Phan Huy Chú... marketing đặt hđ không báo cho đh biết thông tin"`.
   - **Giải pháp VnDriveZ:** Sales nhập đơn trực tiếp trên màn hình **Yêu cầu Đặt xe (`Booking Request`)** -> Đơn nhảy thẳng vào **Hàng chờ Điều phối (`Pending Queue`)** kèm chuông báo realtime cho Điều hành.
2. **Lịch trình nằm tản mát trên Zalo cá nhân, không ai kiểm soát được:**
   - *Bằng chứng (`Comment M3`, `I137`, `F138`):* `"lịch trình đã nhắn lx qua zalo"`. Nếu điều phối viên đó nghỉ ốm, người thay thế mở file Excel ra hoàn toàn không biết xe đang đi đâu, mấy giờ xong!
   - **Giải pháp VnDriveZ:** Toàn bộ lộ trình đa điểm dừng & trao đổi nằm ngay trong **Trip Itinerary + Chat nội bộ gắn theo Chuyến đi**.
3. **Lịch trình đoàn khách Nhật cực kỳ chi tiết nhiều chặng + kèm Link Google Maps từng điểm:**
   - *Bằng chứng (`Comment T139`, `AB139`, `V167`):* Một ngày đi 6–8 điểm liên tiếp (`06:10 Hotel du Parc` → `06:40 Somerset` → `08:00 KCN Quế Võ` → `11:45 Ăn trưa` → `13:00 Tenma VN` → `19:30 Về KS`), kèm link `https://maps.app.goo.gl/...`, mã chuyến bay `VN311 / JL751 / NH898` và giờ hạ cánh `ETA` / cất cánh `ETD`.
   - **Giải pháp VnDriveZ:** Hỗ trợ **Lộ trình Đa Chặng (`Multi-Stop Waypoints`)** trên mỗi chuyến đi; tài xế mở Driver App bấm thẳng nút mở bản đồ từng điểm theo thứ tự thời gian!
4. **Không lượng hóa được thời gian trống giữa 2 ca để biết xe quay đầu có kịp không:**
   - *Bằng chứng (`Comment F235`):* `"21:30 đón Flesta 75 Núi Trúc -> Sân bay Nội Bài T2 -> Roygent Park -> Flesta. Lịch như vậy thì anh Tùng có kịp ko ah?"*; `Comment X233`: `"Lên sân bay đợi để dự phòng trường hợp xe HP ko kịp cuốc 20:50"`.
   - **Giải pháp VnDriveZ:** Trục thời gian Google Calendar + Vị trí GPS thực tế của xe giúp Điều hành nhìn thấy ngay xe đang cách điểm đón tiếp theo bao nhiêu Km và dự kiến mấy giờ kết thúc ca trước!
5. **Khách thay đổi lịch liên tục ("lịch trình báo sau", "update lần 2, lần 3") đè lên nhau trong 1 ô Comment:**
   - *Bằng chứng (`Comment G7`, `AH7`, `P41`):* Một ô Comment chứa 2–3 email nối tiếp nhau bằng dấu `================`, rất dễ đọc nhầm lịch cũ thay vì lịch mới nhất!
   - **Giải pháp VnDriveZ:** Lưu **Lịch sử Phiên bản Lịch trình (`Itinerary Revision History`)**, tài xế luôn nhìn thấy bản cập nhật mới nhất kèm thông báo đẩy *"Lịch trình vừa được cập nhật"*.
6. **Ràng buộc "Ngầm" của từng Tài xế chỉ nằm trong trí nhớ của Điều hành trưởng:**
   - *Bằng chứng:* `Comment C141`: `"ko cử đi canon TL"`, `Row 165`: `"Mr Hieu inf. to study at night from 18:00 on Tue, wed, fri"`, `Comment Y139`: `"*xếp giúp em lái xe biết tiếng anh ạ"`, `Comment Y237`: `"Could you please provide a good driver who speaks English?"`, `Comment Y283`: `"Ms Tuyền (Loa mic)"` (yêu cầu xe có loa mic dẫn đoàn!).
   - **Giải pháp VnDriveZ:** Bộ lọc thông minh khi gán xe/tài xế: lọc theo **Ngoại ngữ tài xế (`EN`/`JA`)**, **Trang bị trên xe (`Loa mic`, `Wifi`, `Ghế VIP`)**, tự động **cảnh báo nếu gán tài xế vào khách hàng bị hạn chế hoặc trùng giờ bận cá nhân**!
7. **Thu hộ Tiền mặt (`Cash Payment`) dễ thất thoát hoặc quên đối soát:**
   - *Bằng chứng (`Comment AA7`, `AB7`, `L7`, `R301`):* `"Payment by Cash 2,600,000 vnd"`, `"VIP CAR 3,000,000 vnd"`, `"K thu"`.
   - **Giải pháp VnDriveZ:** Bổ sung trường **Hình thức thanh toán (`CONTRACT_INVOICE` Công nợ tháng / `CASH_COLLECT_DRIVER` Tài xế thu tiền mặt / `PREPAID` Không thu)** và số tiền cần thu ngay trên màn hình kết thúc chuyến của Driver App!
8. **Đơn Đặt Đoàn Nhiều Xe (`Multi-Car Request`: `2 xe 35c`, `1617 xe 1 + xe 2`, `①Mr.Yamaguchi / ②Mr.Kobayashi`):**
   - **Giải pháp VnDriveZ:** Cho phép 1 Booking của Sales tách ra `N` đầu xe (`Xe 1`, `Xe 2`...) cùng chung mã đoàn để quản lý tập trung và xuất hóa đơn gộp.
9. **Khách Nhật nhắn lịch trực tiếp bằng cả Tiếng Nhật, Tiếng Anh và Tiếng Việt:**
   - *Bằng chứng (`Comment F233`, `G7`, `L137`, `Y237`, `AG237`):* Khách nhắn bằng tiếng Nhật (`10月31日の土曜日に業務でハノイ工科大学などに出かけるため...`, `キープしといて`) hoặc tiếng Anh (`No use Monday, I'm day off`).
   - **Giải pháp VnDriveZ:** App Khách hàng đa ngôn ngữ `VI / EN / JA` để khách Nhật bấm chọn ngày dùng xe / báo nghỉ (`Day Off / Not in use`) hoặc đặt khung giờ trực tiếp trên giao diện tiếng Nhật, hệ thống tự dịch sang tiếng Việt cho Điều phối viên & Tài xế!
10. **Quản lý Đa mục đích sử dụng xe trên cùng 1 hệ thống:**
    - Từ chuyên gia Nhật đi KCN, đón tiễn sân bay theo mã chuyến bay, đánh Golf cuối tuần (xuất phát 04:20–05:00 sáng!), xe tuyến trường học `JS`, đến xe hợp đồng du lịch/cưới hỏi 29–34 chỗ có ăn nghỉ qua đêm (`Comment E305: Lxe ăn ngủ tự túc - có phục vụ`, phụ cấp qua đêm).

---

## 5. Sơ Đồ Luồng Điều Phối Thực Tế Chuyển Đổi Từ Excel Sang Hệ Thống VnDriveZ

```mermaid
flowchart TD
    subgraph Input["1. Nguồn Yêu Cầu Đầu Vào (Thay thế Email/Zalo rời rạc)"]
        S1["Sales tạo Booking Đoàn / Lẻ<br/>(Keep xe Cam hoặc Chốt lịch)"]
        S2["Khách Tháng / Giám đốc trên App<br/>(Đặt lịch cố định hoặc Báo nghỉ Not-in-Use)"]
        S3["Nhân viên đặt Khung giờ Xe dùng chung<br/>(A: 08-09h, B: 09-10h, C: 10-11h)"]
    end

    subgraph Queue["2. Bảng Điều Phối Hợp Nhất (Google Calendar + Ma Trận Tháng Kiểu Excel)"]
        Q1["Hàng đợi Chưa Xếp Xe/Lái (Màu Đỏ nhạt)"]
        Q2["Kiểm tra Ràng buộc Tự động:<br/>• Trùng khung giờ?<br/>• Hạng bằng B2/D/E phù hợp số ghế?<br/>• Ngoại ngữ EN/JA & Loa mic?<br/>• Blacklist nhà máy / Giờ bận tài xế?"]
        Q3{"Đủ thông tin bắt buộc?<br/>(Giờ + Điểm đón + SĐT + Xe + Lái xe)"}
    end

    subgraph States["3. Chuẩn Hóa 4 Trạng Thái Màu Quen Thuộc Của Điều Hành"]
        ST_Hold["🟧 MÀU CAM (HOLD_KEEP)<br/>Giữ xe tạm, chờ Sales chốt lịch"]
        ST_Yellow["🟨 MÀU VÀNG (MISSING_INFO)<br/>Đã gán xe nhưng thiếu giờ/điểm đón/SĐT"]
        ST_Green["🟩 MÀU XANH LÁ (CONFIRMED_READY)<br/>Đủ thông tin -> Tự động bắn thông báo (Thay chữ 'm')"]
        ST_Red["🟥 MÀU ĐỎ (REPAIR / REGISTRY / ON_LEAVE)<br/>Khóa xe/lái -> Gợi ý gán BU Dự phòng 1 chạm"]
    end

    subgraph Exec["4. Thực Thi Trên App & Đối Soát Cuối Ngày"]
        E1["Driver App nhận Lộ trình Đa điểm + Link Map<br/>+ Số tiền mặt cần thu hộ (nếu có)"]
        E2["Customer App xem Live GPS + Số Km hôm nay<br/>+ Chat tự động dịch VI ⇄ EN ⇄ JA"]
        E3["Đối soát Odometer vs Km GPS + Duyệt OT 1 chạm"]
    end

    S1 --> Q1
    S2 --> Q2
    S3 --> Q2
    Q1 --> Q2
    Q2 --> Q3
    Q3 -->|"Mới giữ chỗ"| ST_Hold
    Q3 -->|"Thiếu chi tiết"| ST_Yellow
    Q3 -->|"Đầy đủ 100%"| ST_Green
    ST_Red -.->|"Bấm Đổi BU"| Q2
    ST_Green --> Exec
```

---

## 6. Đề Xuất Nâng Cấp Kiến Trúc Màn Hình Điều Phối & Master Để "Vượt Xa Excel Nhưng Thân Thuộc Ngay Lập Tức"

Để người điều phối đang quen nhìn bảng Excel 30 ngày chuyển sang phần mềm **thích ngay từ phút đầu tiên** mà vẫn có sức mạnh của **Google Calendar theo khung giờ**, thiết kế tối ưu nhất cho **VnDriveZ** là trang bị **4 Chế Độ Nhìn (4-in-1 Dispatch Views)** trên cùng 1 dữ liệu gốc (sửa 1 nơi, tự động cập nhật mọi nơi — xóa sổ nhập tay 2 lần!):

1. **Chế độ 1 — `Timeline Khung Giờ Theo Xe (Hourly Vehicle Timeline 04:00 → 23:00)`** *(Đã dựng sẵn)*:
   - Giải quyết triệt để bài toán **nhiều người đi nối tiếp khung giờ trong ngày** (`8→9h`, `9→10h`, `10→11h` hoặc 3 cuốc sân bay sáng – trưa – tối) mà Excel phải gõ dấu `+`.
2. **Chế độ 2 — `Ma Trận 30 Ngày Theo Xe & Theo Lái Xe (Excel-Familiar Monthly Matrix)`** *(Đề xuất bổ sung thêm tab chuyển đổi nhanh)*:
   - Tái hiện đúng bố cục 30 ngày × Danh sách Xe (hoặc bấm 1 nút lật sang **30 ngày × Danh sách Lái xe** mà **không cần nhập lại lần 2**!), giữ nguyên **4 mã màu quen thuộc (`Cam Keep` • `Vàng Thiếu TT` • `Xanh Đủ TT` • `Đỏ Sửa xe/Nghỉ phép`)**, hiển thị huy hiệu `BU` và `✉️ Đã báo khách` tự động!
3. **Chế độ 3 — `Lịch Tuần / Tháng dạng Google Calendar`** *(Đã dựng sẵn)*.
4. **Chế độ 4 — `Hàng Đợi Đơn Đặt Của Sales Chưa Xếp Xe (Unassigned Queue)`**:
   - Thay thế vùng dòng `130–134` của Excel: Sales nhập yêu cầu (kèm nhiều chặng dừng, mã chuyến bay, yêu cầu tiếng Anh/loa mic, thu tiền mặt), Điều hành chỉ việc bấm gán Xe & Lái xe.

### Các trường dữ liệu thực chiến đề xuất bổ sung thêm vào DB & Form hiện tại (nếu bạn đồng ý nâng cấp ngay):
1. **`booking_code` & `dispatch_color_status`** (`HOLD_ORANGE` | `MISSING_INFO_YELLOW` | `READY_GREEN` | `MAINTENANCE_RED`) + cờ tự động **`customer_notified_at`** (thay cho gõ tay `(m)`).
2. **`trip_stops` (Lộ trình đa điểm dừng trong 1 chuyến)**: Lưu danh sách các chặng `08:00 Lotte -> 09:30 KCN Nội Bài -> 12:00 Ăn trưa -> 14:00 Hưng Yên -> 20:00 Về KS` kèm Google Maps URL cho từng điểm.
3. **`payment_mode` & `cash_collect_vnd`**: Quản lý đơn thu tiền mặt tại chỗ vs đơn công nợ hợp đồng tháng.
4. **`monthly_car_releases` (Lịch khách tháng báo không dùng xe)**: Để giải phóng hợp lệ xe cố định sang chạy Spot/Backup trong những ngày chuyên gia Nhật nghỉ phép.
5. **`driver_constraints` & `vehicle_equipments`**: Lưu hạng bằng (`B2, C, D, D2, E`), ngoại ngữ, giờ bận cá nhân, nhà máy hạn chế, số ghế (`4, 7, 10, 16, 29, 34`), chi nhánh (`Hà Nội` / `Hải Phòng`) và trang bị (`Loa mic`, `DCar VIP`) + nhắc lịch **`Nổ máy`** cho xe dự phòng nằm bãi lâu ngày.
