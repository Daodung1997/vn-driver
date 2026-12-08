-- ============================================================================
-- Migration 005: Rich Live Operational Test Data (Anchored to CURRENT_DATE)
-- Populates realistic schedules, sequential shared-pool slots, 4-color dispatch
-- states, BU swaps, resource blocks, 7-day GPS/Odometer metrics, route polylines,
-- attendance/OT approvals, trilingual alerts, and multilingual chat rooms!
-- ============================================================================

DO $$
DECLARE
    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';

    u_admin UUID := '33333333-3333-4333-8333-333333333301';
    u_dispatcher UUID := '33333333-3333-4333-8333-333333333302';
    u_ga_canon UUID := '33333333-3333-4333-8333-333333333303';

    u_drv_hung UUID := '44444444-4444-4444-8444-444444444401';
    u_drv_bao UUID := '44444444-4444-4444-8444-444444444402';
    u_drv_minh UUID := '44444444-4444-4444-8444-444444444403';
    u_drv_tuan UUID := '44444444-4444-4444-8444-444444444404';
    u_drv_quyen_bus UUID := '44444444-4444-4444-8444-444444444405';
    u_drv_chien_hp UUID := '44444444-4444-4444-8444-444444444406';

    u_tanaka UUID := '55555555-5555-4555-8555-555555555501';
    u_sato UUID := '55555555-5555-4555-8555-555555555502';
    u_lan UUID := '55555555-5555-4555-8555-555555555503';
    u_nam UUID := '55555555-5555-4555-8555-555555555504';
    u_dung UUID := '55555555-5555-4555-8555-555555555506';

    v_camry UUID := '66666666-6666-4666-8666-666666666601';
    v_alphard UUID := '66666666-6666-4666-8666-666666666602';
    v_fortuner_bk UUID := '66666666-6666-4666-8666-666666666603';
    v_carnival_shared UUID := '66666666-6666-4666-8666-666666666604';
    v_innova_pool UUID := '66666666-6666-4666-8666-666666666605';
    v_xpander_bk UUID := '66666666-6666-4666-8666-666666666606';
    v_thaco_34 UUID := '66666666-6666-4666-8666-666666666607';
    v_innova_hp UUID := '66666666-6666-4666-8666-666666666608';

    rec_v RECORD;
    rec_d RECORD;
    day_off INT;
    v_idx INT := 0;
    base_odo DOUBLE PRECISION;
    daily_gps DOUBLE PRECISION;
    daily_odo DOUBLE PRECISION;
    room_new_id UUID;
BEGIN
    -- ========================================================================
    -- 1. LIVE FLEET STATUSES, 7-DAY DAILY KM METRICS & GPS ROUTE POLYLINES
    -- ========================================================================
    FOR rec_v IN
        SELECT id, fixed_driver_id, current_odometer_km, last_lat, last_lng, vehicle_category
        FROM vehicles
        ORDER BY code ASC
        LIMIT 36
    LOOP
        v_idx := v_idx + 1;
        base_odo := GREATEST(rec_v.current_odometer_km, 18500 + v_idx * 920);

        -- Update live statuses & speeds so Fleet Map looks vibrant and realistic
        UPDATE vehicles
        SET status = CASE
                WHEN v_idx % 7 = 0 THEN 'PARKED_WATCH'
                WHEN v_idx % 3 = 0 THEN 'ON_TRIP'
                ELSE 'AVAILABLE'
            END,
            parked_watch_enabled = (v_idx % 7 = 0),
            parked_anchor_lat = CASE WHEN v_idx % 7 = 0 THEN COALESCE(rec_v.last_lat, 21.035) ELSE NULL END,
            parked_anchor_lng = CASE WHEN v_idx % 7 = 0 THEN COALESCE(rec_v.last_lng, 105.812) ELSE NULL END,
            last_speed_kmh = CASE
                WHEN v_idx % 3 = 0 THEN 38 + (v_idx % 28)
                ELSE 0
            END,
            last_heading = (v_idx * 37) % 360,
            last_seen_at = NOW() - ((v_idx % 9) || ' minutes')::INTERVAL
        WHERE id = rec_v.id;

        -- Seed 7 days of daily km reconciliation (including CURRENT_DATE!)
        FOR day_off IN 0..6 LOOP
            daily_gps := ROUND((26.4 + ((v_idx * 7 + day_off * 11) % 68) + (v_idx % 5) * 1.3)::numeric, 1);
            daily_odo := ROUND((daily_gps + ((v_idx + day_off) % 3) * 0.6)::numeric, 1);

            INSERT INTO vehicle_daily_metrics (
                vehicle_id, driver_id, metric_date,
                odometer_start_km, odometer_end_km,
                odometer_driven_km, gps_driven_km,
                total_trips, driving_minutes
            ) VALUES (
                rec_v.id,
                rec_v.fixed_driver_id,
                CURRENT_DATE - day_off,
                base_odo - (day_off + 1) * 55,
                base_odo - (day_off + 1) * 55 + daily_odo,
                daily_odo,
                daily_gps,
                2 + ((v_idx + day_off) % 4),
                75 + ((v_idx * 13 + day_off * 17) % 160)
            )
            ON CONFLICT (vehicle_id, metric_date) DO UPDATE SET
                odometer_start_km = EXCLUDED.odometer_start_km,
                odometer_end_km = EXCLUDED.odometer_end_km,
                odometer_driven_km = EXCLUDED.odometer_driven_km,
                gps_driven_km = EXCLUDED.gps_driven_km,
                total_trips = EXCLUDED.total_trips,
                driving_minutes = EXCLUDED.driving_minutes;
        END LOOP;

        -- Seed 6 GPS polyline route points per vehicle for smooth Leaflet trail rendering
        IF NOT EXISTS (
            SELECT 1 FROM vehicle_telemetry_logs
            WHERE vehicle_id = rec_v.id AND recorded_at >= CURRENT_DATE
        ) THEN
            FOR day_off IN 0..5 LOOP
                INSERT INTO vehicle_telemetry_logs (
                    vehicle_id, driver_id, lat, lng, speed_kmh, heading, delta_km, recorded_at
                ) VALUES (
                    rec_v.id,
                    rec_v.fixed_driver_id,
                    COALESCE(rec_v.last_lat, 21.0285) - (5 - day_off) * 0.0085 + (day_off % 2) * 0.0018,
                    COALESCE(rec_v.last_lng, 105.8042) - (5 - day_off) * 0.0095,
                    35 + day_off * 6,
                    45 + day_off * 12,
                    2.4,
                    NOW() - ((6 - day_off) * 14 || ' minutes')::INTERVAL
                );
            END LOOP;
        END IF;
    END LOOP;

    -- ========================================================================
    -- 2. TODAY & CURRENT-WEEK DISPATCH TRIPS (ALL CATEGORIES & 4 COLORS)
    -- ========================================================================
    -- Executive 1-on-1 Dedicated Trips Today
    INSERT INTO dispatch_trips (
        trip_code, booking_code, company_id, vehicle_id, driver_id, primary_passenger_id,
        trip_category, title, scheduled_start, scheduled_end,
        pickup_address, dropoff_address, estimated_km, actual_km,
        status, dispatch_color_status, customer_notified, customer_notified_at,
        payment_mode, passenger_contact_phone, color_tag, itinerary_stops, created_by
    ) VALUES
    ('TRP-LIVE-EX01', 'MONTHLY-CANON-01', comp_canon, v_camry, u_drv_hung, u_tanaka,
     'EXECUTIVE_DEDICATED', 'Đón TGĐ Tanaka đi Nhà máy Canon Thăng Long & Họp Bộ Công Thương',
     DATE_TRUNC('day', NOW()) + INTERVAL '07 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '17 hours 30 minutes',
     'Vinhomes Metropolis, 29 Liễu Giai, Ba Đình', 'Lô A1 KCN Thăng Long, Đông Anh', 46.5, 24.2,
     'IN_PROGRESS', 'READY_GREEN', TRUE, NOW() - INTERVAL '12 hours',
     'CONTRACT_INVOICE', '0903888001', '#1D4ED8',
     '[{"time":"07:30","location":"Vinhomes Metropolis Tower M2","map_url":"https://maps.google.com/?q=Vinhomes+Metropolis"},{"time":"08:15","location":"Nhà máy Canon Thăng Long"},{"time":"14:00","location":"Bộ Công Thương - 54 Hai Bà Trưng"}]'::jsonb,
     u_dispatcher),

    ('TRP-LIVE-EX02', 'MONTHLY-SUMI-02', comp_sumitomo, v_alphard, u_drv_bao, u_sato,
     'EXECUTIVE_DEDICATED', 'MD Sato — Lịch làm việc KCN Thăng Long II & Tiếp đối tác Keangnam',
     DATE_TRUNC('day', NOW()) + INTERVAL '08 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '18 hours 00 minutes',
     'Fraser Suites, 51 Xuân Diệu, Tây Hồ', 'KCN Thăng Long II, Yên Mỹ, Hưng Yên', 68.0, 34.0,
     'IN_PROGRESS', 'READY_GREEN', TRUE, NOW() - INTERVAL '10 hours',
     'CONTRACT_INVOICE', '0903888002', '#1D4ED8',
     '[{"time":"08:00","location":"Fraser Suites Tây Hồ"},{"time":"09:10","location":"Sumitomo Heavy Industries Hưng Yên"},{"time":"15:30","location":"Keangnam Landmark 72"}]'::jsonb,
     u_dispatcher),

    -- Sequential Shared-Pool Slots Today on 30H-686.86 (08-09h, 09:15-10:15, 10:30-11:30, 13:30-14:45, 15:15-16:30)
    ('TRP-LIVE-SP01', 'POOL-CA1', comp_canon, v_carnival_shared, u_drv_tuan, u_lan,
     'SHARED_POOL', '[Ca 08:00–09:00] NV Phương Lan — Làm việc Hải quan Bắc Hà Nội',
     DATE_TRUNC('day', NOW()) + INTERVAL '08 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '09 hours 00 minutes',
     'Văn phòng Canon 29 Liễu Giai', 'Chi cục Hải quan Bắc Hà Nội', 18.0, 18.4,
     'COMPLETED', 'READY_GREEN', TRUE, NOW() - INTERVAL '5 hours',
     'CONTRACT_INVOICE', '0904555001', '#7C3AED', '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-SP02', 'POOL-CA2', comp_canon, v_carnival_shared, u_drv_tuan, u_nam,
     'SHARED_POOL', '[Ca 09:15–10:15] NV Hải Nam — Nộp hồ sơ Sở KH&ĐT Hà Nội',
     DATE_TRUNC('day', NOW()) + INTERVAL '09 hours 15 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '10 hours 15 minutes',
     'Văn phòng Canon 29 Liễu Giai', '258 Võ Chí Công, Tây Hồ', 14.5, 14.8,
     'IN_PROGRESS', 'READY_GREEN', TRUE, NOW() - INTERVAL '4 hours',
     'CONTRACT_INVOICE', '0904555002', '#7C3AED', '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-SP03', 'POOL-CA3', comp_canon, v_carnival_shared, u_drv_tuan, u_lan,
     'SHARED_POOL', '[Ca 10:30–11:30] Phòng Kế toán — Giao dịch Ngân hàng Mizuho',
     DATE_TRUNC('day', NOW()) + INTERVAL '10 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '11 hours 30 minutes',
     '258 Võ Chí Công, Tây Hồ', '63 Lý Thái Tổ, Hoàn Kiếm', 12.0, 0,
     'SCHEDULED', 'READY_GREEN', TRUE, NOW() - INTERVAL '3 hours',
     'CONTRACT_INVOICE', '0904555001', '#7C3AED', '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-SP04', 'POOL-CA4', comp_canon, v_carnival_shared, u_drv_tuan, u_nam,
     'SHARED_POOL', '[Ca 13:30–14:45] Phòng Mua hàng — Kiểm tra kho KCN Quang Minh',
     DATE_TRUNC('day', NOW()) + INTERVAL '13 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '14 hours 45 minutes',
     'Văn phòng Canon 29 Liễu Giai', 'KCN Quang Minh, Mê Linh', 28.0, 0,
     'SCHEDULED', 'READY_GREEN', TRUE, NOW() - INTERVAL '2 hours',
     'CONTRACT_INVOICE', '0904555002', '#7C3AED', '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-SP05', 'POOL-CA5', comp_canon, v_carnival_shared, u_drv_tuan, u_dung,
     'SHARED_POOL', '[Ca 15:15–16:30] Ban Dự án — Họp đối tác Lotte Mall Tây Hồ',
     DATE_TRUNC('day', NOW()) + INTERVAL '15 hours 15 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '16 hours 30 minutes',
     'KCN Quang Minh, Mê Linh', 'Lotte Mall West Lake, Phú Thượng', 22.0, 0,
     'SCHEDULED', 'READY_GREEN', TRUE, NOW() - INTERVAL '1 hour',
     'CONTRACT_INVOICE', '0904555006', '#7C3AED', '[]'::jsonb, u_dispatcher)
    ON CONFLICT (trip_code) DO NOTHING;

    -- VIP External Guest + Backup BU + 4-Color Queue Trips (Today & Tomorrow & Week)
    INSERT INTO dispatch_trips (
        trip_code, booking_code, company_id, vehicle_id, driver_id, primary_passenger_id,
        is_backup_vehicle, replaced_vehicle_id, backup_reason,
        trip_category, title, scheduled_start, scheduled_end,
        pickup_address, dropoff_address, estimated_km,
        flight_code, welcome_sign_text,
        status, dispatch_color_status, customer_notified,
        payment_mode, cash_collect_vnd, passenger_contact_phone, color_tag, notes, itinerary_stops, created_by
    ) VALUES
    ('TRP-LIVE-BU01', 'HĐ-1710 (BU)', comp_sumitomo, v_fortuner_bk, u_drv_minh, u_dung,
     TRUE, v_xpander_bk, 'Xe 30A-456.78 đang vào xưởng bảo dưỡng cấp 55.000km',
     'EXTERNAL_GUEST', 'Đón Đoàn Chuyên gia Sumitomo Tokyo (Chuyến bay JL751)',
     DATE_TRUNC('day', NOW()) + INTERVAL '13 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '17 hours 00 minutes',
     'Sân bay Nội Bài Ga Quốc tế T2 (Cột 10)', 'Khách sạn Pan Pacific, Số 1 Thanh Niên', 36.0,
     'JL751', 'SUMITOMO CORP - MR. TAKAHASHI',
     'SCHEDULED', 'READY_GREEN', TRUE,
     'CASH_DRIVER', 2800000, '+81-80-9988-1122', '#059669',
     'Đã đổi sang xe dự phòng Fortuner 30G-112.23 & gửi tin báo khách (m).',
     '[{"time":"13:15","location":"Ga Quốc tế T2 Nội Bài - Cột số 10"},{"time":"14:15","location":"Pan Pacific Hanoi"},{"time":"15:30","location":"16 Phan Chu Trinh, Hoàn Kiếm"}]'::jsonb,
     u_dispatcher),

    ('TRP-LIVE-HP01', 'HĐ-HP-088', comp_hq, v_innova_hp, u_drv_chien_hp, NULL,
     FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đưa đón Giám đốc Kỹ thuật Fujifilm: KCN VSIP Hải Phòng → Nội Bài',
     DATE_TRUNC('day', NOW()) + INTERVAL '09 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '14 hours 30 minutes',
     'KCN VSIP Thủy Nguyên, Hải Phòng', 'Sân bay Quốc tế Nội Bài T2', 132.0,
     'NH898', 'FUJIFILM - MR. YAMAMOTO',
     'IN_PROGRESS', 'READY_GREEN', TRUE,
     'CONTRACT_INVOICE', 0, '0913222888', '#059669',
     'Chạy cao tốc 5B Hà Nội - Hải Phòng, qua trạm ETC tự động.',
     '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-YL01', 'HĐ-1715', comp_canon, v_thaco_34, u_drv_quyen_bus, NULL,
     FALSE, NULL, NULL,
     'EXTERNAL_GUEST', 'Đoàn Tham quan Nhà máy KCN Quế Võ (Đang chờ SĐT trưởng đoàn)',
     DATE_TRUNC('day', NOW()) + INTERVAL '12 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '16 hours 30 minutes',
     'Khách sạn Grand Plaza, 117 Trần Duy Hưng', 'KCN Quế Võ, Bắc Ninh', 48.0,
     NULL, NULL,
     'SCHEDULED', 'MISSING_YELLOW', FALSE,
     'CASH_DRIVER', 3500000, NULL, '#EAB308',
     'Thiếu SĐT trưởng đoàn khách — Điều hành cần xác nhận trước 11:00 để chốt Xanh.',
     '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-OR01', 'HĐ-1718 (Keep)', comp_sumitomo, v_innova_pool, NULL, NULL,
     FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[KEEP XE] Đoàn Khảo sát Mizuho Bank đi KCN Đồng Văn III',
     DATE_TRUNC('day', NOW()) + INTERVAL '14 hours 00 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '18 hours 30 minutes',
     '63 Lý Thái Tổ, Hoàn Kiếm', 'KCN Đồng Văn III, Hà Nam', 64.0,
     NULL, NULL,
     'SCHEDULED', 'HOLD_ORANGE', FALSE,
     'CONTRACT_INVOICE', 0, NULL, '#F97316',
     'Sales giữ xe tạm chờ thư ký phía Nhật chốt danh sách 5 chuyên gia.',
     '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-RD01', 'HĐ-1721 (Khẩn)', comp_sumitomo, NULL, NULL, NULL,
     FALSE, NULL, NULL,
     'EXTERNAL_GUEST', '[CHƯA XẾP XE] Đón khẩn Đoàn Kỹ sư Denso từ Nội Bài về KCN Thăng Long',
     DATE_TRUNC('day', NOW()) + INTERVAL '18 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '21 hours 00 minutes',
     'Sân bay Nội Bài T2 (VN311)', 'Khách sạn Nikko / KCN Thăng Long', 34.0,
     'VN311', 'DENSO VIETNAM - TECHNICAL TEAM',
     'SCHEDULED', 'ALERT_RED', FALSE,
     'CONTRACT_INVOICE', 0, '0904999777', '#DC2626',
     'Yêu cầu khẩn từ bộ phận GA Denso — Cần gán xe 7 chỗ & tài xế biết tiếng Nhật cơ bản!',
     '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-RD02', 'HĐ-1725 (Khẩn)', comp_canon, NULL, NULL, NULL,
     FALSE, NULL, NULL,
     'INTERNAL_STAFF', '[CHƯA XẾP XE] Chuyên chở thiết bị kiểm định sang Canon Tiên Sơn',
     DATE_TRUNC('day', NOW()) + INTERVAL '1 day 08 hours 30 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '1 day 12 hours 30 minutes',
     'Canon Thăng Long, Đông Anh', 'Canon Tiên Sơn, Bắc Ninh', 38.0,
     NULL, NULL,
     'SCHEDULED', 'ALERT_RED', FALSE,
     'CONTRACT_INVOICE', 0, '0904111333', '#DC2626',
     'Cần xe 7 chỗ cốp rộng hỗ trợ kỹ thuật viên mang máy đo quang học.',
     '[]'::jsonb, u_dispatcher),

    ('TRP-LIVE-TM01', 'MONTHLY-CANON-02', comp_canon, v_camry, u_drv_hung, u_tanaka,
     FALSE, NULL, NULL,
     'EXECUTIVE_DEDICATED', 'TGĐ Tanaka — Lịch làm việc định kỳ Nhà máy Canon & Tiệc tối',
     DATE_TRUNC('day', NOW()) + INTERVAL '1 day 07 hours 45 minutes',
     DATE_TRUNC('day', NOW()) + INTERVAL '1 day 19 hours 30 minutes',
     'Vinhomes Metropolis, Ba Đình', 'KCN Thăng Long, Đông Anh', 52.0,
     NULL, NULL,
     'SCHEDULED', 'READY_GREEN', TRUE,
     'CONTRACT_INVOICE', 0, '0903888001', '#1D4ED8',
     'Có lịch tiếp khách tối tại Nhà hàng Nhật Kim Mã.',
     '[]'::jsonb, u_dispatcher)
    ON CONFLICT (trip_code) DO NOTHING;

    -- Seed multi-day trips across the next 5 days on additional fleet vehicles so Week/Month views look lively
    v_idx := 0;
    FOR rec_v IN
        SELECT id, fixed_driver_id, company_id, plate_number
        FROM vehicles
        WHERE code LIKE 'CAR-00%' AND fixed_driver_id IS NOT NULL
        ORDER BY code ASC
        LIMIT 12
    LOOP
        v_idx := v_idx + 1;
        INSERT INTO dispatch_trips (
            trip_code, booking_code, company_id, vehicle_id, driver_id,
            trip_category, title, scheduled_start, scheduled_end,
            pickup_address, dropoff_address, estimated_km,
            status, dispatch_color_status, customer_notified,
            payment_mode, passenger_contact_phone, color_tag, created_by
        ) VALUES (
            'TRP-WK-' || LPAD(v_idx::text, 3, '0'),
            'HĐ-WK-' || (1800 + v_idx),
            COALESCE(rec_v.company_id, comp_canon),
            rec_v.id,
            rec_v.fixed_driver_id,
            CASE WHEN v_idx % 2 = 0 THEN 'EXECUTIVE_DEDICATED' ELSE 'SHARED_POOL' END,
            'Lịch đưa đón chuyên gia & kỹ sư tuyến KCN #' || v_idx,
            DATE_TRUNC('day', NOW()) + ((v_idx % 5) || ' days')::INTERVAL + ((7 + (v_idx % 6)) || ' hours')::INTERVAL,
            DATE_TRUNC('day', NOW()) + ((v_idx % 5) || ' days')::INTERVAL + ((11 + (v_idx % 6)) || ' hours')::INTERVAL,
            'Khu Ngoại Giao Đoàn / Kim Mã, Hà Nội',
            'KCN Bắc Thăng Long / KCN Quế Võ',
            36.0,
            'SCHEDULED',
            CASE WHEN v_idx % 6 = 0 THEN 'HOLD_ORANGE' WHEN v_idx % 5 = 0 THEN 'MISSING_YELLOW' ELSE 'READY_GREEN' END,
            (v_idx % 3 <> 0),
            'CONTRACT_INVOICE',
            CASE WHEN v_idx % 5 = 0 THEN NULL ELSE '090466688' || (v_idx % 9) END,
            '#1D4ED8',
            u_dispatcher
        )
        ON CONFLICT (trip_code) DO NOTHING;
    END LOOP;

    -- ========================================================================
    -- 3. ACTIVE RESOURCE BLOCKS FOR TODAY & CURRENT WEEK
    -- ========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM resource_blocks WHERE start_time::date = CURRENT_DATE AND block_type = 'REPAIR'
    ) THEN
        INSERT INTO resource_blocks (vehicle_id, driver_id, block_type, start_time, end_time, title, note, created_by) VALUES
        (v_xpander_bk, NULL, 'REPAIR',
         DATE_TRUNC('day', NOW()) + INTERVAL '07 hours',
         DATE_TRUNC('day', NOW()) + INTERVAL '1 day 18 hours',
         'Bảo dưỡng định kỳ 55.000 km tại Hãng', 'Thay dầu hộp số, má phanh & cân chỉnh thước lái', u_dispatcher),

        (v_fortuner_bk, NULL, 'ENGINE_WARMUP',
         DATE_TRUNC('day', NOW()) + INTERVAL '07 hours 30 minutes',
         DATE_TRUNC('day', NOW()) + INTERVAL '08 hours 15 minutes',
         'Nổ máy sạc ắc-quy & kiểm tra áp suất lốp đầu ca', 'Quy trình kiểm tra xe dự phòng hàng sáng', u_dispatcher),

        (v_alphard, NULL, 'CUSTOMER_NOT_USING',
         DATE_TRUNC('day', NOW()) + INTERVAL '2 days 07 hours',
         DATE_TRUNC('day', NOW()) + INTERVAL '3 days 19 hours',
         'Khách tháng báo nghỉ (Rảnh cho mượn chạy Spot/BU)', 'MD Sato đi công tác TP.HCM 2 ngày', u_dispatcher);
    END IF;

    -- ========================================================================
    -- 4. ATTENDANCE & OT APPROVAL LOGS (PENDING / APPROVED / REJECTED)
    -- ========================================================================
    IF (SELECT COUNT(*) FROM attendance_logs WHERE work_date >= CURRENT_DATE - 2) < 6 THEN
        v_idx := 0;
        FOR rec_d IN
            SELECT dp.user_id, v.id AS vid, v.current_odometer_km
            FROM driver_profiles dp
            LEFT JOIN vehicles v ON v.fixed_driver_id = dp.user_id
            ORDER BY dp.employee_code ASC
            LIMIT 10
        LOOP
            v_idx := v_idx + 1;
            INSERT INTO attendance_logs (
                driver_id, vehicle_id, passenger_id, work_date,
                check_in_at, check_in_lat, check_in_lng, check_in_selfie_url,
                odometer_start_km, check_out_at, odometer_end_km,
                working_minutes, ot_minutes, usage_type, approval_status, adjustment_reason
            ) VALUES (
                rec_d.user_id,
                rec_d.vid,
                CASE WHEN v_idx % 2 = 0 THEN u_tanaka ELSE u_sato END,
                CURRENT_DATE - (v_idx % 3),
                DATE_TRUNC('day', NOW()) - ((v_idx % 3) || ' days')::INTERVAL + INTERVAL '07 hours 15 minutes',
                21.0315, 105.8135, 'selfie_verified_' || v_idx || '.jpg',
                COALESCE(rec_d.current_odometer_km, 32000) - 64,
                CASE WHEN v_idx <= 2 THEN NULL ELSE DATE_TRUNC('day', NOW()) - ((v_idx % 3) || ' days')::INTERVAL + INTERVAL '18 hours 45 minutes' END,
                CASE WHEN v_idx <= 2 THEN NULL ELSE COALESCE(rec_d.current_odometer_km, 32000) END,
                540 + (v_idx * 15),
                60 + (v_idx % 4) * 30,
                'BUSINESS',
                CASE WHEN v_idx <= 6 THEN 'PENDING' WHEN v_idx <= 9 THEN 'APPROVED' ELSE 'REJECTED' END,
                CASE
                    WHEN v_idx % 2 = 1 THEN 'Phục vụ chuyên gia Nhật họp tối tại KCN Thăng Long & chờ tiếp khách tại Kim Mã'
                    ELSE 'Đón đoàn trễ chuyến bay Nội Bài T2 + di chuyển cao tốc giờ cao điểm'
                END
            );
        END LOOP;
    END IF;

    -- ========================================================================
    -- 5. TRILINGUAL SMART FLEET ALERTS (VI / EN / JA)
    -- ========================================================================
    IF (SELECT COUNT(*) FROM alerts WHERE created_at >= CURRENT_DATE - 1) < 5 THEN
        INSERT INTO alerts (
            company_id, vehicle_id, driver_id, alert_type, severity,
            title_vi, title_en, title_ja,
            message_vi, message_en, message_ja,
            lat, lng, is_acknowledged, created_at
        ) VALUES
        (comp_canon, v_camry, u_drv_hung, 'PARKED_MOVEMENT', 'CRITICAL',
         'Cảnh báo dịch chuyển khi đang bật Đỗ chờ!',
         'Unauthorized Vehicle Movement in Parked Watch!',
         '【緊急】駐車監視モード中の車両移動を検知！',
         'Xe 30K-888.88 dịch chuyển 145m khỏi tâm neo đỗ chờ tại 29 Liễu Giai khi chưa tắt khóa bảo vệ.',
         'Vehicle 30K-888.88 moved 145m away from its parked watch anchor at 29 Lieu Giai.',
         '車両 30K-888.88 が駐車監視アンカー地点（29 Lieu Giai）から145m移動しました。',
         21.0318, 105.8142, FALSE, NOW() - INTERVAL '18 minutes'),

        (comp_hq, v_innova_hp, u_drv_chien_hp, 'SPEEDING', 'WARNING',
         'Cảnh báo vượt ngưỡng tốc độ khuyến nghị (104 km/h)',
         'Speed Threshold Warning (104 km/h)',
         '速度超過アラート（104 km/h 検知）',
         'Xe 29H-967.44 ghi nhận vận tốc 104 km/h trên tuyến Cao tốc Hà Nội – Hải Phòng.',
         'Vehicle 29H-967.44 recorded 104 km/h on Hanoi - Hai Phong Expressway.',
         '車両 29H-967.44 がハノイ・ハイフォン高速道路にて 104 km/h を記録しました。',
         20.9125, 106.3145, FALSE, NOW() - INTERVAL '42 minutes'),

        (comp_sumitomo, v_fortuner_bk, u_drv_minh, 'BACKUP_SWAPPED', 'INFO',
         'Đã kích hoạt Xe dự phòng (BU) thay thế thành công',
         'Backup Vehicle (BU) Activated & Customer Notified',
         '予備車両（BU）への切替およびお客様通知完了',
         'Chuyến HĐ-1710 đã tự động chuyển từ 30A-456.78 sang xe BU 30G-112.23 và gửi thông báo (m).',
         'Trip HD-1710 was reassigned from 30A-456.78 to backup car 30G-112.23 with customer notified.',
         '運行 HD-1710 は整備のため予備車両 30G-112.23 へ切り替えられ、お客様へ通知済みです。',
         21.0452, 105.8012, FALSE, NOW() - INTERVAL '1 hour 15 minutes'),

        (comp_hq, v_xpander_bk, NULL, 'DOCUMENT_EXPIRY', 'WARNING',
         'Sắp đến hạn Đăng kiểm định kỳ trong 12 ngày tới',
         'Vehicle Inspection Expiring in 12 Days',
         '車検有効期限の接近通知（残り12日）',
         'Xe 30A-456.78 cần đặt lịch trạm đăng kiểm trước ngày hết hạn để không gián đoạn điều phối.',
         'Vehicle 30A-456.78 requires periodic inspection renewal within 12 days.',
         '車両 30A-456.78 の車検期限が12日後に迫っています。事前に検査予約を行ってください。',
         21.0285, 105.8542, FALSE, NOW() - INTERVAL '3 hours'),

        (comp_canon, v_carnival_shared, u_drv_tuan, 'ODOMETER_MISMATCH', 'WARNING',
         'Chênh lệch nhẹ số Km GPS và Công-tơ-mét (+3.8 km)',
         'Minor GPS vs Odometer Variance (+3.8 km)',
         'GPS走行距離とメーター値の軽微な差異（+3.8 km）',
         'Hệ thống ghi nhận chênh lệch 3.8 km qua hầm đỗ xe tòa nhà Lotte Center (mất sóng GPS hầm B2).',
         'Detected a 3.8 km variance due to underground B2 parking tunnel GPS signal loss.',
         '地下駐車場（B2）でのGPS圏外区間により、3.8 km の差異が検出されました。',
         21.0321, 105.8129, TRUE, NOW() - INTERVAL '5 hours');
    END IF;

    -- ========================================================================
    -- 6. ADDITIONAL TRILINGUAL CHAT ROOMS & CONVERSATIONS (VI ⇄ EN ⇄ JA)
    -- ========================================================================
    IF NOT EXISTS (SELECT 1 FROM chat_rooms WHERE name LIKE '%MD Sato%') THEN
        INSERT INTO chat_rooms (company_id, vehicle_id, room_type, name)
        VALUES (comp_sumitomo, v_alphard, 'DIRECT_DRIVER_PASSENGER', 'MD Sato ⇄ TX Bảo (30K-999.99 VIP)')
        RETURNING id INTO room_new_id;

        INSERT INTO chat_room_members (room_id, user_id) VALUES
        (room_new_id, u_sato), (room_new_id, u_drv_bao), (room_new_id, u_dispatcher)
        ON CONFLICT DO NOTHING;

        INSERT INTO chat_messages (room_id, sender_id, message_type, original_lang, original_text, text_vi, text_en, text_ja, created_at) VALUES
        (room_new_id, u_drv_bao, 'TEXT', 'vi',
         'Chào sếp Sato, em đã đỗ xe chờ sẵn ở sảnh chính Fraser Suites rồi ạ.',
         'Chào sếp Sato, em đã đỗ xe chờ sẵn ở sảnh chính Fraser Suites rồi ạ.',
         'Good morning Mr. Sato, I have parked and am waiting at the Fraser Suites main lobby.',
         '佐藤様、おはようございます。フレイザースイーツの正面ロビーにて待機しております。',
         NOW() - INTERVAL '45 minutes'),
        (room_new_id, u_sato, 'TEXT', 'ja',
         'ありがとう。あと10分で下に降ります。今日は興安工場へ直行してください。',
         'Cảm ơn anh. Khoảng 10 phút nữa tôi sẽ xuống sảnh. Hôm nay vui lòng đi thẳng tới nhà máy Hưng Yên nhé.',
         'Thank you. I will come down in 10 minutes. Please head straight to the Hung Yen factory today.',
         'ありがとう。あと10分で下に降ります。今日は興安工場へ直行してください。',
         NOW() - INTERVAL '42 minutes'),
        (room_new_id, u_drv_bao, 'TEXT', 'vi',
         'Dạ vâng, em đã bật sẵn điều hòa mát và chuẩn bị nước khoáng trên xe ạ!',
         'Dạ vâng, em đã bật sẵn điều hòa mát và chuẩn bị nước khoáng trên xe ạ!',
         'Yes sir, the A/C is cooled and mineral water is ready in the car!',
         'かしこまりました。車内のエアコンを適温にし、ミネラルウォーターをご用意しております！',
         NOW() - INTERVAL '40 minutes');

        -- Shared Pool Coordination Group Room
        INSERT INTO chat_rooms (company_id, vehicle_id, room_type, name)
        VALUES (comp_canon, v_carnival_shared, 'CARPOOL_GROUP', 'Điều phối Xe Dùng Chung 30H-686.86 (Canon)')
        RETURNING id INTO room_new_id;

        INSERT INTO chat_room_members (room_id, user_id) VALUES
        (room_new_id, u_lan), (room_new_id, u_nam), (room_new_id, u_drv_tuan), (room_new_id, u_dispatcher)
        ON CONFLICT DO NOTHING;

        INSERT INTO chat_messages (room_id, sender_id, message_type, original_lang, original_text, text_vi, text_en, text_ja, created_at) VALUES
        (room_new_id, u_dispatcher, 'TEXT', 'vi',
         'Lịch xe chung 30H-686.86 sáng nay: 08:00-09:00 Chị Lan, 09:15-10:15 Anh Nam, 10:30-11:30 Phòng Kế toán.',
         'Lịch xe chung 30H-686.86 sáng nay: 08:00-09:00 Chị Lan, 09:15-10:15 Anh Nam, 10:30-11:30 Phòng Kế toán.',
         'Shared car 30H-686.86 schedule this morning: 08:00-09:00 Ms. Lan, 09:15-10:15 Mr. Nam, 10:30-11:30 Accounting Dept.',
         '本日の共用車 30H-686.86 スケジュール：08:00-09:00 ラン様、09:15-10:15 ナム様、10:30-11:30 経理部。',
         NOW() - INTERVAL '2 hours'),
        (room_new_id, u_drv_tuan, 'TEXT', 'vi',
         'Em vừa trả chị Lan xong và đang quay về sảnh 29 Liễu Giai đón anh Nam đúng 09:15 ạ.',
         'Em vừa trả chị Lan xong và đang quay về sảnh 29 Liễu Giai đón anh Nam đúng 09:15 ạ.',
         'I just dropped off Ms. Lan and am returning to 29 Lieu Giai lobby to pick up Mr. Nam right at 09:15.',
         'ラン様の送迎が完了し、09:15ちょうどにナム様をお迎えするため 29 Lieu Giai ロビーへ戻っております。',
         NOW() - INTERVAL '30 minutes');
    END IF;
END $$;
