-- ============================================================================
-- Migration 013: Clean Corrupted/Synthetic Data & Seed Standard Dispatch Dataset
-- - Removes overlapping/UTC-shifted trips & synthetic `#10..#81` dummy records
-- - Preserves all Web Admin accounts, active auth_sessions, app_versions & hazards
-- - Seeds a 100% conflict-free, +07:00 ICT accurate Enterprise Dispatch Test Dataset
-- ============================================================================

DO $$
DECLARE
    pw_hash TEXT := crypt('Password@123', gen_salt('bf', 10));
    base_d DATE := (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date;

    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';
    comp_mizuho UUID;
    comp_panasonic UUID;
    comp_fujifilm UUID;

    u_dispatcher UUID := '33333333-3333-4333-8333-333333333302';

    -- 12 Authentic Chauffeurs (covering B2, D, E, VI/EN/JA, HANOI/HAIPHONG, Restricted Client & Expired License edge case)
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
    u_drv_expired_test UUID := '44444444-4444-4444-8444-444444444412';

    -- 8 Authentic Corporate Customers across all 4 Tiers
    u_pas_tanaka UUID := '55555555-5555-4555-8555-555555555501';
    u_pas_sato UUID := '55555555-5555-4555-8555-555555555502';
    u_pas_lan UUID := '55555555-5555-4555-8555-555555555503';
    u_pas_nam UUID := '55555555-5555-4555-8555-555555555504';
    u_pas_huong UUID := '55555555-5555-4555-8555-555555555505';
    u_pas_dung UUID := '55555555-5555-4555-8555-555555555506';
    u_pas_takahashi UUID := '55555555-5555-4555-8555-555555555507';
    u_pas_kobayashi UUID := '55555555-5555-4555-8555-555555555508';

    -- 14 Authentic Fleet Vehicles (covering FIXED, POOL, BACKUP, 4c..34c, MAINTENANCE & Expired Inspection edge case)
    v_camry UUID := '66666666-6666-4666-8666-666666666601';
    v_alphard UUID := '66666666-6666-4666-8666-666666666602';
    v_fortuner_bk UUID := '66666666-6666-4666-8666-666666666603';
    v_carnival_shared UUID := '66666666-6666-4666-8666-666666666604';
    v_innova_pool UUID := '66666666-6666-4666-8666-666666666605';
    v_xpander_maint UUID := '66666666-6666-4666-8666-666666666606';
    v_thaco_34 UUID := '66666666-6666-4666-8666-666666666607';
    v_innova_hp UUID := '66666666-6666-4666-8666-666666666608';
    v_camry_hv UUID := '66666666-6666-4666-8666-666666666609';
    v_transit_16 UUID := '66666666-6666-4666-8666-666666666610';
    v_county_29 UUID := '66666666-6666-4666-8666-666666666611';
    v_cx8_repair UUID := '66666666-6666-4666-8666-666666666612';
    v_hiace_warmup UUID := '66666666-6666-4666-8666-666666666613';
    v_vios_expired_insp UUID := '66666666-6666-4666-8666-666666666614';

    r_exec_rule UUID := '77777777-7777-4777-8777-777777777701';

    t_today_tanaka UUID := '88888888-8888-4888-8888-888888888901';
    t_today_pool1 UUID := '88888888-8888-4888-8888-888888888902';
    t_today_pool2 UUID := '88888888-8888-4888-8888-888888888903';
    t_today_pool3 UUID := '88888888-8888-4888-8888-888888888904';
    t_today_bu UUID := '88888888-8888-4888-8888-888888888905';
    t_today_vip UUID := '88888888-8888-4888-8888-888888888906';

    room_tanaka UUID := '99999999-9999-4999-8999-999999999911';
    room_pool UUID := '99999999-9999-4999-8999-999999999912';
BEGIN
    -- ========================================================================
    -- STEP 1: PURGE ALL CORRUPTED DISPATCH / OPERATIONAL & SYNTHETIC `#` DATA
    -- ========================================================================
    DELETE FROM trip_passengers;
    DELETE FROM trip_expenses;
    DELETE FROM alerts;
    DELETE FROM chat_messages;
    DELETE FROM chat_room_members;
    DELETE FROM chat_rooms;
    DELETE FROM dispatch_trips;
    DELETE FROM recurrence_rules;
    DELETE FROM resource_blocks;
    DELETE FROM attendance_logs;
    DELETE FROM vehicle_daily_metrics;
    DELETE FROM vehicle_shared_members;

    -- Remove synthetic `#10..#81` dummy locations, vehicles, drivers & customers from 004
    DELETE FROM saved_locations WHERE name_vi LIKE 'Điểm đón Doanh nghiệp / KCN #%';
    DELETE FROM vehicles WHERE code ~ '^CAR-00[1-9][0-9]$' AND plate_number ~ '^(15B|29LD|30K)-3[2-9][0-9]\.';
    DELETE FROM users WHERE email ~ '^driver[1-9][0-9]@vndrivez\.com$' OR email ~ '^customer[1-9][0-9]@corp-jp\.com$';

    -- Clean `#` contact labels on FDI companies while keeping realistic corporate clients
    UPDATE companies
    SET contact_person = 'Phòng Hành chính Nhân sự (GA Dept)',
        address = CASE code
            WHEN 'FDI-JP-01' THEN '63 Lý Thái Tổ, Hoàn Kiếm, Hà Nội'
            WHEN 'FDI-JP-02' THEN 'Lô J1-J2, KCN Thăng Long, Đông Anh, Hà Nội'
            WHEN 'FDI-JP-03' THEN 'Lô CN12, KCN VSIP Thủy Nguyên, Hải Phòng'
            WHEN 'FDI-JP-04' THEN 'Tầng 12, Lotte Center, 54 Liễu Giai, Ba Đình, Hà Nội'
            WHEN 'FDI-JP-05' THEN '27 Quang Trung, Hoàn Kiếm, Hà Nội'
            ELSE 'KCN Thăng Long II, Yên Mỹ, Hưng Yên'
        END
    WHERE code LIKE 'FDI-JP-%';

    SELECT id INTO comp_mizuho FROM companies WHERE code = 'FDI-JP-01' LIMIT 1;
    SELECT id INTO comp_panasonic FROM companies WHERE code = 'FDI-JP-02' LIMIT 1;
    SELECT id INTO comp_fujifilm FROM companies WHERE code = 'FDI-JP-03' LIMIT 1;
    comp_mizuho := COALESCE(comp_mizuho, comp_sumitomo);
    comp_panasonic := COALESCE(comp_panasonic, comp_canon);
    comp_fujifilm := COALESCE(comp_fujifilm, comp_canon);

    -- ========================================================================
    -- STEP 2: UPSERT CLEAN, AUTHENTIC CHAUFFEURS (DRIVERS MASTER)
    -- ========================================================================
    INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang, is_active) VALUES
    (u_drv_hung, comp_hq, 'hung.driver@vndrivez.com', '0912345001', pw_hash, 'Nguyễn Văn Hùng', 'DRIVER', 'vi', TRUE),
    (u_drv_bao, comp_hq, 'bao.driver@vndrivez.com', '0912345002', pw_hash, 'Trần Quốc Bảo', 'DRIVER', 'vi', TRUE),
    (u_drv_minh, comp_hq, 'minh.backup@vndrivez.com', '0912345003', pw_hash, 'Phạm Đức Minh (Dự phòng)', 'DRIVER', 'vi', TRUE),
    (u_drv_tuan, comp_hq, 'tuan.shared@vndrivez.com', '0912345004', pw_hash, 'Hoàng Anh Tuấn', 'DRIVER', 'vi', TRUE),
    (u_drv_quyen_bus, comp_hq, 'quyen.bus@vndrivez.com', '0987043481', pw_hash, 'Đào Văn Quyền (Xe 34c)', 'DRIVER', 'vi', TRUE),
    (u_drv_chien_hp, comp_hq, 'chien.hp@vndrivez.com', '0912888999', pw_hash, 'Nguyễn Quyết Chiến (Đội Hải Phòng)', 'DRIVER', 'vi', TRUE),
    (u_drv_khoi_b2, comp_hq, 'khoi.b2@vndrivez.com', '0912345007', pw_hash, 'Lê Minh Khôi', 'DRIVER', 'vi', TRUE),
    (u_drv_thang_16c, comp_hq, 'thang.dcar@vndrivez.com', '0912345008', pw_hash, 'Vũ Đình Thắng', 'DRIVER', 'vi', TRUE),
    (u_drv_huy_29c, comp_hq, 'huy.county@vndrivez.com', '0912345009', pw_hash, 'Đặng Quốc Huy', 'DRIVER', 'vi', TRUE),
    (u_drv_truong_spare, comp_hq, 'truong.spare@vndrivez.com', '0912345010', pw_hash, 'Bùi Xuân Trường (Dự phòng B2)', 'DRIVER', 'vi', TRUE),
    (u_drv_son_cx8, comp_hq, 'son.cx8@vndrivez.com', '0912345011', pw_hash, 'Ngô Thanh Sơn', 'DRIVER', 'vi', TRUE),
    (u_drv_expired_test, comp_hq, 'phan.expired@vndrivez.com', '0912345012', pw_hash, 'Phan Văn Nam (Test GPLX Hết hạn)', 'DRIVER', 'vi', TRUE)
    ON CONFLICT (id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        role = 'DRIVER',
        is_active = TRUE;

    INSERT INTO driver_profiles (
        user_id, employee_code, license_number, license_class, license_expiry,
        driver_type, spoken_languages, safety_score, shift_status, branch_code,
        personal_constraint_note, restricted_client_note, notes
    ) VALUES
    (u_drv_hung, 'DRV-0001', '010293847561', 'D', base_d + 540, 'FULL_TIME', ARRAY['vi','ja','en'], 98, 'ON_TRIP', 'HANOI',
     'Chuyên trách TGĐ Nhật Bản, sẵn sàng tăng ca tối', NULL, 'Tài xế cố định xe 30K-888.99'),
    (u_drv_bao, 'DRV-0002', '010293847562', 'D', base_d + 420, 'FULL_TIME', ARRAY['vi','en'], 96, 'ON_DUTY', 'HANOI',
     'Chuyên đón đoàn VIP sân bay Nội Bài', NULL, 'Tài xế cố định dòng xe MPV VIP Alphard'),
    (u_drv_minh, 'DRV-0003', '010293847563', 'D', base_d + 310, 'SPARE_DRIVER', ARRAY['vi','en'], 93, 'ON_TRIP', 'HANOI',
     'Đi học tiếng Nhật buổi tối T3, T5 từ 18:30', 'Không cử đi nhà máy Canon Quế Võ', 'Tài xế dự phòng cơ động'),
    (u_drv_tuan, 'DRV-0004', '010293847564', 'D', base_d + 680, 'FULL_TIME', ARRAY['vi','en'], 95, 'ON_TRIP', 'HANOI',
     NULL, NULL, 'Tài xế cố định Xe Dùng Chung chia ca 30H-777.55'),
    (u_drv_quyen_bus, 'DRV-0005', '010998811220', 'E', base_d + 600, 'FULL_TIME', ARRAY['vi'], 95, 'ON_DUTY', 'HANOI',
     'Chạy cố định tuyến trường học JS sáng/chiều, rảnh trưa 11:30–16:00', NULL, 'Bằng E chuyên lái xe 29–45 chỗ'),
    (u_drv_khoi_b2, 'DRV-0006', '010293847567', 'B2', base_d + 450, 'FULL_TIME', ARRAY['vi','ja'], 97, 'ON_DUTY', 'HANOI',
     'Giao tiếp tiếng Nhật N3 tốt', NULL, 'Bằng B2 lái xe 4–7 chỗ'),
    (u_drv_thang_16c, 'DRV-0007', '010293847568', 'D', base_d + 500, 'FULL_TIME', ARRAY['vi','en'], 94, 'ON_DUTY', 'HANOI',
     'Chuyên dòng DCar Limousine 16 chỗ đưa đón đoàn kỹ sư', NULL, 'Bằng D lái xe 10–30 chỗ'),
    (u_drv_huy_29c, 'DRV-0008', '010293847569', 'E', base_d + 520, 'FULL_TIME', ARRAY['vi','en'], 96, 'ON_DUTY', 'HANOI',
     NULL, NULL, 'Bằng E lái xe khách 29–34 chỗ'),
    (u_drv_truong_spare, 'DRV-0009', '010293847570', 'B2', base_d + 390, 'SPARE_DRIVER', ARRAY['vi'], 91, 'ON_DUTY', 'HANOI',
     NULL, NULL, 'Tài xế dự phòng hạng B2'),
    (u_drv_son_cx8, 'DRV-0010', '010293847571', 'D', base_d + 410, 'FULL_TIME', ARRAY['vi','ja','en'], 95, 'OFF_DUTY', 'HANOI',
     NULL, NULL, 'Tài xế cố định xe 30G-597.74'),
    (u_drv_chien_hp, 'DRV-HP-01', '031099887760', 'D', base_d + 480, 'FULL_TIME', ARRAY['vi','en'], 94, 'ON_TRIP', 'HAIPHONG',
     'Thường trú Đội xe Hải Phòng - chuyên khách Fujifilm & Nội Bài', NULL, 'Đội Hải Phòng'),
    (u_drv_expired_test, 'DRV-EXP-99', '010293849999', 'B2', base_d - 14, 'SPARE_DRIVER', ARRAY['vi'], 85, 'OFF_DUTY', 'HANOI',
     'Dữ liệu mẫu kiểm thử chặn bằng lái hết hạn', NULL, 'GPLX đã hết hạn để test rule chặn điều phối')
    ON CONFLICT (user_id) DO UPDATE SET
        employee_code = EXCLUDED.employee_code,
        license_class = EXCLUDED.license_class,
        license_expiry = EXCLUDED.license_expiry,
        driver_type = EXCLUDED.driver_type,
        spoken_languages = EXCLUDED.spoken_languages,
        safety_score = EXCLUDED.safety_score,
        shift_status = EXCLUDED.shift_status,
        branch_code = EXCLUDED.branch_code,
        personal_constraint_note = EXCLUDED.personal_constraint_note,
        restricted_client_note = EXCLUDED.restricted_client_note,
        notes = EXCLUDED.notes;

    -- ========================================================================
    -- STEP 3: UPSERT CLEAN, AUTHENTIC FLEET VEHICLES (VEHICLES MASTER)
    -- ========================================================================
    INSERT INTO vehicles (
        id, company_id, fixed_driver_id, code, plate_number, brand, model, color,
        seat_capacity, manufacture_year, branch_code, equipments,
        vehicle_category, status, current_odometer_km, fuel_norm_l_per_100km,
        inspection_expiry, insurance_expiry, next_maintenance_km,
        parked_watch_enabled, parked_anchor_lat, parked_anchor_lng,
        last_lat, last_lng, last_speed_kmh, last_heading, last_seen_at
    ) VALUES
    (v_camry, comp_canon, u_drv_hung, 'CAR-0001', '30K-888.99', 'Toyota', 'Camry 2.5Q Luxury', 'Black',
     4, 2024, 'HANOI', ARRAY['Wifi','Nước khoáng','ETC'], 'FIXED', 'ON_TRIP', 42725.0, 8.2,
     base_d + 180, base_d + 210, 45000, FALSE, NULL, NULL, 21.0985, 105.7882, 52.0, 20.0, NOW() - INTERVAL '1 minute'),

    (v_alphard, comp_sumitomo, u_drv_bao, 'CAR-0002', '30K-668.88', 'Toyota', 'Alphard Executive Lounge', 'Pearl White',
     6, 2025, 'HANOI', ARRAY['Ghế VIP','Wifi','ETC'], 'FIXED', 'PARKED_WATCH', 28438.0, 10.5,
     base_d + 240, base_d + 180, 30000, TRUE, 21.0245, 105.8569, 21.0245, 105.8569, 0.0, 180.0, NOW() - INTERVAL '2 minutes'),

    (v_fortuner_bk, comp_hq, u_drv_minh, 'CAR-0003', '30K-999.66', 'Toyota', 'Fortuner Legender (BU)', 'Silver',
     7, 2024, 'HANOI', ARRAY['ETC','Wifi'], 'BACKUP', 'ON_TRIP', 31265.0, 9.2,
     base_d + 300, base_d + 300, 35000, FALSE, NULL, NULL, 21.1180, 105.7760, 46.0, 340.0, NOW() - INTERVAL '1 minute'),

    (v_carnival_shared, comp_canon, u_drv_tuan, 'CAR-0004', '30H-777.55', 'Kia', 'Carnival Signature (Xe dùng chung ca)', 'Deep Blue',
     7, 2025, 'HANOI', ARRAY['DCar VIP','Wifi','ETC'], 'POOL', 'ON_TRIP', 38982.5, 9.4,
     base_d + 160, base_d + 190, 40000, FALSE, NULL, NULL, 21.0262, 105.8415, 38.0, 95.0, NOW() - INTERVAL '30 seconds'),

    (v_innova_pool, comp_sumitomo, NULL, 'CAR-0005', '30E-512.34', 'Toyota', 'Innova Cross Hybrid', 'Silver',
     7, 2025, 'HANOI', ARRAY['Hybrid','ETC','Wifi'], 'POOL', 'AVAILABLE', 19580.0, 6.5,
     base_d + 320, base_d + 290, 25000, FALSE, NULL, NULL, 21.0168, 105.7838, 0.0, 0.0, NOW() - INTERVAL '5 minutes'),

    (v_xpander_maint, comp_hq, NULL, 'CAR-0006', '30A-456.78', 'Mitsubishi', 'Xpander Cross (Đang nằm xưởng)', 'Bronze',
     7, 2022, 'HANOI', ARRAY['ETC'], 'BACKUP', 'MAINTENANCE', 54890.0, 7.4,
     base_d + 120, base_d + 140, 55000, FALSE, NULL, NULL, 20.9950, 105.8412, 0.0, 0.0, NOW() - INTERVAL '1 hour'),

    (v_camry_hv, comp_mizuho, u_drv_khoi_b2, 'CAR-0007', '30H-810.56', 'Toyota', 'Camry 2.5HV Hybrid', 'Black',
     4, 2025, 'HANOI', ARRAY['Hybrid','Wifi','ETC'], 'FIXED', 'AVAILABLE', 14210.0, 5.8,
     base_d + 260, base_d + 260, 20000, FALSE, NULL, NULL, 21.0259, 105.8562, 0.0, 90.0, NOW() - INTERVAL '4 minutes'),

    (v_transit_16, comp_hq, u_drv_thang_16c, 'CAR-0008', '29B-412.88', 'Ford', 'Transit DCar Limousine 16c', 'Black',
     16, 2024, 'HANOI', ARRAY['Loa mic','DCar VIP','Wifi'], 'POOL', 'AVAILABLE', 33400.0, 11.2,
     base_d + 210, base_d + 240, 35000, FALSE, NULL, NULL, 21.0310, 105.7835, 0.0, 0.0, NOW() - INTERVAL '6 minutes'),

    (v_county_29, comp_hq, u_drv_huy_29c, 'CAR-0009', '29B-689.29', 'Hyundai', 'County 29 chỗ Limousine', 'Gold-White',
     29, 2023, 'HANOI', ARRAY['Loa mic','Wifi'], 'POOL', 'AVAILABLE', 48900.0, 14.5,
     base_d + 190, base_d + 210, 50000, FALSE, NULL, NULL, 21.0172, 105.7845, 0.0, 0.0, NOW() - INTERVAL '10 minutes'),

    (v_cx8_repair, comp_panasonic, u_drv_son_cx8, 'CAR-0010', '30G-597.74', 'Mazda', 'CX-8 Premium AWD', 'Deep Crystal Blue',
     7, 2024, 'HANOI', ARRAY['Wifi','ETC'], 'FIXED', 'AVAILABLE', 39920.0, 8.8,
     base_d + 150, base_d + 180, 40000, FALSE, NULL, NULL, 20.9885, 105.8410, 0.0, 0.0, NOW() - INTERVAL '25 minutes'),

    (v_hiace_warmup, comp_hq, NULL, 'CAR-0011', '29K-098.73', 'Toyota', 'Hiace 10 chỗ VIP (Dự phòng)', 'Silver',
     10, 2023, 'HANOI', ARRAY['ETC','Wifi'], 'BACKUP', 'AVAILABLE', 27600.0, 10.2,
     base_d + 220, base_d + 220, 30000, FALSE, NULL, NULL, 21.0166, 105.7836, 0.0, 0.0, NOW() - INTERVAL '12 minutes'),

    (v_thaco_34, comp_hq, u_drv_quyen_bus, 'CAR-JS-01', '29K-098.60', 'THACO', 'Meadow 34 chỗ (Tuyến K)', 'White-Blue',
     34, 2024, 'HANOI', ARRAY['Loa mic','Tủ lạnh','Wifi'], 'POOL', 'AVAILABLE', 41250.0, 16.5,
     base_d + 200, base_d + 230, 45000, FALSE, NULL, NULL, 21.0755, 105.8010, 0.0, 0.0, NOW() - INTERVAL '5 minutes'),

    (v_innova_hp, comp_fujifilm, u_drv_chien_hp, 'CAR-HP-01', '15A-967.44', 'Toyota', 'Innova Venturer (Đội Hải Phòng)', 'Silver',
     7, 2023, 'HAIPHONG', ARRAY['ETC','Wifi'], 'POOL', 'ON_TRIP', 58340.0, 8.5,
     base_d + 175, base_d + 200, 60000, FALSE, NULL, NULL, 20.9105, 106.6750, 54.0, 45.0, NOW() - INTERVAL '1 minute'),

    (v_vios_expired_insp, comp_hq, NULL, 'CAR-EXP-99', '30F-112.99', 'Toyota', 'Vios G (Test Quá hạn Đăng kiểm)', 'Silver',
     4, 2020, 'HANOI', ARRAY['ETC'], 'BACKUP', 'AVAILABLE', 79800.0, 6.3,
     base_d - 10, base_d + 60, 80000, FALSE, NULL, NULL, 21.0164, 105.7834, 0.0, 0.0, NOW() - INTERVAL '3 hours')
    ON CONFLICT (id) DO UPDATE SET
        company_id = EXCLUDED.company_id,
        fixed_driver_id = EXCLUDED.fixed_driver_id,
        code = EXCLUDED.code,
        plate_number = EXCLUDED.plate_number,
        brand = EXCLUDED.brand,
        model = EXCLUDED.model,
        seat_capacity = EXCLUDED.seat_capacity,
        manufacture_year = EXCLUDED.manufacture_year,
        branch_code = EXCLUDED.branch_code,
        equipments = EXCLUDED.equipments,
        vehicle_category = EXCLUDED.vehicle_category,
        status = EXCLUDED.status,
        current_odometer_km = EXCLUDED.current_odometer_km,
        inspection_expiry = EXCLUDED.inspection_expiry,
        insurance_expiry = EXCLUDED.insurance_expiry,
        parked_watch_enabled = EXCLUDED.parked_watch_enabled,
        parked_anchor_lat = EXCLUDED.parked_anchor_lat,
        parked_anchor_lng = EXCLUDED.parked_anchor_lng,
        last_lat = EXCLUDED.last_lat,
        last_lng = EXCLUDED.last_lng,
        last_speed_kmh = EXCLUDED.last_speed_kmh,
        last_seen_at = EXCLUDED.last_seen_at;

    -- ========================================================================
    -- STEP 4: UPSERT CLEAN CORPORATE CUSTOMERS & SHARED POOL MEMBERS
    -- ========================================================================
    INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang, is_active) VALUES
    (u_pas_tanaka, comp_canon, 'tanaka@canon-vn.com', '0903888001', pw_hash, 'Tanaka Kenji (田中 健二)', 'PASSENGER', 'ja', TRUE),
    (u_pas_sato, comp_sumitomo, 'sato@sumitomo-vn.com', '0903888002', pw_hash, 'Sato Hiroshi (佐藤 博)', 'PASSENGER', 'ja', TRUE),
    (u_pas_lan, comp_canon, 'lan.nguyen@canon-vn.com', '0904555001', pw_hash, 'Nguyễn Phương Lan', 'PASSENGER', 'vi', TRUE),
    (u_pas_nam, comp_canon, 'nam.pham@canon-vn.com', '0904555002', pw_hash, 'Phạm Hải Nam', 'PASSENGER', 'vi', TRUE),
    (u_pas_huong, comp_canon, 'huong.le@canon-vn.com', '0904555003', pw_hash, 'Lê Mai Hương', 'PASSENGER', 'vi', TRUE),
    (u_pas_dung, comp_sumitomo, 'dung.vu@sumitomo-vn.com', '0904555004', pw_hash, 'Vũ Quốc Dũng', 'PASSENGER', 'en', TRUE),
    (u_pas_takahashi, comp_mizuho, 'takahashi@mizuho-vn.com', '0903888007', pw_hash, 'Takahashi Ken (高橋 健)', 'PASSENGER', 'ja', TRUE),
    (u_pas_kobayashi, comp_panasonic, 'kobayashi@panasonic-vn.com', '0903888008', pw_hash, 'Kobayashi Taro (小林 太郎)', 'PASSENGER', 'ja', TRUE)
    ON CONFLICT (id) DO UPDATE SET
        company_id = EXCLUDED.company_id,
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        role = 'PASSENGER',
        is_active = TRUE;

    INSERT INTO passenger_profiles (
        user_id, customer_code, customer_tier, dedicated_vehicle_id,
        default_pickup_address, default_pickup_lat, default_pickup_lng,
        default_dropoff_address, default_dropoff_lat, default_dropoff_lng,
        can_approve_ot, job_title
    ) VALUES
    (u_pas_tanaka, 'CUS-EXEC-01', 'EXECUTIVE_DEDICATED', v_camry,
     'Khu căn hộ Ciputra Tây Hồ, Hà Nội', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long, Đông Anh, Hà Nội', 21.1265, 105.7728,
     TRUE, 'General Director (代表取締役社長)'),
    (u_pas_sato, 'CUS-EXEC-02', 'EXECUTIVE_DEDICATED', v_alphard,
     'Khách sạn Lotte Center 54 Liễu Giai, Ba Đình', 21.0319, 105.8124,
     'Tòa nhà CornerStone Phan Chu Trinh, Hoàn Kiếm', 21.0245, 105.8569,
     TRUE, 'Managing Director (常務取締役)'),
    (u_pas_takahashi, 'CUS-EXEC-03', 'EXECUTIVE_DEDICATED', v_camry_hv,
     'Khách sạn Hotel du Parc, 84 Trần Nhân Tông', 21.0175, 105.8425,
     'Ngân hàng Mizuho - 63 Lý Thái Tổ, Hoàn Kiếm', 21.0259, 105.8562,
     TRUE, 'Branch General Manager (支店長)'),
    (u_pas_lan, 'CUS-SHAR-01', 'SHARED_POOL', v_carnival_shared,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     'Cục Thuế TP Hà Nội - 187 Giảng Võ', 21.0264, 105.8268,
     FALSE, 'Chuyên viên Kế toán Thuế (Nhóm Xe Chung Ca 1)'),
    (u_pas_nam, 'CUS-SHAR-02', 'SHARED_POOL', v_carnival_shared,
     'Cục Thuế TP Hà Nội - 187 Giảng Võ', 21.0264, 105.8268,
     'Ngân hàng Mizuho - 63 Lý Thái Tổ', 21.0259, 105.8562,
     FALSE, 'Trưởng nhóm Mua hàng (Nhóm Xe Chung Ca 2)'),
    (u_pas_huong, 'CUS-SHAR-03', 'SHARED_POOL', v_carnival_shared,
     'Ngân hàng Mizuho - 63 Lý Thái Tổ', 21.0259, 105.8562,
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     FALSE, 'Chuyên viên Xuất nhập khẩu (Nhóm Xe Chung Ca 3)'),
    (u_pas_dung, 'CUS-STAF-01', 'INTERNAL_STAFF', NULL,
     'Tòa nhà CornerStone Phan Chu Trinh', 21.0245, 105.8569,
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     TRUE, 'Trưởng phòng Đối ngoại'),
    (u_pas_kobayashi, 'CUS-GUES-01', 'EXTERNAL_GUEST', v_cx8_repair,
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     'Nhà máy Panasonic KCN Thăng Long, Đông Anh', 21.1242, 105.7765,
     FALSE, 'Chuyên gia Kỹ thuật Panasonic Osaka')
    ON CONFLICT (user_id) DO UPDATE SET
        customer_code = EXCLUDED.customer_code,
        customer_tier = EXCLUDED.customer_tier,
        dedicated_vehicle_id = EXCLUDED.dedicated_vehicle_id,
        default_pickup_address = EXCLUDED.default_pickup_address,
        default_dropoff_address = EXCLUDED.default_dropoff_address,
        can_approve_ot = EXCLUDED.can_approve_ot,
        job_title = EXCLUDED.job_title;

    INSERT INTO vehicle_shared_members (vehicle_id, user_id) VALUES
    (v_carnival_shared, u_pas_lan),
    (v_carnival_shared, u_pas_nam),
    (v_carnival_shared, u_pas_huong)
    ON CONFLICT DO NOTHING;

    -- ========================================================================
    -- STEP 5: CLEAN SAVED LOCATIONS & CORPORATE HOLIDAYS
    -- ========================================================================
    INSERT INTO saved_locations (company_id, name_vi, name_en, name_ja, address, lat, lng, geofence_radius_m, location_type)
    SELECT * FROM (VALUES
        (comp_canon, 'Nhà máy Canon Quế Võ - Bắc Ninh', 'Canon Que Vo Factory', 'キヤノン桂武工場（バクニン）', 'KCN Quế Võ, Phương Liễu, Quế Võ, Bắc Ninh', 21.1582::float8, 106.1185::float8, 250, 'FACTORY'),
        (comp_hq, 'Khách sạn Lotte Center 54 Liễu Giai', 'Lotte Center Hanoi Hotel', 'ロッテセンターハノイ', '54 Liễu Giai, Cống Vị, Ba Đình, Hà Nội', 21.0319::float8, 105.8124::float8, 150, 'HOTEL'),
        (comp_mizuho, 'Ngân hàng Mizuho - 63 Lý Thái Tổ', 'Mizuho Bank Hanoi Branch', 'みずほ銀行 ハノイ支店', '63 Lý Thái Tổ, Hoàn Kiếm, Hà Nội', 21.0259::float8, 105.8562::float8, 120, 'OFFICE'),
        (comp_hq, 'Cục Thuế TP Hà Nội - 187 Giảng Võ', 'Hanoi Tax Department', 'ハノイ市税務局', '187 Giảng Võ, Cát Linh, Đống Đa, Hà Nội', 21.0264::float8, 105.8268::float8, 120, 'OFFICE'),
        (comp_panasonic, 'KCN Thăng Long II - Yên Mỹ, Hưng Yên', 'Thang Long II Industrial Park', '第2タンロン工業団地（フンイエン）', 'Yên Mỹ, Hưng Yên', 20.9285::float8, 106.0412::float8, 280, 'FACTORY'),
        (comp_fujifilm, 'Nhà máy Fujifilm VSIP Hải Phòng', 'Fujifilm Manufacturing Hai Phong', '富士フイルム ハイフォン工場', 'KCN VSIP Thủy Nguyên, Hải Phòng', 20.9185::float8, 106.6712::float8, 250, 'FACTORY')
    ) AS v(cid, nvi, nen, nja, addr, la, ln, rad, ltype)
    WHERE NOT EXISTS (SELECT 1 FROM saved_locations sl WHERE sl.name_vi = v.nvi);

    DELETE FROM holidays;
    INSERT INTO holidays (company_id, holiday_date, name_vi, name_en, name_ja) VALUES
    (comp_canon, base_d + 7, 'Ngày Kiểm kê Nhà máy Định kỳ', 'Factory Inventory Holiday', '工場定期棚卸休業日'),
    (comp_hq, DATE '2027-01-01', 'Tết Dương Lịch 2027', 'New Year''s Day 2027', '2027年 元日'),
    (comp_hq, DATE '2027-02-06', 'Nghỉ Tết Nguyên Đán Đinh Mùi', 'Lunar New Year Holiday', '旧正月（テト）休暇');

    -- ========================================================================
    -- STEP 6: SEED 4 CLEAN RESOURCE BLOCKS (+07:00 ICT)
    -- ========================================================================
    INSERT INTO resource_blocks (vehicle_id, driver_id, block_type, start_time, end_time, title, note, created_by) VALUES
    -- 1. REPAIR today on CAR-0010 (30G-597.74) -> CAR-0003 (30K-999.66) runs BU replacement!
    (v_cx8_repair, NULL, 'REPAIR',
     ((base_d + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '18:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Bảo dưỡng định kỳ 40,000km tại Mazda Giải Phóng',
     'Đã điều xe dự phòng 30K-999.66 (Phạm Đức Minh) chạy BU thay thế và báo khách (m)', u_dispatcher),

    -- 2. ENGINE_WARMUP today 07:15 -> 07:45 on spare Hiace 10c (29K-098.73)
    (v_hiace_warmup, NULL, 'ENGINE_WARMUP',
     ((base_d + TIME '07:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '07:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nổ máy sạc ắc-quy & kiểm tra áp suất lốp đầu ca',
     'Checklist xe dự phòng định kỳ mỗi 3 ngày', u_dispatcher),

    -- 3. CUSTOMER_NOT_USING tomorrow on fixed monthly car CAR-0007 (30H-810.56) -> opens car for Spot/BU!
    (v_camry_hv, NULL, 'CUSTOMER_NOT_USING',
     (((base_d + 1) + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '19:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'GĐ Takahashi đi công tác Osaka — Mở xe tháng chạy Spot/BU',
     'Khách tháng báo nghỉ trên Customer App', u_pas_takahashi),

    -- 4. DRIVER_LEAVE on base_d + 2 for spare driver Bùi Xuân Trường
    (NULL, u_drv_truong_spare, 'DRIVER_LEAVE',
     (((base_d + 2) + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 2) + TIME '18:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nghỉ phép năm giải quyết việc gia đình',
     'Đã duyệt bởi Điều phối trưởng', u_dispatcher);

    -- ========================================================================
    -- STEP 7: SEED RECURRENCE RULE & 16 CONFLICT-FREE STANDARD DISPATCH TRIPS (+07:00 ICT)
    -- ========================================================================
    INSERT INTO recurrence_rules (id, frequency, days_of_week, until_date, skip_holidays, created_by) VALUES
    (r_exec_rule, 'WEEKDAYS', ARRAY[1,2,3,4,5], base_d + 14, TRUE, u_dispatcher);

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
    -- [YESTERDAY 1] Completed Executive Trip
    (gen_random_uuid(), 'TRP-STD-Y01', 'MONTHLY-CANON', comp_canon, r_exec_rule,
     v_camry, u_drv_hung, u_pas_tanaka, '0903888001',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Ciputra ⇄ Nhà máy Canon Bắc Thăng Long)',
     (((base_d - 1) + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d - 1) + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     42.0, 44.5, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '26 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Hoàn thành đúng giờ, không phát sinh OT', u_dispatcher),

    -- [YESTERDAY 2] Completed VIP Meeting Trip
    (gen_random_uuid(), 'TRP-STD-Y02', 'HĐ-1680', comp_sumitomo, NULL,
     v_alphard, u_drv_bao, u_pas_sato, '0903888002',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa GĐ Sato Hiroshi họp Bộ Kế hoạch & Đầu tư',
     (((base_d - 1) + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d - 1) + TIME '12:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     'Tòa nhà CornerStone Phan Chu Trinh', 21.0245, 105.8569,
     18.0, 19.2, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '25 hours',
     'CONTRACT_INVOICE', 0, 'ja', 'Ghế VIP', '[]'::jsonb, NULL, u_dispatcher),

    -- [TODAY 1] Executive Dedicated Recurring Trip (07:30 -> 17:30 ICT)
    (t_today_tanaka, 'TRP-STD-T01', 'MONTHLY-CANON', comp_canon, r_exec_rule,
     v_camry, u_drv_hung, u_pas_tanaka, '0903888001',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Ciputra ⇄ Nhà máy Canon Bắc Thăng Long)',
     ((base_d + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     42.0, 21.4, NULL, NULL, NULL, NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Lịch cố định Thứ 2 – Thứ 6', u_dispatcher),

    -- [TODAY 2, 3, 4] SHARED_POOL Back-to-Back Sequential Slots on 30H-777.55 (08:00-09:00, 09:00-10:00, 10:00-11:30 ICT!)
    (t_today_pool1, 'TRP-STD-T02', 'POOL-CA1', comp_canon, NULL,
     v_carnival_shared, u_drv_tuan, u_pas_lan, '0904555001',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 1 • Xe chung] Nguyễn Phương Lan nộp hồ sơ Cục Thuế HN',
     ((base_d + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     'Cục Thuế TP Hà Nội - 187 Giảng Võ', 21.0264, 105.8268,
     19.5, 20.1, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, 'Ca 1 kết thúc tại 187 Giảng Võ để đón tiếp Ca 2 lúc 09:00', u_dispatcher),

    (t_today_pool2, 'TRP-STD-T03', 'POOL-CA2', comp_canon, NULL,
     v_carnival_shared, u_drv_tuan, u_pas_nam, '0904555002',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 2 • Xe chung] Phạm Hải Nam đối soát LC tại Ngân hàng Mizuho',
     ((base_d + TIME '09:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '10:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Cục Thuế TP Hà Nội - 187 Giảng Võ', 21.0264, 105.8268,
     'Ngân hàng Mizuho - 63 Lý Thái Tổ', 21.0259, 105.8562,
     6.8, 7.0, NULL, NULL, NULL, NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '2 hours',
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, 'Nối tiếp sát giờ sau Ca 1 (09:00)', u_dispatcher),

    (t_today_pool3, 'TRP-STD-T04', 'POOL-CA3', comp_canon, NULL,
     v_carnival_shared, u_drv_tuan, u_pas_huong, '0904555003',
     FALSE, FALSE, NULL, NULL,
     'SHARED_POOL', '[Ca 3 • Xe chung] Lê Mai Hương nhận chứng từ Hải quan Nội Bài',
     ((base_d + TIME '10:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '11:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Ngân hàng Mizuho - 63 Lý Thái Tổ', 21.0259, 105.8562,
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     29.5, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '2 hours',
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, 'Nối tiếp sát giờ sau Ca 2 (10:00)', u_dispatcher),

    -- [TODAY 5] BU Backup Vehicle Replacement Demo (30K-999.66 replacing 30G-597.74 in REPAIR)
    (t_today_bu, 'TRP-STD-T05', 'MONTHLY-PANA-BU', comp_panasonic, NULL,
     v_fortuner_bk, u_drv_minh, u_pas_kobayashi, '0903888008',
     TRUE, TRUE, v_cx8_repair, 'Xe chính 30G-597.74 vào hãng bảo dưỡng cấp 40,000km',
     'EXECUTIVE_DEDICATED', 'Đưa đón Chuyên gia Kobayashi Taro (Chạy BU thay xe 30G-597.74)',
     ((base_d + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '16:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     'KCN Thăng Long, Đông Anh, Hà Nội', 21.1242, 105.7765,
     38.0, 19.5, NULL, NULL, NULL, NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, 'en', NULL, '[]'::jsonb, 'Đã gửi thông báo đổi xe BU & SĐT tài xế Minh cho khách (m)', u_dispatcher),

    -- [TODAY 6] VIP Airport Pickup + 3 Sequential Multi-Stop Waypoints + Cash Collect 2,600,000đ
    (t_today_vip, 'TRP-STD-T06', 'HĐ-1688', comp_sumitomo, NULL,
     v_alphard, u_drv_bao, u_pas_dung, '0904555004',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đón Đoàn Giám đốc Sumitomo Tokyo (Chuyến bay JL751 • Lộ trình 3 chặng)',
     ((base_d + TIME '13:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     'Tòa nhà CornerStone Phan Chu Trinh', 21.0245, 105.8569,
     41.0, 0.0, 'Mr. Yamaguchi Kenichi', 'Sumitomo Corp Tokyo', '+81-90-3344-5566', 'JL751', 'WELCOME MR. YAMAGUCHI - SUMITOMO',
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '1 hour',
     'CASH_DRIVER', 2600000, 'en', 'Ghế VIP',
     '[
       {"seq":1,"time":"13:30","location":"Sân bay Quốc tế Nội Bài - Ga Quốc tế T2","lat":21.2187,"lng":105.8042,"map_url":"https://maps.google.com/?q=21.2187,105.8042","note":"Cầm bảng đón tại Cột 10 sảnh Quốc tế đến","completed":false},
       {"seq":2,"time":"14:45","location":"Khách sạn Lotte Center 54 Liễu Giai","lat":21.0319,"lng":105.8124,"map_url":"https://maps.google.com/?q=21.0319,105.8124","note":"Dừng 20 phút gửi hành lý tại lễ tân","completed":false},
       {"seq":3,"time":"15:30","location":"Tòa nhà CornerStone Phan Chu Trinh","lat":21.0245,"lng":105.8569,"map_url":"https://maps.google.com/?q=21.0245,105.8569","note":"Họp Hội đồng & thu hộ 2,600,000đ tiền mặt","completed":false}
     ]'::jsonb,
     'Tài xế Bảo kiểm tra bảng tên đón khách và thu 2,600,000đ xuất phiếu thu.', u_dispatcher),

    -- [TODAY 7, 8, 9] 34-Seat Bus (CAR-JS-01 + Class E Driver) Morning Route + Midday MISSING_YELLOW + Afternoon Route
    (gen_random_uuid(), 'TRP-STD-T07', 'JS-TUYEN-K-AM', comp_hq, NULL,
     v_thaco_34, u_drv_quyen_bus, NULL, '02437778899',
     FALSE, FALSE, NULL, NULL,
     'INTERNAL_STAFF', 'Xe 34c Tuyến K — Đưa đón Ca Sáng (Ciputra → Trường Quốc tế Nhật Bản)',
     ((base_d + TIME '06:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '08:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     'Trường Quốc tế Nhật Bản (JIS) - Tố Hữu, Hà Đông', 20.9845, 105.7745,
     16.5, 16.8, NULL, NULL, NULL, NULL, NULL,
     'COMPLETED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '4 hours',
     'CONTRACT_INVOICE', 0, NULL, 'Loa mic', '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-T08', 'HĐ-1692', comp_canon, NULL,
     v_thaco_34, u_drv_quyen_bus, NULL, NULL,
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đoàn Sự kiện Giao lưu Văn hóa Mỹ Đình (Chờ Sales bổ sung SĐT trưởng đoàn)',
     ((base_d + TIME '11:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '15:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     '27 Quang Trung, Hoàn Kiếm, Hà Nội', 21.0225, 105.8489,
     'Trung tâm Hội nghị Quốc gia Mỹ Đình', 21.0055, 105.7872,
     22.0, 0.0, 'Đoàn Japan Foundation (28 khách)', 'Japan Foundation', NULL, NULL, NULL,
     'SCHEDULED', 'MISSING_YELLOW', '#EAB308', FALSE, NULL,
     'CASH_DRIVER', 3200000, NULL, 'Loa mic', '[]'::jsonb,
     'Tận dụng khung giờ trưa xe 34c rảnh. Tự động cảnh báo Vàng do thiếu SĐT liên hệ của khách.', u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-T09', 'JS-TUYEN-K-PM', comp_hq, NULL,
     v_thaco_34, u_drv_quyen_bus, NULL, '02437778899',
     FALSE, FALSE, NULL, NULL,
     'INTERNAL_STAFF', 'Xe 34c Tuyến K — Đưa đón Ca Chiều (Trường Quốc tế Nhật Bản → Ciputra)',
     ((base_d + TIME '16:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '18:15') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Trường Quốc tế Nhật Bản (JIS) - Tố Hữu, Hà Đông', 20.9845, 105.7745,
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     16.5, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '4 hours',
     'CONTRACT_INVOICE', 0, NULL, 'Loa mic', '[]'::jsonb, NULL, u_dispatcher),

    -- [TODAY 10 & 11] Hai Phong Branch Operations
    (gen_random_uuid(), 'TRP-STD-T10', 'HP-FJF-01', comp_fujifilm, NULL,
     v_innova_hp, u_drv_chien_hp, NULL, '0906112233',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', '[Đội Hải Phòng] Đưa đón Chuyên gia Fujifilm (Pullman HP → VSIP Thủy Nguyên)',
     ((base_d + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '12:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn Pullman Hải Phòng', 20.8588, 106.6882,
     'Nhà máy Fujifilm VSIP Hải Phòng', 20.9185, 106.6712,
     24.0, 24.5, 'Mr. Watanabe', 'Fujifilm Hai Phong', '0906112233', NULL, NULL,
     'IN_PROGRESS', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '2 hours',
     'CONTRACT_INVOICE', 0, 'en', NULL, '[]'::jsonb, NULL, u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-T11', 'HĐ-1695-HP', comp_fujifilm, NULL,
     v_innova_hp, u_drv_chien_hp, NULL, NULL,
     FALSE, FALSE, NULL, NULL,
     'INTERNAL_STAFF', '[Đội Hải Phòng] Kỹ sư khảo sát Cảng Lạch Huyện (Chờ chốt điểm đón & SĐT)',
     ((base_d + TIME '14:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Chờ xác nhận sảnh khách sạn Hải Phòng', 20.8588, 106.6882,
     'Cảng Quốc tế Lạch Huyện, Cát Hải, Hải Phòng', 20.8215, 106.8920,
     36.0, 0.0, NULL, 'Fujifilm Logistics', NULL, NULL, NULL,
     'SCHEDULED', 'MISSING_YELLOW', '#EAB308', FALSE, NULL,
     'CONTRACT_INVOICE', 0, NULL, NULL, '[]'::jsonb, 'Đã gán xe HP nhưng đang chờ điểm đón chính xác & SĐT', u_dispatcher),

    -- [TODAY & TOMORROW: 2 RED UNASSIGNED QUEUE BOOKINGS]
    (gen_random_uuid(), 'TRP-STD-RED01', 'HĐ-1701 (Khẩn)', comp_mizuho, NULL,
     NULL, NULL, NULL, '0903888099',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đón Phó Chủ tịch Mizuho Bank tại Sân bay Nội Bài T2',
     ((base_d + TIME '18:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     ((base_d + TIME '21:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 21.2187, 105.8042,
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     31.0, 0.0, 'Mr. Nishimura Koji', 'Mizuho Financial Group', '+81-80-9988-7766', 'NH897', 'MIZUHO BANK - MR. NISHIMURA',
     'SCHEDULED', 'ALERT_RED', '#EF4444', FALSE, NULL,
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb,
     'Đơn khẩn từ Sales: Yêu cầu gán xe Sedan/MPV sang và tài xế giao tiếp được Tiếng Nhật (JA).', u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-RED02', 'HĐ-1702 (Đoàn 16c)', comp_panasonic, NULL,
     NULL, NULL, NULL, '0904667788',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đoàn 14 Kỹ sư Panasonic đi KCN Thăng Long II Hưng Yên',
     (((base_d + 1) + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '12:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khách sạn Lotte Center 54 Liễu Giai', 21.0319, 105.8124,
     'KCN Thăng Long II - Yên Mỹ, Hưng Yên', 20.9285, 106.0412,
     48.0, 0.0, 'Đoàn Kỹ sư Panasonic (14 người)', 'Panasonic Vietnam', '0904667788', NULL, NULL,
     'SCHEDULED', 'ALERT_RED', '#EF4444', FALSE, NULL,
     'CONTRACT_INVOICE', 0, 'en', 'Loa mic', '[]'::jsonb,
     'Yêu cầu xếp xe >= 16 chỗ có Loa mic dẫn đoàn (bắt buộc lái xe bằng D hoặc E).', u_dispatcher),

    -- [TOMORROW: ORANGE HOLD_KEEP + RECURRING & 16-SEAT CONFIRMED TRIPS]
    (gen_random_uuid(), 'TRP-STD-HOLD01', 'HĐ-1690 (Keep)', comp_sumitomo, NULL,
     v_innova_pool, NULL, NULL, NULL,
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[KEEP XE TẠM] Đoàn NTT East khảo sát KCN Bắc Ninh (Chờ chốt lịch chi tiết)',
     (((base_d + 1) + TIME '08:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '17:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Chờ Sales cập nhật khách sạn đón', 21.0319, 105.8124,
     'KCN VSIP Từ Sơn, Bắc Ninh', 21.0785, 105.9480,
     62.0, 0.0, 'Đoàn NTT East Japan', 'NTT East', NULL, NULL, NULL,
     'SCHEDULED', 'HOLD_ORANGE', '#F97316', FALSE, NULL,
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb,
     'Sales nhờ giữ tạm xe Innova 30E-512.34, chiều khách gửi giờ bay & SĐT.', u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-W01', 'MONTHLY-CANON', comp_canon, r_exec_rule,
     v_camry, u_drv_hung, u_pas_tanaka, '0903888001',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Ciputra ⇄ Nhà máy Canon Bắc Thăng Long)',
     (((base_d + 1) + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 1) + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     42.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Lịch lặp Thứ 2 – Thứ 6', u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-W02', 'MONTHLY-CANON', comp_canon, r_exec_rule,
     v_camry, u_drv_hung, u_pas_tanaka, '0903888001',
     FALSE, FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Ciputra ⇄ Nhà máy Canon Bắc Thăng Long)',
     (((base_d + 2) + TIME '07:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 2) + TIME '17:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Khu căn hộ Ciputra Tây Hồ', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     42.0, 0.0, NULL, NULL, NULL, NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', 0, 'ja', NULL, '[]'::jsonb, 'Lịch lặp Thứ 2 – Thứ 6', u_dispatcher),

    (gen_random_uuid(), 'TRP-STD-W03', 'HĐ-1698', comp_sumitomo, NULL,
     v_transit_16, u_drv_thang_16c, u_pas_dung, '0904555004',
     FALSE, FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đoàn Kiểm toán Sumitomo khảo sát Nhà máy Đông Anh (DCar 16c)',
     (((base_d + 2) + TIME '08:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     (((base_d + 2) + TIME '15:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'),
     'Tòa nhà CornerStone Phan Chu Trinh', 21.0245, 105.8569,
     'KCN Bắc Thăng Long, Đông Anh, Hà Nội', 21.1265, 105.7728,
     45.0, 0.0, 'Đoàn Kiểm toán Tokyo (11 khách)', 'Sumitomo Audit Team', '0904555004', NULL, NULL,
     'SCHEDULED', 'READY_GREEN', '#16A34A', TRUE, NOW() - INTERVAL '1 hour',
     'CONTRACT_INVOICE', 0, 'en', 'Loa mic', '[]'::jsonb, NULL, u_dispatcher);

    -- ========================================================================
    -- STEP 8: MATCHING DAILY METRICS, ATTENDANCE/OT APPROVALS, ALERTS & CHAT
    -- ========================================================================
    INSERT INTO vehicle_daily_metrics (vehicle_id, driver_id, metric_date, odometer_start_km, odometer_end_km, odometer_driven_km, gps_driven_km, total_trips, driving_minutes) VALUES
    (v_camry, u_drv_hung, base_d, 42703.0, 42725.0, 22.0, 21.4, 1, 55),
    (v_carnival_shared, u_drv_tuan, base_d, 38955.0, 38982.5, 27.5, 27.1, 2, 75),
    (v_fortuner_bk, u_drv_minh, base_d, 31245.0, 31265.0, 20.0, 19.5, 1, 48),
    (v_thaco_34, u_drv_quyen_bus, base_d, 41233.0, 41250.0, 17.0, 16.8, 1, 50),
    (v_innova_hp, u_drv_chien_hp, base_d, 58315.0, 58340.0, 25.0, 24.5, 1, 42);

    INSERT INTO attendance_logs (
        driver_id, vehicle_id, passenger_id, work_date,
        check_in_at, check_in_lat, check_in_lng, odometer_start_km,
        check_out_at, check_out_lat, check_out_lng, odometer_end_km,
        working_minutes, ot_minutes, approval_status
    ) VALUES
    (u_drv_hung, v_camry, u_pas_tanaka, base_d - 1,
     (((base_d - 1) + TIME '07:00') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0762, 105.7995, 42658.0,
     (((base_d - 1) + TIME '19:30') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0762, 105.7995, 42703.0,
     750, 150, 'PENDING'),
    (u_drv_bao, v_alphard, u_pas_sato, base_d - 1,
     (((base_d - 1) + TIME '07:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0319, 105.8124, 28418.0,
     (((base_d - 1) + TIME '18:45') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0245, 105.8569, 28438.0,
     660, 90, 'PENDING'),
    (u_drv_hung, v_camry, u_pas_tanaka, base_d,
     ((base_d + TIME '07:05') AT TIME ZONE 'Asia/Ho_Chi_Minh'), 21.0762, 105.7995, 42703.0,
     NULL, NULL, NULL, NULL, 150, 0, 'APPROVED');

    INSERT INTO alerts (
        company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
        title_vi, title_en, title_ja, message_vi, message_en, message_ja, is_acknowledged
    ) VALUES
    (comp_panasonic, v_fortuner_bk, u_drv_minh, t_today_bu, 'BACKUP_SWAPPED', 'INFO',
     'Đã đổi sang Xe dự phòng (BU) 30K-999.66 (m)',
     'Swapped to Backup Vehicle (BU) 30K-999.66 (m)',
     '予備車両（BU）30K-999.66 へ変更・連絡済 (m)',
     'Xe chính 30G-597.74 bảo dưỡng cấp 40,000km — Xe dự phòng 30K-999.66 & TX Phạm Đức Minh đang phục vụ Chuyên gia Kobayashi.',
     'Primary vehicle 30G-597.74 in 40,000km service — Backup 30K-999.66 & driver Pham Duc Minh assigned.',
     '本車両 30G-597.74 定期点検のため、予備車両 30K-999.66（運転手：Minh）を手配済みです。',
     FALSE);

    INSERT INTO chat_rooms (id, company_id, trip_id, vehicle_id, room_type, name) VALUES
    (room_tanaka, comp_canon, t_today_tanaka, v_camry, 'DIRECT_DRIVER_PASSENGER', 'TGĐ Tanaka Kenji ⇄ TX Nguyễn Văn Hùng (30K-888.99)'),
    (room_pool, comp_canon, t_today_pool2, v_carnival_shared, 'DIRECT_DRIVER_PASSENGER', 'Nhóm Xe Dùng Chung 30H-777.55 ⇄ TX Hoàng Anh Tuấn');

    INSERT INTO chat_room_members (room_id, user_id) VALUES
    (room_tanaka, u_pas_tanaka), (room_tanaka, u_drv_hung), (room_tanaka, u_dispatcher),
    (room_pool, u_pas_nam), (room_pool, u_drv_tuan), (room_pool, u_dispatcher)
    ON CONFLICT DO NOTHING;

    INSERT INTO chat_messages (room_id, sender_id, original_lang, original_text, text_vi, text_en, text_ja) VALUES
    (room_tanaka, u_drv_hung, 'vi',
     'Em đã có mặt tại sảnh Ciputra đón Sếp đúng 07:30 ạ.',
     'Em đã có mặt tại sảnh Ciputra đón Sếp đúng 07:30 ạ.',
     'I have arrived at Ciputra lobby for your 07:30 pickup.',
     '07:30のお迎えのため、シプトラのロビーに到着しております。'),
    (room_pool, u_drv_tuan, 'vi',
     'Xe 30H-777.55 đã trả khách Ca 1 tại 187 Giảng Võ, sẵn sàng đón anh Nam Ca 2 lúc 09:00 ạ.',
     'Xe 30H-777.55 đã trả khách Ca 1 tại 187 Giảng Võ, sẵn sàng đón anh Nam Ca 2 lúc 09:00 ạ.',
     'Car 30H-777.55 finished Slot 1 at 187 Giang Vo and is ready for Mr. Nam Slot 2 at 09:00.',
     '車両30H-777.55は第1便の降車を完了し、09:00より第2便のお迎え準備が整いました。');
END $$;
