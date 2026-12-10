-- ============================================================================
-- Migration 016: Unified Bidirectional Notifications Inbox & Proximity Alerts
-- Supports Admin/Dispatcher <-> Driver <-> Customer real-time & persistent notifications
-- ============================================================================

CREATE TABLE IF NOT EXISTS notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id UUID REFERENCES companies(id) ON DELETE CASCADE,
    recipient_user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    sender_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    sender_role VARCHAR(32),
    category VARCHAR(48) NOT NULL DEFAULT 'DISPATCH',
    severity VARCHAR(16) NOT NULL DEFAULT 'INFO',
    title_vi TEXT NOT NULL,
    title_en TEXT NOT NULL,
    title_ja TEXT NOT NULL,
    body_vi TEXT NOT NULL,
    body_en TEXT NOT NULL,
    body_ja TEXT NOT NULL,
    entity_type VARCHAR(48),
    entity_id UUID,
    action_url VARCHAR(255),
    meta_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_recipient_unread
    ON notifications (recipient_user_id, is_read, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_notifications_dedup_proximity
    ON notifications (entity_id, category, created_at DESC);
