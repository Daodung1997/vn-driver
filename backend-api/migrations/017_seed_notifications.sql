-- ============================================================================
-- Migration 017: Seed Realistic Multilingual Notifications (VI / EN / JA)
-- Covers Admin/Dispatcher, Drivers, and Customers across Proximity, Dispatch,
-- Approvals, Alerts, Driver Status, and Chat categories.
-- Idempotent via meta_json->>'seed_key' checks.
-- ============================================================================

DO $$
DECLARE
    v_comp_hq UUID;
    v_comp_canon UUID;
    v_admin UUID;
    v_mgr UUID;
    v_disp UUID;
    v_comp_admin UUID;
    v_drv_hung UUID;
    v_drv_tuan UUID;
    v_drv_minh UUID;
    v_pas_tanaka UUID;
    v_pas_lan UUID;
    v_pas_nam UUID;
    v_pas_dung UUID;
    v_trip_exec UUID;
    v_trip_shared UUID;
BEGIN
    SELECT id INTO v_comp_hq FROM companies WHERE name ILIKE '%VnDriveZ%' LIMIT 1;
    SELECT id INTO v_comp_canon FROM companies WHERE name ILIKE '%Canon%' LIMIT 1;

    SELECT id INTO v_admin FROM users WHERE email = 'admin@vndrivez.com' LIMIT 1;
    SELECT id INTO v_disp FROM users WHERE email = 'dispatcher@vndrivez.com' LIMIT 1;
    SELECT id INTO v_comp_admin FROM users WHERE email = 'ga-manager@canon-vn.com' LIMIT 1;

    SELECT id INTO v_drv_hung FROM users WHERE email = 'hung.driver@vndrivez.com' LIMIT 1;
    SELECT id INTO v_drv_tuan FROM users WHERE email = 'tuan.shared@vndrivez.com' LIMIT 1;
    SELECT id INTO v_drv_minh FROM users WHERE email = 'minh.backup@vndrivez.com' LIMIT 1;

    SELECT id INTO v_pas_tanaka FROM users WHERE email = 'tanaka@canon-vn.com' LIMIT 1;
    SELECT id INTO v_pas_lan FROM users WHERE email = 'lan.nguyen@canon-vn.com' LIMIT 1;
    SELECT id INTO v_pas_nam FROM users WHERE email = 'nam.pham@canon-vn.com' LIMIT 1;
    SELECT id INTO v_pas_dung FROM users WHERE email = 'dung.vu@sumitomo-vn.com' LIMIT 1;

    SELECT id INTO v_trip_exec FROM dispatch_trips WHERE primary_passenger_id = v_pas_tanaka ORDER BY scheduled_start DESC LIMIT 1;
    SELECT id INTO v_trip_shared FROM dispatch_trips WHERE driver_id = v_drv_tuan ORDER BY scheduled_start DESC LIMIT 1;

    -- Helper macro pattern: insert only if seed_key not yet present for that recipient
    -- 1. Managers & Dispatchers: Customer booking request, OT approval pending, Hazard alert, Proximity, Chat
    FOR v_mgr IN
        SELECT id FROM users WHERE id IN (v_admin, v_disp, v_comp_admin) AND id IS NOT NULL
    LOOP
        IF NOT EXISTS (
            SELECT 1 FROM notifications WHERE recipient_user_id = v_mgr AND meta_json->>'seed_key' = 'seed_mgr_req_tanaka'
        ) THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, action_url, meta_json, is_read, created_at
            ) VALUES (
                COALESCE(v_comp_canon, v_comp_hq), v_mgr, v_pas_tanaka, 'PASSENGER',
                'CUSTOMER_REQUEST', 'INFO',
                'Yêu cầu chuyến mới từ TGĐ Tanaka',
                'New trip request from CEO Tanaka',
                '田中社長から新規配車リクエスト',
                'Khách hàng đặt xe đi KCN Thăng Long (đón tại Keangnam Landmark 72 lúc 08:30).',
                'Customer booked a trip to Thang Long IP (pickup at Keangnam Landmark 72 at 08:30).',
                '乗客がタンロン工業団地行き（08:30 ケアンナム発）を予約しました。',
                'trip', v_trip_exec, '/dispatch',
                jsonb_build_object('seed_key', 'seed_mgr_req_tanaka', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '4 minutes'
            );
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM notifications WHERE recipient_user_id = v_mgr AND meta_json->>'seed_key' = 'seed_mgr_ot_hung'
        ) THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, action_url, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_mgr, v_drv_hung, 'DRIVER',
                'APPROVAL', 'WARNING',
                'Tài xế Nguyễn Văn Hùng đề xuất duyệt 45 phút OT',
                'Driver Hung submitted 45 min Overtime for approval',
                'フン運転手より45分の残業承認申請',
                'Chốt ca muộn do đón đối tác tại sân bay Nội Bài. Vui lòng kiểm tra ở mục Duyệt.',
                'Late check-out after Noi Bai Airport VIP pickup. Please review in Approvals.',
                'ノイバイ空港送迎による残業打刻です。承認画面でご確認ください。',
                'attendance', '/approvals',
                jsonb_build_object('seed_key', 'seed_mgr_ot_hung'),
                FALSE, NOW() - INTERVAL '12 minutes'
            );
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM notifications WHERE recipient_user_id = v_mgr AND meta_json->>'seed_key' = 'seed_mgr_hazard_nhattan'
        ) THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, action_url, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_mgr, v_drv_tuan, 'DRIVER',
                'ALERT', 'CRITICAL',
                'Cảnh báo điểm ùn tắc nghiêm trọng trên trục Võ Chí Công',
                'Severe traffic congestion reported on Vo Chi Cong corridor',
                'ヴォー・チー・コン通りで深刻な渋滞発生',
                'Xe dùng chung 30H-777.55 ghi nhận ùn tắc kéo dài 1.8km hướng cầu Nhật Tân.',
                'Shared vehicle 30H-777.55 reports 1.8km slowdown approaching Nhat Tan Bridge.',
                '共用車 30H-777.55 よりニャッタン橋手前で1.8kmの渋滞報告がありました。',
                'road_hazard', '/fleet',
                jsonb_build_object('seed_key', 'seed_mgr_hazard_nhattan'),
                FALSE, NOW() - INTERVAL '19 minutes'
            );
        END IF;

        IF NOT EXISTS (
            SELECT 1 FROM notifications WHERE recipient_user_id = v_mgr AND meta_json->>'seed_key' = 'seed_mgr_proximity'
        ) THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, action_url, meta_json, is_read, created_at
            ) VALUES (
                COALESCE(v_comp_canon, v_comp_hq), v_mgr, v_drv_hung, 'DRIVER',
                'PROXIMITY', 'SUCCESS',
                'Xe 30K-888.99 sắp tới điểm đón (còn ~380m)',
                'Vehicle 30K-888.99 approaching pickup (~380m away)',
                '車両 30K-888.99 が乗車地に接近中（残り約380m）',
                'Geofencing tự động phát hiện xe vào bán kính đón khách tại Keangnam Landmark 72.',
                'Auto-geofence detected vehicle entering pickup zone at Keangnam Landmark 72.',
                'ケアンナムの乗車エリアへ自動ジオフェンス進入を検知しました。',
                'trip', v_trip_exec, '/fleet',
                jsonb_build_object('seed_key', 'seed_mgr_proximity', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '2 minutes'
            );
        END IF;
    END LOOP;

    -- 2. Drivers: Hung, Tuan, Minh
    IF v_drv_hung IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_hung AND meta_json->>'seed_key' = 'seed_drv_hung_disp') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_drv_hung, v_disp, 'DISPATCHER',
                'DISPATCH', 'INFO',
                'Lệnh điều xe mới: Đón TGĐ Tanaka (30K-888.99)',
                'New dispatch order: Pickup CEO Tanaka (30K-888.99)',
                '新規配車指示：田中社長送迎 (30K-888.99)',
                'Đón lúc 08:30 tại Sảnh B Keangnam Landmark 72 → KCN Thăng Long.',
                'Pickup at 08:30 at Lobby B Keangnam Landmark 72 → Thang Long IP.',
                '08:30 ケアンナムB棟ロビーお迎え → タンロン工業団地行き。',
                'trip', v_trip_exec,
                jsonb_build_object('seed_key', 'seed_drv_hung_disp', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '6 minutes'
            );
        END IF;

        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_hung AND meta_json->>'seed_key' = 'seed_drv_hung_prox') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_drv_hung, 'SYSTEM',
                'PROXIMITY', 'SUCCESS',
                'Xe của bạn còn cách điểm đón ~380m',
                'You are ~380m from the pickup point',
                '乗車地まで残り約380mです',
                'Hệ thống đã tự động báo khách hàng chuẩn bị ra điểm đón.',
                'Customer has been automatically notified to head to the pickup lobby.',
                '乗客へ乗車ロビーへの移動通知を自動送信しました。',
                'trip', v_trip_exec,
                jsonb_build_object('seed_key', 'seed_drv_hung_prox', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '2 minutes'
            );
        END IF;

        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_hung AND meta_json->>'seed_key' = 'seed_drv_hung_chat') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_drv_hung, v_pas_tanaka, 'PASSENGER',
                'CHAT', 'INFO',
                'Tin nhắn mới từ TGĐ Tanaka',
                'New message from CEO Tanaka',
                '田中社長から新着メッセージ',
                '「Anh Hùng đỗ giúp tôi ở cửa sảnh B nhé, 3 phút nữa tôi xuống.」',
                '"Please wait near Lobby B entrance, I will be down in 3 minutes."',
                '「B棟ロビー玄関でお待ちください。あと3分で降ります。」',
                'trip', v_trip_exec,
                jsonb_build_object('seed_key', 'seed_drv_hung_chat', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '1 minute'
            );
        END IF;

        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_hung AND meta_json->>'seed_key' = 'seed_drv_hung_exp') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_drv_hung, v_disp, 'DISPATCHER',
                'APPROVAL', 'SUCCESS',
                'Đã duyệt chi phí cầu đường VETC 85.000đ',
                'Approved VETC toll expense (85,000 VND)',
                'VETC通行料精算（85,000 VND）が承認されました',
                'Chứng từ hóa đơn chụp S3 của bạn đã được điều phối viên xác nhận.',
                'Your S3 toll receipt has been verified and approved by Dispatch.',
                'S3に保存された領収書を配車担当が確認・承認しました。',
                'expense',
                jsonb_build_object('seed_key', 'seed_drv_hung_exp'),
                TRUE, NOW() - INTERVAL '45 minutes'
            );
        END IF;
    END IF;

    IF v_drv_tuan IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_tuan AND meta_json->>'seed_key' = 'seed_drv_tuan_disp') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_drv_tuan, v_disp, 'DISPATCHER',
                'DISPATCH', 'INFO',
                'Lịch chia ca xe chung 30H-777.55 (08:00 & 09:00)',
                'Shared Pool Schedule 30H-777.55 (08:00 & 09:00)',
                '共用車スケジュール 30H-777.55 (08:00 & 09:00)',
                'Ca 08:00 đón chị Phương Lan → Ca 09:00 đón anh Hải Nam.',
                '08:00 Pickup Ms. Phuong Lan → 09:00 Pickup Mr. Hai Nam.',
                '08:00 ラン様送迎 → 09:00 ナム様送迎（連続枠）。',
                'trip', v_trip_shared,
                jsonb_build_object('seed_key', 'seed_drv_tuan_disp', 'trip_id', v_trip_shared),
                FALSE, NOW() - INTERVAL '8 minutes'
            );
        END IF;
    END IF;

    IF v_drv_minh IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_drv_minh AND meta_json->>'seed_key' = 'seed_drv_minh_standby') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_drv_minh, v_disp, 'DISPATCHER',
                'DISPATCH', 'WARNING',
                'Trực dự phòng VIP Sân bay (Xe 30K-999.66)',
                'VIP Airport Backup Standby (Vehicle 30K-999.66)',
                '空港VIP予備待機指示 (車両 30K-999.66)',
                'Sẵn sàng thế xe (BU) nếu xe cố định bảo dưỡng hoặc kẹt tuyến Nội Bài.',
                'Stand by for backup (BU) swap if dedicated fleet encounters maintenance or delay.',
                '専属車両の点検または渋滞時に備え、予備出動（BU）待機をお願いします。',
                'vehicle',
                jsonb_build_object('seed_key', 'seed_drv_minh_standby'),
                FALSE, NOW() - INTERVAL '15 minutes'
            );
        END IF;
    END IF;

    -- 3. Customers: Tanaka, Phuong Lan, Hai Nam, Vu Quoc Dung
    IF v_pas_tanaka IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_tanaka AND meta_json->>'seed_key' = 'seed_pas_tanaka_prox') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_pas_tanaka, v_drv_hung, 'DRIVER',
                'PROXIMITY', 'SUCCESS',
                'Xe 30K-888.99 sắp tới điểm đón (còn ~380m)!',
                'Your car 30K-888.99 is arriving (~380m away)!',
                'お迎え車両 30K-888.99 がまもなく到着します（残り約380m）',
                'Tài xế Nguyễn Văn Hùng đang tiến vào sảnh Keangnam Landmark 72. Vui lòng chuẩn bị lên xe.',
                'Chauffeur Nguyen Van Hung is approaching Keangnam Landmark 72 lobby.',
                'フン運転手がケアンナム・ロビー付近に到着予定です。ご準備をお願いいたします。',
                'trip', v_trip_exec,
                jsonb_build_object('seed_key', 'seed_pas_tanaka_prox', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '2 minutes'
            );
        END IF;

        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_tanaka AND meta_json->>'seed_key' = 'seed_pas_tanaka_ot') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_pas_tanaka, v_drv_hung, 'DRIVER',
                'APPROVAL', 'WARNING',
                'Có phiếu chốt giờ tăng ca (OT) cần xác nhận 1 chạm',
                'Overtime check-out awaiting your 1-tap confirmation',
                '運転手の残業実績のワンタップ確認依頼があります',
                'Tài xế chốt ca muộn hôm qua +30 phút theo lịch trình. Vui lòng kiểm tra ở mục Cảnh báo & Duyệt.',
                'Driver logged +30 min OT from yesterday schedule. Tap to review in Alerts & Approvals.',
                '昨日の運行に伴う30分の残業打刻です。承認タブよりご確認ください。',
                'attendance',
                jsonb_build_object('seed_key', 'seed_pas_tanaka_ot'),
                FALSE, NOW() - INTERVAL '10 minutes'
            );
        END IF;

        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_tanaka AND meta_json->>'seed_key' = 'seed_pas_tanaka_chat') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_pas_tanaka, v_drv_hung, 'DRIVER',
                'CHAT', 'INFO',
                'Tin nhắn mới từ Tài xế Nguyễn Văn Hùng',
                'New message from Chauffeur Hung',
                'フン運転手からメッセージ',
                '「Em đang bật điều hòa sẵn ở cổng sảnh B, biển số 30K-888.99 ạ.」',
                '"A/C is ready at Lobby B entrance, plate 30K-888.99."',
                '「B棟ロビー玄関でエアコンをつけて待機しております（車両番号 30K-888.99）。」',
                'trip', v_trip_exec,
                jsonb_build_object('seed_key', 'seed_pas_tanaka_chat', 'trip_id', v_trip_exec),
                FALSE, NOW() - INTERVAL '3 minutes'
            );
        END IF;
    END IF;

    IF v_pas_lan IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_lan AND meta_json->>'seed_key' = 'seed_pas_lan_slot') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_pas_lan, v_disp, 'DISPATCHER',
                'DISPATCH', 'SUCCESS',
                'Xác nhận đặt khung giờ xe chung 08:00–09:00',
                'Confirmed Shared Car Slot 08:00–09:00',
                '共用車枠予約確定 (08:00–09:00)',
                'Xe 30H-777.55 (TX Hoàng Anh Tuấn) sẽ đón bạn đúng giờ tại Keangnam.',
                'Vehicle 30H-777.55 (Driver Tuan) will arrive on schedule at Keangnam.',
                '車両 30H-777.55（トゥアン運転手）がケアンナムへ予定通りお迎えに上がります。',
                'trip', v_trip_shared,
                jsonb_build_object('seed_key', 'seed_pas_lan_slot', 'trip_id', v_trip_shared),
                FALSE, NOW() - INTERVAL '7 minutes'
            );
        END IF;
    END IF;

    IF v_pas_nam IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_nam AND meta_json->>'seed_key' = 'seed_pas_nam_slot') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, entity_id, meta_json, is_read, created_at
            ) VALUES (
                v_comp_canon, v_pas_nam, v_disp, 'DISPATCHER',
                'DRIVER_STATUS', 'INFO',
                'Tài xế chuẩn bị kết thúc ca 08:00–09:00 để đón bạn lúc 09:00',
                'Driver finishing 08:00–09:00 slot ahead of your 09:00 pickup',
                '前の枠（08:00–09:00）終了後、09:00にお迎えへ向かいます',
                'Xe 30H-777.55 đang trên hành trình tới điểm đón ca 09:00–10:00 của bạn.',
                'Vehicle 30H-777.55 is queued for your 09:00–10:00 pickup slot.',
                '共用車 30H-777.55 は09:00–10:00のお迎えに向けて待機しています。',
                'trip', v_trip_shared,
                jsonb_build_object('seed_key', 'seed_pas_nam_slot', 'trip_id', v_trip_shared),
                FALSE, NOW() - INTERVAL '5 minutes'
            );
        END IF;
    END IF;

    IF v_pas_dung IS NOT NULL THEN
        IF NOT EXISTS (SELECT 1 FROM notifications WHERE recipient_user_id = v_pas_dung AND meta_json->>'seed_key' = 'seed_pas_dung_vip') THEN
            INSERT INTO notifications (
                company_id, recipient_user_id, sender_user_id, sender_role,
                category, severity, title_vi, title_en, title_ja, body_vi, body_en, body_ja,
                entity_type, meta_json, is_read, created_at
            ) VALUES (
                v_comp_hq, v_pas_dung, v_disp, 'DISPATCHER',
                'DISPATCH', 'INFO',
                'Điều phối đã bố trí xe dự phòng VIP 30K-999.66',
                'VIP Backup Car 30K-999.66 assigned for guest pickup',
                'VIP来賓送迎用に予備車両 30K-999.66 を手配しました',
                'Tài xế Phạm Đức Minh phụ trách lịch đón khách công tác hôm nay.',
                'Chauffeur Pham Duc Minh is assigned for today''s VIP guest trip.',
                '本日はミン運転手がVIP来賓の送迎を担当いたします。',
                'trip',
                jsonb_build_object('seed_key', 'seed_pas_dung_vip'),
                FALSE, NOW() - INTERVAL '9 minutes'
            );
        END IF;
    END IF;
END $$;
