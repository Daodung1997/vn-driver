-- ============================================================================
-- Migration 019: 24h Daily Auto-Reconciliation & Housekeeping Engine
-- Aligns with SPEC-BUS SUPPORT (BR-SALES-01, BR-KM-01, BR-FLEET-01.4/5, Q-04)
-- Automatically transitions stale past-day trips (IN_PROGRESS / SCHEDULED /
-- DEPARTED / Drafts), unclosed driver shifts, overdue pending approvals,
-- expired maintenance vehicle locks, and >= N-day idle warmup alerts.
-- ============================================================================

CREATE TABLE IF NOT EXISTS daily_housekeeping_settings (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    run_interval_minutes INT NOT NULL DEFAULT 60,
    daily_cutoff_hour_ict INT NOT NULL DEFAULT 0,
    scheduled_grace_hours INT NOT NULL DEFAULT 4,
    in_progress_grace_hours INT NOT NULL DEFAULT 6,
    stale_in_progress_action VARCHAR(24) NOT NULL DEFAULT 'NOT_EXECUTED', -- NOT_EXECUTED | CANCELLED | SMART_AUTO | COMPLETED
    auto_close_open_shifts BOOLEAN NOT NULL DEFAULT TRUE,
    pending_approval_expire_days INT NOT NULL DEFAULT 2,
    pending_approval_action VARCHAR(24) NOT NULL DEFAULT 'CANCELLED', -- CANCELLED | REJECTED | REMIND_ONLY
    auto_release_expired_blocks BOOLEAN NOT NULL DEFAULT TRUE,
    idle_warmup_alert_days INT NOT NULL DEFAULT 5,
    last_run_at TIMESTAMPTZ,
    last_summary_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO daily_housekeeping_settings (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS daily_housekeeping_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    trigger_source VARCHAR(24) NOT NULL, -- STARTUP_CATCHUP | SCHEDULED_24H | MANUAL_ADMIN
    triggered_by UUID REFERENCES users(id) ON DELETE SET NULL,
    trips_marked_not_executed INT NOT NULL DEFAULT 0,
    trips_auto_cancelled INT NOT NULL DEFAULT 0,
    trips_auto_completed INT NOT NULL DEFAULT 0,
    shifts_auto_closed INT NOT NULL DEFAULT 0,
    approvals_expired_cancelled INT NOT NULL DEFAULT 0,
    vehicles_released_from_maintenance INT NOT NULL DEFAULT 0,
    idle_warmup_alerts_created INT NOT NULL DEFAULT 0,
    details_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_daily_housekeeping_runs_created
    ON daily_housekeeping_runs(created_at DESC);
