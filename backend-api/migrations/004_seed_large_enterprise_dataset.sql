-- ============================================================================
-- Migration 004: Enterprise Scale Dataset (70+ Vehicles, Drivers, Customers, Locations)
-- Enables realistic testing of Lazy Infinite-Scroll Pagination (30 records/page)
-- ============================================================================

DO $$
DECLARE
    pw_hash TEXT := crypt('Password@123', gen_salt('bf', 8));
    comp_hq UUID := '11111111-1111-4111-8111-111111111101';
    comp_canon UUID := '11111111-1111-4111-8111-111111111102';
    comp_sumitomo UUID := '11111111-1111-4111-8111-111111111103';
    v_comp UUID;
    v_drv_id UUID;
    v_car_id UUID;
    v_cus_id UUID;
    i INT;
    brands TEXT[] := ARRAY['Toyota','Toyota','Ford','Kia','Mitsubishi','Hyundai','Toyota','THACO'];
    models TEXT[] := ARRAY['Innova Cross 2.0V','Camry 2.5Q','Transit Limousine','Carnival Signature','Xpander AT','County 29 chỗ','Hiace 10 chỗ VIP','Meadow 34 chỗ'];
    seats INT[] := ARRAY[7, 4, 10, 7, 7, 29, 10, 34];
    cats TEXT[] := ARRAY['FIXED','POOL','BACKUP','FIXED','POOL','POOL','BACKUP','POOL'];
    lics TEXT[] := ARRAY['B2','D','E','D2'];
    lnames TEXT[] := ARRAY['Nguyễn','Trần','Lê','Phạm','Hoàng','Vũ','Đặng','Bùi','Đỗ','Ngô'];
    mnames TEXT[] := ARRAY['Văn','Hữu','Đức','Minh','Quốc','Thanh','Tuấn','Mạnh','Xuân','Đình'];
    fnames TEXT[] := ARRAY['Quang','Sơn','Hùng','Trung','Long','Đạt','Phước','Quý','Ước','Thịnh'];
    jp_corps TEXT[] := ARRAY[
        'Mizuho Bank Hanoi','Panasonic Vietnam','Fujifilm Hai Phong','Toyota Tsusho VN',
        'Japan Foundation','Hitachi Astemo','Nidec Precision','Keyence Vietnam',
        'Yusen Logistics','Daiwa Plastics','Toho Gas VN','Nomura Trading'
    ];
BEGIN
    IF (SELECT COUNT(*) FROM vehicles) >= 65 THEN
        RETURN;
    END IF;

    -- 1. Seed 12 Additional Japanese FDI Client Companies
    FOR i IN 1..12 LOOP
        INSERT INTO companies (code, name, company_type, contact_person, contact_phone, address, default_lang, monthly_km_quota)
        VALUES (
            'FDI-JP-' || LPAD(i::TEXT, 2, '0'),
            jp_corps[i],
            'RENTAL_CLIENT',
            'GA Dept #' || i,
            '0243888' || LPAD(i::TEXT, 4, '0'),
            'Khu Công Nghiệp Thăng Long / Nội Bài / VSIP - Lô ' || i,
            CASE WHEN i % 2 = 0 THEN 'ja' ELSE 'vi' END,
            2800
        )
        ON CONFLICT (code) DO NOTHING;
    END LOOP;

    -- 2. Seed 62 Additional Drivers & 62 Additional Vehicles (Total ~70 each -> 3 pages of 30!)
    FOR i IN 10..71 LOOP
        v_drv_id := gen_random_uuid();
        v_car_id := gen_random_uuid();
        v_comp := CASE WHEN i % 3 = 0 THEN comp_canon WHEN i % 3 = 1 THEN comp_sumitomo ELSE comp_hq END;

        INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang)
        VALUES (
            v_drv_id,
            comp_hq,
            'driver' || i || '@vndrivez.com',
            '0915' || LPAD((100000 + i)::TEXT, 6, '0'),
            pw_hash,
            lnames[(i % 10) + 1] || ' ' || mnames[((i * 3) % 10) + 1] || ' ' || fnames[((i * 7) % 10) + 1] || ' #' || i,
            'DRIVER',
            'vi'
        );

        INSERT INTO driver_profiles (
            user_id, employee_code, license_number, license_class, license_expiry,
            driver_type, spoken_languages, safety_score, shift_status, branch_code, personal_constraint_note
        )
        VALUES (
            v_drv_id,
            'DRV-00' || i,
            '01098877' || LPAD(i::TEXT, 4, '0'),
            CASE WHEN seats[(i % 8) + 1] >= 10 THEN 'E' ELSE lics[(i % 4) + 1] END,
            CURRENT_DATE + ((300 + i * 5) || ' days')::INTERVAL,
            CASE WHEN cats[(i % 8) + 1] = 'BACKUP' THEN 'SPARE_DRIVER' ELSE 'FULL_TIME' END,
            CASE WHEN i % 4 = 0 THEN ARRAY['vi','ja'] WHEN i % 2 = 0 THEN ARRAY['vi','en'] ELSE ARRAY['vi'] END,
            88 + (i % 12),
            CASE WHEN i % 5 = 0 THEN 'OFF_DUTY' ELSE 'ON_DUTY' END,
            CASE WHEN i % 6 = 0 THEN 'HAIPHONG' ELSE 'HANOI' END,
            CASE WHEN i % 9 = 0 THEN 'Chuyên tuyến KCN Bắc Ninh - Hải Phòng' ELSE NULL END
        );

        INSERT INTO vehicles (
            id, company_id, fixed_driver_id, code, plate_number, brand, model, color,
            seat_capacity, manufacture_year, branch_code, equipments,
            vehicle_category, status, current_odometer_km,
            last_lat, last_lng, last_speed_kmh, last_seen_at
        )
        VALUES (
            v_car_id,
            v_comp,
            CASE WHEN cats[(i % 8) + 1] = 'BACKUP' AND i % 2 = 1 THEN NULL ELSE v_drv_id END,
            'CAR-00' || i,
            (CASE WHEN i % 6 = 0 THEN '15B-' WHEN i % 2 = 0 THEN '29LD-' ELSE '30K-' END) || LPAD((310 + i)::TEXT, 3, '0') || '.' || LPAD((10 + i)::TEXT, 2, '0'),
            brands[(i % 8) + 1],
            models[(i % 8) + 1],
            CASE WHEN i % 3 = 0 THEN 'Black' WHEN i % 3 = 1 THEN 'Silver' ELSE 'Pearl White' END,
            seats[(i % 8) + 1],
            2021 + (i % 6),
            CASE WHEN i % 6 = 0 THEN 'HAIPHONG' ELSE 'HANOI' END,
            CASE WHEN seats[(i % 8) + 1] >= 29 THEN ARRAY['Loa mic','Wifi'] ELSE ARRAY['ETC','Wifi'] END,
            cats[(i % 8) + 1],
            'AVAILABLE',
            15000 + (i * 640),
            21.015 + ((i % 15) * 0.008),
            105.780 + ((i % 12) * 0.009),
            CASE WHEN i % 4 = 0 THEN 45.0 ELSE 0.0 END,
            NOW() - ((i % 20) || ' minutes')::INTERVAL
        );
    END LOOP;

    -- 3. Seed 72 Additional Corporate Customers / Passengers (Total ~78 -> 3 pages of 30!)
    FOR i IN 10..81 LOOP
        v_cus_id := gen_random_uuid();
        v_comp := CASE WHEN i % 2 = 0 THEN comp_canon ELSE comp_sumitomo END;

        INSERT INTO users (id, company_id, email, phone, password_hash, full_name, role, preferred_lang)
        VALUES (
            v_cus_id,
            v_comp,
            'customer' || i || '@corp-jp.com',
            '0908' || LPAD((200000 + i)::TEXT, 6, '0'),
            pw_hash,
            CASE
                WHEN i % 4 = 0 THEN 'Mr. Yamamoto #' || i || ' (部長)'
                WHEN i % 4 = 1 THEN lnames[(i % 10) + 1] || ' Thị Lan Anh #' || i
                WHEN i % 4 = 2 THEN lnames[((i + 3) % 10) + 1] || ' Minh Tuấn #' || i
                ELSE 'VIP Guest Takashi #' || i
            END,
            'PASSENGER',
            CASE WHEN i % 4 = 0 THEN 'ja' WHEN i % 4 = 3 THEN 'en' ELSE 'vi' END
        );

        INSERT INTO passenger_profiles (
            user_id, customer_code, customer_tier, default_pickup_address, default_dropoff_address, can_approve_ot, job_title
        )
        VALUES (
            v_cus_id,
            'CUS-00' || i,
            CASE
                WHEN i % 4 = 0 THEN 'EXECUTIVE_DEDICATED'
                WHEN i % 4 = 1 THEN 'SHARED_POOL'
                WHEN i % 4 = 2 THEN 'INTERNAL_STAFF'
                ELSE 'EXTERNAL_GUEST'
            END,
            'Lotte Center / Roygent Parks #' || i,
            'KCN Thăng Long / Quế Võ #' || i,
            (i % 4 = 0),
            CASE WHEN i % 4 = 0 THEN 'Department Director' ELSE 'Specialist' END
        );
    END LOOP;

    -- 4. Seed 40 Additional Saved Locations (Industrial Zones, Hotels, Golf Courses)
    FOR i IN 1..40 LOOP
        INSERT INTO saved_locations (company_id, name_vi, name_en, name_ja, address, lat, lng, geofence_radius_m, location_type)
        VALUES (
            comp_hq,
            'Điểm đón Doanh nghiệp / KCN #' || i || ' (' || jp_corps[(i % 12) + 1] || ')',
            'Corporate Hub #' || i || ' (' || jp_corps[(i % 12) + 1] || ')',
            '日系拠点スポット #' || i || ' (' || jp_corps[(i % 12) + 1] || ')',
            'Lô CN-' || i || ', Khu Công Nghiệp Thăng Long / Quế Võ / VSIP',
            21.020 + (i * 0.004),
            105.775 + (i * 0.003),
            180,
            CASE WHEN i % 3 = 0 THEN 'HOTEL' WHEN i % 3 = 1 THEN 'FACTORY' ELSE 'OFFICE' END
        );
    END LOOP;
END $$;
