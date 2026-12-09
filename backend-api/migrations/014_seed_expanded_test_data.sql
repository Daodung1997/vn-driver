-- ============================================================================
-- Migration 014: Expanded Enterprise Test Dataset (Companies, Fleet, Drivers,
-- Passengers, Locations, Multi-Day Conflict-Free Dispatch Trips, Approvals,
-- Resource Blocks, Alerts & Multilingual Chat Rooms)
-- - 100% additive & idempotent on top of Migration 013
-- - Strict +07:00 ICT (Asia/Ho_Chi_Minh) scheduling with zero overlap
-- ============================================================================

DO $$
DECLARE
    pw_hash TEXT := crypt('Password@123', gen_salt('bf', 10));
    base_d DATE := (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date;

    -- Existing core references from 002 / 013
    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';
    comp_panasonic UUID;
    u_dispatcher UUID := '33333333-3333-4333-8333-333333333302';

    -- Existing vehicles/drivers/passengers referenced for extra multi-day trips & approvals
    u_drv_hung UUID := '44444444-4444-4444-8444-444444444401';
    u_drv_bao UUID := '44444444-4444-4444-8444-444444444402';
    u_drv_minh UUID := '44444444-4444-4444-8444-444444444403';
    u_drv_tuan UUID := '44444444-4444-4444-8444-444444444404';
    u_drv_quyen_bus UUID := '44444444-4444-4444-8444-444444444405';
    u_drv_chien_hp UUID := '44444444-4444-4444-8444-444444444406';
    u_drv_khoi_b2 UUID := '44444444-4444-4444-8444-444444444407';
    u_drv_thang_16c UUID := '44444444-4444-4444-8444-444444444408';
    u_drv_huy_29c UUID := '44444444-4444-4444-8444-444444444409';
    u_drv_truong_spare UUID := '44444444-4444-4444-8444-444444444410';
    u_drv_son_cx8 UUID := '44444444-4444-4444-8444-444444444411';

    v_camry UUID := '66666666-6666-4666-8666-666666666601';
    v_alphard UUID := '66666666-6666-4666-8666-666666666602';
    v_fortuner_bk UUID := '66666666-6666-4666-8666-666666666603';
    v_carnival_shared UUID := '66666666-6666-4666-8666-666666666604';
    v_innova_pool UUID := '66666666-6666-4666-8666-666666666605';
    v_camry_hv UUID := '66666666-6666-4666-8666-666666666609';
    v_transit_16 UUID := '66666666-6666-4666-8666-666666666610';
    v_county_29 UUID := '66666666-6666-4666-8666-666666666611';
    v_cx8_repair UUID := '66666666-6666-4666-8666-666666666612';
    v_thaco_34 UUID := '66666666-6666-4666-8666-666666666607';
    v_innova_hp UUID := '66666666-6666-4666-8666-666666666608';

    u_pas_tanaka UUID := '55555555-5555-4555-8555-555555555501';
    u_pas_sato UUID := '55555555-5555-4555-8555-555555555502';
    u_pas_takahashi UUID := '55555555-5555-4555-8555-555555555507';
    t_today_tanaka UUID := '88888888-8888-4888-8888-888888888901';
    t_today_bu UUID := '88888888-8888-4888-8888-888888888905';
    t_today_vip UUID := '88888888-8888-4888-8888-888888888906';

    -- 5 New FDI Enterprise Client Companies
    comp_honda UUID := '11111111-1111-4111-8111-111111111201';
    comp_denso UUID := '11111111-1111-4111-8111-111111111202';
    comp_kyocera UUID := '11111111-1111-4111-8111-111111111203';
    comp_toyota UUID := '11111111-1111-4111-8111-111111111204';
    comp_aeon UUID := '11111111-1111-4111-8111-111111111205';

    -- 6 New Drivers
    u_drv_dat UUID := '44444444-4444-4444-8444-444444444501';
    u_drv_cuong UUID := '44444444-4444-4444-8444-444444444502';
    u_drv_long UUID := '44444444-4444-4444-8444-444444444503';
    u_drv_hai_hp UUID := '44444444-4444-4444-8444-444444444504';
    u_drv_duc UUID := '44444444-4444-4444-8444-444444444505';
    u_drv_tinh UUID := '44444444-4444-4444-8444-444444444506';

    -- 6 New Fleet Vehicles
    v_accord UUID := '66666666-6666-4666-8666-666666666701';
    v_v250_vip UUID := '66666666-6666-4666-8666-666666666702';
    v_carnival_denso UUID := '66666666-6666-4666-8666-666666666703';
    v_solati_16 UUID := '66666666-6666-4666-8666-666666666704';
    v_everest_bu UUID := '66666666-6666-4666-8666-666666666705';
    v_innova_hp2 UUID := '66666666-6666-4666-8666-666666666706';

    -- 8 New Corporate Passengers
    u_pas_nakamura UUID := '55555555-5555-4555-8555-555555555601';
    u_pas_yamamoto UUID := '55555555-5555-4555-8555-555555555602';
    u_pas_linh UUID := '55555555-5555-4555-8555-555555555603';
    u_pas_hoang UUID := '55555555-5555-4555-8555-555555555604';
    u_pas_trang UUID := '55555555-5555-4555-8555-555555555605';
    u_pas_ito UUID := '55555555-5555-4555-8555-555555555606';
    u_pas_kuroda UUID := '55555555-5555-4555-8555-555555555607';
    u_pas_hien UUID := '55555555-5555-4555-8555-555555555608';

    -- Highlight New Trip UUIDs for Expenses & Chat Rooms
    t_exp_01 UUID := '88888888-8888-4888-8888-888888889001';
    t_exp_02 UUID := '88888888-8888-4888-8888-888888889002';
    t_exp_03 UUID := '88888888-8888-4888-8888-888888889003';
    t_exp_04 UUID := '88888888-8888-4888-8888-888888889004';
    t_exp_05 UUID := '88888888-8888-4888-8888-888888889005';
    t_exp_06 UUID := '88888888-8888-4888-8888-888888889006';

    room_honda UUID := '99999999-9999-4999-8999-999999999201';
    room_denso UUID := '99999999-9999-4999-8999-999999999202';
    room_hp2 UUID := '99999999-9999-4999-8999-999999999203';
BEGIN
    SELECT id INTO comp_panasonic FROM companies WHERE code = 'FDI-JP-02' LIMIT 1;
    comp_panasonic := COALESCE(comp_panasonic, comp_canon);

    -- ========================================================================
    -- 1. ADD 5 ENTERPRISE COMPANIES
    -- ========================================================================
    INSERT INTO companies (
        id, code, name, company_type, tax_code, contact_person, contact_phone,
        address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd, is_active
    ) VALUES
    (comp_honda, 'HONDA-VN', 'Honda Vietnam Manufacturing', 'RENTAL_CLIENT', '2500150543',
     'Ms. Nguyễn Thu Thủy (GA Dept)', '02113868888', 'Phúc Thắng, Phúc Yên, Vĩnh Phúc', 'ja', 3200, 9000, 105000, TRUE),
    (comp_denso, 'DENSO-VN', 'DENSO Manufacturing Vietnam Co., Ltd.', 'RENTAL_CLIENT', '0101134567',
     'Mr. Trần Minh Hiếu (Admin)', '02438811608', 'Lô E-1, KCN Thăng Long, Đông Anh, Hà Nội', 'ja', 3000, 8800, 100000, TRUE),
    (comp_kyocera, 'KYOCERA-HP', 'Kyocera Document Technology Vietnam', 'RENTAL_CLIENT', '0201189456',
     'Ms. Lê Ngọc Ánh (HR/GA)', '02253743210', 'Lô 56A, KCN VSIP Hải Phòng, Thủy Nguyên, Hải Phòng', 'ja', 2800, 8500, 95000, TRUE),
    (comp_toyota, 'TOYOTA-HN', 'Toyota Motor Vietnam - Hanoi Office', 'RENTAL_CLIENT', '2500150335',
     'Mr. Phạm Quang Huy (GA)', '02435536878', 'Tầng 8, Tòa nhà Viglacera, 1 Đại lộ Thăng Long, Hà Nội', 'en', 2600, 8800, 100000, TRUE),
    (comp_aeon, 'AEON-VN', 'AEON Vietnam Northern Operations', 'RENTAL_CLIENT', '0311921357',
     'Ms. Vũ Hồng Nhung (Ops)', '02432693001', '27 Cổ Linh, Long Biên, Hà Nội', 'vi', 2500, 8200, 92000, TRUE)
    ON CONFLICT (id) DO NOTHING;

    -- ========================================================================
    -- 2. ADD 6 MORE DRIVERS
    -- ========================================================================
    INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang, is_active) VALUES
    (u_drv_dat, comp_hq, 'dat.accord@vndrivez.com', '0912345013', pw_hash, 'Lê Thành Đạt', 'DRIVER', 'vi', TRUE),
    (u_drv_cuong, comp_hq, 'cuong.v250@vndrivez.com', '0912345014', pw_hash, 'Nguyễn Mạnh Cường', 'DRIVER', 'vi', TRUE),
    (u_drv_long, comp_hq, 'long.denso@vndrivez.com', '0912345015', pw_hash, 'Đỗ Hoàng Long', 'DRIVER', 'vi', TRUE),
    (u_drv_hai_hp, comp_hq, 'hai.hp2@vndrivez.com', '0912888995', pw_hash, 'Vũ Thanh Hải (Đội Hải Phòng)', 'DRIVER', 'vi', TRUE),
    (u_drv_duc, comp_hq, 'duc.solati@vndrivez.com', '0912345016', pw_hash, 'Trần Văn Đức (Xe 16c)', 'DRIVER', 'vi', TRUE),
    (u_drv_tinh, comp_hq, 'tinh.backup@vndrivez.com', '0912345017', pw_hash, 'Nguyễn Văn Tình (Dự phòng SUV)', 'DRIVER', 'vi', TRUE)
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO driver_profiles (
        user_id, employee_code, license_number, license_class, license_expiry,
        driver_type, spoken_languages, safety_score, shift_status, branch_code,
        personal_constraint_note, restricted_client_note, notes
    ) VALUES
    (u_drv_dat, 'DRV-0011', '010293847581', 'B2', base_d + 510, 'FULL_TIME', ARRAY['vi','ja'], 97, 'ON_TRIP', 'HANOI',
     'Chuyên chạy tuyến Hà Nội ⇄ Vĩnh Phúc (Honda), am hiểu cao tốc Nội Bài – Lào Cai', NULL, 'Tài xế cố định xe 30K-518.99'),
    (u_drv_cuong, 'DRV-0012', '010293847582', 'D', base_d + 470, 'FULL_TIME', ARRAY['vi','en','ja'], 98, 'ON_DUTY', 'HANOI',
     'Lái xe hạng sang chuyên đón Chủ tịch & đoàn VIP', NULL, 'Tài xế cố định Mercedes V250'),
    (u_drv_long, 'DRV-0013', '010293847583', 'D', base_d + 620, 'FULL_TIME', ARRAY['vi','en'], 95, 'ON_TRIP', 'HANOI',
     NULL, NULL, 'Tài xế xe dùng chung DENSO 30K-688.77'),
    (u_drv_hai_hp, 'DRV-HP-02', '031099887765', 'D', base_d + 490, 'FULL_TIME', ARRAY['vi','en'], 96, 'ON_DUTY', 'HAIPHONG',
     'Phụ trách khu vực VSIP Thủy Nguyên & Sân bay Cát Bi', NULL, 'Đội Hải Phòng 2'),
    (u_drv_duc, 'DRV-0014', '010293847585', 'D', base_d + 540, 'FULL_TIME', ARRAY['vi'], 93, 'ON_DUTY', 'HANOI',
     'Không chạy ca muộn sau 21:00 Chủ nhật', NULL, 'Tài xế Hyundai Solati 16c'),
    (u_drv_tinh, 'DRV-0015', '010293847586', 'D', base_d + 400, 'SPARE_DRIVER', ARRAY['vi','en'], 94, 'ON_DUTY', 'HANOI',
     NULL, NULL, 'Tài xế dự phòng xe SUV 7 chỗ')
    ON CONFLICT (user_id) DO NOTHING;

    -- ========================================================================
    -- 3. ADD 6 MORE FLEET VEHICLES (With Live Map Coordinates)
    -- ========================================================================
    INSERT INTO vehicles (
        id, company_id, fixed_driver_id, code, plate_number, brand, model, color,
        seat_capacity, manufacture_year, branch_code, equipments,
        vehicle_category, status, current_odometer_km, fuel_norm_l_per_100km,
        inspection_expiry, insurance_expiry, next_maintenance_km,
        parked_watch_enabled, parked_anchor_lat, parked_anchor_lng,
        last_lat, last_lng, last_speed_kmh, last_heading, last_seen_at
    ) VALUES
    (v_accord, comp_honda, u_drv_dat, 'CAR-0012', '30K-518.99', 'Honda', 'Accord 1.5 Turbo RS', 'Meteoroid Gray',
     4, 2024, 'HANOI', ARRAY['Wifi','ETC','Nước khoáng'], 'FIXED', 'ON_TRIP', 26420.0, 7.6,
     base_d + 220, base_d + 250, 30000, FALSE, NULL, NULL, 21.1965, 105.7520, 62.0, 315.0, NOW() - INTERVAL '45 seconds'),

    (v_v250_vip, comp_toyota, u_drv_cuong, 'CAR-0013', '30K-991.68', 'Mercedes-Benz', 'V250 AMG Luxury', 'Obsidian Black',
     6, 2025, 'HANOI', ARRAY['Ghế VIP','Wifi','ETC','Nước khoáng'], 'FIXED', 'AVAILABLE', 11850.0, 9.8,
     base_d + 310, base_d + 310, 15000, FALSE, NULL, NULL, 21.0072, 105.7885, 0.0, 90.0, NOW() - INTERVAL '3 minutes'),

    (v_carnival_denso, comp_denso, u_drv_long, 'CAR-0014', '30K-688.77', 'Kia', 'Carnival Hybrid 2025 (Dùng chung)', 'Snow White Pearl',
     7, 2025, 'HANOI', ARRAY['Hybrid','Wifi','ETC'], 'POOL', 'ON_TRIP', 17340.0, 6.8,
     base_d + 280, base_d + 280, 20000, FALSE, NULL, NULL, 21.0840, 105.7830, 44.0, 15.0, NOW() - INTERVAL '30 seconds'),

    (v_solati_16, comp_hq, u_drv_duc, 'CAR-0015', '29B-523.19', 'Hyundai', 'Solati 16 chỗ Limousine', 'Silver',
     16, 2024, 'HANOI', ARRAY['Loa mic','Wifi','ETC'], 'POOL', 'AVAILABLE', 46200.0, 11.8,
     base_d + 165, base_d + 200, 50000, FALSE, NULL, NULL, 21.0458, 105.8725, 0.0, 180.0, NOW() - INTERVAL '7 minutes'),

    (v_everest_bu, comp_hq, u_drv_tinh, 'CAR-0016', '30L-118.22', 'Ford', 'Everest Titanium+ (BU)', 'Arctic White',
     7, 2025, 'HANOI', ARRAY['ETC','Wifi'], 'BACKUP', 'AVAILABLE', 15290.0, 8.9,
     base_d + 290, base_d + 290, 20000, FALSE, NULL, NULL, 21.0190, 105.7860, 0.0, 0.0, NOW() - INTERVAL '9 minutes'),

    (v_innova_hp2, comp_kyocera, u_drv_hai_hp, 'CAR-HP-02', '15A-882.19', 'Toyota', 'Innova Cross (Đội Hải Phòng)', 'Deep Blue',
     7, 2024, 'HAIPHONG', ARRAY['Hybrid','ETC','Wifi'], 'POOL', 'PARKED_WATCH', 22410.0, 6.4,
     base_d + 210, base_d + 210, 25000, TRUE, 20.9225, 106.6695, 20.9225, 106.6695, 0.0, 270.0, NOW() - INTERVAL '4 minutes')
    ON CONFLICT (id) DO NOTHING;

    -- ========================================================================
    -- 4. ADD 8 MORE CORPORATE PASSENGERS & SHARED POOL MEMBERS
    -- ========================================================================
    INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang, is_active) VALUES
    (u_pas_nakamura, comp_honda, 'nakamura@honda-vn.com', '0903888011', pw_hash, 'Nakamura Yuji (中村 雄二)', 'PASSENGER', 'ja', TRUE),
    (u_pas_yamamoto, comp_toyota, 'yamamoto@toyota-vn.com', '0903888012', pw_hash, 'Yamamoto Shinji (山本 真司)', 'PASSENGER', 'ja', TRUE),
    (u_pas_linh, comp_denso, 'linh.tran@denso-vn.com', '0904555011', pw_hash, 'Trần Khánh Linh', 'PASSENGER', 'vi', TRUE),
    (u_pas_hoang, comp_denso, 'hoang.le@denso-vn.com', '0904555012', pw_hash, 'Lê Minh Hoàng', 'PASSENGER', 'en', TRUE),
    (u_pas_trang, comp_denso, 'trang.nguyen@denso-vn.com', '0904555013', pw_hash, 'Nguyễn Thùy Trang', 'PASSENGER', 'vi', TRUE),
    (u_pas_ito, comp_kyocera, 'ito@kyocera-hp.com', '0903888015', pw_hash, 'Ito Masato (伊藤 雅人)', 'PASSENGER', 'ja', TRUE),
    (u_pas_kuroda, comp_aeon, 'kuroda@aeon-vn.com', '0903888016', pw_hash, 'Kuroda Ken (黒田 健)', 'PASSENGER', 'ja', TRUE),
    (u_pas_hien, comp_aeon, 'hien.pham@aeon-vn.com', '0904555017', pw_hash, 'Phạm Thu Hiền', 'PASSENGER', 'vi', TRUE)
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO passenger_profiles (
        user_id, customer_code, customer_tier, dedicated_vehicle_id,
        default_pickup_address, default_pickup_lat, default_pickup_lng,
        default_dropoff_address, default_dropoff_lat, default_dropoff_lng,
        can_approve_ot, job_title
    ) VALUES
    (u_pas_nakamura, 'CUS-EXEC-04', 'EXECUTIVE_DEDICATED', v_accord,
     'Khách sạn JW Marriott Hà Nội', 21.0068, 105.7834,
     'Nhà máy Honda Việt Nam - Phúc Yên, Vĩnh Phúc', 21.2315, 105.7165,
     TRUE, 'Factory Director (工場長)'),
    (u_pas_yamamoto, 'CUS-EXEC-05', 'EXECUTIVE_DEDICATED', v_v250_vip,
     'Keangnam Landmark 72, Phạm Hùng', 21.0169, 105.7840,
     'Toyota Motor Vietnam - Vĩnh Phúc', 21.2380, 105.7022,
     TRUE, 'Vice President (副社長)'),
    (u_pas_linh, 'CUS-SHAR-04', 'SHARED_POOL', v_carnival_denso,
     'Nhà máy DENSO KCN Thăng Long, Đông Anh', 21.1255, 105.7740,
     'Sở Công Thương Hà Nội - Hai Bà Trưng', 21.0135, 105.8490,
     FALSE, 'Quản lý Xuất nhập khẩu (DENSO Pool Ca 1)'),
    (u_pas_hoang, 'CUS-SHAR-05', 'SHARED_POOL', v_carnival_denso,
     'Sở Công Thương Hà Nội - Hai Bà Trưng', 21.0135, 105.8490,
     'Keangnam Landmark 72, Phạm Hùng', 21.0169, 105.7840,
     FALSE, 'Kỹ sư Chuỗi cung ứng (DENSO Pool Ca 2)'),
    (u_pas_trang, 'CUS-SHAR-06', 'SHARED_POOL', v_carnival_denso,
     'Keangnam Landmark 72, Phạm Hùng', 21.0169, 105.7840,
     'Nhà máy DENSO KCN Thăng Long, Đông Anh', 21.1255, 105.7740,
     FALSE, 'Trưởng nhóm Nhân sự (DENSO Pool Ca 3)'),
    (u_pas_ito, 'CUS-EXEC-06', 'EXECUTIVE_DEDICATED', v_innova_hp2,
     'Khách sạn Nikko Hải Phòng', 20.8240, 106.6845,
     'Nhà máy Kyocera VSIP Hải Phòng', 20.9225, 106.6695,
     TRUE, 'Technical Advisor (技術顧問)'),
    (u_pas_kuroda, 'CUS-GUES-02', 'EXTERNAL_GUEST', NULL,
     'AEON Mall Long Biên - 27 Cổ Linh', 21.0268, 105.8992,
     'AEON Mall Hà Đông', 20.9901, 105.7524,
     TRUE, 'Retail Expansion Director'),
    (u_pas_hien, 'CUS-STAF-02', 'INTERNAL_STAFF', NULL,
     'AEON Mall Long Biên - 27 Cổ Linh', 21.0268, 105.8992,
     'Sân bay Quốc tế Nội Bài - Ga Quốc nội T1', 21.2165, 105.8012,
     FALSE, 'Trợ lý Dự án Miền Bắc')
    ON CONFLICT (user_id) DO NOTHING;

    INSERT INTO vehicle_shared_members (vehicle_id, user_id) VALUES
    (v_carnival_denso, u_pas_linh),
    (v_carnival_denso, u_pas_hoang),
    (v_carnival_denso, u_pas_trang)
    ON CONFLICT DO NOTHING;

    -- ========================================================================
    -- 5. ADD 8 MORE SAVED LOCATIONS (Industrial Parks, Hotels, Airports)
    -- ========================================================================
    INSERT INTO saved_locations (company_id, name_vi, name_en, name_ja, address, lat, lng, geofence_radius_m, location_type)
    SELECT * FROM (VALUES
        (comp_honda, 'Nhà máy Honda Việt Nam - Phúc Yên', 'Honda Vietnam Factory Phuc Yen', 'ホンダベトナム フックイエン工場', 'Phúc Thắng, Phúc Yên, Vĩnh Phúc', 21.2315::float8, 105.7165::float8, 300, 'FACTORY'),
        (comp_denso, 'Nhà máy DENSO Việt Nam - KCN Thăng Long', 'DENSO Vietnam Thang Long IP', 'デンソーベトナム（タンロン工業団地）', 'Lô E-1, KCN Thăng Long, Đông Anh, Hà Nội', 21.1255::float8, 105.7740::float8, 250, 'FACTORY'),
        (comp_kyocera, 'Nhà máy Kyocera VSIP Hải Phòng', 'Kyocera VSIP Hai Phong', '京セラ ハイフォン工場（VSIP）', 'Lô 56A, KCN VSIP Hải Phòng, Thủy Nguyên', 20.9225::float8, 106.6695::float8, 250, 'FACTORY'),
        (comp_hq, 'Sân bay Quốc tế Cát Bi - Hải Phòng', 'Cat Bi International Airport (HPH)', 'カットビ国際空港（ハイフォン）', 'Lê Hồng Phong, Hải An, Hải Phòng', 20.8235::float8, 106.7248::float8, 300, 'AIRPORT'),
        (comp_toyota, 'Khách sạn JW Marriott Hà Nội', 'JW Marriott Hotel Hanoi', 'JWマリオット・ホテル・ハノイ', 'Số 8 Đỗ Đức Dục, Mễ Trì, Nam Từ Liêm, Hà Nội', 21.0068::float8, 105.7834::float8, 180, 'HOTEL'),
        (comp_toyota, 'Keangnam Landmark 72 - Phạm Hùng', 'Keangnam Hanoi Landmark Tower', '京南ランドマーク72', 'Khu E6 Cầu Giấy, Mễ Trì, Nam Từ Liêm, Hà Nội', 21.0169::float8, 105.7840::float8, 160, 'OFFICE'),
        (comp_hq, 'KCN Yên Phong (Samsung) - Bắc Ninh', 'Yen Phong Industrial Park (Bac Ninh)', 'イエンフォン工業団地（バクニン）', 'Yên Trung, Yên Phong, Bắc Ninh', 21.2015::float8, 105.9840::float8, 320, 'FACTORY'),
        (comp_aeon, 'AEON Mall Long Biên - 27 Cổ Linh', 'AEON Mall Long Bien', 'イオンモール ロンビエン', '27 Cổ Linh, Long Biên, Hà Nội', 21.0268::float8, 105.8992::float8, 200, 'OFFICE')
    ) AS v(cid, nvi, nen, nja, addr, la, ln, rad, ltype)
    WHERE NOT EXISTS (SELECT 1 FROM saved_locations sl WHERE sl.name_vi = v.nvi);

    -- ========================================================================
    -- 6. ADD 4 MORE RESOURCE BLOCKS (No overlap with existing trips/blocks)
    -- ========================================================================
    INSERT INTO resource_blocks (vehicle_id, driver_id, block_type, start_time, end_time, title, note, created_by)
    SELECT * FROM (VALUES
        (v_solati_16, NULL::uuid, 'REGISTRY',
         (((base_d + 3) + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         (((base_d + 3) + TIME '11:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         'Đăng kiểm định kỳ xe 16 chỗ tại Trạm 29-03V',
         'Chuẩn bị hồ sơ bảo hiểm TNDS & kiểm tra phanh trước đăng kiểm', u_dispatcher),

        (v_county_29, NULL::uuid, 'CLEAN_REPAINT',
         (((base_d + 2) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         (((base_d + 2) + TIME '16:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         'Vệ sinh nội thất, khử khuẩn & dọn khoang xe 29 chỗ',
         'Chuẩn bị phục vụ đoàn sự kiện cuối tuần', u_dispatcher),

        (NULL::uuid, u_drv_huy_29c, 'DRIVER_LEAVE',
         (((base_d + 2) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         (((base_d + 2) + TIME '17:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         'Nghỉ phép bù lịch tăng ca cuối tuần trước',
         'Trùng ngày xe 29B-689.29 bảo dưỡng nội thất', u_dispatcher),

        (v_v250_vip, NULL::uuid, 'CUSTOMER_NOT_USING',
         (((base_d + 2) + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         (((base_d + 2) + TIME '18:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
         'Phó TGĐ Yamamoto họp nội bộ trực tuyến — Mở xe V250 chạy Spot',
         'Báo nghỉ trên Customer App, có thể gán đón khách VIP sân bay', u_pas_yamamoto)
    ) AS b(vid, did, btype, st, et, ttl, nt, cby)
    WHERE NOT EXISTS (
        SELECT 1 FROM resource_blocks rb WHERE rb.title = b.ttl AND rb.start_time = b.st
    );

    -- ========================================================================
    -- 7. ADD 18 CONFLICT-FREE DISPATCH TRIPS (Yesterday, Today, Next 4 Days)
    -- ========================================================================
    INSERT INTO dispatch_trips (
        id, trip_code, booking_code, company_id, recurrence_rule_id,
        vehicle_id, driver_id, primary_passenger_id, passenger_contact_phone,
        is_backup_vehicle, is_backup_driver, replaced_vehicle_id, backup_reason,
        trip_category, title, scheduled_start, scheduled_end,
        pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng,
        estimated_km, actual_km, guest_name, guest_company, guest_phone, flight_code, welcome_sign_text,
        status, dispatch_color_status, color_tag, customer_notified, customer_notified_at,
        payment_mode, cash_collect_vnd, required_language, required_equipment, itinerary_stops, notes, created_by
    ) VALUES
    -- [YESTERDAY - COMPLETED TRIPS FOR HISTORY & ANALYTICS]
    (t_exp_01, 'TRP-EXP-Y03', 'HĐ-HONDA-01', comp_honda, NULL,
     v_accord, u_drv_dat, u_pas_nakamura, '0903888011',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón GĐ Nakamura Yuji (JW Marriott ⇄ Nhà máy Honda Phúc Yên)',
     (((base_d - 1) + TIME '07:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d - 1) + TIME '17:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn JW Marriott Hà Nội', 21.0068, 105.7834,
     'Nhà máy Honda Việt Nam - Phúc Yên', 21.2315, 105.7165,
     68.0, 71.2, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '27 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Hoàn tất đối soát vé VETC & Km thực tế', u_dispatcher),

    (t_exp_02, 'TRP-EXP-Y04', 'HĐ-1682', comp_toyota, NULL,
     v_v250_vip, u_drv_cuong, u_pas_yamamoto, '0903888012',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đón Phó TGĐ Yamamoto đi khảo sát KCN Yên Phong Samsung',
     (((base_d - 1) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d - 1) + TIME '16:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Keangnam Landmark 72 - Phạm Hùng', 21.0169, 105.7840,
     'KCN Yên Phong (Samsung) - Bắc Ninh', 21.2015, 105.9840,
     86.0, 89.4, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '26 hours',
     'CONTRACT_INVOICE', 0, 'ja', 'Ghế VIP', '[]'::jsonb, NULL, u_dispatcher),

    (t_exp_03, 'TRP-EXP-Y05', 'HĐ-1684', comp_kyocera, NULL,
     v_innova_hp2, u_drv_hai_hp, u_pas_ito, '0903888015',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[Đội Hải Phòng] Đón chuyên gia Kyocera tại Sân bay Cát Bi',
     (((base_d - 1) + TIME '13:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d - 1) + TIME '17:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Sân bay Quốc tế Cát Bi - Hải Phòng', 20.8235, 106.7248,
     'Nhà máy Kyocera VSIP Hải Phòng', 20.9225, 106.6695,
     28.0, 29.5, 'Mr. Morita Ken', 'Kyocera Kyoto HQ', '+81-90-1122-3344', 'VN1182', 'WELCOME MR. MORITA - KYOCERA',
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '22 hours',
     'CASH_DRIVER', 1450000, 'en', NULL, '[]'::jsonb, 'Đã thu 1,450,000đ tiền mặt và nộp phiếu thu', u_dispatcher),

    -- [TODAY - HONDA VIP + DENSO SHARED POOL 3 SLOTS + SPOT TRIPS + CASH + RED QUEUE]
    (t_exp_04, 'TRP-EXP-T12', 'HĐ-HONDA-02', comp_honda, NULL,
     v_accord, u_drv_dat, u_pas_nakamura, '0903888011',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón GĐ Nakamura Yuji (JW Marriott ⇄ Honda Phúc Yên)',
     ((base_d + TIME '07:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn JW Marriott Hà Nội', 21.0068, 105.7834,
     'Nhà máy Honda Việt Nam - Phúc Yên', 21.2315, 105.7165,
     68.0, 34.5, NULL, NULL, NULL, NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Đang trên cao tốc Nội Bài – Phúc Yên', u_dispatcher),

    -- DENSO Shared Pool Sequential Ca 1, Ca 2, Ca 3 on 30K-688.77
    (t_exp_05, 'TRP-EXP-T13', 'DENSO-CA1', comp_denso, NULL,
     v_carnival_denso, u_drv_long, u_pas_linh, '0904555011',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 1 • DENSO Pool] Trần Khánh Linh nộp chứng từ C/O Sở Công Thương',
     ((base_d + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nhà máy DENSO Việt Nam - KCN Thăng Long', 21.1255, 105.7740,
     'Sở Công Thương Hà Nội - Hai Bà Trưng', 21.0135, 105.8490,
     22.0, 22.4, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '4 hours',
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, NULL, u_dispatcher),

    (t_exp_06, 'TRP-EXP-T14', 'DENSO-CA2', comp_denso, NULL,
     v_carnival_denso, u_drv_long, u_pas_hoang, '0904555012',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 2 • DENSO Pool] Lê Minh Hoàng họp đối tác Logistics tại Landmark 72',
     ((base_d + TIME '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '11:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Sở Công Thương Hà Nội - Hai Bà Trưng', 21.0135, 105.8490,
     'Keangnam Landmark 72 - Phạm Hùng', 21.0169, 105.7840,
     11.5, 6.2, NULL, NULL, NULL, NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '2 hours',
     'CONTRACT_INVOICE', 0, 'en', NULL, '[]'::jsonb, 'Nối tiếp Ca 1 tại nội thành', u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-T15', 'DENSO-CA3', comp_denso, NULL,
     v_carnival_denso, u_drv_long, u_pas_trang, '0904555013',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 3 • DENSO Pool] Nguyễn Thùy Trang về nhà máy DENSO Thăng Long',
     ((base_d + TIME '11:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '13:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Keangnam Landmark 72 - Phạm Hùng', 21.0169, 105.7840,
     'Nhà máy DENSO Việt Nam - KCN Thăng Long', 21.1255, 105.7740,
     18.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '1 hour',
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, NULL, u_dispatcher),

    -- Today Afternoon AEON Multi-Stop + Cash Collect on V250
    (gen_random_uuid(), 'TRP-EXP-T16', 'HĐ-AEON-01', comp_aeon, NULL,
     v_v250_vip, u_drv_cuong, u_pas_kuroda, '0903888016',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đoàn AEON Japan khảo sát 3 điểm mặt bằng (Long Biên → Hà Đông → Nội Bài)',
     ((base_d + TIME '13:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '18:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'AEON Mall Long Biên - 27 Cổ Linh', 21.0268, 105.8992,
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     58.0, 0.0, 'Mr. Kuroda Ken & 3 Guests', 'AEON Co., Ltd. Chiba', '+81-80-5544-3322', 'VN311', 'AEON VIETNAM - VIP INSPECTION',
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '1 hour',
     'CASH_DRIVER', 3850000, 'ja', 'Ghế VIP',
     '[
       {"seq":1,"time":"13:00","location":"AEON Mall Long Biên - 27 Cổ Linh","lat":21.0268,"lng":105.8992,"note":"Đón đoàn tại sảnh Đông","completed":false},
       {"seq":2,"time":"14:30","location":"AEON Mall Hà Đông","lat":20.9901,"lng":105.7524,"note":"Khảo sát 90 phút khu mở rộng","completed":false},
       {"seq":3,"time":"17:30","location":"Sân bay Quốc tế Nội Bài - Ga Quốc tế T2","lat":21.2187,"lng":105.8042,"note":"Tiễn đoàn bay chuyến tối & thu 3,850,000đ","completed":false}
     ]'::jsonb,
     'Thu hộ tiền mặt 3,850,000đ theo hợp đồng chuyến Spot.', u_dispatcher),

    -- Today Afternoon Solati 16c Backup-style Shuttle + Cash
    (gen_random_uuid(), 'TRP-EXP-T17', 'HĐ-1703', comp_canon, NULL,
     v_solati_16, u_drv_duc, NULL, '0904223344',
     FALSE, FALSE, NULL, NULL,
     'INTERNAL_STAFF', 'Đoàn Kỹ sư Canon Quế Võ đi đào tạo tại KCN Bắc Thăng Long (Solati 16c)',
     ((base_d + TIME '13:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nhà máy Canon Quế Võ - Bắc Ninh', 21.1582, 106.1185,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     46.0, 0.0, 'Nhóm Kỹ sư QA (12 người)', 'Canon Vietnam', '0904223344', NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '50 minutes',
     'CONTRACT_INVOICE', 0, NULL, 'Loa mic', '[]'::jsonb, NULL, u_dispatcher),

    -- Today Unassigned Urgent Red #3 (Needs immediate dispatch assignment)
    (gen_random_uuid(), 'TRP-EXP-RED03', 'HĐ-1704 (Khẩn)', comp_toyota, NULL,
     NULL, NULL, u_pas_hien, '0904555017',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đón Giám đốc Chuỗi cung ứng Toyota tại Ga T1 Nội Bài',
     ((base_d + TIME '19:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '21:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Sân bay Quốc tế Nội Bài - Ga Quốc nội T1', 21.2165, 105.8012,
     'Khách sạn JW Marriott Hà Nội', 21.0068, 105.7834,
     29.5, 0.0, 'Mr. Sato Kenichi', 'Toyota Asia Pacific', '+65-9123-4567', 'VN254', 'TOYOTA MOTOR - MR. SATO',
     'SCHEDULED', 'ALERT_RED', '#EF4444', FALSE, NULL,
     'CASH_DRIVER', 1200000, 'en', NULL, '[]'::jsonb,
     'Đơn gấp buổi tối: Cần xe 4-7 chỗ hạng sang đón ga T1.', u_dispatcher),

    -- [TOMORROW (base_d + 1) — FULL DAY COVERAGE]
    (gen_random_uuid(), 'TRP-EXP-N01', 'HĐ-HONDA-03', comp_honda, NULL,
     v_accord, u_drv_dat, u_pas_nakamura, '0903888011',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón GĐ Nakamura Yuji (JW Marriott ⇄ Honda Phúc Yên)',
     (((base_d + 1) + TIME '07:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn JW Marriott Hà Nội', 21.0068, 105.7834,
     'Nhà máy Honda Việt Nam - Phúc Yên', 21.2315, 105.7165,
     68.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '30 minutes',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-N02', 'HĐ-1705', comp_toyota, NULL,
     v_v250_vip, u_drv_cuong, u_pas_yamamoto, '0903888012',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Phó TGĐ Yamamoto họp Sở Giao thông & Đối tác Hoàn Kiếm',
     (((base_d + 1) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '15:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Keangnam Landmark 72 - Phạm Hùng', 21.0169, 105.7840,
     'Tòa nhà CornerStone Phan Chu Trinh', 21.0245, 105.8569,
     24.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '25 minutes',
     'CONTRACT_INVOICE', 0, 'ja', 'Ghế VIP', '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-N03', 'HĐ-1706 (Keep)', comp_denso, NULL,
     v_everest_bu, u_drv_tinh, NULL, NULL,
     TRUE, TRUE, NULL, 'Dự phòng phương án tăng cường xe 7 chỗ cho đoàn khách Nhật',
     'EXTERNAL_GUEST', '[KEEP XE TẠM] Đón đoàn Kiểm toán DENSO đi KCN Thăng Long II Hưng Yên',
     (((base_d + 1) + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '16:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Chờ Sales xác nhận khách sạn đón đoàn', 21.0245, 105.8569,
     'KCN Thăng Long II - Yên Mỹ, Hưng Yên', 20.9285, 106.0412,
     54.0, 0.0, 'Đoàn Audit DENSO Kariya (5 khách)', 'DENSO Corp Japan', NULL, NULL, NULL,
     'SCHEDULED', 'HOLD_ORANGE', '#F97316', FALSE, NULL,
     'CONTRACT_INVOICE', 0, 'en', NULL, '[]'::jsonb,
     'Đã giữ tạm Ford Everest BU; chờ Sales bổ sung SĐT trưởng đoàn trước 17:00 hôm nay.', u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-N04', 'HP-KYO-01', comp_kyocera, NULL,
     v_innova_hp2, u_drv_hai_hp, u_pas_ito, '0903888015',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', '[Đội Hải Phòng] Chuyên gia Ito công tác Hải Phòng → KCN Yên Phong BN',
     (((base_d + 1) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '17:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nhà máy Kyocera VSIP Hải Phòng', 20.9225, 106.6695,
     'KCN Yên Phong (Samsung) - Bắc Ninh', 21.2015, 105.9840,
     196.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '20 minutes',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Chạy cao tốc 5B Hà Nội – Hải Phòng', u_dispatcher),

    -- [DAY + 2 & DAY + 3 — MULTI-DAY DISPATCH PLANNING]
    (gen_random_uuid(), 'TRP-EXP-D201', 'HĐ-1708', comp_sumitomo, NULL,
     v_alphard, u_drv_bao, u_pas_sato, '0903888002',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa GĐ Sato Hiroshi tiễn sân bay Nội Bài & đón khách mới',
     (((base_d + 2) + TIME '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 2) + TIME '14:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     56.0, 0.0, NULL, NULL, NULL, 'JL752', 'SUMITOMO - VIP GUEST',
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '15 minutes',
     'CONTRACT_INVOICE', 0, 'ja', 'Ghế VIP', '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-D202', 'HĐ-1709', comp_aeon, NULL,
     v_solati_16, u_drv_duc, NULL, '0904555017',
     FALSE, FALSE, NULL, NULL,
     'INTERNAL_STAFF', 'Đoàn Quản lý Cửa hàng AEON đi đào tạo liên tỉnh Hưng Yên (16c)',
     (((base_d + 2) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 2) + TIME '17:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'AEON Mall Long Biên - 27 Cổ Linh', 21.0268, 105.8992,
     'KCN Thăng Long II - Yên Mỹ, Hưng Yên', 20.9285, 106.0412,
     64.0, 0.0, 'Nhóm Đào tạo AEON (15 người)', 'AEON Vietnam', '0904555017', NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '15 minutes',
     'CONTRACT_INVOICE', 0, NULL, 'Loa mic', '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-D301', 'HĐ-1710 (Chờ thông tin)', comp_panasonic, NULL,
     v_camry_hv, u_drv_khoi_b2, u_pas_takahashi, NULL,
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa GĐ Takahashi thăm Nhà máy Panasonic Đông Anh (Thiếu SĐT lễ tân)',
     (((base_d + 3) + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 3) + TIME '15:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Ngân hàng Mizuho - 63 Lý Thái Tổ', 21.0259, 105.8562,
     'Nhà máy Panasonic KCN Thăng Long, Đông Anh', 21.1242, 105.7765,
     36.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'MISSING_YELLOW', '#EAB308', FALSE, NULL,
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb,
     'Tự động cảnh báo Vàng do thiếu SĐT liên hệ khách.', u_dispatcher),

    (gen_random_uuid(), 'TRP-EXP-D302', 'HĐ-1711 (Chờ xếp xe)', comp_kyocera, NULL,
     NULL, NULL, u_pas_ito, '0903888015',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đoàn 25 kỹ sư Kyocera Hải Phòng đi Hội nghị Quốc gia HN',
     (((base_d + 3) + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 3) + TIME '18:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nhà máy Kyocera VSIP Hải Phòng', 20.9225, 106.6695,
     'Trung tâm Hội nghị Quốc gia Mỹ Đình', 21.0055, 105.7872,
     235.0, 0.0, 'Đoàn Kỹ sư Kyocera (25 khách)', 'Kyocera Vietnam', '0903888015', NULL, NULL,
     'SCHEDULED', 'ALERT_RED', '#EF4444', FALSE, NULL,
     'CASH_DRIVER', 6500000, 'vi', 'Loa mic', '[]'::jsonb,
     'Yêu cầu xe 29–34 chỗ (bằng E) đi cao tốc Hà Nội – Hải Phòng.', u_dispatcher)
    ON CONFLICT (trip_code) DO NOTHING;

    -- ========================================================================
    -- 8. SEED TRIP EXPENSES (/approvals?tab=expenses)
    -- ========================================================================
    INSERT INTO trip_expenses (
        id, trip_id, vehicle_id, driver_id, expense_type, amount_vnd,
        receipt_url, note, approval_status, created_at
    ) VALUES
    ('88111111-1111-4111-8111-111111111201', t_today_tanaka, v_camry, u_drv_hung,
     'TOLL_VETC', 145000, 'vetc_thanglong_noibai_01.jpg',
     'Phí VETC trạm Bắc Thăng Long – Nội Bài (2 lượt đi/về)', 'PENDING', NOW() - INTERVAL '2 hours'),

    ('88111111-1111-4111-8111-111111111202', t_today_vip, v_alphard, u_drv_bao,
     'AIRPORT_FEE', 45000, 'noibai_t2_vip_parking.jpg',
     'Phí dừng đỗ sảnh Quốc tế T2 đón Mr. Yamaguchi (Sumitomo)', 'PENDING', NOW() - INTERVAL '90 minutes'),

    ('88111111-1111-4111-8111-111111111203', t_exp_04, v_accord, u_drv_dat,
     'TOLL_VETC', 190000, 'vetc_noibai_laocai_ic3.jpg',
     'Phí cao tốc Nội Bài – Lào Cai trạm Phúc Yên (Honda)', 'PENDING', NOW() - INTERVAL '70 minutes'),

    ('88111111-1111-4111-8111-111111111204', t_exp_06, v_carnival_denso, u_drv_long,
     'FUEL', 1120000, 'petrolimex_ron95_denso.jpg',
     'Đổ đầy bình xăng RON 95-V Petrolimex Cầu Giấy (HĐĐT công ty)', 'PENDING', NOW() - INTERVAL '50 minutes'),

    ('88111111-1111-4111-8111-111111111205', t_today_bu, v_fortuner_bk, u_drv_minh,
     'PARKING', 60000, 'lotte_center_basement_b2.jpg',
     'Phí gửi xe hầm B2 Lotte Center chờ chuyên gia Kobayashi', 'PENDING', NOW() - INTERVAL '35 minutes'),

    ('88111111-1111-4111-8111-111111111206', t_exp_01, v_accord, u_drv_dat,
     'FUEL', 960000, 'petrolimex_phucyen_01.jpg',
     'Đổ nhiên liệu ca Phúc Yên ngày hôm qua', 'APPROVED', NOW() - INTERVAL '20 hours'),

    ('88111111-1111-4111-8111-111111111207', t_exp_02, v_v250_vip, u_drv_cuong,
     'TOLL_VETC', 170000, 'vetc_ql18_yenphong.jpg',
     'Phí cầu đường đi KCN Yên Phong Samsung Bắc Ninh', 'APPROVED', NOW() - INTERVAL '18 hours'),

    ('88111111-1111-4111-8111-111111111208', t_exp_03, v_innova_hp2, u_drv_hai_hp,
     'AIRPORT_FEE', 35000, 'catbi_airport_ticket.jpg',
     'Vé vào cổng sân bay Cát Bi đón đoàn Kyocera', 'APPROVED', NOW() - INTERVAL '16 hours'),

    ('88111111-1111-4111-8111-111111111209', t_exp_05, v_carnival_denso, u_drv_long,
     'PARKING', 85000, 'congthuong_parking_slip.jpg',
     'Gửi xe khu vực Sở Công Thương (vượt khung hỗ trợ cần hóa đơn)', 'REJECTED', NOW() - INTERVAL '3 hours')
    ON CONFLICT (id) DO NOTHING;

    -- ========================================================================
    -- 9. SEED MORE ATTENDANCE & OT LOGS (/approvals?tab=attendance)
    -- ========================================================================
    INSERT INTO attendance_logs (
        id, driver_id, vehicle_id, passenger_id, work_date,
        check_in_at, check_in_lat, check_in_lng, odometer_start_km,
        check_out_at, check_out_lat, check_out_lng, odometer_end_km,
        working_minutes, ot_minutes, usage_type, approval_status, adjustment_reason
    ) VALUES
    ('88222222-2222-4222-8222-222222222101', u_drv_dat, v_accord, u_pas_nakamura, base_d - 1,
     (((base_d - 1) + TIME '06:50') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0068, 105.7834, 26314.0,
     (((base_d - 1) + TIME '19:20') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0068, 105.7834, 26385.5,
     750, 150, 'BUSINESS', 'PENDING', 'Sếp Nakamura làm thêm giờ kiểm tra dây chuyền Phúc Yên'),

    ('88222222-2222-4222-8222-222222222102', u_drv_cuong, v_v250_vip, u_pas_yamamoto, base_d - 1,
     (((base_d - 1) + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0169, 105.7840, 11760.0,
     (((base_d - 1) + TIME '18:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0169, 105.7840, 11850.0,
     675, 105, 'BUSINESS', 'PENDING', 'Kẹt xe nút giao Thanh Xuân – Vành đai 3 chiều về'),

    ('88222222-2222-4222-8222-222222222103', u_drv_long, v_carnival_denso, u_pas_linh, base_d - 1,
     (((base_d - 1) + TIME '07:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.1255, 105.7740, 17255.0,
     (((base_d - 1) + TIME '17:50') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.1255, 105.7740, 17317.0,
     635, 35, 'BUSINESS', 'PENDING', NULL),

    ('88222222-2222-4222-8222-222222222104', u_drv_hai_hp, v_innova_hp2, u_pas_ito, base_d - 1,
     (((base_d - 1) + TIME '07:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 20.8240, 106.6845, 22380.0,
     (((base_d - 1) + TIME '18:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 20.8240, 106.6845, 22410.0,
     645, 65, 'BUSINESS', 'PENDING', 'Chuyến bay VN1182 hạ cánh trễ 40 phút tại Cát Bi'),

    ('88222222-2222-4222-8222-222222222105', u_drv_quyen_bus, v_thaco_34, NULL, base_d - 2,
     (((base_d - 2) + TIME '06:20') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0762, 105.7995, 41180.0,
     (((base_d - 2) + TIME '18:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0762, 105.7995, 41233.0,
     730, 130, 'BUSINESS', 'APPROVED', 'Đã đối chiếu lịch đưa đón Tuyến K + sự kiện trường'),

    ('88222222-2222-4222-8222-222222222106', u_drv_tuan, v_carnival_shared, NULL, base_d - 2,
     (((base_d - 2) + TIME '07:40') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.1265, 105.7728, 38900.0,
     (((base_d - 2) + TIME '17:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.1265, 105.7728, 38955.0,
     605, 5, 'BUSINESS', 'APPROVED', NULL),

    ('88222222-2222-4222-8222-222222222107', u_drv_chien_hp, v_innova_hp, NULL, base_d - 2,
     (((base_d - 2) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 20.8588, 106.6882, 58270.0,
     (((base_d - 2) + TIME '19:40') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 20.8588, 106.6882, 58315.0,
     700, 100, 'PRIVATE', 'REJECTED', 'Không khớp lệnh điều động tăng ca trên hệ thống')
    ON CONFLICT (id) DO NOTHING;

    -- ========================================================================
    -- 10. SEED ALERTS & MULTILINGUAL CHAT ROOMS/MESSAGES
    -- ========================================================================
    INSERT INTO alerts (
        id, company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
        title_vi, title_en, title_ja, message_vi, message_en, message_ja, lat, lng, is_acknowledged, created_at
    ) VALUES
    ('88333333-3333-4333-8333-333333333101', comp_canon, v_carnival_shared, u_drv_tuan, NULL,
     'DOCUMENT_EXPIRY', 'WARNING',
     'Sắp đến hạn đăng kiểm xe 30H-777.55 (còn 9 ngày)',
     'Upcoming Inspection Expiry: 30H-777.55 (9 days left)',
     '車検期限接近：30H-777.55（残り9日）',
     'Xe dùng chung 30H-777.55 chuẩn bị đến hạn đăng kiểm và bảo dưỡng 40,000km. Vui lòng xếp lịch trạm đăng kiểm.',
     'Shared vehicle 30H-777.55 inspection due in 9 days and approaching 40,000km service.',
     '共用車両 30H-777.55 は9日後に車検期限、まもなく40,000km定期点検です。', 21.0262, 105.8415, FALSE, NOW() - INTERVAL '50 minutes'),

    ('88333333-3333-4333-8333-333333333102', comp_honda, v_accord, u_drv_dat, t_exp_04,
     'SPEEDING', 'INFO',
     'Cảnh báo ùn tắc trục Phạm Văn Đồng trên lộ trình xe 30K-518.99',
     'Traffic Congestion Advisory along Route of 30K-518.99',
     '走行ルート渋滞注意：30K-518.99',
     'Đồng bộ TomTom/Open-Meteo ghi nhận mật độ xe cao đoạn Phạm Văn Đồng; khuyến nghị đi trục Võ Chí Công – Cầu Nhật Tân.',
     'Third-party traffic feed reports slow movement on Pham Van Dong; Vo Chi Cong corridor recommended.',
     '外部交通データによりファムバンドン通りの混雑を検知。ヴォーチコン通り経由を推奨。', 21.0595, 105.7852, FALSE, NOW() - INTERVAL '25 minutes'),

    ('88333333-3333-4333-8333-333333333103', comp_kyocera, v_innova_hp2, u_drv_hai_hp, NULL,
     'PARKED_MOVEMENT', 'CRITICAL',
     'Cảnh báo giám sát đỗ: Xe 15A-882.19 tại KCN VSIP Hải Phòng',
     'Parked Watch Active: 15A-882.19 at VSIP Hai Phong',
     '駐車監視中：15A-882.19（VSIPハイフォン）',
     'Xe đang bật chế độ Parked Watch tại bãi đỗ nhà máy Kyocera VSIP Thủy Nguyên.',
     'Parked Watch active at Kyocera VSIP Hai Phong parking zone.',
     '京セラVSIPハイフォン駐車場にて駐車監視モード作動中。', 20.9225, 106.6695, TRUE, NOW() - INTERVAL '4 hours')
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO chat_rooms (id, company_id, trip_id, vehicle_id, room_type, name) VALUES
    (room_honda, comp_honda, t_exp_04, v_accord, 'DIRECT_DRIVER_PASSENGER', 'GĐ Nakamura Yuji ⇄ TX Lê Thành Đạt (30K-518.99)'),
    (room_denso, comp_denso, t_exp_06, v_carnival_denso, 'CARPOOL_GROUP', 'Nhóm Xe Chung DENSO 30K-688.77 ⇄ TX Đỗ Hoàng Long'),
    (room_hp2, comp_kyocera, NULL, v_innova_hp2, 'DISPATCH_SUPPORT', 'Đội Hải Phòng • Hỗ trợ Chuyên gia Ito (15A-882.19)')
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO chat_room_members (room_id, user_id) VALUES
    (room_honda, u_pas_nakamura), (room_honda, u_drv_dat), (room_honda, u_dispatcher),
    (room_denso, u_pas_linh), (room_denso, u_pas_hoang), (room_denso, u_pas_trang), (room_denso, u_drv_long), (room_denso, u_dispatcher),
    (room_hp2, u_pas_ito), (room_hp2, u_drv_hai_hp), (room_hp2, u_dispatcher)
    ON CONFLICT DO NOTHING;

    INSERT INTO chat_messages (room_id, sender_id, original_lang, original_text, text_vi, text_en, text_ja)
    SELECT * FROM (VALUES
        (room_honda, u_drv_dat, 'vi',
         'Em đã qua trạm thu phí Cao tốc Nội Bài, dự kiến 15 phút nữa tới cổng nhà máy Honda Phúc Yên ạ.',
         'Em đã qua trạm thu phí Cao tốc Nội Bài, dự kiến 15 phút nữa tới cổng nhà máy Honda Phúc Yên ạ.',
         'Passed Noi Bai expressway toll gate; ETA 15 minutes to Honda Phuc Yen gate.',
         'ノイバイ高速料金所を通過しました。あと約15分でホンダフックイエン工場に到着予定です。'),
        (room_honda, u_pas_nakamura, 'ja',
         '了解しました。安全運転でお願いします。',
         'Tôi đã rõ. Vui lòng lái xe an toàn nhé.',
         'Understood. Please drive safely.',
         '了解しました。安全運転でお願いします。'),
        (room_denso, u_drv_long, 'vi',
         'Xe DENSO 30K-688.77 đang di chuyển đón anh Hoàng Ca 2 tại Landmark 72, chị Trang chuẩn bị cho Ca 3 lúc 11:30 giúp em nhé.',
         'Xe DENSO 30K-688.77 đang di chuyển đón anh Hoàng Ca 2 tại Landmark 72, chị Trang chuẩn bị cho Ca 3 lúc 11:30 giúp em nhé.',
         'DENSO car 30K-688.77 is picking up Mr. Hoang for Slot 2 at Landmark 72; Ms. Trang please get ready for Slot 3 at 11:30.',
         'DENSO車両 30K-688.77 はランドマーク72で第2便（ホアン様）をお迎えに向かっています。チャン様は11:30の第3便をご準備ください。'),
        (room_hp2, u_pas_ito, 'ja',
         '明日の朝08:00にVSIP工場からバクニン工業団地へ出発予定です。よろしくお願いします。',
         'Sáng mai 08:00 tôi dự kiến xuất phát từ nhà máy VSIP đi KCN Bắc Ninh. Nhờ đội hỗ trợ nhé.',
         'Planning to depart tomorrow at 08:00 from VSIP factory to Bac Ninh IP. Thank you.',
         '明日の朝08:00にVSIP工場からバクニン工業団地へ出発予定です。よろしくお願いします。')
    ) AS m(rid, sid, lang, orig, tvi, ten, tja)
    WHERE NOT EXISTS (
        SELECT 1 FROM chat_messages cm WHERE cm.room_id = m.rid AND cm.original_text = m.orig
    );
END $$;
