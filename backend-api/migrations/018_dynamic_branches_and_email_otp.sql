-- 018_dynamic_branches_and_email_otp.sql
-- Dynamic Branch / Fleet Team Master (SCR_WEB_014), Email Delivery Audit Log & Password/OTP Standards (06_EMAIL_TEMPLATES / BR-AUTH-01)

CREATE TABLE IF NOT EXISTS branches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(24) NOT NULL UNIQUE,
    name_vi VARCHAR(120) NOT NULL,
    name_ja VARCHAR(120),
    name_en VARCHAR(120),
    operating_region VARCHAR(120),
    manager_name VARCHAR(120),
    phone VARCHAR(32),
    address VARCHAR(255),
    dot_color VARCHAR(16) NOT NULL DEFAULT '#2563EB',
    lat DOUBLE PRECISION,
    lng DOUBLE PRECISION,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_branches_active ON branches (is_active, code);

INSERT INTO branches (code, name_vi, name_ja, name_en, operating_region, manager_name, phone, address, dot_color, lat, lng, is_active)
VALUES
    ('HANOI', 'Chi nhánh Hà Nội', 'ハノイ拠点', 'Hanoi Headquarters', 'Hà Nội & Vùng Thủ đô', 'Nguyễn Quang Minh', '024-3888-1001', 'Tòa nhà Keangnam Landmark 72, Nam Từ Liêm, Hà Nội', '#2563EB', 21.0285, 105.8542, TRUE),
    ('HAIPHONG', 'Đội xe Hải Phòng', 'ハイフォン車両チーム', 'Haiphong Fleet Team', 'Hải Phòng & KCN VSIP / Tràng Duệ', 'Trần Đức Chiến', '0225-3888-2002', 'Lô A5 KCN VSIP Hải Phòng, Thủy Nguyên, Hải Phòng', '#0891B2', 20.8449, 106.6881, TRUE),
    ('BACNINH', 'Đội xe Bắc Ninh', 'バクニン拠点', 'Bac Ninh Fleet Team', 'Bắc Ninh & KCN Quế Võ / Yên Phong', 'Lê Văn Hoàng', '0222-3888-3003', 'Số 18 Lý Thái Tổ, TP. Bắc Ninh, Bắc Ninh', '#7C3AED', 21.1861, 106.0763, TRUE),
    ('DANANG', 'Chi nhánh Đà Nẵng', 'ダナン拠点', 'Da Nang Branch', 'Đà Nẵng & Miền Trung', 'Phạm Gia Bảo', '0236-3888-4004', 'Số 120 Nguyễn Văn Linh, Hải Châu, Đà Nẵng', '#059669', 16.0544, 108.2022, TRUE),
    ('HCMC', 'Chi nhánh TP. Hồ Chí Minh', 'ホーチミン拠点', 'Ho Chi Minh City Branch', 'TP. HCM & Bình Dương / Đồng Nai', 'Võ Thành Long', '028-3888-5005', 'Số 88 Lê Lợi, Quận 1, TP. Hồ Chí Minh', '#D97706', 10.7769, 106.7009, TRUE)
ON CONFLICT (code) DO NOTHING;

-- Ensure any custom branch_code already used on existing vehicles/drivers gets registered automatically
INSERT INTO branches (code, name_vi, name_ja, name_en, is_active)
SELECT DISTINCT UPPER(TRIM(branch_code)), UPPER(TRIM(branch_code)), UPPER(TRIM(branch_code)), UPPER(TRIM(branch_code)), TRUE
FROM (
    SELECT branch_code FROM vehicles WHERE TRIM(COALESCE(branch_code, '')) <> ''
    UNION
    SELECT branch_code FROM driver_profiles WHERE TRIM(COALESCE(branch_code, '')) <> ''
) existing_codes
ON CONFLICT (code) DO NOTHING;

CREATE TABLE IF NOT EXISTS email_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_id VARCHAR(32) NOT NULL,
    recipient_email VARCHAR(255) NOT NULL,
    recipient_lang VARCHAR(8) NOT NULL DEFAULT 'vi',
    subject VARCHAR(255) NOT NULL,
    body_preview TEXT NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'LOGGED',
    provider VARCHAR(32) NOT NULL DEFAULT 'SMTP',
    error_message TEXT,
    entity_type VARCHAR(40),
    entity_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_email_logs_created ON email_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_logs_entity ON email_logs (entity_type, entity_id);

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS force_password_change BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE dispatch_trips
    ADD COLUMN IF NOT EXISTS guest_email VARCHAR(255),
    ADD COLUMN IF NOT EXISTS guest_lang VARCHAR(8);
