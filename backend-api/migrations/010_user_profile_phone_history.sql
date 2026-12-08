-- ============================================================================
-- Migration 010: Self-Service User Profile Updates (Avatar, Name, Phone)
-- & Automatic Previous Phone Number Audit History + Notes
-- ============================================================================

BEGIN;

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS previous_phone VARCHAR(40),
    ADD COLUMN IF NOT EXISTS phone_note TEXT,
    ADD COLUMN IF NOT EXISTS phone_history JSONB NOT NULL DEFAULT '[]'::jsonb;

CREATE INDEX IF NOT EXISTS idx_users_phone ON users(phone);
CREATE INDEX IF NOT EXISTS idx_users_previous_phone ON users(previous_phone);

COMMIT;
