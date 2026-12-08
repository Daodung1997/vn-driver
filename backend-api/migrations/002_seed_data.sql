-- ============================================================================
-- VnDriveZ Realistic Enterprise Seed Data (VI / EN / JA)
-- Demo Password for ALL accounts: Password@123
-- ============================================================================

DO $$
DECLARE
    pw_hash TEXT := crypt('Password@123', gen_salt('bf', 10));

    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';

    dept_ops UUID := '22222222-2222-4222-8222-222222222201';
    dept_exec UUID := '22222222-2222-4222-8222-222222222202';
    dept_eng UUID := '22222222-2222-4222-8222-222222222203';
    dept_sales UUID := '22222222-2222-4222-8222-222222222204';

    u_admin UUID := '33333333-3333-4333-8333-333333333301';
    u_dispatcher UUID := '33333333-3333-4333-8333-333333333302';
    u_comp_admin UUID := '33333333-3333-4333-8333-333333333303';

    u_drv_hung UUID := '44444444-4444-4444-8444-444444444401';
    u_drv_bao UUID := '44444444-4444-4444-8444-444444444402';
    u_drv_minh UUID := '44444444-4444-4444-8444-444444444403';
    u_drv_tuan UUID := '44444444-4444-4444-8444-444444444404';

    u_pas_tanaka UUID := '55555555-5555-4555-8555-555555555501';
    u_pas_sato UUID := '55555555-5555-4555-8555-555555555502';
    u_pas_lan UUID := '55555555-5555-4555-8555-555555555503';
    u_pas_nam UUID := '55555555-5555-4555-8555-555555555504';
    u_pas_huong UUID := '55555555-5555-4555-8555-555555555505';
    u_pas_dung UUID := '55555555-5555-4555-8555-555555555506';

    v_camry UUID := '66666666-6666-4666-8666-666666666601';
    v_alphard UUID := '66666666-6666-4666-8666-666666666602';
    v_fortuner_bk UUID := '66666666-6666-4666-8666-666666666603';
    v_carnival_shared UUID := '66666666-6666-4666-8666-666666666604';
    v_innova_pool UUID := '66666666-6666-4666-8666-666666666605';
    v_xpander_bk UUID := '66666666-6666-4666-8666-666666666606';

    r_exec_rule UUID := '77777777-7777-4777-8777-777777777701';

    t_tanaka_am UUID := '88888888-8888-4888-8888-888888888801';
    t_shared_slot_a UUID := '88888888-8888-4888-8888-888888888802';
    t_shared_slot_b UUID := '88888888-8888-4888-8888-888888888803';
    t_shared_slot_c UUID := '88888888-8888-4888-8888-888888888804';
    t_vip_airport UUID := '88888888-8888-4888-8888-888888888805';
    t_staff_spot UUID := '88888888-8888-4888-8888-888888888806';
    t_tanaka_pm UUID := '88888888-8888-4888-8888-888888888807';

    room_tanaka UUID := '99999999-9999-4999-8999-999999999901';
    room_shared_a UUID := '99999999-9999-4999-8999-999999999902';
BEGIN
    IF EXISTS (SELECT 1 FROM companies WHERE id = comp_hq) THEN
        RETURN;
    END IF;

    -- 1. Companies
    INSERT INTO companies (id, code, name, company_type, tax_code, contact_person, contact_phone, address, default_lang, monthly_km_quota, over_km_rate_vnd, ot_hourly_rate_vnd) VALUES
    (comp_hq, 'VNDRIVEZ-HQ', 'VnDriveZ Mobility Vietnam Co., Ltd.', 'INTERNAL', '0109988776', 'Đào Văn Dũng', '0901234567', 'Tầng 18, Keangnam Landmark 72, Nam Từ Liêm, Hà Nội', 'vi', 99999, 0, 85000),
    (comp_canon, 'CANON-VN', 'Canon Vietnam Precision (KCN Bắc Thăng Long)', 'RENTAL_CLIENT', '0101234568', 'Yamamoto Ken / Lê Thu Hà', '02438812345', 'Lô A1, KCN Thăng Long, Đông Anh, Hà Nội', 'ja', 3000, 9000, 110000),
    (comp_sumitomo, 'SUMITOMO-VN', 'Sumitomo Corporation Vietnam', 'RENTAL_CLIENT', '0106655443', 'Sato Hiroshi', '02439334455', 'CornerStone Building, 16 Phan Chu Trinh, Hoàn Kiếm, Hà Nội', 'ja', 2600, 9500, 115000);

    -- 2. Departments
    INSERT INTO departments (id, company_id, code, name, cost_center) VALUES
    (dept_ops, comp_hq, 'DISPATCH-OPS', 'Trung tâm Điều phối & Quản lý Đội xe', 'CC-OPS-01'),
    (dept_exec, comp_canon, 'BOD-JP', 'Ban Tổng Giám Đốc (経営企画室)', 'CC-JP-001'),
    (dept_eng, comp_canon, 'RND-ENG', 'Khối Kỹ thuật & Mua hàng (技術購買部)', 'CC-ENG-002'),
    (dept_sales, comp_sumitomo, 'BIZ-DEV', 'Phòng Phát triển Kinh doanh & Đối ngoại', 'CC-BIZ-003');

    -- 3. Users
    INSERT INTO users (id, company_id, department_id, email, phone, password_hash, full_name, role, preferred_lang) VALUES
    (u_admin, comp_hq, dept_ops, 'admin@vndrivez.com', '0901000001', pw_hash, 'Quản Trị Hệ Thống (Admin)', 'SUPER_ADMIN', 'vi'),
    (u_dispatcher, comp_hq, dept_ops, 'dispatcher@vndrivez.com', '0901000002', pw_hash, 'Trần Thanh Tùng (Điều Phối)', 'DISPATCHER', 'vi'),
    (u_comp_admin, comp_canon, dept_exec, 'ga-manager@canon-vn.com', '0902000001', pw_hash, 'Lê Thu Hà (GA Manager)', 'COMPANY_ADMIN', 'ja'),

    (u_drv_hung, comp_hq, dept_ops, 'hung.driver@vndrivez.com', '0912345001', pw_hash, 'Nguyễn Văn Hùng', 'DRIVER', 'vi'),
    (u_drv_bao, comp_hq, dept_ops, 'bao.driver@vndrivez.com', '0912345002', pw_hash, 'Trần Quốc Bảo', 'DRIVER', 'vi'),
    (u_drv_minh, comp_hq, dept_ops, 'minh.backup@vndrivez.com', '0912345003', pw_hash, 'Phạm Đức Minh (Dự phòng)', 'DRIVER', 'vi'),
    (u_drv_tuan, comp_hq, dept_ops, 'tuan.shared@vndrivez.com', '0912345004', pw_hash, 'Hoàng Anh Tuấn', 'DRIVER', 'vi'),

    (u_pas_tanaka, comp_canon, dept_exec, 'tanaka@canon-vn.com', '0903888001', pw_hash, 'Tanaka Kenji (田中 健二)', 'PASSENGER', 'ja'),
    (u_pas_sato, comp_sumitomo, dept_sales, 'sato@sumitomo-vn.com', '0903888002', pw_hash, 'Sato Hiroshi (佐藤 博)', 'PASSENGER', 'ja'),
    (u_pas_lan, comp_canon, dept_eng, 'lan.nguyen@canon-vn.com', '0904555001', pw_hash, 'Nguyễn Phương Lan (Nhân viên A)', 'PASSENGER', 'vi'),
    (u_pas_nam, comp_canon, dept_eng, 'nam.pham@canon-vn.com', '0904555002', pw_hash, 'Phạm Hải Nam (Nhân viên B)', 'PASSENGER', 'vi'),
    (u_pas_huong, comp_canon, dept_eng, 'huong.le@canon-vn.com', '0904555003', pw_hash, 'Lê Mai Hương (Nhân viên C)', 'PASSENGER', 'vi'),
    (u_pas_dung, comp_sumitomo, dept_sales, 'dung.vu@sumitomo-vn.com', '0904555004', pw_hash, 'Vũ Quốc Dũng (Đối ngoại)', 'PASSENGER', 'en');

    -- 4. Driver Profiles
    INSERT INTO driver_profiles (user_id, employee_code, license_number, license_class, license_expiry, driver_type, spoken_languages, safety_score, shift_status, notes) VALUES
    (u_drv_hung, 'DRV-0001', '010293847561', 'D', CURRENT_DATE + INTERVAL '540 days', 'FULL_TIME', ARRAY['vi','ja','en'], 96, 'ON_TRIP', 'Tài xế cố định phục vụ TGĐ Tanaka Kenji'),
    (u_drv_bao, 'DRV-0002', '010293847562', 'D', CURRENT_DATE + INTERVAL '420 days', 'FULL_TIME', ARRAY['vi','en'], 94, 'ON_DUTY', 'Tài xế cố định dòng xe MPV VIP Alphard'),
    (u_drv_minh, 'DRV-0003', '010293847563', 'D', CURRENT_DATE + INTERVAL '310 days', 'SPARE_DRIVER', ARRAY['vi','en'], 91, 'ON_DUTY', 'Tài xế dự phòng cơ động thay thế trong 20 phút'),
    (u_drv_tuan, 'DRV-0004', '010293847564', 'D', CURRENT_DATE + INTERVAL '680 days', 'FULL_TIME', ARRAY['vi','en'], 93, 'ON_TRIP', 'Tài xế cố định Xe Dùng Chung theo khung giờ (30H-777.55)');

    -- 5. Vehicles (FIXED paired 1-1 with Driver, BACKUP spare, POOL shared sequentially by time-slots)
    INSERT INTO vehicles (
        id, company_id, fixed_driver_id, code, plate_number, brand, model, color,
        seat_capacity, vehicle_category, status, current_odometer_km, fuel_norm_l_per_100km,
        inspection_expiry, insurance_expiry, next_maintenance_km,
        parked_watch_enabled, parked_anchor_lat, parked_anchor_lng,
        last_lat, last_lng, last_speed_kmh, last_heading, last_seen_at
    ) VALUES
    (v_camry, comp_canon, u_drv_hung, 'CAR-0001', '30K-888.99', 'Toyota', 'Camry 2.5Q Luxury', 'Black',
     4, 'FIXED', 'ON_TRIP', 42680.5, 8.2,
     CURRENT_DATE + INTERVAL '180 days', CURRENT_DATE + INTERVAL '210 days', 45000,
     FALSE, NULL, NULL,
     21.0815, 105.8142, 48.5, 35.0, NOW() - INTERVAL '1 minute'),

    (v_alphard, comp_sumitomo, u_drv_bao, 'CAR-0002', '30K-668.88', 'Toyota', 'Alphard Executive Lounge', 'Pearl White',
     6, 'FIXED', 'PARKED_WATCH', 28410.0, 10.5,
     CURRENT_DATE + INTERVAL '240 days', CURRENT_DATE + INTERVAL '95 days', 30000,
     TRUE, 21.0245, 105.8569,
     21.0245, 105.8569, 0.0, 180.0, NOW() - INTERVAL '2 minutes'),

    (v_fortuner_bk, comp_hq, u_drv_minh, 'CAR-0003', '30K-999.66', 'Toyota', 'Fortuner Legender', 'Silver',
     7, 'BACKUP', 'AVAILABLE', 31200.0, 9.2,
     CURRENT_DATE + INTERVAL '300 days', CURRENT_DATE + INTERVAL '300 days', 35000,
     FALSE, NULL, NULL,
     21.0168, 105.7838, 0.0, 90.0, NOW() - INTERVAL '5 minutes'),

    (v_carnival_shared, comp_canon, u_drv_tuan, 'CAR-0004', '30H-777.55', 'Kia', 'Carnival Signature (Xe dùng chung ca)', 'Deep Blue',
     7, 'POOL', 'ON_TRIP', 38940.2, 9.4,
     CURRENT_DATE + INTERVAL '22 days', CURRENT_DATE + INTERVAL '150 days', 40000,
     FALSE, NULL, NULL,
     21.0352, 105.8124, 42.0, 115.0, NOW() - INTERVAL '30 seconds'),

    (v_innova_pool, comp_sumitomo, NULL, 'CAR-0005', '30E-512.34', 'Toyota', 'Innova Cross Hybrid', 'Silver',
     7, 'POOL', 'AVAILABLE', 19540.0, 6.5,
     CURRENT_DATE + INTERVAL '320 days', CURRENT_DATE + INTERVAL '290 days', 20000,
     FALSE, NULL, NULL,
     21.0285, 105.8542, 0.0, 0.0, NOW() - INTERVAL '8 minutes'),

    (v_xpander_bk, comp_hq, NULL, 'CAR-0006', '30A-456.78', 'Mitsubishi', 'Xpander Cross', 'Bronze',
     7, 'BACKUP', 'MAINTENANCE', 54890.0, 7.4,
     CURRENT_DATE + INTERVAL '120 days', CURRENT_DATE + INTERVAL '140 days', 55000,
     FALSE, NULL, NULL,
     21.0165, 105.7840, 0.0, 0.0, NOW() - INTERVAL '2 hours');

    -- 6. Passenger Profiles (4 Customer Tiers)
    INSERT INTO passenger_profiles (
        user_id, customer_code, customer_tier, dedicated_vehicle_id,
        default_pickup_address, default_pickup_lat, default_pickup_lng,
        default_dropoff_address, default_dropoff_lat, default_dropoff_lng,
        can_approve_ot, job_title
    ) VALUES
    (u_pas_tanaka, 'CUS-EXEC-01', 'EXECUTIVE_DEDICATED', v_camry,
     'Khu đô thị Ciputra, Tây Hồ, Hà Nội', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long, Đông Anh, Hà Nội', 21.1265, 105.7728,
     TRUE, 'General Director (代表取締役社長)'),
    (u_pas_sato, 'CUS-EXEC-02', 'EXECUTIVE_DEDICATED', v_alphard,
     'Somerset Grand Hanoi, 49 Hai Bà Trưng, Hoàn Kiếm', 21.0258, 105.8465,
     'CornerStone Building, 16 Phan Chu Trinh, Hoàn Kiếm', 21.0245, 105.8569,
     TRUE, 'Managing Director (常務取締役)'),
    -- 3 Employees (A, B, C) assigned to share CAR-0004 (30H-777.55) by sequential time slots!
    (u_pas_lan, 'CUS-SHAR-01', 'SHARED_POOL', v_carnival_shared,
     'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
     'Cục Thuế TP Hà Nội, 187 Giảng Võ', 21.0264, 105.8268,
     FALSE, 'Chuyên viên Kế toán Thuế (Nhóm Xe Chung)'),
    (u_pas_nam, 'CUS-SHAR-02', 'SHARED_POOL', v_carnival_shared,
     '187 Giảng Võ, Ba Đình, Hà Nội', 21.0264, 105.8268,
     'Ngân hàng Mizuho - 63 Lý Thái Tổ, Hoàn Kiếm', 21.0259, 105.8562,
     FALSE, 'Trưởng nhóm Mua hàng (Nhóm Xe Chung)'),
    (u_pas_huong, 'CUS-SHAR-03', 'SHARED_POOL', v_carnival_shared,
     '63 Lý Thái Tổ, Hoàn Kiếm, Hà Nội', 21.0259, 105.8562,
     'Kho Logistics Nội Bài, Sóc Sơn', 21.2095, 105.7980,
     FALSE, 'Chuyên viên Xuất nhập khẩu (Nhóm Xe Chung)'),
    (u_pas_dung, 'CUS-STAF-01', 'INTERNAL_STAFF', NULL,
     '16 Phan Chu Trinh, Hoàn Kiếm, Hà Nội', 21.0245, 105.8569,
     'Sân bay Quốc tế Nội Bài (Nhà ga T2)', 21.2187, 105.8042,
     TRUE, 'External Relations Lead');

    -- Link A, B, C to Shared Vehicle CAR-0004
    INSERT INTO vehicle_shared_members (vehicle_id, user_id) VALUES
    (v_carnival_shared, u_pas_lan),
    (v_carnival_shared, u_pas_nam),
    (v_carnival_shared, u_pas_huong);

    -- 7. Saved Locations Master
    INSERT INTO saved_locations (company_id, name_vi, name_en, name_ja, address, lat, lng, geofence_radius_m, location_type) VALUES
    (comp_canon, 'Nhà máy Canon Bắc Thăng Long', 'Canon Thang Long Factory', 'キヤノン北タンロン工場', 'Lô A1, KCN Bắc Thăng Long, Đông Anh, Hà Nội', 21.1265, 105.7728, 250, 'FACTORY'),
    (comp_canon, 'Khu căn hộ Ciputra Tây Hồ', 'Ciputra Residence Tay Ho', 'シプトラ・レジデンス西湖', 'Phú Thượng, Tây Hồ, Hà Nội', 21.0762, 105.7995, 150, 'RESIDENCE'),
    (comp_hq, 'Sân bay Quốc tế Nội Bài - Ga Quốc tế T2', 'Noi Bai International Airport T2', 'ノイバイ国際空港 第2ターミナル', 'Phú Minh, Sóc Sơn, Hà Nội', 21.2187, 105.8042, 300, 'AIRPORT'),
    (comp_sumitomo, 'Tòa nhà CornerStone Phan Chu Trinh', 'CornerStone Office Building', 'コーナーストーンビル本社', '16 Phan Chu Trinh, Hoàn Kiếm, Hà Nội', 21.0245, 105.8569, 120, 'OFFICE');

    -- 8. Work Schedules & Holidays
    INSERT INTO work_schedules (company_id, name, start_time, end_time, working_days, ot1_multiplier, ot2_multiplier, ot3_multiplier) VALUES
    (comp_canon, 'Lịch chuẩn Chuyên gia Nhật (T2-T6 07:30-17:30)', '07:30', '17:30', ARRAY[1,2,3,4,5], 1.5, 2.0, 3.0),
    (comp_sumitomo, 'Lịch Văn phòng Hoàn Kiếm (T2-T6 08:00-17:00)', '08:00', '17:00', ARRAY[1,2,3,4,5], 1.5, 2.0, 3.0);

    INSERT INTO holidays (company_id, holiday_date, name_vi, name_en, name_ja) VALUES
    (comp_canon, DATE_TRUNC('year', CURRENT_DATE)::DATE, 'Tết Dương Lịch', 'New Year''s Day', '元日'),
    (comp_canon, CURRENT_DATE + INTERVAL '14 days', 'Ngày Kiểm kê Nhà máy Canon', 'Canon Factory Inventory Holiday', '工場棚卸休業日');

    -- 9. Recurrence Rules & Dispatch Trips
    INSERT INTO recurrence_rules (id, frequency, days_of_week, until_date, skip_holidays, created_by) VALUES
    (r_exec_rule, 'WEEKDAYS', ARRAY[1,2,3,4,5], CURRENT_DATE + INTERVAL '60 days', TRUE, u_dispatcher);

    INSERT INTO dispatch_trips (
        id, trip_code, company_id, recurrence_rule_id, vehicle_id, driver_id, primary_passenger_id,
        trip_category, title, scheduled_start, scheduled_end, actual_start,
        pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng,
        estimated_km, actual_km, is_carpool, max_passengers, booked_seats, status, color_tag, notes, created_by
    ) VALUES
    -- 1) Executive 1-1 Dedicated Car (Camry 30K-888.99)
    (t_tanaka_am, 'TRP-2026-0001', comp_canon, r_exec_rule, v_camry, u_drv_hung, u_pas_tanaka,
     'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Sáng)',
     DATE_TRUNC('day', NOW()) + INTERVAL '7 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '8 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '7 hours 25 minutes',
     'Ciputra Residence E4, Tây Hồ, Hà Nội', 21.0762, 105.7995,
     'Nhà máy Canon Bắc Thăng Long, Đông Anh', 21.1265, 105.7728,
     16.5, 17.2, FALSE, 1, 1, 'COMPLETED', '#1D4ED8',
     'Xe cố định 1-1 chuyên trách TGĐ Tanaka', u_dispatcher),

    -- 2) Shared Vehicle (30H-777.55) Sequential Time-Slots:
    --    Slot A: 08:00 -> 09:00 (Nguyễn Phương Lan)
    (t_shared_slot_a, 'TRP-2026-0002', comp_canon, NULL, v_carnival_shared, u_drv_tuan, u_pas_lan,
     'SHARED_POOL', '[Ca 08:00-09:00] NV A (Phương Lan): Nộp hồ sơ Cục Thuế',
     DATE_TRUNC('day', NOW()) + INTERVAL '8 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '9 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '8 hours 00 minutes',
     'Văn phòng Cầu Giấy, Hà Nội', 21.0288, 105.7905,
     'Cục Thuế TP Hà Nội - 187 Giảng Võ', 21.0264, 105.8268,
     8.4, 8.6, FALSE, 1, 1, 'COMPLETED', '#7C3AED',
     'Xe dùng chung 30H-777.55 — Ca 1 (08h-09h): Phương Lan đi một mình', u_dispatcher),

    --    Slot B: 09:00 -> 10:00 (Phạm Hải Nam)
    (t_shared_slot_b, 'TRP-2026-0003', comp_canon, NULL, v_carnival_shared, u_drv_tuan, u_pas_nam,
     'SHARED_POOL', '[Ca 09:00-10:00] NV B (Hải Nam): Giao dịch Ngân hàng Mizuho',
     DATE_TRUNC('day', NOW()) + INTERVAL '9 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '10 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '9 hours 02 minutes',
     '187 Giảng Võ, Ba Đình, Hà Nội', 21.0264, 105.8268,
     'Mizuho Bank - 63 Lý Thái Tổ, Hoàn Kiếm', 21.0259, 105.8562,
     6.2, 6.5, FALSE, 1, 1, 'IN_PROGRESS', '#7C3AED',
     'Xe dùng chung 30H-777.55 — Ca 2 nối tiếp (09h-10h): Hải Nam sử dụng', u_dispatcher),

    --    Slot C: 10:00 -> 11:00 (Lê Mai Hương)
    (t_shared_slot_c, 'TRP-2026-0004', comp_canon, NULL, v_carnival_shared, u_drv_tuan, u_pas_huong,
     'SHARED_POOL', '[Ca 10:00-11:00] NV C (Mai Hương): Kiểm tra Kho Hải Quan',
     DATE_TRUNC('day', NOW()) + INTERVAL '10 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '11 hours 00 minutes',
     NULL,
     '63 Lý Thái Tổ, Hoàn Kiếm, Hà Nội', 21.0259, 105.8562,
     'Kho Logistics Nội Bài, Sóc Sơn', 21.2095, 105.7980,
     26.0, 0, FALSE, 1, 1, 'SCHEDULED', '#7C3AED',
     'Xe dùng chung 30H-777.55 — Ca 3 nối tiếp (10h-11h): Mai Hương sử dụng', u_dispatcher),

    -- 3) External VIP Guest Airport Pickup
    (t_vip_airport, 'TRP-2026-0005', comp_sumitomo, NULL, v_innova_pool, u_drv_minh, u_pas_dung,
     'EXTERNAL_GUEST', 'Đón Đoàn Khách VIP Tokyo (Chuyến bay JL751)',
     DATE_TRUNC('day', NOW()) + INTERVAL '13 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '15 hours 30 minutes',
     NULL,
     'Sân bay Quốc tế Nội Bài - Sảnh A2 Ga Quốc tế T2', 21.2187, 105.8042,
     'Khách sạn Lotte Center & Trụ sở CornerStone', 21.0245, 105.8569,
     34.0, 0, FALSE, 4, 3, 'SCHEDULED', '#D97706',
     'Tài xế cầm bảng đón tên tại cột số 10 Ga đến Quốc tế T2', u_dispatcher),

    -- 4) Individual Staff Spot Business Trip using Backup Car
    (t_staff_spot, 'TRP-2026-0006', comp_sumitomo, NULL, v_fortuner_bk, u_drv_minh, u_pas_dung,
     'INTERNAL_STAFF', 'Công tác Sở Kế Hoạch & Đầu Tư Hà Nội',
     DATE_TRUNC('day', NOW()) + INTERVAL '15 hours 45 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '17 hours 15 minutes',
     NULL,
     '16 Phan Chu Trinh, Hoàn Kiếm, Hà Nội', 21.0245, 105.8569,
     '258 Võ Chí Công, Tây Hồ, Hà Nội', 21.0672, 105.8048,
     18.0, 0, FALSE, 4, 1, 'SCHEDULED', '#059669',
     'Điều động xe dự phòng Fortuner 30K-999.66 hỗ trợ nhân viên công tác lẻ', u_dispatcher),

    -- 5) Executive Return Trip Evening
    (t_tanaka_pm, 'TRP-2026-0007', comp_canon, r_exec_rule, v_camry, u_drv_hung, u_pas_tanaka,
     'EXECUTIVE_DEDICATED', 'Đón TGĐ Tanaka Kenji về Ciputra (Chiều)',
     DATE_TRUNC('day', NOW()) + INTERVAL '17 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '18 hours 30 minutes',
     NULL,
     'Nhà máy Canon Bắc Thăng Long, Đông Anh', 21.1265, 105.7728,
     'Ciputra Residence E4, Tây Hồ, Hà Nội', 21.0762, 105.7995,
     16.5, 0, FALSE, 1, 1, 'SCHEDULED', '#1D4ED8',
     'Lịch cố định buổi chiều', u_dispatcher);

    UPDATE dispatch_trips SET
        guest_name = 'Mr. Kobayashi Takashi & Partner',
        guest_company = 'Sumitomo Heavy Industries Tokyo',
        guest_phone = '+81-90-1234-5678',
        flight_code = 'JL751',
        welcome_sign_text = 'SUMITOMO CORP - MR. KOBAYASHI TAKASHI',
        is_backup_driver = TRUE
    WHERE id = t_vip_airport;

    -- Seed recurring executive schedule across week for Google Calendar view
    INSERT INTO dispatch_trips (
        trip_code, company_id, recurrence_rule_id, vehicle_id, driver_id, primary_passenger_id,
        trip_category, title, scheduled_start, scheduled_end,
        pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng,
        estimated_km, actual_km, is_carpool, max_passengers, booked_seats, status, color_tag, created_by
    )
    SELECT
        'TRP-REC-' || d::TEXT || '-AM',
        comp_canon, r_exec_rule, v_camry, u_drv_hung, u_pas_tanaka,
        'EXECUTIVE_DEDICATED', 'Đưa đón TGĐ Tanaka Kenji (Định kỳ)',
        DATE_TRUNC('day', NOW()) + (d || ' days')::INTERVAL + INTERVAL '7 hours 30 minutes',
        DATE_TRUNC('day', NOW()) + (d || ' days')::INTERVAL + INTERVAL '8 hours 30 minutes',
        'Ciputra Residence E4, Tây Hồ', 21.0762, 105.7995,
        'Nhà máy Canon Bắc Thăng Long', 21.1265, 105.7728,
        16.5, CASE WHEN d < 0 THEN 16.8 ELSE 0 END,
        FALSE, 1, 1,
        CASE WHEN d < 0 THEN 'COMPLETED' ELSE 'SCHEDULED' END,
        '#1D4ED8', u_dispatcher
    FROM generate_series(-2, 4) AS d
    WHERE d <> 0;

    -- 10. Daily Vehicle Km Metrics
    INSERT INTO vehicle_daily_metrics (vehicle_id, driver_id, metric_date, odometer_start_km, odometer_end_km, odometer_driven_km, gps_driven_km, total_trips, driving_minutes) VALUES
    (v_camry, u_drv_hung, CURRENT_DATE, 42615.0, 42680.5, 65.5, 64.8, 3, 108),
    (v_alphard, u_drv_bao, CURRENT_DATE, 28362.0, 28410.0, 48.0, 47.6, 2, 85),
    (v_carnival_shared, u_drv_tuan, CURRENT_DATE, 38885.0, 38940.2, 55.2, 54.6, 3, 112),
    (v_fortuner_bk, u_drv_minh, CURRENT_DATE, 31182.0, 31200.0, 18.0, 18.1, 1, 35),
    (v_camry, u_drv_hung, CURRENT_DATE - INTERVAL '1 day', 42520.0, 42615.0, 95.0, 94.2, 4, 165);

    -- Sample Route Polyline Points for Camry today
    INSERT INTO vehicle_telemetry_logs (vehicle_id, driver_id, trip_id, lat, lng, speed_kmh, heading, delta_km, recorded_at) VALUES
    (v_camry, u_drv_hung, t_tanaka_am, 21.0762, 105.7995, 0.0, 45.0, 0.0, NOW() - INTERVAL '25 minutes'),
    (v_camry, u_drv_hung, t_tanaka_am, 21.0834, 105.8128, 52.0, 38.0, 1.8, NOW() - INTERVAL '18 minutes'),
    (v_camry, u_drv_hung, t_tanaka_am, 21.0958, 105.8205, 68.0, 12.0, 2.4, NOW() - INTERVAL '12 minutes'),
    (v_camry, u_drv_hung, t_tanaka_am, 21.1120, 105.7980, 60.0, 325.0, 3.1, NOW() - INTERVAL '6 minutes'),
    (v_camry, u_drv_hung, t_tanaka_am, 21.1210, 105.7810, 48.5, 310.0, 2.2, NOW() - INTERVAL '1 minute');

    -- 11. Attendance Logs
    INSERT INTO attendance_logs (
        driver_id, vehicle_id, passenger_id, work_date,
        check_in_at, check_in_lat, check_in_lng, odometer_start_km,
        check_out_at, check_out_lat, check_out_lng, odometer_end_km,
        working_minutes, ot_minutes, usage_type, approval_status, adjustment_reason
    ) VALUES
    (u_drv_hung, v_camry, u_pas_tanaka, CURRENT_DATE - INTERVAL '1 day',
     DATE_TRUNC('day', NOW() - INTERVAL '1 day') + INTERVAL '6 hours 45 minutes', 21.0762, 105.7995, 42520.0,
     DATE_TRUNC('day', NOW() - INTERVAL '1 day') + INTERVAL '20 hours 30 minutes', 21.0762, 105.7995, 42615.0,
     765, 180, 'BUSINESS', 'PENDING', 'Phục vụ TGĐ Tanaka tiếp đối tác ăn tối tại khách sạn Lotte đến 20:30'),
    (u_drv_bao, v_alphard, u_pas_sato, CURRENT_DATE - INTERVAL '1 day',
     DATE_TRUNC('day', NOW() - INTERVAL '1 day') + INTERVAL '7 hours 30 minutes', 21.0258, 105.8465, 28290.0,
     DATE_TRUNC('day', NOW() - INTERVAL '1 day') + INTERVAL '19 hours 15 minutes', 21.0258, 105.8465, 28362.0,
     645, 135, 'BUSINESS', 'PENDING', 'Đợi sếp họp hội nghị Hiệp hội Doanh nghiệp Nhật Bản JCCI'),
    (u_drv_hung, v_camry, u_pas_tanaka, CURRENT_DATE,
     DATE_TRUNC('day', NOW()) + INTERVAL '6 hours 50 minutes', 21.0762, 105.7995, 42615.0,
     NULL, NULL, NULL, NULL,
     240, 0, 'BUSINESS', 'PENDING', NULL);

    -- 12. Smart Alerts
    INSERT INTO alerts (
        company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
        title_vi, title_en, title_ja,
        message_vi, message_en, message_ja,
        lat, lng, is_acknowledged
    ) VALUES
    (comp_sumitomo, v_alphard, u_drv_bao, NULL, 'PARKED_MOVEMENT', 'CRITICAL',
     'Cảnh báo: Xe 30K-668.88 dịch chuyển khi đang bật Đỗ Chờ!',
     'Alert: Vehicle 30K-668.88 moved while Parked Watch was active!',
     '警告：駐車監視モード中の車両 30K-668.88 が移動しました！',
     'Xe Toyota Alphard (30K-668.88) vừa di chuyển 140m khỏi vị trí neo 16 Phan Chu Trinh lúc khách đang họp.',
     'Toyota Alphard (30K-668.88) moved 140m from anchor point 16 Phan Chu Trinh while passenger was in meeting.',
     'お客様が会議中に、アルファード（30K-668.88）が待機地点（16 Phan Chu Trinh）から140m移動しました。',
     21.0252, 105.8576, FALSE),
    (comp_canon, v_carnival_shared, u_drv_tuan, t_shared_slot_b, 'DOCUMENT_EXPIRY', 'WARNING',
     'Sắp đến hạn đăng kiểm xe dùng chung 30H-777.55 (còn 22 ngày)',
     'Inspection expiring soon for shared car 30H-777.55 (22 days left)',
     '共用車両 30H-777.55 の車検期限が近づいています（残り22日）',
     'Đề xuất xếp lịch bảo dưỡng & điều động xe dự phòng 30K-999.66 thay thế cho các ca 8h-11h.',
     'Recommend scheduling inspection and swapping with backup vehicle 30K-999.66.',
     '点検スケジュールを設定し、予備車両 30K-999.66 への代替手配を推奨します。',
     21.0352, 105.8124, FALSE);

    -- 13. Multilingual Chat Rooms & Messages
    INSERT INTO chat_rooms (id, company_id, trip_id, vehicle_id, room_type, name) VALUES
    (room_tanaka, comp_canon, t_tanaka_am, v_camry, 'DIRECT_DRIVER_PASSENGER', 'TGĐ Tanaka Kenji ⇄ Tài xế Hùng (30K-888.99)'),
    (room_shared_a, comp_canon, t_shared_slot_b, v_carnival_shared, 'DIRECT_DRIVER_PASSENGER', '[Ca 09:00-10:00] Hải Nam ⇄ Tài xế Tuấn (30H-777.55)');

    INSERT INTO chat_room_members (room_id, user_id) VALUES
    (room_tanaka, u_pas_tanaka),
    (room_tanaka, u_drv_hung),
    (room_tanaka, u_dispatcher),
    (room_shared_a, u_pas_nam),
    (room_shared_a, u_drv_tuan),
    (room_shared_a, u_dispatcher);

    INSERT INTO chat_messages (room_id, sender_id, message_type, original_lang, original_text, text_vi, text_en, text_ja, created_at) VALUES
    (room_tanaka, u_drv_hung, 'TEXT', 'vi',
     'Chào buổi sáng Sếp Tanaka, em đã đỗ xe Camry 30K-888.99 trước sảnh E4 Ciputra rồi ạ.',
     'Chào buổi sáng Sếp Tanaka, em đã đỗ xe Camry 30K-888.99 trước sảnh E4 Ciputra rồi ạ.',
     'Good morning Mr. Tanaka, I have parked the Camry 30K-888.99 in front of Ciputra E4 Lobby.',
     '田中社長、おはようございます。シプトラE4ロビー前に黒いカムリ（30K-888.99）を待機させております。',
     NOW() - INTERVAL '32 minutes'),
    (room_tanaka, u_pas_tanaka, 'TEXT', 'ja',
     'ありがとう、あと5分で降ります。今日は工場の第2ゲートに着けてください。',
     'Cảm ơn anh, 5 phút nữa tôi xuống. Hôm nay vui lòng đỗ ở Cổng số 2 của nhà máy nhé.',
     'Thank you, I will come down in 5 minutes. Today please drop me off at Factory Gate 2.',
     'ありがとう、あと5分で降ります。今日は工場の第2ゲートに着けてください。',
     NOW() - INTERVAL '30 minutes'),
    (room_tanaka, u_drv_hung, 'STAMP', 'vi',
     'Dạ em đã rõ ạ! Chúc Sếp ngày làm việc hiệu quả.',
     'Dạ em đã rõ ạ! Chúc Sếp ngày làm việc hiệu quả.',
     'Understood! Wishing you a productive day.',
     '承知いたしました！本日もよろしくお願いいたします。',
     NOW() - INTERVAL '29 minutes'),
    (room_shared_a, u_drv_tuan, 'TEXT', 'vi',
     'Anh vừa trả chị Phương Lan (ca 08h-09h) tại 187 Giảng Võ, xe đang sẵn sàng đón Nam đi ca 09h-10h nhé!',
     'Anh vừa trả chị Phương Lan (ca 08h-09h) tại 187 Giảng Võ, xe đang sẵn sàng đón Nam đi ca 09h-10h nhé!',
     'I just dropped off Ms. Lan (08:00-09:00 slot) at 187 Giang Vo, the car is ready to pick you up for your 09:00-10:00 slot!',
     '8:00〜9:00枠のラン様を降車しました。9:00〜10:00枠のお迎え準備ができております！',
     NOW() - INTERVAL '15 minutes'),
    (room_shared_a, u_pas_nam, 'TEXT', 'vi',
     'Tuyệt quá bác tài ơi, em xuống sảnh ngay đây ạ, đúng 09:55 em xong việc để kịp ca 10h của chị Hương.',
     'Tuyệt quá bác tài ơi, em xuống sảnh ngay đây ạ, đúng 09:55 em xong việc để kịp ca 10h của chị Hương.',
     'Great driver, I am coming down right now and will wrap up by 09:55 in time for Ms. Huong''s 10:00 slot.',
     'ありがとうございます、すぐ降ります。10:00からのフオン様の枠に間に合うよう9:55に終了します。',
     NOW() - INTERVAL '13 minutes');
END $$;
