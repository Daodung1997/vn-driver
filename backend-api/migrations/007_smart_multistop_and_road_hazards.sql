-- ============================================================================
-- Migration 007: Sequential Multi-Stop Itineraries (Verified OSM Coords)
-- & Real-Time Road Hazards (Traffic Jam, Flooding, Narrow/Difficult Roads)
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS road_hazards (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    hazard_type VARCHAR(32) NOT NULL, -- 'TRAFFIC_JAM' | 'FLOODING' | 'NARROW_DIFFICULT'
    severity VARCHAR(20) NOT NULL DEFAULT 'WARNING', -- 'HIGH' | 'WARNING' | 'MODERATE'
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL,
    radius_m DOUBLE PRECISION NOT NULL DEFAULT 600,
    penalty_minutes DOUBLE PRECISION NOT NULL DEFAULT 12,
    title_vi VARCHAR(200) NOT NULL,
    title_en VARCHAR(200) NOT NULL,
    title_ja VARCHAR(200) NOT NULL,
    advice_vi TEXT NOT NULL,
    advice_en TEXT NOT NULL,
    advice_ja TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    reported_by UUID REFERENCES users(id) ON DELETE SET NULL,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DELETE FROM road_hazards WHERE reported_by IS NULL;

INSERT INTO road_hazards (
    id, hazard_type, severity, lat, lng, radius_m, penalty_minutes,
    title_vi, title_en, title_ja,
    advice_vi, advice_en, advice_ja
) VALUES
-- 1. TRAFFIC_JAM (Tắc đường)
(
    '77777777-7777-4777-8777-777777777701',
    'TRAFFIC_JAM', 'HIGH', 21.059500, 105.785200, 780, 16,
    'Ùn tắc Phạm Văn Đồng – Cầu Thăng Long',
    'Heavy Congestion: Pham Van Dong – Thang Long Bridge',
    '渋滞情報：ファムバンドン通り〜タンロン橋',
    'Mật độ xe tải cao hướng KCN Bắc Thăng Long. Ưu tiên đi trục Võ Chí Công – Cầu Nhật Tân thông thoáng hơn.',
    'Heavy truck congestion toward Thang Long IP. Prefer Vo Chi Cong – Nhat Tan Bridge corridor.',
    '北タンロン工業団地方面で大型車渋滞中。ヴォーチコン通り〜ニャッタン橋ルートを優先推奨。'
),
(
    '77777777-7777-4777-8777-777777777702',
    'TRAFFIC_JAM', 'HIGH', 21.037800, 105.862200, 700, 15,
    'Ùn ứ đầu Cầu Chương Dương – Nguyễn Văn Cừ',
    'Congestion: Chuong Duong Bridge Approach',
    '渋滞情報：チュオンズオン橋アプローチ',
    'Lưu lượng giờ cao điểm đông đúc. Khuyến nghị đi Cầu Vĩnh Tuy hoặc Cầu Nhật Tân.',
    'Peak-hour bottleneck crossing Red River. Recommended alternate crossing via Vinh Tuy or Nhat Tan Bridge.',
    '紅河横断部の混雑区間。ビントゥイ橋またはニャッタン橋経由を推奨します。'
),
(
    '77777777-7777-4777-8777-777777777703',
    'TRAFFIC_JAM', 'WARNING', 20.994200, 105.804500, 750, 14,
    'Ùn tắc Vành đai 3 – Nút giao Khuất Duy Tiến',
    'Traffic Jam: Ring Road 3 – Khuat Duy Tien Junction',
    '渋滞情報：環状3号線・クアットズイティエン交差点',
    'Xe container di chuyển chậm trên Vành đai 3.',
    'Slow-moving traffic along elevated Ring Road 3.',
    '環状3号線で車列の速度低下が発生中。'
),
(
    '77777777-7777-4777-8777-777777777704',
    'TRAFFIC_JAM', 'WARNING', 20.854500, 106.663500, 650, 12,
    'Ùn tắc Nút giao Tôn Đức Thắng – An Dương (Hải Phòng)',
    'Traffic Bottleneck: Ton Duc Thang – An Duong (Hai Phong)',
    '渋滞情報：トンドゥックタン交差点（ハイフォン）',
    'Xe container ra vào cảng đông, ưu tiên đi trục Nguyễn Văn Linh / Cầu Bính.',
    'Heavy port container traffic; prefer Nguyen Van Linh / Binh Bridge arterial.',
    '港湾コンテナ車両混雑中。グエンバンリン幹線・ビン橋ルートを推奨。'
),

-- 2. FLOODING (Ngập nước)
(
    '77777777-7777-4777-8777-777777777705',
    'FLOODING', 'HIGH', 21.019500, 105.783000, 560, 22,
    'Cảnh báo Ngập nước: Dương Đình Nghệ – Phạm Hùng',
    'Flooding Risk: Duong Dinh Nghe – Pham Hung Basin',
    '冠水警戒：ズオンディンゲ〜ファムフン低地',
    'Điểm trũng đọng nước 25–30cm khi mưa lớn. Hạn chế xe Sedan gầm thấp, ưu tiên đi Trần Duy Hưng / Mễ Trì.',
    'Waterlogged low basin (25-30cm in heavy rain). Avoid with low-clearance sedans; use Tran Duy Hung / Me Tri.',
    '大雨時に25〜30cm冠水しやすい低地区間。セダン車両はチャンドゥイフン通りへ迂回推奨。'
),
(
    '77777777-7777-4777-8777-777777777706',
    'FLOODING', 'HIGH', 21.084500, 105.782500, 620, 20,
    'Điểm ngập cục bộ: Cổ Nhuế – Chân cầu Thăng Long',
    'Localized Flooding: Co Nhue – Thang Long Underpass',
    '冠水注意：コーニュエ〜タンロン高架下アンダーパス',
    'Đường gom gầm cầu đọng nước sâu. Xe đoàn nên đi hướng Võ Chí Công – Cầu Nhật Tân cao ráo.',
    'Deep water pooling in underpass service road. Take elevated Vo Chi Cong – Nhat Tan Bridge route.',
    '高架下側道で水溜まり発生。高架のヴォーチコン〜ニャッタン橋ルートを最優先推奨。'
),
(
    '77777777-7777-4777-8777-777777777707',
    'FLOODING', 'WARNING', 21.005500, 105.718500, 600, 18,
    'Điểm ngập đường gom Hầm chui An Khánh – ĐL Thăng Long',
    'Flooded Service Lane: An Khanh Underpass – Thang Long Blvd',
    '冠水注意：アンカイン地下道側道（タンロン大通り）',
    'Chỉ đi làn chính cao tốc Đại lộ Thăng Long, tránh xuống đường gom hầm chui.',
    'Stay on Thang Long Boulevard main expressway lanes; avoid service underpass.',
    'タンロン大通りの本線車線を走行し、側道地下道を避けてください。'
),
(
    '77777777-7777-4777-8777-777777777708',
    'FLOODING', 'WARNING', 20.835500, 106.713500, 520, 15,
    'Đọng nước triều cường: Lê Hồng Phong – Hải An (HP)',
    'Tidal Waterlogging: Le Hong Phong Right Lane (Hai Phong)',
    '冠水注意：レホンフォン通り側道（ハイフォン）',
    'Đi làn giữa trục chính Lê Hồng Phong hoặc vòng Ngô Gia Tự.',
    'Keep to elevated center lanes on Le Hong Phong Ave.',
    'レホンフォン通りの中央本線車線を走行してください。'
),

-- 3. NARROW_DIFFICULT (Đường nhỏ khó đi)
(
    '77777777-7777-4777-8777-777777777709',
    'NARROW_DIFFICULT', 'WARNING', 21.066800, 105.823500, 540, 11,
    'Đường đê nhỏ & cua gấp: Âu Cơ – Ngõ Quảng An Tây Hồ',
    'Narrow Dyke & Tight Turns: Au Co – Quang An Alley',
    '狭路・急カーブ注意：アウコー堤防・クアンアン路地',
    'Mặt đường hẹp khó tránh xe 16–45 chỗ. Ưu tiên đi đại lộ Võ Chí Công rộng 6 làn xe.',
    'Narrow lanes difficult for 16-45 seat coaches. Prefer 6-lane Vo Chi Cong arterial.',
    '道幅が狭く中型・大型車はすれ違い困難。6車線のヴォーチコン幹線道路を優先推奨。'
),
(
    '77777777-7777-4777-8777-777777777710',
    'NARROW_DIFFICULT', 'WARNING', 21.114500, 105.766500, 560, 12,
    'Đường dân sinh nhỏ khó đi: Thôn Bầu – Kim Chung Đông Anh',
    'Narrow Village Road: Kim Chung Backroad (Dong Anh)',
    '狭路注意：キムチュン生活道路（ドンアイン）',
    'Đường làng hẹp nhiều gờ giảm tốc. Nên đi thẳng Võ Nguyên Giáp rẽ Cầu vượt Kim Chung vào cổng chính KCN.',
    'Narrow local shortcut with speed bumps. Use Vo Nguyen Giap -> Kim Chung Overpass main gate.',
    '道幅の狭い生活道路。ヴォーグエンザップ大通りからキムチュン陸橋経由で工業団地正門へ進入推奨。'
),
(
    '77777777-7777-4777-8777-777777777711',
    'NARROW_DIFFICULT', 'MODERATE', 21.031500, 105.847500, 500, 10,
    'Phố cổ đường hẹp một chiều: Hàng Bông – Phùng Hưng',
    'Narrow One-Way Old Quarter Streets: Hang Bong – Phung Hung',
    '狭路・一方通行：旧市街ハンボン〜フンフン通り',
    'Đường nhỏ đông xe máy, ưu tiên đi vòng Trần Quang Khải / Hai Bà Trưng.',
    'Narrow congested streets; prefer Tran Quang Khai / Hai Ba Trung arterial.',
    '二輪車が多く狭路のため、チャンクアンカイ幹線経由を推奨。'
);

-- Update key multi-stop active trips with exact verified sequential OSM stops!
-- 1) TRP-LIVE-EX01 (30K-888.99 - Driver Hung & CEO Tanaka): A (29 Lieu Giai) -> Stop 1 [DONE] (Khu Doan Ngoai Giao) -> [Car] -> Stop 2 [NEXT] (Lotte Mall West Lake) -> B (Canon Bac Thang Long)
UPDATE dispatch_trips
SET itinerary_stops = '[
  {
    "seq": 1,
    "time": "07:45",
    "location": "Khu Đoàn Ngoại Giao, Xuân Tảo, Bắc Từ Liêm",
    "address": "Xuân Tảo, Bắc Từ Liêm, Hà Nội",
    "lat": 21.065200,
    "lng": 105.799200,
    "note": "Đón Cố vấn Kỹ thuật Yamamoto (Đã lên xe)",
    "completed": true,
    "completed_at": "2026-12-07T00:48:00Z"
  },
  {
    "seq": 2,
    "time": "08:05",
    "location": "Lotte Mall West Lake, 272 Võ Chí Công, Tây Hồ",
    "address": "272 Võ Chí Công, Phú Thượng, Tây Hồ, Hà Nội",
    "lat": 21.076000,
    "lng": 105.812300,
    "note": "Nhận hồ sơ Hải quan tại sảnh Văn phòng",
    "completed": false
  }
]'::jsonb
WHERE trip_code = 'TRP-LIVE-EX01';

-- 2) TRP-LIVE-SP02 (30H-777.55 - Driver Tuan Shared Pool): A (29 Lieu Giai) -> Stop 1 [NEXT] (Daewoo 360 Kim Ma) -> Stop 2 [PENDING] (Khu Doan Ngoai Giao) -> B (258 Vo Chi Cong)
UPDATE dispatch_trips
SET itinerary_stops = '[
  {
    "seq": 1,
    "time": "09:10",
    "location": "Khách sạn Hà Nội Daewoo, 360 Kim Mã",
    "address": "360 Kim Mã, Ngọc Khánh, Ba Đình, Hà Nội",
    "lat": 21.030800,
    "lng": 105.811800,
    "note": "Đón chuyên viên Phòng Kế toán Thuế",
    "completed": false
  },
  {
    "seq": 2,
    "time": "09:28",
    "location": "Khu Đoàn Ngoại Giao, Xuân Tảo",
    "address": "Xuân Tảo, Bắc Từ Liêm, Hà Nội",
    "lat": 21.065200,
    "lng": 105.799200,
    "note": "Bàn giao chứng từ chi nhánh Bắc Từ Liêm",
    "completed": false
  }
]'::jsonb
WHERE trip_code = 'TRP-LIVE-SP02';

-- 3) TRP-LIVE-BU01 (30K-999.66 - Driver Minh Backup VIP): A (Noi Bai T2) -> Stop 1 [DONE] (Lotte Mall West Lake) -> Stop 2 [NEXT] (Sheraton Tay Ho) -> B (Pan Pacific Thanh Nien)
UPDATE dispatch_trips
SET itinerary_stops = '[
  {
    "seq": 1,
    "time": "13:40",
    "location": "Lotte Mall West Lake, 272 Võ Chí Công",
    "address": "272 Võ Chí Công, Phú Thượng, Tây Hồ, Hà Nội",
    "lat": 21.076000,
    "lng": 105.812300,
    "note": "Trả hành lý ký gửi văn phòng đại diện",
    "completed": true,
    "completed_at": "2026-12-07T04:15:00Z"
  },
  {
    "seq": 2,
    "time": "14:00",
    "location": "Khách sạn Sheraton Hà Nội, K5 Nghi Tàm",
    "address": "K5 Nghi Tàm, 11 Xuân Diệu, Tây Hồ, Hà Nội",
    "lat": 21.059800,
    "lng": 105.831800,
    "note": "Trả 2 chuyên gia đoàn 1 check-in",
    "completed": false
  }
]'::jsonb
WHERE trip_code = 'TRP-LIVE-BU01';

-- 4) TRP-LIVE-EX02 (30K-668.88 - Sumitomo): A (Fraser Suites) -> Stop 1 [DONE] (63 Ly Thai To) -> Stop 2 [NEXT] (AEON Sai Dong B) -> B (KCN Thang Long II Hung Yen)
UPDATE dispatch_trips
SET itinerary_stops = '[
  {
    "seq": 1,
    "time": "08:15",
    "location": "Tòa nhà 63 Lý Thái Tổ - Mizuho Bank",
    "address": "63 Lý Thái Tổ, Tràng Tiền, Hoàn Kiếm, Hà Nội",
    "lat": 21.026100,
    "lng": 105.856600,
    "note": "Đón Giám đốc Tài chính Sumitomo",
    "completed": true,
    "completed_at": "2026-12-07T01:18:00Z"
  },
  {
    "seq": 2,
    "time": "08:40",
    "location": "KCN Sài Đồng B - AEON Long Biên",
    "address": "Đường Cổ Linh, Sài Đồng, Long Biên, Hà Nội",
    "lat": 21.032800,
    "lng": 105.910200,
    "note": "Kiểm tra kho trung chuyển Long Biên",
    "completed": false
  }
]'::jsonb
WHERE trip_code = 'TRP-LIVE-EX02';

-- 5) TRP-WK-007 (15B-322.22 - Hai Phong): A (Le Hong Phong) -> Stop 1 [NEXT] (Pullman Hai Phong) -> B (KCN VSIP Thuy Nguyen)
UPDATE dispatch_trips
SET itinerary_stops = '[
  {
    "seq": 1,
    "time": "08:15",
    "location": "Khách sạn Pullman Hải Phòng, 12 Trần Phú",
    "address": "12 Trần Phú, Ngô Quyền, Hải Phòng",
    "lat": 20.858200,
    "lng": 106.686500,
    "note": "Đón Trưởng đoàn Kỹ sư Nhật Bản",
    "completed": false
  }
]'::jsonb
WHERE trip_code = 'TRP-WK-007';

COMMIT;
