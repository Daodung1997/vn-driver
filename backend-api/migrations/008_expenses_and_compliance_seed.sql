-- ============================================================================
-- Migration 008: Seed Realistic Trip Expenses (G10) & Proactive Maintenance/Inspection Milestones (G9)
-- ============================================================================

BEGIN;

-- Set upcoming inspection / maintenance thresholds on 3 fleet vehicles so Proactive Compliance Watch (G9) is visible
UPDATE vehicles
SET inspection_expiry = CURRENT_DATE + 14,
    insurance_expiry = CURRENT_DATE + 22,
    next_maintenance_km = current_odometer_km + 620
WHERE plate_number = '30K-888.99';

UPDATE vehicles
SET inspection_expiry = CURRENT_DATE + 9,
    next_maintenance_km = current_odometer_km + 380
WHERE plate_number = '30H-777.55';

UPDATE vehicles
SET inspection_expiry = CURRENT_DATE + 26,
    next_maintenance_km = current_odometer_km + 950
WHERE plate_number = '15B-322.22';

-- Seed realistic Trip Expenses (Toll VETC/ePass, Fuel, Airport Fee, Parking) if empty
INSERT INTO trip_expenses (id, trip_id, vehicle_id, driver_id, expense_type, amount_vnd, receipt_url, note, approval_status, created_at)
SELECT
    '88111111-1111-4111-8111-111111111101'::uuid,
    t.id, t.vehicle_id, t.driver_id,
    'TOLL_VETC', 115000, 'vetc_receipt_001.jpg',
    'Vé trạm thu phí cao tốc Hà Nội – Bắc Ninh / Nội Bài (VETC tự động)',
    'PENDING', NOW() - INTERVAL '45 minutes'
FROM dispatch_trips t
WHERE t.trip_code = 'TRP-LIVE-EX01' AND t.vehicle_id IS NOT NULL AND t.driver_id IS NOT NULL
ON CONFLICT (id) DO NOTHING;

INSERT INTO trip_expenses (id, trip_id, vehicle_id, driver_id, expense_type, amount_vnd, receipt_url, note, approval_status, created_at)
SELECT
    '88111111-1111-4111-8111-111111111102'::uuid,
    t.id, t.vehicle_id, t.driver_id,
    'AIRPORT_FEE', 35000, 'noibai_t2_lane_fee.jpg',
    'Vé ra vào sân đỗ Ga Quốc tế T2 Sân bay Nội Bài đón chuyên gia VIP',
    'PENDING', NOW() - INTERVAL '110 minutes'
FROM dispatch_trips t
WHERE t.trip_code = 'TRP-LIVE-BU01' AND t.vehicle_id IS NOT NULL AND t.driver_id IS NOT NULL
ON CONFLICT (id) DO NOTHING;

INSERT INTO trip_expenses (id, trip_id, vehicle_id, driver_id, expense_type, amount_vnd, receipt_url, note, approval_status, created_at)
SELECT
    '88111111-1111-4111-8111-111111111103'::uuid,
    t.id, t.vehicle_id, t.driver_id,
    'FUEL', 980000, 'petrolimex_ron95_invoice.jpg',
    'Đổ xăng RON 95-V Petrolimex Cầu Giấy (Hóa đơn VAT công ty)',
    'PENDING', NOW() - INTERVAL '3 hours'
FROM dispatch_trips t
WHERE t.trip_code = 'TRP-LIVE-SP02' AND t.vehicle_id IS NOT NULL AND t.driver_id IS NOT NULL
ON CONFLICT (id) DO NOTHING;

INSERT INTO trip_expenses (id, trip_id, vehicle_id, driver_id, expense_type, amount_vnd, receipt_url, note, approval_status, created_at)
SELECT
    '88111111-1111-4111-8111-111111111104'::uuid,
    t.id, t.vehicle_id, t.driver_id,
    'PARKING', 50000, 'metropolis_basement_b2.jpg',
    'Phí gửi xe hầm B2 tòa nhà đối tác chờ khách họp (2.5 giờ)',
    'APPROVED', NOW() - INTERVAL '1 day'
FROM dispatch_trips t
WHERE t.trip_code = 'TRP-LIVE-EX01' AND t.vehicle_id IS NOT NULL AND t.driver_id IS NOT NULL
ON CONFLICT (id) DO NOTHING;

COMMIT;
