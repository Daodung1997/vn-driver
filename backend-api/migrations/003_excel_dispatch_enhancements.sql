-- ============================================================================
-- Migration 003: Real-World Excel Dispatch Enhancements (サンプルシート.xlsx)
-- - 4-Color Dispatch Status (HOLD_ORANGE, MISSING_YELLOW, READY_GREEN, ALERT_RED)
-- - Auto Customer Notification Flag `(m)` + Timestamp
-- - Multi-Stop Itinerary JSONB + Google Maps Links + Cash Collection (COD)
-- - Branch Teams (HANOI / HAIPHONG), Vehicle Year, Equipments (Loa mic, VIP), Old Plate
-- - Driver License Validation, Personal Constraints & Factory Restrictions
-- - Resource Blocks: REPAIR, REGISTRY, ENGINE_WARMUP (Nổ máy), DRIVER_LEAVE, CUSTOMER_NOT_USING
-- ============================================================================

ALTER TABLE vehicles
    ADD COLUMN IF NOT EXISTS manufacture_year INT NOT NULL DEFAULT 2023,
    ADD COLUMN IF NOT EXISTS branch_code VARCHAR(24) NOT NULL DEFAULT 'HANOI', -- HANOI | HAIPHONG
    ADD COLUMN IF NOT EXISTS equipments TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    ADD COLUMN IF NOT EXISTS old_plate_number VARCHAR(32),
    ADD COLUMN IF NOT EXISTS fixed_route_code VARCHAR(24);

ALTER TABLE driver_profiles
    ADD COLUMN IF NOT EXISTS branch_code VARCHAR(24) NOT NULL DEFAULT 'HANOI',
    ADD COLUMN IF NOT EXISTS personal_constraint_note TEXT,
    ADD COLUMN IF NOT EXISTS restricted_client_note TEXT;

ALTER TABLE dispatch_trips
    ADD COLUMN IF NOT EXISTS booking_code VARCHAR(48),
    ADD COLUMN IF NOT EXISTS dispatch_color_status VARCHAR(24) NOT NULL DEFAULT 'READY_GREEN', -- HOLD_ORANGE | MISSING_YELLOW | READY_GREEN | ALERT_RED
    ADD COLUMN IF NOT EXISTS customer_notified BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS customer_notified_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS replaced_driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS payment_mode VARCHAR(24) NOT NULL DEFAULT 'CONTRACT_INVOICE', -- CONTRACT_INVOICE | CASH_DRIVER | NO_COLLECT
    ADD COLUMN IF NOT EXISTS cash_collect_vnd DOUBLE PRECISION NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS required_language VARCHAR(16),
    ADD COLUMN IF NOT EXISTS required_equipment VARCHAR(64),
    ADD COLUMN IF NOT EXISTS passenger_contact_phone VARCHAR(48),
    ADD COLUMN IF NOT EXISTS itinerary_stops JSONB NOT NULL DEFAULT '[]'::jsonb;

CREATE TABLE IF NOT EXISTS resource_blocks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vehicle_id UUID REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id UUID REFERENCES users(id) ON DELETE CASCADE,
    block_type VARCHAR(32) NOT NULL, -- REPAIR | REGISTRY | CLEAN_REPAINT | ENGINE_WARMUP | DRIVER_LEAVE | CUSTOMER_NOT_USING
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    title VARCHAR(180) NOT NULL,
    note TEXT,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_resource_blocks_time ON resource_blocks(start_time, end_time);

-- Enrich existing seeded vehicles & drivers with real Excel attributes (Branches, Year, Equipments, Constraints)
DO $$
DECLARE
    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';
    u_dispatcher UUID := '33333333-3333-4333-8333-333333333302';

    u_drv_hung UUID := '44444444-4444-4444-8444-444444444401';
    u_drv_bao UUID := '44444444-4444-4444-8444-444444444402';
    u_drv_minh UUID := '44444444-4444-4444-8444-444444444403';
    u_drv_tuan UUID := '44444444-4444-4444-8444-444444444404';
    u_drv_quyen_bus UUID := '44444444-4444-4444-8444-444444444405';
    u_drv_chien_hp UUID := '44444444-4444-4444-8444-444444444406';

    v_camry UUID := '66666666-6666-4666-8666-666666666601';
    v_alphard UUID := '66666666-6666-4666-8666-666666666602';
    v_fortuner_bk UUID := '66666666-6666-4666-8666-666666666603';
    v_carnival_shared UUID := '66666666-6666-4666-8666-666666666604';
    v_innova_pool UUID := '66666666-6666-4666-8666-666666666605';
    v_xpander_bk UUID := '66666666-6666-4666-8666-666666666606';
    v_thaco_34 UUID := '66666666-6666-4666-8666-666666666607';
    v_innova_hp UUID := '66666666-6666-4666-8666-666666666608';

    pw_hash TEXT := crypt('Password@123', gen_salt('bf', 10));
BEGIN
    UPDATE vehicles SET manufacture_year = 2024, branch_code = 'HANOI', equipments = ARRAY['Wifi','Nước khoáng'] WHERE id = v_camry;
    UPDATE vehicles SET manufacture_year = 2025, branch_code = 'HANOI', equipments = ARRAY['Ghế VIP','Wifi'] WHERE id = v_alphard;
    UPDATE vehicles SET manufacture_year = 2023, branch_code = 'HANOI', equipments = ARRAY['ETC'] WHERE id = v_fortuner_bk;
    UPDATE vehicles SET manufacture_year = 2025, branch_code = 'HANOI', equipments = ARRAY['DCar VIP','Wifi'] WHERE id = v_carnival_shared;
    UPDATE vehicles SET manufacture_year = 2026, branch_code = 'HANOI', equipments = ARRAY['Hybrid','ETC'] WHERE id = v_innova_pool;
    UPDATE vehicles SET manufacture_year = 2022, branch_code = 'HANOI', equipments = ARRAY['ETC'] WHERE id = v_xpander_bk;

    UPDATE driver_profiles SET
        personal_constraint_note = 'Chuyên trách TGĐ Nhật, có thể tăng ca tối',
        branch_code = 'HANOI'
    WHERE user_id = u_drv_hung;

    UPDATE driver_profiles SET
        personal_constraint_note = 'Đi học tiếng Nhật buổi tối T3, T5 từ 18:30',
        restricted_client_note = 'Không cử đi nhà máy Canon Quế Võ',
        branch_code = 'HANOI'
    WHERE user_id = u_drv_minh;

    -- Add 34-seat JS Bus + E-license Driver & Hai Phong Branch Team Car + Driver (from Excel!)
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = u_drv_quyen_bus) THEN
        INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang) VALUES
        (u_drv_quyen_bus, comp_hq, 'quyen.bus@vndrivez.com', '0987043481', pw_hash, 'Đào Văn Quyền (Xe 34c Tuyến JS)', 'DRIVER', 'vi'),
        (u_drv_chien_hp, comp_hq, 'chien.hp@vndrivez.com', '0912888999', pw_hash, 'Nguyễn Quyết Chiến (Đội Hải Phòng)', 'DRIVER', 'vi');

        INSERT INTO driver_profiles (user_id, employee_code, license_number, license_class, license_expiry, driver_type, spoken_languages, safety_score, shift_status, branch_code, personal_constraint_note) VALUES
        (u_drv_quyen_bus, 'DRV-0005', '01099881122', 'E', CURRENT_DATE + INTERVAL '600 days', 'FULL_TIME', ARRAY['vi'], 95, 'ON_DUTY', 'HANOI', 'Chạy cố định tuyến trường học JS sáng/chiều, rảnh khung 11:30-16:00 & cuối tuần'),
        (u_drv_chien_hp, 'DRV-HP-01', '03109988776', 'D', CURRENT_DATE + INTERVAL '480 days', 'FULL_TIME', ARRAY['vi','en'], 94, 'ON_DUTY', 'HAIPHONG', 'Thường trú Đội xe Hải Phòng - chuyên khách Fujifilm & sân bay Nội Bài');

        INSERT INTO vehicles (
            id, company_id, fixed_driver_id, code, plate_number, brand, model, color,
            seat_capacity, vehicle_category, status, current_odometer_km, manufacture_year,
            branch_code, equipments, old_plate_number, fixed_route_code,
            last_lat, last_lng, last_speed_kmh, last_seen_at
        ) VALUES
        (v_thaco_34, comp_hq, u_drv_quyen_bus, 'CAR-JS-01', '29K-098.60', 'THACO', 'Meadow 34 chỗ (Tuyến K)', 'White-Blue',
         34, 'POOL', 'AVAILABLE', 41200, 2024, 'HANOI', ARRAY['Loa mic','Tủ lạnh'], '29LD-016.16', 'TUYEN-K',
         21.0312, 105.7825, 0, NOW()),
        (v_innova_hp, comp_hq, u_drv_chien_hp, 'CAR-HP-01', '29H-967.44', 'Toyota', 'Innova Venturer (HP Team)', 'Silver',
         7, 'POOL', 'AVAILABLE', 58300, 2022, 'HAIPHONG', ARRAY['ETC','Wifi'], NULL, NULL,
         20.8449, 106.6881, 55, NOW());

        -- Update existing seeded trips with realistic booking codes, `(m)` notification flags, multi-stop & 4-color statuses
        UPDATE dispatch_trips SET
            booking_code = 'MONTHLY-CANON',
            dispatch_color_status = 'READY_GREEN',
            customer_notified = TRUE,
            customer_notified_at = NOW() - INTERVAL '1 day',
            passenger_contact_phone = '0903888001'
        WHERE trip_category = 'EXECUTIVE_DEDICATED';

        UPDATE dispatch_trips SET
            booking_code = 'POOL-CANON',
            dispatch_color_status = 'READY_GREEN',
            customer_notified = TRUE,
            customer_notified_at = NOW() - INTERVAL '2 hours',
            passenger_contact_phone = '0904555001'
        WHERE trip_category = 'SHARED_POOL';

        UPDATE dispatch_trips SET
            booking_code = 'HĐ-1658',
            dispatch_color_status = 'READY_GREEN',
            customer_notified = TRUE,
            customer_notified_at = NOW() - INTERVAL '3 hours',
            payment_mode = 'CASH_DRIVER',
            cash_collect_vnd = 2600000,
            required_language = 'en',
            passenger_contact_phone = '+81-90-1234-5678',
            itinerary_stops = '[
              {"time":"13:30","location":"Sân bay Nội Bài Ga T2 (Cột 10 - JL751)","map_url":"https://maps.google.com/?q=Noi+Bai+T2","note":"Cầm biển đón Mr. Kobayashi"},
              {"time":"14:30","location":"Khách sạn Lotte Center 54 Liễu Giai","map_url":"https://maps.google.com/?q=Lotte+Center+Hanoi","note":"Check-in gửi hành lý"},
              {"time":"15:15","location":"CornerStone 16 Phan Chu Trinh","map_url":"https://maps.google.com/?q=16+Phan+Chu+Trinh","note":"Họp văn phòng Sumitomo & thu 2,600,000đ tiền mặt"}
            ]'::jsonb
        WHERE trip_code = 'TRP-2026-0005';

        -- Add 3 Excel-realistic Bookings demonstrating ORANGE (Keep), YELLOW (Missing Info), and RED (Unassigned Sales Queue)!
        INSERT INTO dispatch_trips (
            trip_code, booking_code, company_id, vehicle_id, driver_id,
            trip_category, title, scheduled_start, scheduled_end,
            pickup_address, dropoff_address, estimated_km,
            status, dispatch_color_status, color_tag, customer_notified,
            payment_mode, cash_collect_vnd, required_language, required_equipment, notes, created_by
        ) VALUES
        -- 1) ORANGE HOLD_KEEP: Sales keeps vehicle, itinerary TBD ("keep xe chưa fix lịch trình")
        ('TRP-HOLD-01', 'HĐ-1690 (Keep)', comp_sumitomo, v_innova_pool, NULL,
         'EXTERNAL_GUEST', '[KEEP XE] Đoàn NTT East đi khảo sát KCN (Lịch báo sau)',
         DATE_TRUNC('day', NOW()) + INTERVAL '1 day 08 hours',
         DATE_TRUNC('day', NOW()) + INTERVAL '1 day 17 hours',
         'Chờ Sales cập nhật khách sạn', 'Bắc Ninh - Hải Dương', 95,
         'SCHEDULED', 'HOLD_ORANGE', '#F97316', FALSE,
         'CONTRACT_INVOICE', 0, 'ja', NULL,
         'Vũ Ngọc Lan (Sales): Vui lòng keep xe Innova 30E-512.34 giúp em, chiều khách gửi giờ đón chi tiết.', u_dispatcher),

        -- 2) YELLOW MISSING_INFO: Fixed car & route but missing customer phone / exact pickup time
        ('TRP-MISS-01', 'HĐ-1692', comp_canon, v_thaco_34, u_drv_quyen_bus,
         'EXTERNAL_GUEST', 'Đoàn Sự kiện Trường Quốc tế (Thiếu SĐT trưởng đoàn)',
         DATE_TRUNC('day', NOW()) + INTERVAL '11 hours 50 minutes',
         DATE_TRUNC('day', NOW()) + INTERVAL '16 hours 30 minutes',
         'Trịnh Hoài Đức, Đống Đa', 'Mỹ Đình, Nam Từ Liêm', 24,
         'SCHEDULED', 'MISSING_YELLOW', '#EAB308', FALSE,
         'CASH_DRIVER', 3000000, NULL, 'Loa mic',
         'Tranh thủ khung giờ trưa xe 34c Tuyến K rảnh. Đang chờ bổ sung SĐT người liên hệ.', u_dispatcher),

        -- 3) RED ALERT_UNASSIGNED: Urgent Sales booking in Unassigned Queue (no car/driver yet!)
        ('TRP-UNAS-01', 'HĐ-1699 (Khẩn)', comp_sumitomo, NULL, NULL,
         'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đón chuyên gia Mizuho Sân bay Nội Bài → Hải Phòng',
         DATE_TRUNC('day', NOW()) + INTERVAL '20 hours 30 minutes',
         DATE_TRUNC('day', NOW()) + INTERVAL '23 hours 00 minutes',
         'Sân bay Nội Bài T2 (NH897)', 'Khách sạn AVANI Hải Phòng', 125,
         'SCHEDULED', 'ALERT_RED', '#EF4444', FALSE,
         'CONTRACT_INVOICE', 0, 'en', NULL,
         'Đơn khẩn từ Sales Dương Huyền Chi — Cần điều phối gán xe 7 chỗ & tài xế ngay!', u_dispatcher);

        -- Seed Realistic Resource Blocks (Repair, Registry, Nổ máy, Driver Leave, and Monthly Customer Not-in-Use!)
        INSERT INTO resource_blocks (vehicle_id, driver_id, block_type, start_time, end_time, title, note, created_by) VALUES
        (v_xpander_bk, NULL, 'REPAIR',
         DATE_TRUNC('day', NOW()), DATE_TRUNC('day', NOW()) + INTERVAL '2 days',
         'Repair (Bảo dưỡng & Sơn gò)', 'Xe 30A-456.78 vào xưởng bảo dưỡng định kỳ 55.000 km', u_dispatcher),

        (v_fortuner_bk, NULL, 'ENGINE_WARMUP',
         DATE_TRUNC('day', NOW()) + INTERVAL '08 hours', DATE_TRUNC('day', NOW()) + INTERVAL '08 hours 30 minutes',
         'Nổ máy & Kiểm tra xe tại bãi', 'Xe dự phòng nổ máy 20 phút sạc ắc-quy đầu ngày', u_dispatcher),

        (v_alphard, NULL, 'CUSTOMER_NOT_USING',
         DATE_TRUNC('day', NOW()) + INTERVAL '2 days 07 hours', DATE_TRUNC('day', NOW()) + INTERVAL '3 days 19 hours',
         'Khách tháng báo nghỉ (Sẵn sàng chạy Spot/BU)', 'MD Sato đi công tác Tokyo 2 ngày — Cho phép Điều hành mượn xe chạy khách VIP lẻ', u_dispatcher),

        (NULL, u_drv_minh, 'DRIVER_LEAVE',
         DATE_TRUNC('day', NOW()) + INTERVAL '3 days', DATE_TRUNC('day', NOW()) + INTERVAL '3 days 23 hours',
         'On Leave (Xin nghỉ phép cá nhân)', 'Tài xế Minh xin nghỉ phép 1 ngày đã báo trước', u_dispatcher);
    END IF;
END $$;
