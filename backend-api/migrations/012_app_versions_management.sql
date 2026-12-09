-- ============================================================================
-- Migration 012: Mobile App Version Management (Android & iOS • DEV & PRODUCTION)
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS app_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    app_target VARCHAR(24) NOT NULL DEFAULT 'DRIVER',       -- DRIVER | CUSTOMER
    platform VARCHAR(16) NOT NULL,                          -- ANDROID | IOS
    version_name VARCHAR(40) NOT NULL,                      -- e.g. 1.2.0, 1.3.0-beta.2
    build_number INTEGER NOT NULL DEFAULT 1,
    env_status VARCHAR(16) NOT NULL DEFAULT 'DEV',          -- DEV | PRODUCTION
    download_url TEXT NOT NULL,
    file_size_mb DOUBLE PRECISION,
    min_os_version VARCHAR(40),
    sha256_checksum VARCHAR(128),
    is_force_update BOOLEAN NOT NULL DEFAULT FALSE,
    is_latest BOOLEAN NOT NULL DEFAULT FALSE,
    release_notes_vi TEXT,
    release_notes_en TEXT,
    release_notes_ja TEXT,
    download_count BIGINT NOT NULL DEFAULT 0,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    released_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_app_versions_platform CHECK (platform IN ('ANDROID', 'IOS')),
    CONSTRAINT chk_app_versions_env_status CHECK (env_status IN ('DEV', 'PRODUCTION')),
    CONSTRAINT chk_app_versions_target CHECK (app_target IN ('DRIVER', 'CUSTOMER'))
);

CREATE INDEX IF NOT EXISTS idx_app_versions_lookup
    ON app_versions (app_target, platform, env_status, is_latest DESC, build_number DESC);

-- Seed initial Android & iOS releases across PRODUCTION and DEV for Driver & Customer apps
INSERT INTO app_versions (
    id, app_target, platform, version_name, build_number, env_status,
    download_url, file_size_mb, min_os_version, is_force_update, is_latest,
    release_notes_vi, release_notes_en, release_notes_ja, download_count, released_at
) VALUES
(
    '99111111-1111-4111-8111-111111111101',
    'DRIVER', 'ANDROID', '1.2.0', 12, 'PRODUCTION',
    'http://localhost:3011/vndrivez-driver.apk', 54.4, 'Android 8.0+', TRUE, TRUE,
    'Bản chính thức cho Tài xế: Dẫn đường đa chặng chống lệch tuyến, đệm GPS ngoại tuyến qua hầm, Chat dịch tự động 3 ngôn ngữ & đối soát Km kép.',
    'Production Chauffeur Release: Multi-stop navigation, offline tunnel GPS buffer, trilingual auto-translated chat & Dual-Km reconciliation.',
    'ドライバー向け正式版：複数経由地ナビ、オフラインGPSバッファ、3言語自動翻訳チャット、距離二重照合。',
    48, NOW() - INTERVAL '2 days'
),
(
    '99111111-1111-4111-8111-111111111102',
    'DRIVER', 'ANDROID', '1.3.0-dev.4', 16, 'DEV',
    'http://localhost:3011/vndrivez-driver.apk', 55.1, 'Android 8.0+', FALSE, TRUE,
    'Bản thử nghiệm DEV: Thêm thanh xác nhận 1 chạm khi áp sát điểm đón < 220m và đồng bộ cảnh báo ngập/tắc Open-Meteo 5 phút/lần.',
    'DEV Testing Build: 1-tap proximity arrival banner (< 220m) and 5-min Open-Meteo flood/traffic hazard sync.',
    'DEV検証ビルド：迎車地220m接近時のワンタップ確認バーおよびOpen-Meteo冠水・渋滞5分同期。',
    15, NOW() - INTERVAL '4 hours'
),
(
    '99111111-1111-4111-8111-111111111103',
    'DRIVER', 'IOS', '1.2.0', 12, 'PRODUCTION',
    '/api/v1/app-versions/99111111-1111-4111-8111-111111111103/ios-webclip.mobileconfig', 48.2, 'iOS 15.0+', TRUE, TRUE,
    'Bản chính thức iOS (App Store / Enterprise): Hỗ trợ FaceID đăng nhập nhanh, định vị nền liên tục & upload chứng từ S3.',
    'Official iOS Release: FaceID quick login, continuous background GPS & S3 receipt upload.',
    'iOS正式版：FaceIDログイン、連続バックグラウンドGPS追跡、S3領収書アップロード対応。',
    31, NOW() - INTERVAL '2 days'
),
(
    '99111111-1111-4111-8111-111111111104',
    'DRIVER', 'IOS', '1.3.0-dev.4', 16, 'DEV',
    '/api/v1/app-versions/99111111-1111-4111-8111-111111111104/ios-webclip.mobileconfig', 49.0, 'iOS 15.0+', FALSE, TRUE,
    'Bản TestFlight nội bộ cho đội QA & Tài xế trưởng kiểm thử tính năng chia sẻ ghim GPS trực tiếp trong phòng Chat.',
    'Internal TestFlight build for QA & Lead Chauffeurs testing 1-tap live GPS pin sharing in Chat.',
    'QAおよびリーダードライバー向けTestFlight検証版（チャット内ワンタップ現在地共有）。',
    9, NOW() - INTERVAL '3 hours'
),
(
    '99111111-1111-4111-8111-111111111105',
    'CUSTOMER', 'ANDROID', '1.2.0', 12, 'PRODUCTION',
    'http://localhost:3012/vndrivez-customer.apk', 46.8, 'Android 8.0+', FALSE, TRUE,
    'Bản chính thức cho Khách hàng doanh nghiệp: Đặt xe theo khung giờ nối tiếp, theo dõi GPS thời gian thực & duyệt OT 1 chạm.',
    'Official Corporate Customer Release: Sequential pool slot booking, live GPS tracking & 1-tap OT approval.',
    '法人顧客向け正式版：時間枠共用車予約、リアルタイムGPS追跡、残業ワンタップ承認。',
    64, NOW() - INTERVAL '3 days'
),
(
    '99111111-1111-4111-8111-111111111106',
    'CUSTOMER', 'ANDROID', '1.3.0-dev.2', 15, 'DEV',
    'http://localhost:3012/vndrivez-customer.apk', 47.3, 'Android 8.0+', FALSE, TRUE,
    'Bản DEV Khách hàng: Tự động gợi ý khung giờ trống kế tiếp khi chạm vào ca xe chung đã kín và hiển thị huy hiệu đối soát Km kép.',
    'Customer DEV Build: Smart next-free-slot suggestion on occupied pool slots & Dual-Km badge on OT cards.',
    '顧客アプリDEV版：満枠タップ時の次空き時間枠自動提案および残業承認カードの距離照合バッジ。',
    12, NOW() - INTERVAL '2 hours'
),
(
    '99111111-1111-4111-8111-111111111107',
    'CUSTOMER', 'IOS', '1.2.0', 12, 'PRODUCTION',
    '/api/v1/app-versions/99111111-1111-4111-8111-111111111107/ios-webclip.mobileconfig', 44.5, 'iOS 15.0+', FALSE, TRUE,
    'Bản chính thức iOS dành cho Chuyên gia Nhật Bản & Quản lý GA (VI / EN / JA), tích hợp Cảnh giới đỗ xe an toàn.',
    'Official iOS Release for Japanese Executives & GA Managers (VI / EN / JA) with Parked Vehicle Guard.',
    '日本人駐在員・総務管理者向けiOS正式版（日・英・越対応、駐車監視ガード搭載）。',
    52, NOW() - INTERVAL '3 days'
),
(
    '99111111-1111-4111-8111-111111111108',
    'CUSTOMER', 'IOS', '1.3.0-dev.2', 15, 'DEV',
    '/api/v1/app-versions/99111111-1111-4111-8111-111111111108/ios-webclip.mobileconfig', 45.1, 'iOS 15.0+', FALSE, TRUE,
    'Bản TestFlight DEV thử nghiệm mở phòng Chat theo chuyến 0ms và gọi nhanh tài xế 1 chạm.',
    'TestFlight DEV build with 0ms instant per-trip Chat room provisioning and 1-tap driver phone copy.',
    'TestFlight DEV版：運行別チャット即時起動（0ms）および運転手電話番号ワンタップコピー。',
    7, NOW() - INTERVAL '1 hour'
)
ON CONFLICT (id) DO NOTHING;

COMMIT;
