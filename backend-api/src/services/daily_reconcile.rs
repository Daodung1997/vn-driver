use axum::{extract::State, Json};
use chrono::{DateTime, Duration as ChronoDuration, Timelike, Utc};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::time::Duration;
use uuid::Uuid;

use crate::{
    error::AppResult,
    middleware::auth::AuthUser,
    services::notifier::{self, NotificationPayload},
    state::{AppState, RealtimeEvent},
};

#[derive(sqlx::FromRow, Serialize, Deserialize, Clone, Debug)]
pub struct HousekeepingSettingsDto {
    pub id: i32,
    pub is_enabled: bool,
    pub run_interval_minutes: i32,
    pub daily_cutoff_hour_ict: i32,
    pub scheduled_grace_hours: i32,
    pub in_progress_grace_hours: i32,
    pub stale_in_progress_action: String, // NOT_EXECUTED | CANCELLED | SMART_AUTO | COMPLETED
    pub auto_close_open_shifts: bool,
    pub pending_approval_expire_days: i32,
    pub pending_approval_action: String, // CANCELLED | REJECTED | REMIND_ONLY
    pub auto_release_expired_blocks: bool,
    pub idle_warmup_alert_days: i32,
    pub last_run_at: Option<DateTime<Utc>>,
    pub last_summary_json: Value,
    pub updated_at: DateTime<Utc>,
}

#[derive(sqlx::FromRow, Serialize, Debug)]
pub struct HousekeepingRunDto {
    pub id: Uuid,
    pub trigger_source: String,
    pub triggered_by: Option<Uuid>,
    pub triggered_by_name: Option<String>,
    pub trips_marked_not_executed: i32,
    pub trips_auto_cancelled: i32,
    pub trips_auto_completed: i32,
    pub shifts_auto_closed: i32,
    pub approvals_expired_cancelled: i32,
    pub vehicles_released_from_maintenance: i32,
    pub idle_warmup_alerts_created: i32,
    pub details_json: Value,
    pub created_at: DateTime<Utc>,
}

#[derive(Deserialize)]
pub struct UpdateHousekeepingSettingsReq {
    pub is_enabled: Option<bool>,
    pub run_interval_minutes: Option<i32>,
    pub daily_cutoff_hour_ict: Option<i32>,
    pub scheduled_grace_hours: Option<i32>,
    pub in_progress_grace_hours: Option<i32>,
    pub stale_in_progress_action: Option<String>,
    pub auto_close_open_shifts: Option<bool>,
    pub pending_approval_expire_days: Option<i32>,
    pub pending_approval_action: Option<String>,
    pub auto_release_expired_blocks: Option<bool>,
    pub idle_warmup_alert_days: Option<i32>,
}

/// Ensures the 24h housekeeping tables exist even when `AUTO_MIGRATE_SEED=false`.
pub async fn ensure_housekeeping_schema(db: &sqlx::PgPool) -> Result<(), sqlx::Error> {
    sqlx::query(
        r#"
        CREATE TABLE IF NOT EXISTS daily_housekeeping_settings (
            id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
            is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
            run_interval_minutes INT NOT NULL DEFAULT 60,
            daily_cutoff_hour_ict INT NOT NULL DEFAULT 0,
            scheduled_grace_hours INT NOT NULL DEFAULT 4,
            in_progress_grace_hours INT NOT NULL DEFAULT 6,
            stale_in_progress_action VARCHAR(24) NOT NULL DEFAULT 'NOT_EXECUTED',
            auto_close_open_shifts BOOLEAN NOT NULL DEFAULT TRUE,
            pending_approval_expire_days INT NOT NULL DEFAULT 2,
            pending_approval_action VARCHAR(24) NOT NULL DEFAULT 'CANCELLED',
            auto_release_expired_blocks BOOLEAN NOT NULL DEFAULT TRUE,
            idle_warmup_alert_days INT NOT NULL DEFAULT 5,
            last_run_at TIMESTAMPTZ,
            last_summary_json JSONB NOT NULL DEFAULT '{}'::jsonb,
            updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        )
        "#,
    )
    .execute(db)
    .await?;

    sqlx::query(
        "INSERT INTO daily_housekeeping_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING",
    )
    .execute(db)
    .await?;

    sqlx::query(
        r#"
        CREATE TABLE IF NOT EXISTS daily_housekeeping_runs (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            trigger_source VARCHAR(24) NOT NULL,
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
        )
        "#,
    )
    .execute(db)
    .await?;

    sqlx::query(
        "CREATE INDEX IF NOT EXISTS idx_daily_housekeeping_runs_created ON daily_housekeeping_runs(created_at DESC)",
    )
    .execute(db)
    .await?;

    Ok(())
}

pub async fn fetch_settings(db: &sqlx::PgPool) -> Result<HousekeepingSettingsDto, sqlx::Error> {
    ensure_housekeeping_schema(db).await?;
    sqlx::query_as::<_, HousekeepingSettingsDto>(
        r#"
        SELECT
            id, is_enabled, run_interval_minutes, daily_cutoff_hour_ict,
            scheduled_grace_hours, in_progress_grace_hours, stale_in_progress_action,
            auto_close_open_shifts, pending_approval_expire_days, pending_approval_action,
            auto_release_expired_blocks, idle_warmup_alert_days,
            last_run_at, last_summary_json, updated_at
        FROM daily_housekeeping_settings
        WHERE id = 1
        "#,
    )
    .fetch_one(db)
    .await
}

pub async fn compute_overdue_preview(
    db: &sqlx::PgPool,
    settings: &HousekeepingSettingsDto,
) -> Result<Value, sqlx::Error> {
    let stale_drafts: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM dispatch_trips
        WHERE status IN ('SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP')
          AND (vehicle_id IS NULL OR dispatch_color_status IN ('HOLD_ORANGE', 'ALERT_RED', 'MISSING_YELLOW'))
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        "#,
    )
    .bind(settings.scheduled_grace_hours)
    .fetch_one(db)
    .await?;

    let stale_scheduled: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM dispatch_trips
        WHERE status IN ('SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP')
          AND vehicle_id IS NOT NULL
          AND dispatch_color_status = 'READY_GREEN'
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        "#,
    )
    .bind(settings.scheduled_grace_hours)
    .fetch_one(db)
    .await?;

    let stale_in_progress: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM dispatch_trips
        WHERE status = 'IN_PROGRESS'
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        "#,
    )
    .bind(settings.in_progress_grace_hours)
    .fetch_one(db)
    .await?;

    let open_past_shifts: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM attendance_logs
        WHERE check_out_at IS NULL
          AND work_date < (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
        "#,
    )
    .fetch_one(db)
    .await?;

    let stale_att_approvals: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM attendance_logs
        WHERE approval_status = 'PENDING'
          AND work_date <= ((NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - $1::int)
        "#,
    )
    .bind(settings.pending_approval_expire_days)
    .fetch_one(db)
    .await?;

    let stale_exp_approvals: i64 = sqlx::query_scalar(
        r#"
        SELECT COUNT(*)
        FROM trip_expenses
        WHERE approval_status = 'PENDING'
          AND (created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= ((NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - $1::int)
        "#,
    )
    .bind(settings.pending_approval_expire_days)
    .fetch_one(db)
    .await?;

    Ok(json!({
        "stale_draft_trips": stale_drafts,
        "stale_scheduled_trips": stale_scheduled,
        "stale_in_progress_trips": stale_in_progress,
        "open_past_shifts": open_past_shifts,
        "stale_pending_attendance": stale_att_approvals,
        "stale_pending_expenses": stale_exp_approvals,
        "total_overdue_items": stale_drafts + stale_scheduled + stale_in_progress + open_past_shifts + stale_att_approvals + stale_exp_approvals
    }))
}

pub fn spawn_background_daily_reconcile(state: AppState) {
    tokio::spawn(async move {
        // Initial catch-up sweep 5 seconds after boot (handles Render cold-starts / missed midnight windows)
        tokio::time::sleep(Duration::from_secs(5)).await;
        if let Err(e) = ensure_housekeeping_schema(&state.db).await {
            tracing::warn!("Housekeeping schema bootstrap warning: {:?}", e);
        } else if let Ok(settings) = fetch_settings(&state.db).await {
            if settings.is_enabled {
                match execute_reconcile(&state, "STARTUP_CATCHUP", None, false).await {
                    Ok(summary) => {
                        tracing::info!(
                            "Initial 24h Auto-Reconciliation sweep completed: {}",
                            summary
                        );
                    }
                    Err(e) => {
                        tracing::warn!("Initial 24h Auto-Reconciliation warning: {:?}", e);
                    }
                }
            }
        }

        // Check every 15 minutes whether interval elapsed or a new Vietnam day (UTC+7) passed cutoff hour
        let mut ticker = tokio::time::interval(Duration::from_secs(900));
        ticker.tick().await;
        loop {
            ticker.tick().await;
            let Ok(settings) = fetch_settings(&state.db).await else {
                continue;
            };
            if !settings.is_enabled {
                continue;
            }

            let now_utc = Utc::now();
            let now_ict = now_utc + ChronoDuration::hours(7);
            let should_run = match settings.last_run_at {
                None => true,
                Some(last_utc) => {
                    let elapsed_mins = (now_utc - last_utc).num_minutes();
                    let last_ict_date = (last_utc + ChronoDuration::hours(7)).date_naive();
                    let crossed_daily_cutoff = last_ict_date < now_ict.date_naive()
                        && (now_ict.hour() as i32) >= settings.daily_cutoff_hour_ict;
                    elapsed_mins >= i64::from(settings.run_interval_minutes.max(5))
                        || crossed_daily_cutoff
                }
            };

            if should_run {
                if let Err(e) = execute_reconcile(&state, "SCHEDULED_24H", None, false).await {
                    tracing::warn!("Scheduled 24h Auto-Reconciliation error: {:?}", e);
                }
            }
        }
    });
}

/// Core 24h Auto-Reconciliation Engine executing all daily rules atomically & auditably.
pub async fn execute_reconcile(
    state: &AppState,
    trigger_source: &str,
    triggered_by: Option<Uuid>,
    always_log_run: bool,
) -> AppResult<Value> {
    let settings = fetch_settings(&state.db).await?;

    let mut details: Vec<Value> = Vec::new();
    let mut trips_not_executed = 0_i32;
    let mut trips_cancelled = 0_i32;
    let mut trips_completed = 0_i32;
    let mut shifts_closed = 0_i32;
    let mut approvals_expired = 0_i32;
    let mut vehicles_released = 0_i32;
    let mut idle_warmup_alerts = 0_i32;
    let mut affected_drivers: Vec<Uuid> = Vec::new();

    // 1. Stale Draft / Hold / Unassigned Trips -> CANCELLED (SPEC-BUS FLOW-SALES / BR-SALES-01)
    let draft_rows: Vec<(Uuid, String, String, DateTime<Utc>, Option<Uuid>)> = sqlx::query_as(
        r#"
        UPDATE dispatch_trips
        SET status = 'CANCELLED',
            notes = CASE
                WHEN notes IS NULL OR TRIM(notes) = '' THEN '[Auto-24h] Đã hủy tự động do đơn nháp/Keep/thiếu thông tin quá ngày chạy.'
                WHEN notes LIKE '%[Auto-24h]%' THEN notes
                ELSE notes || ' | [Auto-24h] Đã hủy tự động do đơn nháp/Keep quá ngày chạy.'
            END
        WHERE status IN ('SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP')
          AND (vehicle_id IS NULL OR dispatch_color_status IN ('HOLD_ORANGE', 'ALERT_RED', 'MISSING_YELLOW'))
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        RETURNING id, COALESCE(booking_code, trip_code), title, scheduled_start, driver_id
        "#,
    )
    .bind(settings.scheduled_grace_hours)
    .fetch_all(&state.db)
    .await?;

    for (tid, code, title, s_start, drv_id) in draft_rows {
        trips_cancelled += 1;
        if let Some(d) = drv_id {
            affected_drivers.push(d);
        }
        details.push(json!({
            "category": "TRIP_DRAFT_CANCELLED",
            "entity_id": tid,
            "code": code,
            "title": title,
            "date": (s_start + ChronoDuration::hours(7)).format("%Y-%m-%d").to_string(),
            "new_status": "CANCELLED"
        }));
    }

    // 2. Stale Official Scheduled / Departed / Arrived Trips -> NOT_EXECUTED ("Không thực hiện")
    let unexecuted_rows: Vec<(Uuid, String, String, DateTime<Utc>, Option<Uuid>)> = sqlx::query_as(
        r#"
        UPDATE dispatch_trips
        SET status = 'NOT_EXECUTED',
            notes = CASE
                WHEN notes IS NULL OR TRIM(notes) = '' THEN '[Auto-24h] Chuyển Không thực hiện do quá ngày chạy mà chưa thực hiện hành trình.'
                WHEN notes LIKE '%[Auto-24h]%' THEN notes
                ELSE notes || ' | [Auto-24h] Chuyển Không thực hiện do quá ngày chạy.'
            END
        WHERE status IN ('SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP')
          AND vehicle_id IS NOT NULL
          AND dispatch_color_status = 'READY_GREEN'
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        RETURNING id, COALESCE(booking_code, trip_code), title, scheduled_start, driver_id
        "#,
    )
    .bind(settings.scheduled_grace_hours)
    .fetch_all(&state.db)
    .await?;

    for (tid, code, title, s_start, drv_id) in unexecuted_rows {
        trips_not_executed += 1;
        if let Some(d) = drv_id {
            affected_drivers.push(d);
        }
        details.push(json!({
            "category": "TRIP_NOT_EXECUTED",
            "entity_id": tid,
            "code": code,
            "title": title,
            "date": (s_start + ChronoDuration::hours(7)).format("%Y-%m-%d").to_string(),
            "new_status": "NOT_EXECUTED"
        }));
    }

    // 3. Stale Stuck IN_PROGRESS Trips past scheduled_end + in_progress_grace_hours
    let stuck_in_progress: Vec<(
        Uuid,
        String,
        String,
        DateTime<Utc>,
        DateTime<Utc>,
        f64,
        f64,
        Option<Uuid>,
    )> = sqlx::query_as(
        r#"
        SELECT
            id,
            COALESCE(booking_code, trip_code),
            title,
            scheduled_start,
            scheduled_end,
            actual_km,
            estimated_km,
            driver_id
        FROM dispatch_trips
        WHERE status = 'IN_PROGRESS'
          AND scheduled_end + ($1::int * INTERVAL '1 hour') < NOW()
        "#,
    )
    .bind(settings.in_progress_grace_hours)
    .fetch_all(&state.db)
    .await?;

    let action_mode = settings.stale_in_progress_action.trim().to_uppercase();
    for (tid, code, title, s_start, s_end, act_km, est_km, drv_id) in stuck_in_progress {
        let target_status = match action_mode.as_str() {
            "COMPLETED" => "COMPLETED",
            "CANCELLED" => "CANCELLED",
            "SMART_AUTO" => {
                if act_km > 0.5 {
                    "COMPLETED"
                } else {
                    "NOT_EXECUTED"
                }
            }
            _ => "NOT_EXECUTED",
        };

        let auto_note = match target_status {
            "COMPLETED" => "[Auto-24h] Tự động hoàn thành cuối ngày do tài xế quên bấm kết thúc.",
            "CANCELLED" => "[Auto-24h] Đã hủy tự động do treo trạng thái Đang hành trình quá ngày.",
            _ => "[Auto-24h] Chuyển Không thực hiện do treo Đang hành trình quá ngày chưa hoàn tất.",
        };

        if target_status == "COMPLETED" {
            let final_km = if act_km > 0.0 { act_km } else { est_km };
            sqlx::query(
                r#"
                UPDATE dispatch_trips
                SET status = 'COMPLETED',
                    actual_end = COALESCE(actual_end, $2),
                    actual_km = $3,
                    notes = CASE
                        WHEN notes IS NULL OR TRIM(notes) = '' THEN $4
                        WHEN notes LIKE '%[Auto-24h]%' THEN notes
                        ELSE notes || ' | ' || $4
                    END
                WHERE id = $1
                "#,
            )
            .bind(tid)
            .bind(s_end)
            .bind(final_km)
            .bind(auto_note)
            .execute(&state.db)
            .await?;
            trips_completed += 1;
        } else {
            sqlx::query(
                r#"
                UPDATE dispatch_trips
                SET status = $2,
                    notes = CASE
                        WHEN notes IS NULL OR TRIM(notes) = '' THEN $3
                        WHEN notes LIKE '%[Auto-24h]%' THEN notes
                        ELSE notes || ' | ' || $3
                    END
                WHERE id = $1
                "#,
            )
            .bind(tid)
            .bind(target_status)
            .bind(auto_note)
            .execute(&state.db)
            .await?;
            if target_status == "CANCELLED" {
                trips_cancelled += 1;
            } else {
                trips_not_executed += 1;
            }
        }

        if let Some(d) = drv_id {
            affected_drivers.push(d);
        }
        details.push(json!({
            "category": "TRIP_STALE_IN_PROGRESS",
            "entity_id": tid,
            "code": code,
            "title": title,
            "date": (s_start + ChronoDuration::hours(7)).format("%Y-%m-%d").to_string(),
            "new_status": target_status
        }));
    }

    // 4. Auto-Close Open Driver Shifts from Past Days
    if settings.auto_close_open_shifts {
        let closed_rows: Vec<(Uuid, Uuid, chrono::NaiveDate)> = sqlx::query_as(
            r#"
            UPDATE attendance_logs
            SET check_out_at = LEAST(NOW(), check_in_at + INTERVAL '9 hours'),
                working_minutes = GREATEST(
                    0,
                    (EXTRACT(EPOCH FROM (LEAST(NOW(), check_in_at + INTERVAL '9 hours') - check_in_at)) / 60)::int
                ),
                odometer_end_km = COALESCE(odometer_end_km, odometer_start_km),
                adjustment_reason = CASE
                    WHEN adjustment_reason IS NULL OR TRIM(adjustment_reason) = '' THEN '[Auto-24h] Tự động đóng ca do quên bấm tan ca qua ngày.'
                    WHEN adjustment_reason LIKE '%[Auto-24h]%' THEN adjustment_reason
                    ELSE adjustment_reason || ' | [Auto-24h] Tự động đóng ca qua ngày.'
                END
            WHERE check_out_at IS NULL
              AND work_date < (NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
            RETURNING id, driver_id, work_date
            "#,
        )
        .fetch_all(&state.db)
        .await?;

        for (aid, drv_id, wdate) in closed_rows {
            shifts_closed += 1;
            affected_drivers.push(drv_id);
            let _ = sqlx::query(
                r#"
                UPDATE driver_profiles
                SET shift_status = 'OFF_DUTY'
                WHERE user_id = $1
                  AND NOT EXISTS (
                      SELECT 1 FROM attendance_logs
                      WHERE driver_id = $1 AND check_out_at IS NULL
                  )
                "#,
            )
            .bind(drv_id)
            .execute(&state.db)
            .await;

            details.push(json!({
                "category": "SHIFT_AUTO_CLOSED",
                "entity_id": aid,
                "code": format!("ATT-{}", wdate),
                "title": format!("Tự đóng ca quên check-out ngày {}", wdate),
                "date": wdate.to_string(),
                "new_status": "CLOSED_SHIFT"
            }));
        }
    }

    // 5. Overdue Pending Approvals (Attendance / OT & Trip Expenses)
    let appr_mode = settings.pending_approval_action.trim().to_uppercase();
    let exp_days = settings.pending_approval_expire_days.max(1);
    if matches!(appr_mode.as_str(), "CANCELLED" | "REJECTED") {
        let att_expired: Vec<(Uuid, Uuid, chrono::NaiveDate)> = sqlx::query_as(
            r#"
            UPDATE attendance_logs
            SET approval_status = $2,
                approved_at = NOW(),
                adjustment_reason = CASE
                    WHEN adjustment_reason IS NULL OR TRIM(adjustment_reason) = '' THEN '[Auto-24h] Quá hạn phê duyệt — tự động chuyển Đã hủy.'
                    WHEN adjustment_reason LIKE '%[Auto-24h] Quá hạn phê duyệt%' THEN adjustment_reason
                    ELSE adjustment_reason || ' | [Auto-24h] Quá hạn phê duyệt.'
                END
            WHERE approval_status = 'PENDING'
              AND work_date <= ((NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - $1::int)
            RETURNING id, driver_id, work_date
            "#,
        )
        .bind(exp_days)
        .bind(&appr_mode)
        .fetch_all(&state.db)
        .await?;

        for (aid, drv_id, wdate) in att_expired {
            approvals_expired += 1;
            affected_drivers.push(drv_id);
            details.push(json!({
                "category": "ATTENDANCE_APPROVAL_EXPIRED",
                "entity_id": aid,
                "code": format!("OT-{}", wdate),
                "title": format!("Phiếu chấm công/OT ngày {} quá hạn duyệt ({} ngày)", wdate, exp_days),
                "date": wdate.to_string(),
                "new_status": appr_mode
            }));
        }

        let exp_expired: Vec<(Uuid, Uuid, String, f64, DateTime<Utc>)> = sqlx::query_as(
            r#"
            UPDATE trip_expenses
            SET approval_status = $2,
                note = CASE
                    WHEN note IS NULL OR TRIM(note) = '' THEN '[Auto-24h] Quá hạn phê duyệt — tự động chuyển Đã hủy.'
                    WHEN note LIKE '%[Auto-24h] Quá hạn phê duyệt%' THEN note
                    ELSE note || ' | [Auto-24h] Quá hạn phê duyệt.'
                END
            WHERE approval_status = 'PENDING'
              AND (created_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date <= ((NOW() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date - $1::int)
            RETURNING id, driver_id, expense_type, amount_vnd, created_at
            "#,
        )
        .bind(exp_days)
        .bind(&appr_mode)
        .fetch_all(&state.db)
        .await?;

        for (eid, drv_id, etype, amt, c_at) in exp_expired {
            approvals_expired += 1;
            affected_drivers.push(drv_id);
            let d_str = (c_at + ChronoDuration::hours(7))
                .format("%Y-%m-%d")
                .to_string();
            details.push(json!({
                "category": "EXPENSE_APPROVAL_EXPIRED",
                "entity_id": eid,
                "code": etype,
                "title": format!("Chứng từ {} ({:.0}đ) quá hạn duyệt ({} ngày)", etype, amt, exp_days),
                "date": d_str,
                "new_status": appr_mode
            }));
        }
    }

    // 6. SPEC-BUS BR-FLEET-01.4: Auto-release Vehicles whose Maintenance / Registry blocks ended
    if settings.auto_release_expired_blocks {
        let released: Vec<(Uuid, String)> = sqlx::query_as(
            r#"
            UPDATE vehicles v
            SET status = 'AVAILABLE'
            WHERE v.status = 'MAINTENANCE'
              AND NOT EXISTS (
                  SELECT 1 FROM resource_blocks rb
                  WHERE rb.vehicle_id = v.id
                    AND rb.block_type IN ('REPAIR', 'REGISTRY', 'CLEAN_REPAINT')
                    AND rb.start_time <= NOW()
                    AND rb.end_time >= NOW()
              )
            RETURNING v.id, v.plate_number
            "#,
        )
        .fetch_all(&state.db)
        .await?;

        for (vid, plate) in released {
            vehicles_released += 1;
            details.push(json!({
                "category": "VEHICLE_MAINTENANCE_RELEASED",
                "entity_id": vid,
                "code": plate.clone(),
                "title": format!("Mở khóa tự động xe {} sau kỳ bảo dưỡng/đăng kiểm", plate),
                "date": (Utc::now() + ChronoDuration::hours(7)).format("%Y-%m-%d").to_string(),
                "new_status": "AVAILABLE"
            }));
        }
    }

    // 7. SPEC-BUS BR-FLEET-01.5 & Q-04: Alert for Vehicles idle >= N days needing Engine Warmup ("Nổ máy")
    let warmup_days = settings.idle_warmup_alert_days.max(2);
    let idle_cars: Vec<(Uuid, Option<Uuid>, String)> = sqlx::query_as(
        r#"
        SELECT v.id, v.company_id, v.plate_number
        FROM vehicles v
        WHERE v.status = 'AVAILABLE'
          AND NOT EXISTS (
              SELECT 1 FROM dispatch_trips dt
              WHERE dt.vehicle_id = v.id
                AND dt.status IN ('IN_PROGRESS', 'COMPLETED')
                AND dt.scheduled_end >= NOW() - ($1::int * INTERVAL '1 day')
          )
          AND NOT EXISTS (
              SELECT 1 FROM resource_blocks rb
              WHERE rb.vehicle_id = v.id
                AND rb.block_type = 'ENGINE_WARMUP'
                AND rb.end_time >= NOW() - ($1::int * INTERVAL '1 day')
          )
          AND NOT EXISTS (
              SELECT 1 FROM alerts a
              WHERE a.vehicle_id = v.id
                AND a.alert_type = 'IDLE_WARMUP_REMINDER'
                AND a.created_at >= NOW() - INTERVAL '24 hours'
          )
        LIMIT 8
        "#,
    )
    .bind(warmup_days)
    .fetch_all(&state.db)
    .await?;

    for (vid, cid, plate) in idle_cars {
        let _ = sqlx::query(
            r#"
            INSERT INTO alerts (
                company_id, vehicle_id, alert_type, severity,
                title_vi, title_en, title_ja,
                message_vi, message_en, message_ja
            )
            VALUES ($1, $2, 'IDLE_WARMUP_REMINDER', 'WARNING', $3, $4, $5, $6, $7, $8)
            "#,
        )
        .bind(cid)
        .bind(vid)
        .bind(format!("🔋 Nhắc xếp lịch Nổ máy xe {}", plate))
        .bind(format!("🔋 Engine Warmup Reminder: {}", plate))
        .bind(format!("🔋 暖機運転リマインダー: {}", plate))
        .bind(format!(
            "Xe {} đã đỗ bãi >= {} ngày chưa phát sinh chuyến chạy hoặc lịch Nổ máy (BR-FLEET-01).",
            plate, warmup_days
        ))
        .bind(format!(
            "Vehicle {} has been idle for >= {} days without trips or Engine Warmup.",
            plate, warmup_days
        ))
        .bind(format!(
            "車両 {} は {} 日以上稼働・暖機記録がありません。暖機スケジュールを設定してください。",
            plate, warmup_days
        ))
        .execute(&state.db)
        .await;

        idle_warmup_alerts += 1;
        details.push(json!({
            "category": "IDLE_WARMUP_ALERT",
            "entity_id": vid,
            "code": plate.clone(),
            "title": format!("Cảnh báo xe {} đỗ bãi >= {} ngày cần Nổ máy", plate, warmup_days),
            "date": (Utc::now() + ChronoDuration::hours(7)).format("%Y-%m-%d").to_string(),
            "new_status": "WARNING_ALERT"
        }));
    }

    let total_changes = trips_not_executed
        + trips_cancelled
        + trips_completed
        + shifts_closed
        + approvals_expired
        + vehicles_released
        + idle_warmup_alerts;

    let summary = json!({
        "trigger_source": trigger_source,
        "trips_marked_not_executed": trips_not_executed,
        "trips_auto_cancelled": trips_cancelled,
        "trips_auto_completed": trips_completed,
        "shifts_auto_closed": shifts_closed,
        "approvals_expired_cancelled": approvals_expired,
        "vehicles_released_from_maintenance": vehicles_released,
        "idle_warmup_alerts_created": idle_warmup_alerts,
        "total_changes": total_changes,
        "ran_at": Utc::now()
    });

    sqlx::query(
        r#"
        UPDATE daily_housekeeping_settings
        SET last_run_at = NOW(),
            last_summary_json = $1
        WHERE id = 1
        "#,
    )
    .bind(&summary)
    .execute(&state.db)
    .await?;

    let mut run_id: Option<Uuid> = None;
    if total_changes > 0 || always_log_run {
        let rid: Uuid = sqlx::query_scalar(
            r#"
            INSERT INTO daily_housekeeping_runs (
                trigger_source, triggered_by,
                trips_marked_not_executed, trips_auto_cancelled, trips_auto_completed,
                shifts_auto_closed, approvals_expired_cancelled,
                vehicles_released_from_maintenance, idle_warmup_alerts_created,
                details_json
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
            RETURNING id
            "#,
        )
        .bind(trigger_source)
        .bind(triggered_by)
        .bind(trips_not_executed)
        .bind(trips_cancelled)
        .bind(trips_completed)
        .bind(shifts_closed)
        .bind(approvals_expired)
        .bind(vehicles_released)
        .bind(idle_warmup_alerts)
        .bind(Value::Array(details.clone()))
        .fetch_one(&state.db)
        .await?;
        run_id = Some(rid);
    }

    if total_changes > 0 {
        state.broadcast(RealtimeEvent::DispatchUpdated(json!({
            "action": "DAILY_AUTO_RECONCILED",
            "summary": summary
        })));

        notifier::notify_managers(
            state,
            None,
            NotificationPayload {
                company_id: None,
                sender_user_id: triggered_by,
                sender_role: Some("SYSTEM".to_string()),
                category: "DISPATCH".to_string(),
                severity: "INFO".to_string(),
                title_vi: format!(
                    "🔄 Đối soát tự động 24h: đã chuẩn hóa {} bản ghi quá hạn",
                    total_changes
                ),
                title_en: format!(
                    "🔄 24h Auto-Reconciliation: processed {} overdue records",
                    total_changes
                ),
                title_ja: format!(
                    "🔄 24時間自動ステータス整理: 期限切れ {} 件を更新しました",
                    total_changes
                ),
                body_vi: format!(
                    "Không thực hiện: {} chuyến • Hủy đơn nháp/quá hạn: {} • Tự hoàn thành: {} • Đóng ca cũ: {} • Hủy duyệt quá hạn: {} • Mở xe bảo dưỡng: {} • Nhắc nổ máy: {}.",
                    trips_not_executed, trips_cancelled, trips_completed, shifts_closed, approvals_expired, vehicles_released, idle_warmup_alerts
                ),
                body_en: format!(
                    "Not executed: {} trips • Auto-cancelled: {} • Auto-completed: {} • Closed shifts: {} • Expired approvals: {} • Maintenance released: {} • Warmup alerts: {}.",
                    trips_not_executed, trips_cancelled, trips_completed, shifts_closed, approvals_expired, vehicles_released, idle_warmup_alerts
                ),
                body_ja: format!(
                    "未実施移行: {}便 • 自動取消: {}便 • 自動完了: {}便 • シフト自動終了: {}件 • 承認期限切れ: {}件 • 整備解除: {}台 • 暖機警告: {}台。",
                    trips_not_executed, trips_cancelled, trips_completed, shifts_closed, approvals_expired, vehicles_released, idle_warmup_alerts
                ),
                entity_type: Some("housekeeping_run".to_string()),
                entity_id: run_id,
                action_url: Some("/masters/auto-rules".to_string()),
                meta_json: summary.clone(),
                exclude_sender: false,
            },
        )
        .await;

        affected_drivers.sort();
        affected_drivers.dedup();
        if !affected_drivers.is_empty() {
            notifier::notify_users(
                state,
                affected_drivers,
                NotificationPayload {
                    company_id: None,
                    sender_user_id: triggered_by,
                    sender_role: Some("SYSTEM".to_string()),
                    category: "DRIVER_STATUS".to_string(),
                    severity: "INFO".to_string(),
                    title_vi: "🔄 Hệ thống đã tự động chốt các chuyến/ca trực cũ quá ngày".to_string(),
                    title_en: "🔄 Past-day overdue trips/shifts have been auto-reconciled".to_string(),
                    title_ja: "🔄 前日以前の未完了運行・シフトが自動整理されました".to_string(),
                    body_vi: "Các chuyến xe hoặc ca chấm công từ ngày trước chưa bấm kết thúc đã được hệ thống chuyển trạng thái theo quy định đối soát 24h.".to_string(),
                    body_en: "Overdue trips or unclosed shifts from previous days were updated automatically by 24h reconciliation rules.".to_string(),
                    body_ja: "前日以前に完了操作がされていなかった運行やシフトが日次自動ルールにより更新されました。".to_string(),
                    entity_type: Some("housekeeping_run".to_string()),
                    entity_id: run_id,
                    action_url: Some("/dispatch".to_string()),
                    meta_json: json!({ "run_id": run_id }),
                    exclude_sender: false,
                },
            )
            .await;
        }
    }

    Ok(json!({
        "run_id": run_id,
        "summary": summary,
        "details": details
    }))
}

/// GET /api/v1/masters/housekeeping
pub async fn get_housekeeping_overview(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    auth.require_manager()?;
    let settings = fetch_settings(&state.db).await?;
    let preview = compute_overdue_preview(&state.db, &settings).await?;
    let recent_runs = sqlx::query_as::<_, HousekeepingRunDto>(
        r#"
        SELECT
            r.id, r.trigger_source, r.triggered_by, u.full_name AS triggered_by_name,
            r.trips_marked_not_executed, r.trips_auto_cancelled, r.trips_auto_completed,
            r.shifts_auto_closed, r.approvals_expired_cancelled,
            r.vehicles_released_from_maintenance, r.idle_warmup_alerts_created,
            r.details_json, r.created_at
        FROM daily_housekeeping_runs r
        LEFT JOIN users u ON u.id = r.triggered_by
        ORDER BY r.created_at DESC
        LIMIT 25
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "settings": settings,
            "overdue_preview": preview,
            "recent_runs": recent_runs
        }
    })))
}

/// PUT /api/v1/masters/housekeeping
pub async fn update_housekeeping_settings(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpdateHousekeepingSettingsReq>,
) -> AppResult<Json<Value>> {
    auth.require_manager()?;
    let current = fetch_settings(&state.db).await?;

    let stale_action = req
        .stale_in_progress_action
        .as_deref()
        .map(|s| s.trim().to_uppercase())
        .filter(|s| matches!(s.as_str(), "NOT_EXECUTED" | "CANCELLED" | "SMART_AUTO" | "COMPLETED"))
        .unwrap_or(current.stale_in_progress_action);

    let appr_action = req
        .pending_approval_action
        .as_deref()
        .map(|s| s.trim().to_uppercase())
        .filter(|s| matches!(s.as_str(), "CANCELLED" | "REJECTED" | "REMIND_ONLY"))
        .unwrap_or(current.pending_approval_action);

    let updated = sqlx::query_as::<_, HousekeepingSettingsDto>(
        r#"
        UPDATE daily_housekeeping_settings
        SET is_enabled = $1,
            run_interval_minutes = $2,
            daily_cutoff_hour_ict = $3,
            scheduled_grace_hours = $4,
            in_progress_grace_hours = $5,
            stale_in_progress_action = $6,
            auto_close_open_shifts = $7,
            pending_approval_expire_days = $8,
            pending_approval_action = $9,
            auto_release_expired_blocks = $10,
            idle_warmup_alert_days = $11,
            updated_at = NOW()
        WHERE id = 1
        RETURNING
            id, is_enabled, run_interval_minutes, daily_cutoff_hour_ict,
            scheduled_grace_hours, in_progress_grace_hours, stale_in_progress_action,
            auto_close_open_shifts, pending_approval_expire_days, pending_approval_action,
            auto_release_expired_blocks, idle_warmup_alert_days,
            last_run_at, last_summary_json, updated_at
        "#,
    )
    .bind(req.is_enabled.unwrap_or(current.is_enabled))
    .bind(req.run_interval_minutes.unwrap_or(current.run_interval_minutes).clamp(5, 1440))
    .bind(req.daily_cutoff_hour_ict.unwrap_or(current.daily_cutoff_hour_ict).clamp(0, 23))
    .bind(req.scheduled_grace_hours.unwrap_or(current.scheduled_grace_hours).clamp(1, 72))
    .bind(req.in_progress_grace_hours.unwrap_or(current.in_progress_grace_hours).clamp(1, 72))
    .bind(stale_action)
    .bind(req.auto_close_open_shifts.unwrap_or(current.auto_close_open_shifts))
    .bind(req.pending_approval_expire_days.unwrap_or(current.pending_approval_expire_days).clamp(1, 30))
    .bind(appr_action)
    .bind(req.auto_release_expired_blocks.unwrap_or(current.auto_release_expired_blocks))
    .bind(req.idle_warmup_alert_days.unwrap_or(current.idle_warmup_alert_days).clamp(2, 30))
    .fetch_one(&state.db)
    .await?;

    let preview = compute_overdue_preview(&state.db, &updated).await?;
    Ok(Json(json!({
        "success": true,
        "data": {
            "settings": updated,
            "overdue_preview": preview
        }
    })))
}

/// POST /api/v1/masters/housekeeping/run
pub async fn trigger_housekeeping_now(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<Value>> {
    auth.require_manager()?;
    let result = execute_reconcile(&state, "MANUAL_ADMIN", Some(auth.user_id), true).await?;
    Ok(Json(json!({
        "success": true,
        "data": result
    })))
}
