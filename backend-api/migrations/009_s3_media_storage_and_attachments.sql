-- ============================================================================
-- Migration 009: Enterprise S3 Object Storage (Images & Files) across
-- Masters (Accounts, Companies, Vehicles, Drivers, Customers, Locations),
-- Multilingual Real-Time Chat Attachments, Attendance Selfies & Trip Expenses
-- ============================================================================

BEGIN;

-- 1. Central S3 Media & File Assets Registry
CREATE TABLE IF NOT EXISTS media_assets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE SET NULL,
    uploaded_by UUID REFERENCES users(id) ON DELETE SET NULL,
    s3_bucket VARCHAR(120) NOT NULL,
    s3_key TEXT NOT NULL UNIQUE,
    file_url TEXT NOT NULL,
    original_filename VARCHAR(255) NOT NULL,
    content_type VARCHAR(140) NOT NULL,
    size_bytes BIGINT NOT NULL DEFAULT 0,
    is_image BOOLEAN NOT NULL DEFAULT FALSE,
    category VARCHAR(48) NOT NULL DEFAULT 'GENERAL',
    entity_type VARCHAR(48),
    entity_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_media_assets_entity ON media_assets(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_media_assets_created ON media_assets(created_at DESC);

-- 2. Masters Image & Multi-File Attachments Columns
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE companies
    ADD COLUMN IF NOT EXISTS logo_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE vehicles
    ADD COLUMN IF NOT EXISTS image_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE driver_profiles
    ADD COLUMN IF NOT EXISTS license_image_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE passenger_profiles
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE saved_locations
    ADD COLUMN IF NOT EXISTS image_url TEXT,
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 3. Chat Messages Image & Document Attachments Columns
ALTER TABLE chat_messages
    ADD COLUMN IF NOT EXISTS attachment_url TEXT,
    ADD COLUMN IF NOT EXISTS attachment_name VARCHAR(255),
    ADD COLUMN IF NOT EXISTS attachment_mime VARCHAR(140),
    ADD COLUMN IF NOT EXISTS attachment_size BIGINT;

COMMIT;
