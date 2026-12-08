-- ============================================================================
-- Migration 011: 3rd-Party Traffic & Hydrological Flood Sync Engine + Analytics
-- Providers: Open-Meteo Hydrology, TomTom Traffic v5, HERE Traffic v7,
--            OSM Road Geometry, Automated Fleet GPS Telemetry & Driver Reports
-- ============================================================================

BEGIN;

-- 1. Extend road_hazards with 3rd-party provenance, metrics & hydrological thresholds
ALTER TABLE road_hazards
    ADD COLUMN IF NOT EXISTS source_provider VARCHAR(40) NOT NULL DEFAULT 'BASELINE_CORRIDOR',
    ADD COLUMN IF NOT EXISTS external_ref VARCHAR(120),
    ADD COLUMN IF NOT EXISTS region_code VARCHAR(32) NOT NULL DEFAULT 'HANOI',
    ADD COLUMN IF NOT EXISTS corridor_name VARCHAR(160),
    ADD COLUMN IF NOT EXISTS rain_mm_1h DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS rain_mm_3h DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS estimated_water_cm DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS drainage_threshold_mm DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS current_speed_kmh DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS free_flow_speed_kmh DOUBLE PRECISION,
    ADD COLUMN IF NOT EXISTS confidence_pct INTEGER NOT NULL DEFAULT 90,
    ADD COLUMN IF NOT EXISTS occurrence_count INTEGER NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS last_synced_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ADD COLUMN IF NOT EXISTS resolved_at TIMESTAMPTZ;

CREATE UNIQUE INDEX IF NOT EXISTS idx_road_hazards_external_ref
    ON road_hazards (external_ref)
    WHERE external_ref IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_road_hazards_region_active
    ON road_hazards (region_code, hazard_type, is_active);

-- Enrich existing seeded rows with 3rd-party sensor/corridor metadata
UPDATE road_hazards SET
    source_provider = 'URBAN_FLOW_MODEL',
    external_ref = 'CORRIDOR-HN-PVD-TL',
    region_code = 'HANOI',
    corridor_name = 'Phạm Văn Đồng – Cầu Thăng Long',
    current_speed_kmh = 14.5,
    free_flow_speed_kmh = 55.0,
    confidence_pct = 94,
    occurrence_count = 38
WHERE id = '77777777-7777-4777-8777-777777777701';

UPDATE road_hazards SET
    source_provider = 'URBAN_FLOW_MODEL',
    external_ref = 'CORRIDOR-HN-CD-NVC',
    region_code = 'HANOI',
    corridor_name = 'Cầu Chương Dương – Nguyễn Văn Cừ',
    current_speed_kmh = 12.0,
    free_flow_speed_kmh = 45.0,
    confidence_pct = 93,
    occurrence_count = 42
WHERE id = '77777777-7777-4777-8777-777777777702';

UPDATE road_hazards SET
    source_provider = 'URBAN_FLOW_MODEL',
    external_ref = 'CORRIDOR-HN-VD3-KDT',
    region_code = 'HANOI',
    corridor_name = 'Vành đai 3 – Nút giao Khuất Duy Tiến',
    current_speed_kmh = 16.0,
    free_flow_speed_kmh = 60.0,
    confidence_pct = 95,
    occurrence_count = 51
WHERE id = '77777777-7777-4777-8777-777777777703';

UPDATE road_hazards SET
    source_provider = 'URBAN_FLOW_MODEL',
    external_ref = 'CORRIDOR-HP-TDT-AD',
    region_code = 'HAIPHONG',
    corridor_name = 'Nút giao Tôn Đức Thắng – An Dương (HP)',
    current_speed_kmh = 15.5,
    free_flow_speed_kmh = 50.0,
    confidence_pct = 92,
    occurrence_count = 27
WHERE id = '77777777-7777-4777-8777-777777777704';

UPDATE road_hazards SET
    source_provider = 'OPEN_METEO_HYDRO',
    external_ref = 'BASIN-HN-DDN-PH',
    region_code = 'HANOI',
    corridor_name = 'Lưu vực Dương Đình Nghệ – Phạm Hùng',
    drainage_threshold_mm = 18.0,
    estimated_water_cm = 0.0,
    confidence_pct = 96,
    occurrence_count = 19
WHERE id = '77777777-7777-4777-8777-777777777705';

UPDATE road_hazards SET
    source_provider = 'OPEN_METEO_HYDRO',
    external_ref = 'BASIN-HN-CN-CTL',
    region_code = 'HANOI',
    corridor_name = 'Cổ Nhuế – Gầm cầu Thăng Long',
    drainage_threshold_mm = 20.0,
    estimated_water_cm = 0.0,
    confidence_pct = 95,
    occurrence_count = 16
WHERE id = '77777777-7777-4777-8777-777777777706';

UPDATE road_hazards SET
    source_provider = 'OPEN_METEO_HYDRO',
    external_ref = 'BASIN-HN-AK-DLTL',
    region_code = 'HANOI',
    corridor_name = 'Hầm chui An Khánh – Đại lộ Thăng Long',
    drainage_threshold_mm = 22.0,
    estimated_water_cm = 0.0,
    confidence_pct = 96,
    occurrence_count = 21
WHERE id = '77777777-7777-4777-8777-777777777707';

UPDATE road_hazards SET
    source_provider = 'OPEN_METEO_HYDRO',
    external_ref = 'BASIN-HP-LHP-HA',
    region_code = 'HAIPHONG',
    corridor_name = 'Lê Hồng Phong – Hải An (Triều cường & Mưa)',
    drainage_threshold_mm = 20.0,
    estimated_water_cm = 0.0,
    confidence_pct = 94,
    occurrence_count = 14
WHERE id = '77777777-7777-4777-8777-777777777708';

UPDATE road_hazards SET
    source_provider = 'OSM_ROAD_GEOMETRY',
    external_ref = 'OSM-HN-AUCO-QA',
    region_code = 'HANOI',
    corridor_name = 'Đê Âu Cơ – Ngõ Quảng An Tây Hồ',
    confidence_pct = 98,
    occurrence_count = 12
WHERE id = '77777777-7777-4777-8777-777777777709';

UPDATE road_hazards SET
    source_provider = 'OSM_ROAD_GEOMETRY',
    external_ref = 'OSM-HN-KIMCHUNG-DA',
    region_code = 'HANOI',
    corridor_name = 'Đường dân sinh Thôn Bầu – Kim Chung',
    confidence_pct = 98,
    occurrence_count = 10
WHERE id = '77777777-7777-4777-8777-777777777710';

UPDATE road_hazards SET
    source_provider = 'OSM_ROAD_GEOMETRY',
    external_ref = 'OSM-HN-HANGBONG-PH',
    region_code = 'HANOI',
    corridor_name = 'Phố cổ Hàng Bông – Phùng Hưng',
    confidence_pct = 99,
    occurrence_count = 15
WHERE id = '77777777-7777-4777-8777-777777777711';

-- Add additional major FDI corridors (Bac Ninh & HCMC) so national multi-hub tracking is complete
INSERT INTO road_hazards (
    hazard_type, severity, lat, lng, radius_m, penalty_minutes,
    title_vi, title_en, title_ja,
    advice_vi, advice_en, advice_ja,
    source_provider, external_ref, region_code, corridor_name,
    current_speed_kmh, free_flow_speed_kmh, drainage_threshold_mm,
    confidence_pct, occurrence_count, is_active
) VALUES
(
    'TRAFFIC_JAM', 'WARNING', 21.198500, 105.964200, 680, 13,
    'Ùn ứ giờ đổi ca: QL18 – Lối vào KCN Yên Phong (Bắc Ninh)',
    'Shift-Change Congestion: QL18 – Yen Phong IP Gate (Bac Ninh)',
    '渋滞注意：国道18号線・イエンフォン工業団地入口（バクニン）',
    'Mật độ xe đưa đón công nhân cao giờ giao ca. Ưu tiên đi nhánh ĐT295 / cổng phụ Đông Yên.',
    'Heavy shuttle bus traffic during factory shift changes; prefer DT295 east gate.',
    '交代時間帯の送迎バス混雑区間。東側ゲート経由を推奨します。',
    'URBAN_FLOW_MODEL', 'CORRIDOR-BN-QL18-YP', 'BACNINH', 'QL18 – Cổng KCN Yên Phong (Bắc Ninh)',
    17.5, 60.0, NULL, 93, 29, TRUE
),
(
    'TRAFFIC_JAM', 'HIGH', 10.799800, 106.751800, 750, 18,
    'Ùn tắc Nút giao An Phú – Mai Chí Thọ (TP.HCM)',
    'Heavy Congestion: An Phu Interchange – Mai Chi Tho (HCMC)',
    '渋滞情報：アンフー交差点〜マイチートー大通り（ホーチミン）',
    'Khu vực thi công nút giao và xe container ra vào cảng Cát Lái. Ưu tiên đi Xa lộ Hà Nội – Cầu Sài Gòn.',
    'Ongoing interchange construction & port container traffic. Prefer Hanoi Highway – Saigon Bridge.',
    '交差点工事および港湾車両混雑中。サイゴン橋経由ルートを推奨。',
    'URBAN_FLOW_MODEL', 'CORRIDOR-HCM-ANPHU', 'HCMC', 'Nút giao An Phú – Mai Chí Thọ (TP.HCM)',
    11.5, 50.0, NULL, 95, 46, TRUE
),
(
    'FLOODING', 'WARNING', 10.791200, 106.718600, 580, 19,
    'Điểm trũng ngập mưa & triều cường: Nguyễn Hữu Cảnh – Bình Thạnh (TP.HCM)',
    'Flood & Tidal Basin: Nguyen Huu Canh – Binh Thanh (HCMC)',
    '冠水警戒区間：グエンフーカイン通り（ホーチミン・ビンタイン区）',
    'Tự động kích hoạt khi lượng mưa Open-Meteo vượt 18mm/h. Ưu tiên đi Điện Biên Phủ – Cầu Thủ Thiêm.',
    'Automatically triggered when Open-Meteo rainfall exceeds 18mm/h. Use Dien Bien Phu arterial.',
    'Open-Meteo降雨量が18mm/hを超えると自動発報。ディエンビエンフー大通りへ迂回推奨。',
    'OPEN_METEO_HYDRO', 'BASIN-HCM-NHC', 'HCMC', 'Nguyễn Hữu Cảnh – Bình Thạnh (TP.HCM)',
    NULL, NULL, 18.0, 96, 17, FALSE
)
ON CONFLICT (external_ref) WHERE external_ref IS NOT NULL DO NOTHING;

-- 2. Runtime 3rd-Party Provider Configs (API Keys & Sync Intervals editable via Admin UI)
CREATE TABLE IF NOT EXISTS third_party_provider_configs (
    provider_code VARCHAR(40) PRIMARY KEY,
    display_name VARCHAR(120) NOT NULL,
    category VARCHAR(32) NOT NULL, -- 'WEATHER_FLOOD' | 'TRAFFIC_FLOW' | 'FLEET_PROBE'
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    api_key TEXT,
    sync_interval_sec INTEGER NOT NULL DEFAULT 300,
    last_status VARCHAR(32) NOT NULL DEFAULT 'READY',
    last_message TEXT,
    last_synced_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO third_party_provider_configs (
    provider_code, display_name, category, is_enabled, api_key, sync_interval_sec, last_status, last_message
) VALUES
(
    'OPEN_METEO_HYDRO',
    'Open-Meteo Weather & Urban Drainage Hydrology API',
    'WEATHER_FLOOD',
    TRUE,
    NULL,
    300,
    'ACTIVE',
    'Miễn phí 100% (Không cần API Key) — Đồng bộ lượng mưa thực tế (mm/h) & kích hoạt cảnh báo ngập tự động cho 6 vùng.'
),
(
    'TOMTOM_TRAFFIC',
    'TomTom Traffic Incidents v5 & Flow Segment API',
    'TRAFFIC_FLOW',
    TRUE,
    NULL,
    300,
    'AWAITING_API_KEY',
    'Hỗ trợ gói Free 2.500 req/ngày — Nhập TOMTOM_API_KEY để kéo trực tiếp sự cố & vận tốc kẹt xe toàn thành phố.'
),
(
    'HERE_TRAFFIC',
    'HERE Traffic API v7 (JamFactor & Road Incidents)',
    'TRAFFIC_FLOW',
    TRUE,
    NULL,
    300,
    'AWAITING_API_KEY',
    'Hỗ trợ gói Freemium 250.000 req/tháng — Nhập HERE_API_KEY để đồng bộ chỉ số JamFactor (0–10).'
),
(
    'FLEET_TELEMETRY_AUTO',
    'VnDriveZ Auto-Telemetry Slow-Speed & Rush-Hour Fusion',
    'FLEET_PROBE',
    TRUE,
    NULL,
    180,
    'ACTIVE',
    'Tự động phát hiện ùn tắc khi xe đang chạy thực tế giảm tốc < 13 km/h kết hợp mô hình lưu lượng giờ cao điểm Việt Nam.'
)
ON CONFLICT (provider_code) DO NOTHING;

-- 3. Regional Live Weather & Flood Risk Snapshots (Updated live from Open-Meteo API)
CREATE TABLE IF NOT EXISTS regional_weather_snapshots (
    region_code VARCHAR(32) PRIMARY KEY,
    region_name_vi VARCHAR(100) NOT NULL,
    region_name_en VARCHAR(100) NOT NULL,
    region_name_ja VARCHAR(100) NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL,
    temperature_c DOUBLE PRECISION NOT NULL DEFAULT 26.0,
    current_rain_mm DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    rain_1h_mm DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    rain_3h_mm DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    forecast_next_3h_mm DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    weather_code INTEGER NOT NULL DEFAULT 0,
    flood_risk_level VARCHAR(20) NOT NULL DEFAULT 'LOW',
    provider VARCHAR(40) NOT NULL DEFAULT 'OPEN_METEO_HYDRO',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO regional_weather_snapshots (
    region_code, region_name_vi, region_name_en, region_name_ja, lat, lng
) VALUES
('HANOI', 'Hà Nội', 'Hanoi', 'ハノイ', 21.0285, 105.8542),
('HAIPHONG', 'Hải Phòng', 'Hai Phong', 'ハイフォン', 20.8449, 106.6881),
('BACNINH', 'Bắc Ninh', 'Bac Ninh', 'バクニン', 21.1861, 106.0763),
('DANANG', 'Đà Nẵng', 'Da Nang', 'ダナン', 16.0544, 108.2022),
('HCMC', 'TP. Hồ Chí Minh', 'Ho Chi Minh City', 'ホーチミン', 10.7769, 106.7009),
('BINHDUONG', 'Bình Dương', 'Binh Duong', 'ビンズン', 10.9804, 106.6519)
ON CONFLICT (region_code) DO NOTHING;

-- 4. Sync Execution Audit Trail
CREATE TABLE IF NOT EXISTS hazard_sync_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider VARCHAR(40) NOT NULL,
    status VARCHAR(24) NOT NULL,
    regions_scanned INTEGER NOT NULL DEFAULT 0,
    hazards_synced INTEGER NOT NULL DEFAULT 0,
    latency_ms INTEGER NOT NULL DEFAULT 0,
    summary_note TEXT,
    synced_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Historical Time-Series Observations for 14-Day Statistical Reporting
CREATE TABLE IF NOT EXISTS hazard_observation_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    hazard_id UUID REFERENCES road_hazards(id) ON DELETE SET NULL,
    region_code VARCHAR(32) NOT NULL,
    corridor_name VARCHAR(160) NOT NULL,
    hazard_type VARCHAR(32) NOT NULL,
    source_provider VARCHAR(40) NOT NULL,
    severity VARCHAR(20) NOT NULL,
    delay_minutes DOUBLE PRECISION NOT NULL DEFAULT 12.0,
    rain_mm DOUBLE PRECISION,
    water_depth_cm DOUBLE PRECISION,
    speed_kmh DOUBLE PRECISION,
    confidence_pct INTEGER NOT NULL DEFAULT 92,
    observed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_hazard_obs_time
    ON hazard_observation_logs (observed_at DESC, region_code, hazard_type);

-- Seed 14-day realistic historical observations (only if table is empty)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM hazard_observation_logs LIMIT 1) THEN
        -- Generate 14 days of realistic peak-hour congestion & rain-triggered flood observations
        INSERT INTO hazard_observation_logs (
            region_code, corridor_name, hazard_type, source_provider, severity,
            delay_minutes, rain_mm, water_depth_cm, speed_kmh, confidence_pct, observed_at
        )
        SELECT
            c.region_code,
            c.corridor_name,
            c.hazard_type,
            c.source_provider,
            c.severity,
            c.base_delay + ((d.day_offset % 5) * 1.8),
            CASE WHEN c.hazard_type = 'FLOODING' THEN 24.0 + ((d.day_offset % 4) * 6.5) ELSE NULL END,
            CASE WHEN c.hazard_type = 'FLOODING' THEN 18.0 + ((d.day_offset % 4) * 4.0) ELSE NULL END,
            CASE WHEN c.hazard_type = 'TRAFFIC_JAM' THEN 10.5 + ((d.day_offset % 5) * 1.4) ELSE NULL END,
            c.conf,
            ( date_trunc('day', NOW()) - (d.day_offset || ' days')::interval + (c.hour_utc || ' hours')::interval )
        FROM generate_series(0, 13) AS d(day_offset)
        CROSS JOIN (
            VALUES
                ('HANOI', 'Vành đai 3 – Nút giao Khuất Duy Tiến', 'TRAFFIC_JAM', 'TOMTOM_TRAFFIC', 'HIGH', 17.5, 96, 1),
                ('HANOI', 'Vành đai 3 – Nút giao Khuất Duy Tiến', 'TRAFFIC_JAM', 'FLEET_TELEMETRY_AUTO', 'HIGH', 19.0, 93, 10),
                ('HANOI', 'Phạm Văn Đồng – Cầu Thăng Long', 'TRAFFIC_JAM', 'TOMTOM_TRAFFIC', 'HIGH', 16.0, 95, 1),
                ('HANOI', 'Cầu Chương Dương – Nguyễn Văn Cừ', 'TRAFFIC_JAM', 'HERE_TRAFFIC', 'HIGH', 15.0, 94, 11),
                ('HCMC', 'Nút giao An Phú – Mai Chí Thọ (TP.HCM)', 'TRAFFIC_JAM', 'TOMTOM_TRAFFIC', 'HIGH', 20.0, 97, 10),
                ('BACNINH', 'QL18 – Cổng KCN Yên Phong (Bắc Ninh)', 'TRAFFIC_JAM', 'FLEET_TELEMETRY_AUTO', 'WARNING', 13.0, 91, 0),
                ('HAIPHONG', 'Nút giao Tôn Đức Thắng – An Dương (HP)', 'TRAFFIC_JAM', 'HERE_TRAFFIC', 'WARNING', 12.5, 93, 9)
        ) AS c(region_code, corridor_name, hazard_type, source_provider, severity, base_delay, conf, hour_utc);

        -- Add rainy-day hydrological flood events on 5 rainy days over the past 14 days + a small % of driver reports
        INSERT INTO hazard_observation_logs (
            region_code, corridor_name, hazard_type, source_provider, severity,
            delay_minutes, rain_mm, water_depth_cm, speed_kmh, confidence_pct, observed_at
        )
        SELECT
            f.region_code,
            f.corridor_name,
            f.hazard_type,
            f.source_provider,
            f.severity,
            f.delay_min,
            f.rain_mm,
            f.water_cm,
            f.spd,
            f.conf,
            ( date_trunc('day', NOW()) - (r.day_offset || ' days')::interval + (f.hour_utc || ' hours')::interval )
        FROM (VALUES (2), (5), (6), (9), (12)) AS r(day_offset)
        CROSS JOIN (
            VALUES
                ('HANOI', 'Lưu vực Dương Đình Nghệ – Phạm Hùng', 'FLOODING', 'OPEN_METEO_HYDRO', 'HIGH', 24.0, 38.5, 28.0, NULL, 96, 8),
                ('HANOI', 'Hầm chui An Khánh – Đại lộ Thăng Long', 'FLOODING', 'OPEN_METEO_HYDRO', 'HIGH', 21.0, 35.2, 24.0, NULL, 96, 8),
                ('HANOI', 'Cổ Nhuế – Gầm cầu Thăng Long', 'FLOODING', 'OPEN_METEO_HYDRO', 'WARNING', 18.0, 29.0, 19.0, NULL, 95, 9),
                ('HCMC', 'Nguyễn Hữu Cảnh – Bình Thạnh (TP.HCM)', 'FLOODING', 'OPEN_METEO_HYDRO', 'HIGH', 23.0, 42.0, 26.0, NULL, 96, 10),
                ('HAIPHONG', 'Lê Hồng Phong – Hải An (Triều cường & Mưa)', 'FLOODING', 'OPEN_METEO_HYDRO', 'WARNING', 16.0, 27.5, 17.0, NULL, 94, 9),
                ('HANOI', 'Đường nội bộ KCN Bắc Thăng Long', 'FLOODING', 'DRIVER_REPORT', 'WARNING', 14.0, NULL, 15.0, NULL, 74, 9),
                ('HANOI', 'Đê Âu Cơ – Ngõ Quảng An Tây Hồ', 'NARROW_DIFFICULT', 'DRIVER_REPORT', 'WARNING', 11.0, NULL, NULL, 14.0, 76, 3)
        ) AS f(region_code, corridor_name, hazard_type, source_provider, severity, delay_min, rain_mm, water_cm, spd, conf, hour_utc);
    END IF;
END $$;

COMMIT;
