-- ============================================================================
-- VnDriveZ Enterprise Fleet & Driver Dispatch System - Initial Schema (PG 16)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Companies (Internal Fleet Operator & Corporate Rental Clients)
CREATE TABLE IF NOT EXISTS companies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(32) UNIQUE NOT NULL,
    name VARCHAR(180) NOT NULL,
    company_type VARCHAR(32) NOT NULL DEFAULT 'RENTAL_CLIENT', -- INTERNAL | RENTAL_CLIENT
    tax_code VARCHAR(50),
    contact_person VARCHAR(120),
    contact_phone VARCHAR(40),
    address TEXT,
    default_lang VARCHAR(8) NOT NULL DEFAULT 'vi', -- vi | en | ja
    monthly_km_quota DOUBLE PRECISION NOT NULL DEFAULT 2500.0,
    over_km_rate_vnd DOUBLE PRECISION NOT NULL DEFAULT 8500.0,
    ot_hourly_rate_vnd DOUBLE PRECISION NOT NULL DEFAULT 95000.0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Departments / Cost Centers
CREATE TABLE IF NOT EXISTS departments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    code VARCHAR(32) NOT NULL,
    name VARCHAR(120) NOT NULL,
    cost_center VARCHAR(64),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (company_id, code)
);

-- 3. Users (All Actors: SUPER_ADMIN, DISPATCHER, COMPANY_ADMIN, DRIVER, PASSENGER)
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE SET NULL,
    department_id UUID REFERENCES departments(id) ON DELETE SET NULL,
    email VARCHAR(160) UNIQUE NOT NULL,
    phone VARCHAR(40),
    password_hash TEXT NOT NULL,
    full_name VARCHAR(160) NOT NULL,
    avatar_url TEXT,
    role VARCHAR(32) NOT NULL, -- SUPER_ADMIN | DISPATCHER | COMPANY_ADMIN | DRIVER | PASSENGER
    preferred_lang VARCHAR(8) NOT NULL DEFAULT 'vi', -- vi | en | ja
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);
CREATE INDEX IF NOT EXISTS idx_users_company ON users(company_id);

-- 4. Driver Profiles
CREATE TABLE IF NOT EXISTS driver_profiles (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    employee_code VARCHAR(40) UNIQUE NOT NULL,
    license_number VARCHAR(50) NOT NULL,
    license_class VARCHAR(16) NOT NULL DEFAULT 'B2',
    license_expiry DATE NOT NULL,
    driver_type VARCHAR(32) NOT NULL DEFAULT 'FULL_TIME', -- FULL_TIME | SPARE_DRIVER
    spoken_languages TEXT[] NOT NULL DEFAULT ARRAY['vi'],
    safety_score INT NOT NULL DEFAULT 95,
    shift_status VARCHAR(32) NOT NULL DEFAULT 'OFF_DUTY', -- ON_DUTY | ON_TRIP | OFF_DUTY | ON_LEAVE
    notes TEXT
);

-- 5. Vehicles (FIXED, BACKUP, POOL, OUTSOURCED + Fixed Driver Pairing)
CREATE TABLE IF NOT EXISTS vehicles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE SET NULL,
    fixed_driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    code VARCHAR(32) UNIQUE NOT NULL,
    plate_number VARCHAR(32) UNIQUE NOT NULL,
    brand VARCHAR(64) NOT NULL,
    model VARCHAR(80) NOT NULL,
    color VARCHAR(40) NOT NULL DEFAULT 'Black',
    seat_capacity INT NOT NULL DEFAULT 4,
    vehicle_category VARCHAR(32) NOT NULL DEFAULT 'FIXED', -- FIXED | BACKUP | POOL | OUTSOURCED
    status VARCHAR(32) NOT NULL DEFAULT 'AVAILABLE', -- AVAILABLE | ON_TRIP | PARKED_WATCH | MAINTENANCE | INACTIVE
    current_odometer_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    fuel_norm_l_per_100km DOUBLE PRECISION NOT NULL DEFAULT 8.5,
    inspection_expiry DATE,
    insurance_expiry DATE,
    next_maintenance_km DOUBLE PRECISION NOT NULL DEFAULT 50000,
    parked_watch_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    parked_anchor_lat DOUBLE PRECISION,
    parked_anchor_lng DOUBLE PRECISION,
    parked_watch_by UUID REFERENCES users(id) ON DELETE SET NULL,
    last_lat DOUBLE PRECISION,
    last_lng DOUBLE PRECISION,
    last_speed_kmh DOUBLE PRECISION NOT NULL DEFAULT 0,
    last_heading DOUBLE PRECISION NOT NULL DEFAULT 0,
    last_seen_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_vehicles_category ON vehicles(vehicle_category);
CREATE INDEX IF NOT EXISTS idx_vehicles_company ON vehicles(company_id);

-- 6. Passenger / Customer Profiles (4 Specialized Customer Tiers)
CREATE TABLE IF NOT EXISTS passenger_profiles (
    user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    customer_code VARCHAR(40) UNIQUE NOT NULL,
    customer_tier VARCHAR(32) NOT NULL DEFAULT 'INTERNAL_STAFF', -- EXECUTIVE_DEDICATED | INTERNAL_STAFF | SHARED_POOL | EXTERNAL_GUEST
    dedicated_vehicle_id UUID REFERENCES vehicles(id) ON DELETE SET NULL, -- Dedicated car (Executive) OR Assigned Shared Car (SHARED_POOL)
    default_pickup_address TEXT,
    default_pickup_lat DOUBLE PRECISION,
    default_pickup_lng DOUBLE PRECISION,
    default_dropoff_address TEXT,
    default_dropoff_lat DOUBLE PRECISION,
    default_dropoff_lng DOUBLE PRECISION,
    can_approve_ot BOOLEAN NOT NULL DEFAULT FALSE,
    job_title VARCHAR(100)
);

-- Authorized Employees Sharing a Specific Pool Vehicle (Sequential Time-Slot Sharing: A 8-9h, B 9-10h, C 10-11h)
CREATE TABLE IF NOT EXISTS vehicle_shared_members (
    vehicle_id UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (vehicle_id, user_id)
);

-- 7. Saved Locations & Geofences Master
CREATE TABLE IF NOT EXISTS saved_locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    name_vi VARCHAR(160) NOT NULL,
    name_en VARCHAR(160) NOT NULL,
    name_ja VARCHAR(160) NOT NULL,
    address TEXT NOT NULL,
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL,
    geofence_radius_m INT NOT NULL DEFAULT 150,
    location_type VARCHAR(32) NOT NULL DEFAULT 'OFFICE', -- OFFICE | FACTORY | AIRPORT | RESIDENCE | HOTEL
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. Work Schedules & Holiday Calendars Master
CREATE TABLE IF NOT EXISTS work_schedules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    name VARCHAR(120) NOT NULL,
    start_time VARCHAR(8) NOT NULL DEFAULT '08:00',
    end_time VARCHAR(8) NOT NULL DEFAULT '17:00',
    working_days INT[] NOT NULL DEFAULT ARRAY[1,2,3,4,5], -- ISO weekday 1=Mon..7=Sun
    ot1_multiplier DOUBLE PRECISION NOT NULL DEFAULT 1.5,
    ot2_multiplier DOUBLE PRECISION NOT NULL DEFAULT 2.0,
    ot3_multiplier DOUBLE PRECISION NOT NULL DEFAULT 3.0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS holidays (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    holiday_date DATE NOT NULL,
    name_vi VARCHAR(160) NOT NULL,
    name_en VARCHAR(160) NOT NULL,
    name_ja VARCHAR(160) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_holidays_date ON holidays(holiday_date);

-- 9. Authentication Sessions, Biometrics (Fingerprint / FaceID) & Password Resets
CREATE TABLE IF NOT EXISTS auth_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    refresh_token_hash TEXT NOT NULL,
    device_info VARCHAR(200),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS biometric_devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_id VARCHAR(160) NOT NULL,
    device_name VARCHAR(160) NOT NULL,
    platform VARCHAR(32) NOT NULL DEFAULT 'flutter',
    biometric_token_hash TEXT NOT NULL,
    last_used_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, device_id)
);

CREATE TABLE IF NOT EXISTS password_resets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    email VARCHAR(160) NOT NULL,
    reset_code VARCHAR(16) NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Recurrence Rules & Google-Calendar Dispatch Trips
CREATE TABLE IF NOT EXISTS recurrence_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    frequency VARCHAR(24) NOT NULL, -- DAILY | WEEKDAYS | WEEKLY | MONTHLY
    days_of_week INT[] NOT NULL DEFAULT ARRAY[1,2,3,4,5],
    until_date DATE NOT NULL,
    skip_holidays BOOLEAN NOT NULL DEFAULT TRUE,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS dispatch_trips (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_code VARCHAR(32) UNIQUE NOT NULL,
    company_id UUID REFERENCES companies(id) ON DELETE SET NULL,
    recurrence_rule_id UUID REFERENCES recurrence_rules(id) ON DELETE SET NULL,
    vehicle_id UUID REFERENCES vehicles(id) ON DELETE SET NULL,
    driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    primary_passenger_id UUID REFERENCES users(id) ON DELETE SET NULL,
    is_backup_vehicle BOOLEAN NOT NULL DEFAULT FALSE,
    is_backup_driver BOOLEAN NOT NULL DEFAULT FALSE,
    replaced_vehicle_id UUID REFERENCES vehicles(id) ON DELETE SET NULL,
    backup_reason TEXT,
    trip_category VARCHAR(32) NOT NULL DEFAULT 'INTERNAL_STAFF', -- EXECUTIVE_DEDICATED | INTERNAL_STAFF | SHARED_POOL | EXTERNAL_GUEST
    title VARCHAR(200) NOT NULL,
    scheduled_start TIMESTAMPTZ NOT NULL,
    scheduled_end TIMESTAMPTZ NOT NULL,
    actual_start TIMESTAMPTZ,
    actual_end TIMESTAMPTZ,
    pickup_address TEXT NOT NULL,
    pickup_lat DOUBLE PRECISION,
    pickup_lng DOUBLE PRECISION,
    dropoff_address TEXT NOT NULL,
    dropoff_lat DOUBLE PRECISION,
    dropoff_lng DOUBLE PRECISION,
    estimated_km DOUBLE PRECISION NOT NULL DEFAULT 15.0,
    actual_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    is_carpool BOOLEAN NOT NULL DEFAULT FALSE,
    max_passengers INT NOT NULL DEFAULT 3,
    booked_seats INT NOT NULL DEFAULT 1,
    guest_name VARCHAR(120),
    guest_company VARCHAR(160),
    guest_phone VARCHAR(40),
    flight_code VARCHAR(32),
    welcome_sign_text VARCHAR(160),
    status VARCHAR(32) NOT NULL DEFAULT 'SCHEDULED', -- SCHEDULED | DEPARTED | ARRIVED_PICKUP | IN_PROGRESS | COMPLETED | CANCELLED
    color_tag VARCHAR(24) NOT NULL DEFAULT '#2563EB',
    notes TEXT,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_dispatch_trips_time ON dispatch_trips(scheduled_start, scheduled_end);
CREATE INDEX IF NOT EXISTS idx_dispatch_trips_vehicle_time ON dispatch_trips(vehicle_id, scheduled_start, scheduled_end);
CREATE INDEX IF NOT EXISTS idx_dispatch_trips_driver_time ON dispatch_trips(driver_id, scheduled_start, scheduled_end);

-- Passengers / Shared Carpool Seats per Trip
CREATE TABLE IF NOT EXISTS trip_passengers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_id UUID NOT NULL REFERENCES dispatch_trips(id) ON DELETE CASCADE,
    passenger_id UUID REFERENCES users(id) ON DELETE CASCADE,
    passenger_name VARCHAR(160) NOT NULL,
    passenger_phone VARCHAR(40),
    seats_count INT NOT NULL DEFAULT 1,
    pickup_stop TEXT,
    dropoff_stop TEXT,
    pickup_time TIMESTAMPTZ,
    boarding_status VARCHAR(24) NOT NULL DEFAULT 'BOOKED', -- BOOKED | BOARDED | DROPPED_OFF | CANCELLED
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (trip_id, passenger_id)
);

-- 11. Vehicle Daily Km Metrics & GPS Telemetry Logs
CREATE TABLE IF NOT EXISTS vehicle_daily_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    vehicle_id UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    metric_date DATE NOT NULL DEFAULT CURRENT_DATE,
    odometer_start_km DOUBLE PRECISION,
    odometer_end_km DOUBLE PRECISION,
    odometer_driven_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    gps_driven_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    total_trips INT NOT NULL DEFAULT 0,
    driving_minutes INT NOT NULL DEFAULT 0,
    UNIQUE (vehicle_id, metric_date)
);

CREATE TABLE IF NOT EXISTS vehicle_telemetry_logs (
    id BIGSERIAL PRIMARY KEY,
    vehicle_id UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    trip_id UUID REFERENCES dispatch_trips(id) ON DELETE SET NULL,
    lat DOUBLE PRECISION NOT NULL,
    lng DOUBLE PRECISION NOT NULL,
    speed_kmh DOUBLE PRECISION NOT NULL DEFAULT 0,
    heading DOUBLE PRECISION NOT NULL DEFAULT 0,
    delta_km DOUBLE PRECISION NOT NULL DEFAULT 0,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_telemetry_vehicle_time ON vehicle_telemetry_logs(vehicle_id, recorded_at DESC);

-- 12. Attendance / Timesheets (GPS + Selfie + Odometer + 1-Tap Approval)
CREATE TABLE IF NOT EXISTS attendance_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    driver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    vehicle_id UUID REFERENCES vehicles(id) ON DELETE SET NULL,
    passenger_id UUID REFERENCES users(id) ON DELETE SET NULL,
    work_date DATE NOT NULL DEFAULT CURRENT_DATE,
    check_in_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    check_in_lat DOUBLE PRECISION,
    check_in_lng DOUBLE PRECISION,
    check_in_selfie_url TEXT,
    odometer_start_km DOUBLE PRECISION,
    check_out_at TIMESTAMPTZ,
    check_out_lat DOUBLE PRECISION,
    check_out_lng DOUBLE PRECISION,
    check_out_selfie_url TEXT,
    odometer_end_km DOUBLE PRECISION,
    working_minutes INT NOT NULL DEFAULT 0,
    ot_minutes INT NOT NULL DEFAULT 0,
    usage_type VARCHAR(24) NOT NULL DEFAULT 'BUSINESS', -- BUSINESS | PRIVATE
    approval_status VARCHAR(24) NOT NULL DEFAULT 'PENDING', -- PENDING | APPROVED | REJECTED
    adjustment_reason TEXT,
    approved_by UUID REFERENCES users(id) ON DELETE SET NULL,
    approved_at TIMESTAMPTZ
);

-- 13. Trip Expenses (Fuel, ETC Tolls, Parking)
CREATE TABLE IF NOT EXISTS trip_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trip_id UUID REFERENCES dispatch_trips(id) ON DELETE SET NULL,
    vehicle_id UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    expense_type VARCHAR(32) NOT NULL, -- FUEL | TOLL_ETC | PARKING | WASH_MAINTENANCE | OTHER
    amount_vnd DOUBLE PRECISION NOT NULL,
    receipt_url TEXT,
    note TEXT,
    approval_status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 14. Smart Fleet Alerts (Parked Watch Movement, Off-Duty, Speeding, Expiry)
CREATE TABLE IF NOT EXISTS alerts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    vehicle_id UUID REFERENCES vehicles(id) ON DELETE CASCADE,
    driver_id UUID REFERENCES users(id) ON DELETE SET NULL,
    trip_id UUID REFERENCES dispatch_trips(id) ON DELETE SET NULL,
    alert_type VARCHAR(40) NOT NULL, -- PARKED_MOVEMENT | OFF_DUTY_MOVEMENT | SPEEDING | ODOMETER_MISMATCH | DOCUMENT_EXPIRY | SOS | BACKUP_SWAPPED
    severity VARCHAR(20) NOT NULL DEFAULT 'WARNING', -- INFO | WARNING | CRITICAL
    title_vi TEXT NOT NULL,
    title_en TEXT NOT NULL,
    title_ja TEXT NOT NULL,
    message_vi TEXT NOT NULL,
    message_en TEXT NOT NULL,
    message_ja TEXT NOT NULL,
    lat DOUBLE PRECISION,
    lng DOUBLE PRECISION,
    is_acknowledged BOOLEAN NOT NULL DEFAULT FALSE,
    acknowledged_by UUID REFERENCES users(id) ON DELETE SET NULL,
    acknowledged_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_alerts_created ON alerts(created_at DESC);

-- 15. Multilingual Real-Time Chat (VI / EN / JA)
CREATE TABLE IF NOT EXISTS chat_rooms (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    trip_id UUID REFERENCES dispatch_trips(id) ON DELETE SET NULL,
    vehicle_id UUID REFERENCES vehicles(id) ON DELETE SET NULL,
    room_type VARCHAR(32) NOT NULL DEFAULT 'DIRECT_DRIVER_PASSENGER', -- DIRECT_DRIVER_PASSENGER | CARPOOL_GROUP | DISPATCH_SUPPORT
    name VARCHAR(180) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS chat_room_members (
    room_id UUID NOT NULL REFERENCES chat_rooms(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    last_read_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (room_id, user_id)
);

CREATE TABLE IF NOT EXISTS chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id UUID NOT NULL REFERENCES chat_rooms(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    message_type VARCHAR(24) NOT NULL DEFAULT 'TEXT', -- TEXT | LOCATION | STAMP | IMAGE | SYSTEM
    original_lang VARCHAR(8) NOT NULL DEFAULT 'vi',
    original_text TEXT NOT NULL,
    text_vi TEXT NOT NULL,
    text_en TEXT NOT NULL,
    text_ja TEXT NOT NULL,
    stamp_code VARCHAR(40),
    lat DOUBLE PRECISION,
    lng DOUBLE PRECISION,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_room_time ON chat_messages(room_id, created_at ASC);
