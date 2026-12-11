use axum::{
    extract::{Path, Query, State},
    Json,
};
use chrono::{DateTime, Datelike, Duration, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use serde_json::json;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::AuthUser,
    services::{
        mailer::{self, BackupMailBuInfo, DispatchMailMInfo},
        notifier::{self, NotificationPayload},
    },
    state::{AppState, RealtimeEvent},
};

fn fmt_vn_datetime(dt: DateTime<Utc>) -> String {
    (dt + Duration::hours(7)).format("%d/%m/%Y %H:%M").to_string()
}

fn spawn_dispatch_m_email(state: &AppState, trip_id: Uuid) {
    let db = state.db.clone();
    let cfg = state.config.clone();
    tokio::spawn(async move {
        let row: Option<(
            Option<String>,
            String,
            Option<String>,
            Option<String>,
            Option<String>,
            Option<String>,
            Option<String>,
            Option<String>,
            DateTime<Utc>,
            String,
            String,
            Option<String>,
            Option<String>,
        )> = sqlx::query_as(
            r#"
            SELECT
                t.booking_code, t.trip_code,
                COALESCE(NULLIF(TRIM(t.guest_email), ''), NULLIF(TRIM(pu.email), '')) AS recip_email,
                COALESCE(NULLIF(TRIM(t.guest_lang), ''), NULLIF(TRIM(pu.preferred_lang), ''), 'vi') AS recip_lang,
                COALESCE(NULLIF(TRIM(t.guest_name), ''), NULLIF(TRIM(pu.full_name), ''), t.title) AS cus_name,
                t.flight_code, v.plate_number,
                NULLIF(TRIM(COALESCE(v.brand, '') || ' ' || COALESCE(v.model, '')), '') AS veh_model,
                t.scheduled_start, t.pickup_address, t.dropoff_address,
                du.full_name AS drv_name, du.phone AS drv_phone
            FROM dispatch_trips t
            LEFT JOIN users pu ON pu.id = t.primary_passenger_id
            LEFT JOIN vehicles v ON v.id = t.vehicle_id
            LEFT JOIN users du ON du.id = t.driver_id
            WHERE t.id = $1
            "#,
        )
        .bind(trip_id)
        .fetch_optional(&db)
        .await
        .ok()
        .flatten();

        let Some((
            booking_code,
            trip_code,
            Some(recip_email),
            recip_lang,
            cus_name,
            flight_code,
            plate,
            veh_model,
            sched_start,
            pickup,
            dropoff,
            drv_name,
            drv_phone,
        )) = row
        else {
            return;
        };

        mailer::send_dispatch_m_confirmation_email(
            Some(&db),
            &cfg,
            DispatchMailMInfo {
                trip_id,
                booking_code: booking_code.unwrap_or(trip_code),
                recipient_email: recip_email,
                recipient_lang: recip_lang.unwrap_or_else(|| "vi".to_string()),
                customer_name: cus_name.unwrap_or_else(|| "Quý khách".to_string()),
                pickup_datetime: fmt_vn_datetime(sched_start),
                pickup_location: pickup,
                dropoff_location: dropoff,
                flight_info: flight_code.unwrap_or_default(),
                vehicle_plate: plate.unwrap_or_else(|| "—".to_string()),
                vehicle_model: veh_model.unwrap_or_else(|| "Xe hợp đồng".to_string()),
                driver_name: drv_name.unwrap_or_else(|| "—".to_string()),
                driver_phone: drv_phone.unwrap_or_else(|| "—".to_string()),
            },
        )
        .await;
    });
}

fn spawn_backup_bu_email(
    state: &AppState,
    trip_id: Uuid,
    old_driver_name: String,
    old_plate: String,
    reason: String,
) {
    let db = state.db.clone();
    let cfg = state.config.clone();
    tokio::spawn(async move {
        let row: Option<(
            Option<String>,
            String,
            Option<String>,
            Option<String>,
            Option<String>,
            DateTime<Utc>,
            Option<String>,
            Option<String>,
            Option<String>,
        )> = sqlx::query_as(
            r#"
            SELECT
                t.booking_code, t.trip_code,
                COALESCE(NULLIF(TRIM(t.guest_email), ''), NULLIF(TRIM(pu.email), '')) AS recip_email,
                COALESCE(NULLIF(TRIM(t.guest_lang), ''), NULLIF(TRIM(pu.preferred_lang), ''), 'vi') AS recip_lang,
                COALESCE(NULLIF(TRIM(t.guest_name), ''), NULLIF(TRIM(pu.full_name), ''), t.title) AS cus_name,
                t.scheduled_start, v.plate_number, du.full_name, du.phone
            FROM dispatch_trips t
            LEFT JOIN users pu ON pu.id = t.primary_passenger_id
            LEFT JOIN vehicles v ON v.id = t.vehicle_id
            LEFT JOIN users du ON du.id = t.driver_id
            WHERE t.id = $1
            "#,
        )
        .bind(trip_id)
        .fetch_optional(&db)
        .await
        .ok()
        .flatten();

        let Some((
            booking_code,
            trip_code,
            Some(recip_email),
            recip_lang,
            cus_name,
            sched_start,
            new_plate,
            new_drv,
            new_phone,
        )) = row
        else {
            return;
        };

        mailer::send_backup_bu_swap_email(
            Some(&db),
            &cfg,
            BackupMailBuInfo {
                trip_id,
                booking_code: booking_code.unwrap_or(trip_code),
                recipient_email: recip_email,
                recipient_lang: recip_lang.unwrap_or_else(|| "vi".to_string()),
                customer_name: cus_name.unwrap_or_else(|| "Quý khách".to_string()),
                service_date: fmt_vn_datetime(sched_start),
                old_driver_name,
                old_plate,
                new_driver_name: new_drv.unwrap_or_else(|| "—".to_string()),
                new_driver_phone: new_phone.unwrap_or_else(|| "—".to_string()),
                new_plate: new_plate.unwrap_or_else(|| "—".to_string()),
                reason,
            },
        )
        .await;
    });
}

/// Ensures a trip has a 3-party chat room (Dispatcher • Driver • Customer) and all active members enrolled.
async fn ensure_trip_chat_room_members(
    pool: &sqlx::PgPool,
    company_id: Option<Uuid>,
    trip_id: Uuid,
    vehicle_id: Option<Uuid>,
    driver_id: Option<Uuid>,
    passenger_id: Option<Uuid>,
    title: &str,
    code: &str,
    actor_id: Uuid,
) {
    let existing_id: Option<Uuid> = sqlx::query_scalar(
        "SELECT id FROM chat_rooms WHERE trip_id = $1 ORDER BY created_at DESC LIMIT 1",
    )
    .bind(trip_id)
    .fetch_optional(pool)
    .await
    .ok()
    .flatten();

    let room_id = match existing_id {
        Some(id) => {
            if vehicle_id.is_some() {
                let _ = sqlx::query("UPDATE chat_rooms SET vehicle_id = COALESCE($1, vehicle_id) WHERE id = $2")
                    .bind(vehicle_id)
                    .bind(id)
                    .execute(pool)
                    .await;
            }
            Some(id)
        }
        None if driver_id.is_some() && passenger_id.is_some() => {
            let room_name: String = format!("{} ({})", title.trim(), code)
                .chars()
                .take(175)
                .collect();
            sqlx::query_scalar(
                r#"
                INSERT INTO chat_rooms (company_id, trip_id, vehicle_id, room_type, name)
                VALUES ($1, $2, $3, 'DIRECT_DRIVER_PASSENGER', $4)
                RETURNING id
                "#,
            )
            .bind(company_id)
            .bind(trip_id)
            .bind(vehicle_id)
            .bind(room_name)
            .fetch_optional(pool)
            .await
            .ok()
            .flatten()
        }
        None => None,
    };

    if let Some(rid) = room_id {
        for uid_opt in [driver_id, passenger_id, Some(actor_id)] {
            if let Some(uid) = uid_opt {
                let _ = sqlx::query(
                    "INSERT INTO chat_room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING",
                )
                .bind(rid)
                .bind(uid)
                .execute(pool)
                .await;
            }
        }
    }
}

#[derive(sqlx::FromRow, Serialize, Clone)]
pub struct DispatchTripDto {
    pub id: Uuid,
    pub trip_code: String,
    pub booking_code: Option<String>,
    pub company_id: Option<Uuid>,
    pub company_name: Option<String>,
    pub recurrence_rule_id: Option<Uuid>,
    pub vehicle_id: Option<Uuid>,
    pub vehicle_code: Option<String>,
    pub vehicle_plate: Option<String>,
    pub vehicle_model: Option<String>,
    pub vehicle_category: Option<String>,
    pub vehicle_seat_capacity: Option<i32>,
    pub vehicle_branch: Option<String>,
    pub vehicle_fixed_driver_id: Option<Uuid>,
    pub vehicle_fixed_driver_name: Option<String>,
    pub driver_id: Option<Uuid>,
    pub driver_name: Option<String>,
    pub driver_phone: Option<String>,
    pub driver_license_class: Option<String>,
    pub primary_passenger_id: Option<Uuid>,
    pub passenger_name: Option<String>,
    pub passenger_phone: Option<String>,
    pub passenger_contact_phone: Option<String>,
    pub is_backup_vehicle: bool,
    pub is_backup_driver: bool,
    pub replaced_vehicle_plate: Option<String>,
    pub replaced_driver_name: Option<String>,
    pub backup_reason: Option<String>,
    pub trip_category: String,
    pub title: String,
    pub scheduled_start: DateTime<Utc>,
    pub scheduled_end: DateTime<Utc>,
    pub pickup_address: String,
    pub pickup_lat: Option<f64>,
    pub pickup_lng: Option<f64>,
    pub dropoff_address: String,
    pub dropoff_lat: Option<f64>,
    pub dropoff_lng: Option<f64>,
    pub estimated_km: f64,
    pub actual_km: f64,
    pub guest_name: Option<String>,
    pub guest_company: Option<String>,
    pub guest_phone: Option<String>,
    pub guest_email: Option<String>,
    pub guest_lang: Option<String>,
    pub flight_code: Option<String>,
    pub welcome_sign_text: Option<String>,
    pub status: String,
    pub dispatch_color_status: String, // HOLD_ORANGE | MISSING_YELLOW | READY_GREEN | ALERT_RED
    pub customer_notified: bool,       // Replaces Excel manual `(m)`!
    pub customer_notified_at: Option<DateTime<Utc>>,
    pub payment_mode: String,          // CONTRACT_INVOICE | CASH_DRIVER | NO_COLLECT
    pub cash_collect_vnd: f64,
    pub required_language: Option<String>,
    pub required_equipment: Option<String>,
    pub itinerary_stops: serde_json::Value,
    pub color_tag: String,
    pub notes: Option<String>,
    pub created_at: DateTime<Utc>,
}

#[derive(Deserialize)]
pub struct CalendarQuery {
    pub from: Option<DateTime<Utc>>,
    pub to: Option<DateTime<Utc>>,
    pub vehicle_id: Option<Uuid>,
    pub driver_id: Option<Uuid>,
    pub passenger_id: Option<Uuid>,
    pub company_id: Option<Uuid>,
    pub vehicle_category: Option<String>,
    pub trip_category: Option<String>,
    pub color_status: Option<String>,
    pub branch: Option<String>,
}

const TRIP_SELECT_SQL: &str = r#"
    SELECT
        t.id, t.trip_code, t.booking_code,
        t.company_id, c.name AS company_name,
        t.recurrence_rule_id,
        t.vehicle_id, v.code AS vehicle_code, v.plate_number AS vehicle_plate,
        (v.brand || ' ' || v.model) AS vehicle_model, v.vehicle_category,
        v.seat_capacity AS vehicle_seat_capacity, v.branch_code AS vehicle_branch,
        v.fixed_driver_id AS vehicle_fixed_driver_id, vdu.full_name AS vehicle_fixed_driver_name,
        t.driver_id, du.full_name AS driver_name, du.phone AS driver_phone,
        dp.license_class AS driver_license_class,
        t.primary_passenger_id, pu.full_name AS passenger_name, pu.phone AS passenger_phone,
        t.passenger_contact_phone,
        t.is_backup_vehicle, t.is_backup_driver,
        rv.plate_number AS replaced_vehicle_plate,
        rdu.full_name AS replaced_driver_name,
        t.backup_reason,
        t.trip_category, t.title,
        t.scheduled_start, t.scheduled_end,
        t.pickup_address, t.pickup_lat, t.pickup_lng,
        t.dropoff_address, t.dropoff_lat, t.dropoff_lng,
        t.estimated_km, t.actual_km,
        t.guest_name, t.guest_company, t.guest_phone, t.guest_email, t.guest_lang, t.flight_code, t.welcome_sign_text,
        t.status, t.dispatch_color_status,
        t.customer_notified, t.customer_notified_at,
        t.payment_mode, t.cash_collect_vnd,
        t.required_language, t.required_equipment,
        t.itinerary_stops,
        t.color_tag, t.notes, t.created_at
    FROM dispatch_trips t
    LEFT JOIN companies c ON c.id = t.company_id
    LEFT JOIN vehicles v ON v.id = t.vehicle_id
    LEFT JOIN users vdu ON vdu.id = v.fixed_driver_id
    LEFT JOIN vehicles rv ON rv.id = t.replaced_vehicle_id
    LEFT JOIN users du ON du.id = t.driver_id
    LEFT JOIN driver_profiles dp ON dp.user_id = t.driver_id
    LEFT JOIN users rdu ON rdu.id = t.replaced_driver_id
    LEFT JOIN users pu ON pu.id = t.primary_passenger_id
"#;

pub async fn get_calendar(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<CalendarQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let from = q.from.unwrap_or_else(|| Utc::now() - Duration::days(15));
    let to = q.to.unwrap_or_else(|| Utc::now() + Duration::days(35));

    let driver_filter = if auth.role == "DRIVER" {
        Some(auth.user_id)
    } else {
        q.driver_id
    };

    let passenger_filter = if auth.role == "PASSENGER" {
        Some(auth.user_id)
    } else {
        q.passenger_id
    };

    let sql = format!(
        r#"
        {}
        WHERE t.scheduled_end >= $1
          AND t.scheduled_start <= $2
          AND ($3::uuid IS NULL OR t.vehicle_id = $3)
          AND ($4::uuid IS NULL OR t.driver_id = $4)
          AND ($5::uuid IS NULL OR t.primary_passenger_id = $5)
          AND ($6::text IS NULL OR v.vehicle_category = $6)
          AND ($7::text IS NULL OR t.trip_category = $7)
          AND ($8::uuid IS NULL OR t.company_id = $8)
          AND ($9::text IS NULL OR t.dispatch_color_status = $9)
          AND ($10::text IS NULL OR v.branch_code = $10 OR t.vehicle_id IS NULL)
        ORDER BY t.scheduled_start ASC
        "#,
        TRIP_SELECT_SQL
    );

    let rows = sqlx::query_as::<_, DispatchTripDto>(&sql)
        .bind(from)
        .bind(to)
        .bind(q.vehicle_id)
        .bind(driver_filter)
        .bind(passenger_filter)
        .bind(q.vehicle_category)
        .bind(q.trip_category)
        .bind(q.company_id)
        .bind(q.color_status)
        .bind(q.branch)
        .fetch_all(&state.db)
        .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize, Clone)]
pub struct RecurrenceInput {
    pub frequency: String, // NONE | DAILY | WEEKDAYS | MON_SAT | WEEKLY | CUSTOM
    pub days_of_week: Option<Vec<i32>>,
    pub until_date: Option<NaiveDate>,
    pub skip_holidays: Option<bool>,
    pub skip_conflicts: Option<bool>,
}

#[derive(Deserialize)]
pub struct CreateTripReq {
    pub booking_code: Option<String>,
    pub company_id: Option<Uuid>,
    pub vehicle_id: Option<Uuid>,
    pub driver_id: Option<Uuid>,
    pub primary_passenger_id: Option<Uuid>,
    pub passenger_contact_phone: Option<String>,
    pub trip_category: String,
    pub title: String,
    pub scheduled_start: DateTime<Utc>,
    pub scheduled_end: DateTime<Utc>,
    pub pickup_address: String,
    pub pickup_lat: Option<f64>,
    pub pickup_lng: Option<f64>,
    pub dropoff_address: String,
    pub dropoff_lat: Option<f64>,
    pub dropoff_lng: Option<f64>,
    pub estimated_km: Option<f64>,
    pub guest_name: Option<String>,
    pub guest_company: Option<String>,
    pub guest_phone: Option<String>,
    pub guest_email: Option<String>,
    pub guest_lang: Option<String>,
    pub flight_code: Option<String>,
    pub welcome_sign_text: Option<String>,
    pub backup_reason: Option<String>,
    pub is_hold_keep: Option<bool>, // Orange "Keep xe chưa fix lịch"
    pub customer_notified: Option<bool>,
    pub payment_mode: Option<String>,
    pub cash_collect_vnd: Option<f64>,
    pub required_language: Option<String>,
    pub required_equipment: Option<String>,
    pub itinerary_stops: Option<serde_json::Value>,
    pub color_tag: Option<String>,
    pub notes: Option<String>,
    pub recurrence: Option<RecurrenceInput>,
}

/// Evaluates the 4-color operational status modeled directly from the dispatcher's Excel rules:
/// - HOLD_ORANGE: Keep car tentatively, schedule details pending
/// - ALERT_RED: Urgent booking with no vehicle assigned yet
/// - MISSING_YELLOW: Vehicle assigned, but missing driver, pickup point, or customer phone
/// - READY_GREEN: Complete information (vehicle + driver + pickup + contact)
fn evaluate_dispatch_color(
    is_hold: bool,
    vehicle_id: Option<Uuid>,
    driver_id: Option<Uuid>,
    pickup_addr: &str,
    has_contact: bool,
) -> (&'static str, &'static str) {
    if is_hold {
        return ("HOLD_ORANGE", "#F97316");
    }
    if vehicle_id.is_none() {
        return ("ALERT_RED", "#EF4444");
    }
    let addr_clean = pickup_addr.trim().to_lowercase();
    let addr_incomplete =
        addr_clean.is_empty() || addr_clean.contains("chờ") || addr_clean.contains("tbd");
    if driver_id.is_none() || addr_incomplete || !has_contact {
        return ("MISSING_YELLOW", "#EAB308");
    }
    ("READY_GREEN", "#16A34A")
}

#[derive(Clone, Serialize)]
pub struct ConflictMsgI18n {
    pub vi: String,
    pub en: String,
    pub ja: String,
}

#[derive(Default, Clone, Copy)]
struct AssignmentExtraCtx<'a> {
    is_hold: bool,
    required_language: Option<&'a str>,
    required_equipment: Option<&'a str>,
    client_text_context: Option<&'a str>,
}

fn extract_restricted_target(raw_note: &str) -> Option<String> {
    let mut s = raw_note.trim().to_lowercase();
    for prefix in [
        "không cử đi nhà máy",
        "ko cử đi nhà máy",
        "không cử đi",
        "ko cử đi",
        "không phân công đi",
        "hạn chế khách hàng",
        "hạn chế khách",
        "hạn chế đi",
        "hạn chế:",
        "hạn chế",
        "blacklist:",
        "blacklist",
        "restricted:",
        "restricted",
    ] {
        if let Some(rest) = s.strip_prefix(prefix) {
            s = rest.trim().trim_matches(|c: char| c == ':' || c == '-' || c == ',').trim().to_string();
            break;
        }
    }
    if s.chars().count() >= 3 {
        Some(s)
    } else {
        None
    }
}

/// Validates license compatibility (`10..=30` seats requires `D`/`D2`/`E`; `> 30` seats requires `E`),
/// vehicle status/inspection/equipment, driver active/license-expiry/language/restricted-client,
/// vehicle/driver/customer time-slot overlap, and `resource_blocks` (`REPAIR`, `REGISTRY`, `DRIVER_LEAVE`).
async fn validate_assignment_and_conflicts(
    db: &sqlx::PgPool,
    vehicle_id: Option<Uuid>,
    driver_id: Option<Uuid>,
    passenger_id: Option<Uuid>,
    guest_name: Option<&str>,
    passenger_phone: Option<&str>,
    start: DateTime<Utc>,
    end: DateTime<Utc>,
    exclude_trip_id: Option<Uuid>,
    extra: AssignmentExtraCtx<'_>,
) -> AppResult<Option<ConflictMsgI18n>> {
    let ict = chrono::FixedOffset::east_opt(7 * 3600).unwrap();
    let trip_local_date = start.with_timezone(&ict).date_naive();

    // 1. Validate Vehicle Status, Inspection Expiry, Seat Capacity & Required Equipment
    let mut v_seats_opt: Option<i32> = None;
    if let Some(vid) = vehicle_id {
        let v_row: Option<(String, String, i32, Option<chrono::NaiveDate>, Vec<String>)> =
            sqlx::query_as(
                "SELECT plate_number, status, seat_capacity, inspection_expiry, equipments FROM vehicles WHERE id = $1",
            )
            .bind(vid)
            .fetch_optional(db)
            .await?;

        let Some((plate, v_status, v_seats, v_exp, v_equips)) = v_row else {
            return Err(AppError::NotFound("Vehicle not found".to_string()));
        };
        v_seats_opt = Some(v_seats);

        if !extra.is_hold && (v_status == "MAINTENANCE" || v_status == "INACTIVE") {
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Xe {} đang ở trạng thái Bảo dưỡng / Ngừng khai thác, vui lòng chọn Xe dự phòng (BU)!",
                    plate
                ),
                en: format!(
                    "Vehicle {} is currently in Maintenance / Inactive status. Please select a Backup (BU) vehicle!",
                    plate
                ),
                ja: format!(
                    "車両 {} は現在整備中または稼働停止中です。予備車両（BU）を選択してください！",
                    plate
                ),
            }));
        }

        if let Some(exp) = v_exp {
            if exp < trip_local_date {
                return Ok(Some(ConflictMsgI18n {
                    vi: format!("Xe {} đã hết hạn Đăng kiểm ({}), vui lòng chuyển sang Xe dự phòng (BU)!", plate, exp),
                    en: format!("Vehicle {} inspection expired on {}. Please assign a Backup (BU) vehicle!", plate, exp),
                    ja: format!("車両 {} は車検期限切れ（{}）です。予備車両（BU）を割り当ててください！", plate, exp),
                }));
            }
        }

        if !extra.is_hold {
            if let Some(req_eq) = extra.required_equipment.map(str::trim).filter(|s| !s.is_empty()) {
                let req_eq_low = req_eq.to_lowercase();
                let eq_ok = v_equips.iter().any(|e| {
                    let el = e.trim().to_lowercase();
                    !el.is_empty() && (el.contains(&req_eq_low) || req_eq_low.contains(&el))
                });
                if !eq_ok {
                    return Ok(Some(ConflictMsgI18n {
                        vi: format!(
                            "Chuyến đi yêu cầu xe có trang bị [{}], nhưng xe {} chỉ có [{}]!",
                            req_eq,
                            plate,
                            if v_equips.is_empty() { "Tiêu chuẩn".to_string() } else { v_equips.join(", ") }
                        ),
                        en: format!(
                            "Trip requires vehicle equipment [{}], which vehicle {} does not have!",
                            req_eq, plate
                        ),
                        ja: format!(
                            "この運行には車両設備［{}］が必要ですが、車両 {} は未装備です！",
                            req_eq, plate
                        ),
                    }));
                }
            }
        }
    }

    // 1b. Validate Driver Active Status, License Expiry, License Class vs Seats, Required Language & Restricted Client
    if let Some(did) = driver_id {
        let d_row: Option<(
            String,
            bool,
            String,
            chrono::NaiveDate,
            Vec<String>,
            Option<String>,
        )> = sqlx::query_as(
            r#"
            SELECT u.full_name, u.is_active, dp.license_class, dp.license_expiry,
                   dp.spoken_languages, dp.restricted_client_note
            FROM users u
            INNER JOIN driver_profiles dp ON dp.user_id = u.id
            WHERE u.id = $1
            "#,
        )
        .bind(did)
        .fetch_optional(db)
        .await?;

        let Some((d_name, d_active, d_lic, d_exp, d_langs, d_restricted)) = d_row else {
            return Err(AppError::NotFound("Driver profile not found".to_string()));
        };

        if !d_active {
            return Ok(Some(ConflictMsgI18n {
                vi: format!("Tài khoản lái xe {} đang bị tạm khóa, vui lòng chọn lái xe đang hoạt động!", d_name),
                en: format!("Driver {}'s account is currently locked. Please select an active driver!", d_name),
                ja: format!("運転手 {} のアカウントはロックされています。有効な運転手を選択してください！", d_name),
            }));
        }

        if d_exp < trip_local_date {
            return Ok(Some(ConflictMsgI18n {
                vi: format!("Giấy phép lái xe của tài xế {} đã hết hạn ({}), vui lòng chọn lái xe dự phòng!", d_name, d_exp),
                en: format!("Driver {}'s license expired on {}. Please assign an active driver!", d_name, d_exp),
                ja: format!("運転手 {} の免許証が期限切れ（{}）です。別の運転手を選択してください！", d_name, d_exp),
            }));
        }

        if let Some(seats) = v_seats_opt {
            let lic_up = d_lic.trim().to_uppercase();
            if seats > 30 && lic_up != "E" {
                return Err(AppError::bad_request_i18n(
                    format!(
                        "Xe {} chỗ (> 30 chỗ) bắt buộc lái xe có bằng hạng E (tài xế {} đang có bằng {})",
                        seats, d_name, lic_up
                    ),
                    format!(
                        "{}-seat bus (> 30 seats) strictly requires license class E (driver {} holds class {})",
                        seats, d_name, lic_up
                    ),
                    format!(
                        "{}人乗りバス（30席超）にはE種免許が必須です（運転手 {} は{}免許です）",
                        seats, d_name, lic_up
                    ),
                ));
            }
            if seats >= 10 && !matches!(lic_up.as_str(), "D" | "D2" | "E") {
                return Err(AppError::bad_request_i18n(
                    format!(
                        "Xe {} chỗ (10–30 chỗ) bắt buộc lái xe có bằng D, D2 hoặc E (tài xế {} đang có bằng {})",
                        seats, d_name, lic_up
                    ),
                    format!(
                        "{}-seat vehicle (10–30 seats) requires license class D, D2, or E (driver {} holds class {})",
                        seats, d_name, lic_up
                    ),
                    format!(
                        "{}人乗り車両（10〜30席）にはD・D2・E種免許が必要です（運転手 {} は{}免許です）",
                        seats, d_name, lic_up
                    ),
                ));
            }
        }

        if !extra.is_hold {
            if let Some(req_lang) = extra.required_language.map(str::trim).filter(|s| !s.is_empty()) {
                let rl = req_lang.to_lowercase();
                let speaks = d_langs.iter().any(|l| l.trim().to_lowercase() == rl);
                if !speaks {
                    let drv_langs_label = if d_langs.is_empty() {
                        "VI".to_string()
                    } else {
                        d_langs.join("/").to_uppercase()
                    };
                    return Ok(Some(ConflictMsgI18n {
                        vi: format!(
                            "Chuyến đi yêu cầu lái xe giao tiếp ngoại ngữ [{}], nhưng tài xế {} chỉ hỗ trợ [{}]!",
                            rl.to_uppercase(),
                            d_name,
                            drv_langs_label
                        ),
                        en: format!(
                            "Trip requires a [{}]-speaking chauffeur, whereas {} speaks [{}]!",
                            rl.to_uppercase(),
                            d_name,
                            drv_langs_label
                        ),
                        ja: format!(
                            "この運行には［{}］対応ドライバーが必要ですが、{} の対応言語は［{}］です！",
                            rl.to_uppercase(),
                            d_name,
                            drv_langs_label
                        ),
                    }));
                }
            }

            if let (Some(note), Some(ctx_txt)) = (
                d_restricted.as_deref().map(str::trim).filter(|s| !s.is_empty()),
                extra.client_text_context.map(str::trim).filter(|s| !s.is_empty()),
            ) {
                if let Some(target_kw) = extract_restricted_target(note) {
                    if ctx_txt.to_lowercase().contains(&target_kw) {
                        return Ok(Some(ConflictMsgI18n {
                            vi: format!(
                                "Lái xe {} có ghi chú hạn chế phục vụ địa điểm/khách hàng này ({}), vui lòng chọn lái xe khác!",
                                d_name, note
                            ),
                            en: format!(
                                "Driver {} has a client/site restriction ({}). Please assign another driver!",
                                d_name, note
                            ),
                            ja: format!(
                                "運転手 {} には訪問先・顧客制限メモ（{}）があります。別の運転手を選択してください！",
                                d_name, note
                            ),
                        }));
                    }
                }
            }
        }
    }

    if let Some(pid) = passenger_id {
        let p_active: Option<bool> =
            sqlx::query_scalar("SELECT is_active FROM users WHERE id = $1")
                .bind(pid)
                .fetch_optional(db)
                .await?;
        if p_active == Some(false) {
            return Ok(Some(ConflictMsgI18n {
                vi: "Tài khoản khách hàng đang bị tạm khóa, không thể đặt chuyến!".to_string(),
                en: "Selected customer account is locked and cannot be scheduled!".to_string(),
                ja: "選択された顧客アカウントはロックされているため配車できません！".to_string(),
            }));
        }
    }

    // 2. Check Vehicle Maintenance/Registry Block & Overlapping Trips
    if let Some(vid) = vehicle_id {
        let maint_block: Option<(String, String)> = sqlx::query_as(
            r#"
            SELECT block_type, title
            FROM resource_blocks
            WHERE vehicle_id = $1
              AND block_type IN ('REPAIR', 'REGISTRY', 'CLEAN_REPAINT')
              AND start_time < $3
              AND end_time > $2
            LIMIT 1
            "#,
        )
        .bind(vid)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some((btype, btitle)) = maint_block {
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Xe đang có lịch khóa kỹ thuật [{} - {}], vui lòng chọn Xe dự phòng (BU)!",
                    btype, btitle
                ),
                en: format!(
                    "Vehicle is blocked for technical maintenance [{} - {}]. Please select a Backup (BU) vehicle!",
                    btype, btitle
                ),
                ja: format!(
                    "該当車両は整備・検査ブロック中［{} - {}］です。予備車両（BU）を選択してください。",
                    btype, btitle
                ),
            }));
        }

        let conflict: Option<(String, String, DateTime<Utc>, DateTime<Utc>)> = sqlx::query_as(
            r#"
            SELECT trip_code, title, scheduled_start, scheduled_end
            FROM dispatch_trips
            WHERE vehicle_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND ($2::uuid IS NULL OR id <> $2)
              AND scheduled_start < $4
              AND scheduled_end > $3
            LIMIT 1
            "#,
        )
        .bind(vid)
        .bind(exclude_trip_id)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some((code, title, s, e)) = conflict {
            let d_str = s.with_timezone(&ict).format("%d/%m").to_string();
            let s_str = s.with_timezone(&ict).format("%H:%M").to_string();
            let e_str = e.with_timezone(&ict).format("%H:%M").to_string();
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Trùng khung giờ xe ngày {} với đơn {} ({}) [{} → {}]",
                    d_str, code, title, s_str, e_str
                ),
                en: format!(
                    "Vehicle time-slot on {} overlaps with trip {} ({}) [{} → {}]",
                    d_str, code, title, s_str, e_str
                ),
                ja: format!(
                    "車両の時間枠（{}）が既存の運行 {}（{}）［{} → {}］と重複しています",
                    d_str, code, title, s_str, e_str
                ),
            }));
        }
    }

    // 3. Check Driver Leave Block & Overlapping Trips
    if let Some(did) = driver_id {
        let leave_block: Option<String> = sqlx::query_scalar(
            r#"
            SELECT title
            FROM resource_blocks
            WHERE driver_id = $1
              AND block_type = 'DRIVER_LEAVE'
              AND start_time < $3
              AND end_time > $2
            LIMIT 1
            "#,
        )
        .bind(did)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some(ltitle) = leave_block {
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Lái xe đang đăng ký nghỉ phép ({}), vui lòng chọn Lái xe dự phòng (BU)!",
                    ltitle
                ),
                en: format!(
                    "Driver is on registered leave ({}). Please assign a Spare/Backup driver!",
                    ltitle
                ),
                ja: format!(
                    "運転手は休暇登録中（{}）です。予備ドライバー（BU）を割り当ててください。",
                    ltitle
                ),
            }));
        }

        let conflict: Option<(String, String, DateTime<Utc>, DateTime<Utc>)> = sqlx::query_as(
            r#"
            SELECT trip_code, title, scheduled_start, scheduled_end
            FROM dispatch_trips
            WHERE driver_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND ($2::uuid IS NULL OR id <> $2)
              AND scheduled_start < $4
              AND scheduled_end > $3
            LIMIT 1
            "#,
        )
        .bind(did)
        .bind(exclude_trip_id)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some((code, title, s, e)) = conflict {
            let d_str = s.with_timezone(&ict).format("%d/%m").to_string();
            let s_str = s.with_timezone(&ict).format("%H:%M").to_string();
            let e_str = e.with_timezone(&ict).format("%H:%M").to_string();
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Lái xe trùng ca ngày {} với đơn {} ({}) [{} → {}]",
                    d_str, code, title, s_str, e_str
                ),
                en: format!(
                    "Driver shift on {} overlaps with trip {} ({}) [{} → {}]",
                    d_str, code, title, s_str, e_str
                ),
                ja: format!(
                    "運転手のシフト（{}）が運行 {}（{}）［{} → {}］と重複しています",
                    d_str, code, title, s_str, e_str
                ),
            }));
        }
    }

    // 4. Check Customer / Passenger Overlapping Trips (1 customer cannot have 2 overlapping bookings)
    if let Some(pid) = passenger_id {
        let p_conflict: Option<(String, String, String, DateTime<Utc>, DateTime<Utc>)> =
            sqlx::query_as(
                r#"
                SELECT
                    t.trip_code,
                    t.title,
                    COALESCE(u.full_name, 'Khách hàng') AS pname,
                    t.scheduled_start,
                    t.scheduled_end
                FROM dispatch_trips t
                LEFT JOIN users u ON u.id = t.primary_passenger_id
                WHERE t.primary_passenger_id = $1
                  AND t.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                  AND ($2::uuid IS NULL OR t.id <> $2)
                  AND t.scheduled_start < $4
                  AND t.scheduled_end > $3
                LIMIT 1
                "#,
            )
            .bind(pid)
            .bind(exclude_trip_id)
            .bind(start)
            .bind(end)
            .fetch_optional(db)
            .await?;

        if let Some((code, title, pname, s, e)) = p_conflict {
            let d_str = s.with_timezone(&ict).format("%d/%m").to_string();
            let s_str = s.with_timezone(&ict).format("%H:%M").to_string();
            let e_str = e.with_timezone(&ict).format("%H:%M").to_string();
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Khách hàng {} đã có đơn {} ({}) trùng khung giờ ngày {} [{} → {}]",
                    pname, code, title, d_str, s_str, e_str
                ),
                en: format!(
                    "Customer {} already has an overlapping booking {} ({}) on {} [{} → {}]",
                    pname, code, title, d_str, s_str, e_str
                ),
                ja: format!(
                    "顧客 {} は {}［{} → {}］に別の予約 {}（{}）と重複しています",
                    pname, d_str, s_str, e_str, code, title
                ),
            }));
        }
    } else if let Some(gname) = guest_name.map(str::trim).filter(|s| s.len() >= 2) {
        let g_conflict: Option<(String, String, DateTime<Utc>, DateTime<Utc>)> = sqlx::query_as(
            r#"
            SELECT trip_code, title, scheduled_start, scheduled_end
            FROM dispatch_trips
            WHERE status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND ($2::uuid IS NULL OR id <> $2)
              AND LOWER(TRIM(COALESCE(guest_name, ''))) = LOWER($1)
              AND scheduled_start < $4
              AND scheduled_end > $3
            LIMIT 1
            "#,
        )
        .bind(gname)
        .bind(exclude_trip_id)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some((code, title, s, e)) = g_conflict {
            let d_str = s.with_timezone(&ict).format("%d/%m").to_string();
            let s_str = s.with_timezone(&ict).format("%H:%M").to_string();
            let e_str = e.with_timezone(&ict).format("%H:%M").to_string();
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Khách {} đã có đơn {} ({}) trùng khung giờ ngày {} [{} → {}]",
                    gname, code, title, d_str, s_str, e_str
                ),
                en: format!(
                    "Guest {} already has an overlapping booking {} ({}) on {} [{} → {}]",
                    gname, code, title, d_str, s_str, e_str
                ),
                ja: format!(
                    "ゲスト {} は {}［{} → {}］に別の予約 {}（{}）と重複しています",
                    gname, d_str, s_str, e_str, code, title
                ),
            }));
        }
    } else if let Some(phone) = passenger_phone.map(str::trim).filter(|s| s.len() >= 9) {
        let ph_conflict: Option<(String, String, DateTime<Utc>, DateTime<Utc>)> = sqlx::query_as(
            r#"
            SELECT trip_code, title, scheduled_start, scheduled_end
            FROM dispatch_trips
            WHERE primary_passenger_id IS NULL
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND ($2::uuid IS NULL OR id <> $2)
              AND TRIM(COALESCE(passenger_contact_phone, '')) = $1
              AND scheduled_start < $4
              AND scheduled_end > $3
            LIMIT 1
            "#,
        )
        .bind(phone)
        .bind(exclude_trip_id)
        .bind(start)
        .bind(end)
        .fetch_optional(db)
        .await?;

        if let Some((code, title, s, e)) = ph_conflict {
            let d_str = s.with_timezone(&ict).format("%d/%m").to_string();
            let s_str = s.with_timezone(&ict).format("%H:%M").to_string();
            let e_str = e.with_timezone(&ict).format("%H:%M").to_string();
            return Ok(Some(ConflictMsgI18n {
                vi: format!(
                    "Khách SĐT {} đã có đơn {} ({}) trùng khung giờ ngày {} [{} → {}]",
                    phone, code, title, d_str, s_str, e_str
                ),
                en: format!(
                    "Customer ({}) already has an overlapping booking {} ({}) on {} [{} → {}]",
                    phone, code, title, d_str, s_str, e_str
                ),
                ja: format!(
                    "顧客（{}）は {}［{} → {}］に別の予約 {}（{}）と重複しています",
                    phone, d_str, s_str, e_str, code, title
                ),
            }));
        }
    }

    Ok(None)
}

async fn resolve_saved_coords(db: &sqlx::PgPool, addr: &str) -> Option<(f64, f64)> {
    let trimmed = addr.trim();
    if trimmed.is_empty() {
        return None;
    }
    sqlx::query_as::<_, (f64, f64)>(
        r#"
        SELECT lat, lng
        FROM saved_locations
        WHERE LOWER($1) LIKE '%' || LOWER(name_vi) || '%'
           OR LOWER($1) LIKE '%' || LOWER(name_en) || '%'
           OR LOWER($1) LIKE '%' || LOWER(address) || '%'
           OR LOWER(name_vi) LIKE '%' || LOWER($1) || '%'
        ORDER BY LENGTH(name_vi) DESC
        LIMIT 1
        "#,
    )
    .bind(trimmed)
    .fetch_optional(db)
    .await
    .ok()
    .flatten()
}

pub async fn create_trip(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateTripReq>,
) -> AppResult<Json<serde_json::Value>> {
    if req.scheduled_end <= req.scheduled_start {
        return Err(AppError::bad_request_i18n(
            "Thời gian kết thúc phải lớn hơn thời gian bắt đầu",
            "End time must be after start time",
            "終了日時は開始日時より後に設定してください",
        ));
    }

    let passenger_id = req.primary_passenger_id.or({
        if auth.role == "PASSENGER" {
            Some(auth.user_id)
        } else {
            None
        }
    });

    // Only auto-resolve vehicle if caller is a PASSENGER and did not leave it intentionally unassigned
    let mut resolved_vehicle_id = req.vehicle_id;
    if resolved_vehicle_id.is_none() && auth.role == "PASSENGER" {
        if let Some(pid) = passenger_id {
            resolved_vehicle_id = sqlx::query_scalar(
                "SELECT dedicated_vehicle_id FROM passenger_profiles WHERE user_id = $1",
            )
            .bind(pid)
            .fetch_optional(&state.db)
            .await?
            .flatten();
        }
    }

    let is_hold = req.is_hold_keep.unwrap_or(false);

    let mut resolved_driver_id = req.driver_id;
    let mut is_backup_vehicle = false;
    let mut is_backup_driver = false;
    let mut replaced_driver_id: Option<Uuid> = None;
    let mut resolved_backup_reason = req
        .backup_reason
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(str::to_string);
    if let Some(vid) = resolved_vehicle_id {
        let v_info: Option<(Option<Uuid>, Option<String>, String, String)> = sqlx::query_as(
            r#"
            SELECT v.fixed_driver_id, fu.full_name, v.vehicle_category, v.status
            FROM vehicles v
            LEFT JOIN users fu ON fu.id = v.fixed_driver_id
            WHERE v.id = $1
            "#,
        )
        .bind(vid)
        .fetch_optional(&state.db)
        .await?;

        if let Some((fixed_drv, fixed_drv_name, cat, st)) = v_info {
            if (st == "MAINTENANCE" || st == "INACTIVE") && !is_hold {
                return Err(AppError::conflict_i18n(
                    "Xe đang ở trạng thái Bảo dưỡng / Ngừng khai thác. Vui lòng chọn Xe dự phòng (BU).",
                    "Vehicle is currently in Maintenance / Inactive status. Please select a Backup (BU) vehicle.",
                    "選択された車両は現在整備中または稼働停止中です。予備車両（BU）を選択してください。",
                ));
            }
            if resolved_driver_id.is_none() && !is_hold {
                resolved_driver_id = fixed_drv;
            }
            if let (Some(assigned_d), Some(fixed_d)) = (resolved_driver_id, fixed_drv) {
                if assigned_d != fixed_d {
                    is_backup_driver = true;
                    replaced_driver_id = Some(fixed_d);
                    if resolved_backup_reason.is_none() {
                        resolved_backup_reason = Some(format!(
                            "Thay lái xe mặc định ({})",
                            fixed_drv_name.as_deref().unwrap_or("Lái xe chính")
                        ));
                    }
                }
            }
            if cat == "BACKUP" {
                is_backup_vehicle = true;
            }
        }
    }

    let has_contact = passenger_id.is_some()
        || req
            .passenger_contact_phone
            .as_deref()
            .map(|s| !s.trim().is_empty())
            .unwrap_or(false)
        || req
            .guest_phone
            .as_deref()
            .map(|s| !s.trim().is_empty())
            .unwrap_or(false);

    let (color_status, default_hex) = evaluate_dispatch_color(
        is_hold,
        resolved_vehicle_id,
        resolved_driver_id,
        &req.pickup_address,
        has_contact,
    );
    let color = req
        .color_tag
        .clone()
        .unwrap_or_else(|| default_hex.to_string());

    let duration = req.scheduled_end - req.scheduled_start;
    let mut windows: Vec<(DateTime<Utc>, DateTime<Utc>)> = Vec::new();
    let mut recurrence_id: Option<Uuid> = None;
    let mut skip_conflicts_mode = false;
    let ict = chrono::FixedOffset::east_opt(7 * 3600).unwrap();

    if let Some(rec) = &req.recurrence {
        let freq = rec.frequency.trim().to_uppercase();
        if freq != "NONE" && !freq.is_empty() {
            skip_conflicts_mode = rec.skip_conflicts.unwrap_or(false);
            let start_local_date = req.scheduled_start.with_timezone(&ict).date_naive();
            let until = rec
                .until_date
                .unwrap_or_else(|| start_local_date + Duration::days(14));
            let skip_holidays = rec.skip_holidays.unwrap_or(true);
            let default_wd = req
                .scheduled_start
                .with_timezone(&ict)
                .weekday()
                .number_from_monday() as i32;
            let days = rec.days_of_week.clone().unwrap_or_else(|| match freq.as_str() {
                "WEEKDAYS" => vec![1, 2, 3, 4, 5],
                "MON_SAT" => vec![1, 2, 3, 4, 5, 6],
                "WEEKLY" => vec![default_wd],
                _ => vec![1, 2, 3, 4, 5],
            });

            let rule_id: Uuid = sqlx::query_scalar(
                r#"
                INSERT INTO recurrence_rules (frequency, days_of_week, until_date, skip_holidays, created_by)
                VALUES ($1, $2, $3, $4, $5)
                RETURNING id
                "#,
            )
            .bind(&freq)
            .bind(&days)
            .bind(until)
            .bind(skip_holidays)
            .bind(auth.user_id)
            .fetch_one(&state.db)
            .await?;
            recurrence_id = Some(rule_id);

            let holidays: Vec<NaiveDate> = if skip_holidays {
                sqlx::query_scalar("SELECT holiday_date FROM holidays")
                    .fetch_all(&state.db)
                    .await?
            } else {
                vec![]
            };

            let mut cursor = req.scheduled_start;
            let mut safety = 0;
            while cursor.with_timezone(&ict).date_naive() <= until && safety < 185 {
                safety += 1;
                let local_dt = cursor.with_timezone(&ict);
                let local_date = local_dt.date_naive();
                let iso_wd = local_dt.weekday().number_from_monday() as i32;
                let matches = match freq.as_str() {
                    "DAILY" => true,
                    "WEEKDAYS" => (1..=5).contains(&iso_wd),
                    "MON_SAT" => (1..=6).contains(&iso_wd),
                    "WEEKLY" | "CUSTOM" => days.contains(&iso_wd),
                    _ => cursor == req.scheduled_start,
                };
                if matches && !holidays.contains(&local_date) {
                    windows.push((cursor, cursor + duration));
                }
                cursor += Duration::days(1);
            }
        }
    }

    if windows.is_empty() {
        windows.push((req.scheduled_start, req.scheduled_end));
    }

    // Validate time-slot conflicts & special rules across Vehicle, Driver, AND Customer/Passenger
    let client_ctx_combined = format!(
        "{} {} {} {}",
        req.title,
        req.pickup_address,
        req.dropoff_address,
        req.guest_company.as_deref().unwrap_or("")
    );
    let extra_ctx = AssignmentExtraCtx {
        is_hold,
        required_language: req.required_language.as_deref(),
        required_equipment: req.required_equipment.as_deref(),
        client_text_context: Some(client_ctx_combined.as_str()),
    };

    let mut verified_windows: Vec<(DateTime<Utc>, DateTime<Utc>)> = Vec::with_capacity(windows.len());
    let mut skipped_conflict_count: usize = 0;

    for (idx, (win_s, win_e)) in windows.iter().enumerate() {
        if let Some(reason) = validate_assignment_and_conflicts(
            &state.db,
            resolved_vehicle_id,
            resolved_driver_id,
            passenger_id,
            req.guest_name.as_deref(),
            req.passenger_contact_phone.as_deref(),
            *win_s,
            *win_e,
            None,
            extra_ctx,
        )
        .await?
        {
            if idx > 0 && skip_conflicts_mode {
                skipped_conflict_count += 1;
                continue;
            }
            return Err(AppError::conflict_i18n(reason.vi, reason.en, reason.ja));
        }
        verified_windows.push((*win_s, *win_e));
    }

    let stops_json = enrich_itinerary_stops_coords(
        &state.db,
        req.itinerary_stops.unwrap_or_else(|| json!([])),
    )
    .await;
    let notified = req
        .customer_notified
        .unwrap_or(color_status == "READY_GREEN");
    let payment_mode = req
        .payment_mode
        .unwrap_or_else(|| "CONTRACT_INVOICE".to_string());
    let cash_vnd = req.cash_collect_vnd.unwrap_or(0.0);

    let (resolved_p_lat, resolved_p_lng) = match (req.pickup_lat, req.pickup_lng) {
        (Some(la), Some(ln)) => (Some(la), Some(ln)),
        _ => match resolve_saved_coords(&state.db, &req.pickup_address).await {
            Some((la, ln)) => (Some(la), Some(ln)),
            None => (None, None),
        },
    };
    let (resolved_d_lat, resolved_d_lng) = match (req.dropoff_lat, req.dropoff_lng) {
        (Some(la), Some(ln)) => (Some(la), Some(ln)),
        _ => match resolve_saved_coords(&state.db, &req.dropoff_address).await {
            Some((la, ln)) => (Some(la), Some(ln)),
            None => (None, None),
        },
    };

    let mut created_ids: Vec<Uuid> = Vec::new();
    for (idx, (win_s, win_e)) in verified_windows.iter().enumerate() {

        let code = format!(
            "TRP-{}",
            &Uuid::new_v4().to_string().replace('-', "")[..8].to_uppercase()
        );
        let company_id = req.company_id.or(auth.company_id);

        let trip_id: Uuid = sqlx::query_scalar(
            r#"
            INSERT INTO dispatch_trips (
                trip_code, booking_code, company_id, recurrence_rule_id,
                vehicle_id, driver_id, primary_passenger_id, passenger_contact_phone,
                is_backup_vehicle, is_backup_driver, replaced_driver_id, backup_reason,
                trip_category, title, scheduled_start, scheduled_end,
                pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng,
                estimated_km, guest_name, guest_company, guest_phone, guest_email, guest_lang, flight_code, welcome_sign_text,
                status, dispatch_color_status, customer_notified, customer_notified_at,
                payment_mode, cash_collect_vnd, required_language, required_equipment, itinerary_stops,
                color_tag, notes, created_by
            )
            VALUES (
                $1, $2, $3, $4,
                $5, $6, $7, $8,
                $9, $36, $37, $38,
                $10, $11, $12, $13,
                $14, $15, $16, $17, $18, $19,
                COALESCE($20, 15.0), $21, $22, $23, $39, $40, $24, $25,
                'SCHEDULED', $26, $27, CASE WHEN $27 THEN NOW() ELSE NULL END,
                $28, $29, $30, $31, $32,
                $33, $34, $35
            )
            RETURNING id
            "#,
        )
        .bind(&code)
        .bind(&req.booking_code)
        .bind(company_id)
        .bind(recurrence_id)
        .bind(resolved_vehicle_id)
        .bind(resolved_driver_id)
        .bind(passenger_id)
        .bind(&req.passenger_contact_phone)
        .bind(is_backup_vehicle)
        .bind(&req.trip_category)
        .bind(req.title.trim())
        .bind(win_s)
        .bind(win_e)
        .bind(req.pickup_address.trim())
        .bind(resolved_p_lat)
        .bind(resolved_p_lng)
        .bind(req.dropoff_address.trim())
        .bind(resolved_d_lat)
        .bind(resolved_d_lng)
        .bind(req.estimated_km)
        .bind(&req.guest_name)
        .bind(&req.guest_company)
        .bind(&req.guest_phone)
        .bind(&req.flight_code)
        .bind(&req.welcome_sign_text)
        .bind(color_status)
        .bind(notified)
        .bind(&payment_mode)
        .bind(cash_vnd)
        .bind(&req.required_language)
        .bind(&req.required_equipment)
        .bind(&stops_json)
        .bind(&color)
        .bind(&req.notes)
        .bind(auth.user_id)
        .bind(is_backup_driver)
        .bind(replaced_driver_id)
        .bind(&resolved_backup_reason)
        .bind(req.guest_email.as_deref().map(str::trim).filter(|s| !s.is_empty()))
        .bind(req.guest_lang.as_deref().map(str::trim).filter(|s| !s.is_empty()))
        .fetch_one(&state.db)
        .await?;

        if idx == 0 {
            ensure_trip_chat_room_members(
                &state.db,
                company_id,
                trip_id,
                resolved_vehicle_id,
                resolved_driver_id,
                passenger_id,
                &req.title,
                &code,
                auth.user_id,
            )
            .await;
        }

        created_ids.push(trip_id);
    }

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "CREATED",
        "count": created_ids.len(),
        "color_status": color_status
    })));

    if let Some(&first_trip_id) = created_ids.first() {
        let is_cust_req = matches!(auth.role.as_str(), "CUSTOMER" | "PASSENGER");
        let start_lbl = req.scheduled_start.format("%d/%m %H:%M").to_string();
        let trip_title = req.title.trim().to_string();
        let comp_id = req.company_id.or(auth.company_id);

        if is_cust_req {
            let mut explicit = Vec::new();
            if let Some(d) = resolved_driver_id {
                explicit.push(d);
            }
            notifier::notify_users_and_managers(
                &state,
                explicit,
                comp_id,
                NotificationPayload {
                    company_id: comp_id,
                    sender_user_id: Some(auth.user_id),
                    sender_role: Some(auth.role.clone()),
                    category: "CUSTOMER_REQUEST".to_string(),
                    severity: "INFO".to_string(),
                    title_vi: format!("📩 Yêu cầu đặt xe mới: {}", trip_title),
                    title_en: format!("📩 New Ride Request: {}", trip_title),
                    title_ja: format!("📩 新規配車リクエスト: {}", trip_title),
                    body_vi: format!("Khách vừa đặt '{}' lúc {} ({} → {}).", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    body_en: format!("Customer requested '{}' at {} ({} → {}).", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    body_ja: format!("顧客が「{}」（{}）を予約しました（{} → {}）。", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    entity_type: Some("dispatch_trip".to_string()),
                    entity_id: Some(first_trip_id),
                    action_url: Some("/dispatch".to_string()),
                    meta_json: json!({ "trip_id": first_trip_id, "count": created_ids.len() }),
                    exclude_sender: true,
                },
            )
            .await;
        } else {
            let mut recips = Vec::new();
            if let Some(d) = resolved_driver_id {
                recips.push(d);
            }
            if !is_hold || color_status == "CONFIRMED_BLUE" {
                if let Some(p) = passenger_id {
                    recips.push(p);
                }
            }
            notifier::notify_users(
                &state,
                recips,
                NotificationPayload {
                    company_id: comp_id,
                    sender_user_id: Some(auth.user_id),
                    sender_role: Some(auth.role.clone()),
                    category: "DISPATCH".to_string(),
                    severity: "INFO".to_string(),
                    title_vi: format!("🆕 Lịch chuyến mới: {}", trip_title),
                    title_en: format!("🆕 New Trip Scheduled: {}", trip_title),
                    title_ja: format!("🆕 新規配車通知: {}", trip_title),
                    body_vi: format!("Chuyến '{}' khởi hành lúc {} ({} → {}).", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    body_en: format!("Trip '{}' departs at {} ({} → {}).", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    body_ja: format!("「{}」{} 出発予定（{} → {}）。", trip_title, start_lbl, req.pickup_address.trim(), req.dropoff_address.trim()),
                    entity_type: Some("dispatch_trip".to_string()),
                    entity_id: Some(first_trip_id),
                    action_url: Some("/dispatch".to_string()),
                    meta_json: json!({ "trip_id": first_trip_id, "count": created_ids.len(), "is_backup_driver": is_backup_driver }),
                    exclude_sender: true,
                },
            )
            .await;
        }
        if notified {
            spawn_dispatch_m_email(&state, first_trip_id);
        }
    }

    Ok(Json(json!({
        "success": true,
        "data": {
            "created_count": created_ids.len(),
            "skipped_conflict_count": skipped_conflict_count,
            "trip_ids": created_ids,
            "dispatch_color_status": color_status
        }
    })))
}

#[derive(Deserialize)]
pub struct UpdateTripReq {
    pub scheduled_start: Option<DateTime<Utc>>,
    pub scheduled_end: Option<DateTime<Utc>>,
    pub vehicle_id: Option<Uuid>,
    pub clear_vehicle: Option<bool>,
    pub driver_id: Option<Uuid>,
    pub clear_driver: Option<bool>,
    pub primary_passenger_id: Option<Uuid>,
    pub clear_passenger: Option<bool>,
    pub passenger_contact_phone: Option<String>,
    pub booking_code: Option<String>,
    pub trip_category: Option<String>,
    pub is_hold_keep: Option<bool>,
    pub dispatch_color_status: Option<String>,
    pub status: Option<String>,
    pub actual_km: Option<f64>,
    pub title: Option<String>,
    pub pickup_address: Option<String>,
    pub pickup_lat: Option<f64>,
    pub pickup_lng: Option<f64>,
    pub dropoff_address: Option<String>,
    pub dropoff_lat: Option<f64>,
    pub dropoff_lng: Option<f64>,
    pub guest_name: Option<String>,
    pub guest_company: Option<String>,
    pub guest_phone: Option<String>,
    pub guest_email: Option<String>,
    pub guest_lang: Option<String>,
    pub flight_code: Option<String>,
    pub welcome_sign_text: Option<String>,
    pub required_language: Option<String>,
    pub required_equipment: Option<String>,
    pub payment_mode: Option<String>,
    pub cash_collect_vnd: Option<f64>,
    pub itinerary_stops: Option<serde_json::Value>,
    pub backup_reason: Option<String>,
    pub notes: Option<String>,
}

#[derive(sqlx::FromRow)]
struct CurrentTripUpdateRow {
    vehicle_id: Option<Uuid>,
    driver_id: Option<Uuid>,
    scheduled_start: DateTime<Utc>,
    scheduled_end: DateTime<Utc>,
    pickup_address: String,
    primary_passenger_id: Option<Uuid>,
    passenger_contact_phone: Option<String>,
    guest_phone: Option<String>,
    dispatch_color_status: String,
    status: String,
    guest_name: Option<String>,
    title: String,
    dropoff_address: String,
    guest_company: Option<String>,
    required_language: Option<String>,
    required_equipment: Option<String>,
    is_backup_vehicle: bool,
    backup_reason: Option<String>,
}

pub async fn update_trip(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpdateTripReq>,
) -> AppResult<Json<serde_json::Value>> {
    let current = sqlx::query_as::<_, CurrentTripUpdateRow>(
        r#"
        SELECT vehicle_id, driver_id, scheduled_start, scheduled_end,
               pickup_address, primary_passenger_id, passenger_contact_phone, guest_phone,
               dispatch_color_status, status, guest_name,
               title, dropoff_address, guest_company, required_language, required_equipment,
               is_backup_vehicle, backup_reason
        FROM dispatch_trips
        WHERE id = $1
        "#,
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Trip not found".to_string()))?;

    let is_hold = if let Some(h) = req.is_hold_keep {
        h
    } else if let Some(ref cs) = req.dispatch_color_status {
        cs == "HOLD_ORANGE"
    } else {
        current.dispatch_color_status == "HOLD_ORANGE"
    };

    let new_vid = if req.clear_vehicle.unwrap_or(false) {
        None
    } else {
        req.vehicle_id.or(current.vehicle_id)
    };
    let mut new_did = if req.clear_driver.unwrap_or(false) {
        None
    } else {
        req.driver_id.or(current.driver_id)
    };

    let mut veh_fixed_drv: Option<Uuid> = None;
    let mut veh_fixed_drv_name: Option<String> = None;
    if let Some(vid) = new_vid {
        let f_info: Option<(Option<Uuid>, Option<String>)> = sqlx::query_as(
            "SELECT v.fixed_driver_id, fu.full_name FROM vehicles v LEFT JOIN users fu ON fu.id = v.fixed_driver_id WHERE v.id = $1",
        )
        .bind(vid)
        .fetch_optional(&state.db)
        .await?;
        if let Some((fd, fname)) = f_info {
            veh_fixed_drv = fd;
            veh_fixed_drv_name = fname;
        }
        // Auto-fill fixed_driver_id when assigning a new vehicle and no driver was explicitly supplied
        if (new_did.is_none() || (req.driver_id.is_none() && current.vehicle_id != Some(vid)))
            && !req.clear_driver.unwrap_or(false)
            && !is_hold
            && veh_fixed_drv.is_some()
        {
            new_did = veh_fixed_drv;
        }
    }

    let (next_is_backup_driver, next_replaced_driver_id, next_backup_reason) =
        match (new_vid, new_did, veh_fixed_drv) {
            (Some(_), Some(assigned_d), Some(fixed_d)) if assigned_d != fixed_d => {
                let r = req
                    .backup_reason
                    .as_deref()
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(str::to_string)
                    .or_else(|| current.backup_reason.clone())
                    .or_else(|| {
                        Some(format!(
                            "Thay lái xe mặc định ({})",
                            veh_fixed_drv_name.as_deref().unwrap_or("Lái xe chính")
                        ))
                    });
                (true, Some(fixed_d), r)
            }
            _ => {
                let r = req
                    .backup_reason
                    .as_deref()
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .map(str::to_string)
                    .or_else(|| {
                        if current.is_backup_vehicle {
                            current.backup_reason.clone()
                        } else {
                            None
                        }
                    });
                (false, None, r)
            }
        };

    let new_start = req.scheduled_start.unwrap_or(current.scheduled_start);
    let new_end = req.scheduled_end.unwrap_or(current.scheduled_end);
    if new_end <= new_start {
        return Err(AppError::bad_request_i18n(
            "Thời gian kết thúc phải lớn hơn thời gian bắt đầu",
            "End time must be after start time",
            "終了日時は開始日時より後に設定してください",
        ));
    }
    let new_pickup = req
        .pickup_address
        .clone()
        .unwrap_or_else(|| current.pickup_address.clone());
    let new_dropoff = req
        .dropoff_address
        .clone()
        .unwrap_or_else(|| current.dropoff_address.clone());
    let new_title = req.title.clone().unwrap_or_else(|| current.title.clone());
    let new_pid = if req.clear_passenger.unwrap_or(false) {
        None
    } else {
        req.primary_passenger_id.or(current.primary_passenger_id)
    };
    let new_phone = match &req.passenger_contact_phone {
        Some(p) => Some(p.clone()),
        None => current.passenger_contact_phone.clone(),
    };
    let new_guest_phone = match &req.guest_phone {
        Some(gp) => Some(gp.clone()),
        None => current.guest_phone.clone(),
    };
    let new_guest_name = match &req.guest_name {
        Some(g) => Some(g.clone()),
        None => current.guest_name.clone(),
    };
    let new_guest_company = match &req.guest_company {
        Some(gc) => Some(gc.clone()),
        None => current.guest_company.clone(),
    };
    let new_req_lang = match &req.required_language {
        Some(rl) => Some(rl.clone()),
        None => current.required_language.clone(),
    };
    let new_req_equip = match &req.required_equipment {
        Some(re) => Some(re.clone()),
        None => current.required_equipment.clone(),
    };
    let final_status = req.status.clone().unwrap_or_else(|| current.status.clone());

    if !matches!(final_status.as_str(), "CANCELLED" | "NOT_EXECUTED") {
        let upd_ctx_str = format!(
            "{} {} {} {}",
            new_title,
            new_pickup,
            new_dropoff,
            new_guest_company.as_deref().unwrap_or("")
        );
        if let Some(conflict) = validate_assignment_and_conflicts(
            &state.db,
            new_vid,
            new_did,
            new_pid,
            new_guest_name.as_deref(),
            new_phone.as_deref(),
            new_start,
            new_end,
            Some(id),
            AssignmentExtraCtx {
                is_hold,
                required_language: new_req_lang.as_deref(),
                required_equipment: new_req_equip.as_deref(),
                client_text_context: Some(upd_ctx_str.as_str()),
            },
        )
        .await?
        {
            return Err(AppError::conflict_i18n(
                conflict.vi,
                conflict.en,
                conflict.ja,
            ));
        }
    }

    let has_contact = new_pid.is_some()
        || new_phone
            .as_deref()
            .map(|s| !s.trim().is_empty())
            .unwrap_or(false)
        || new_guest_phone
            .as_deref()
            .map(|s| !s.trim().is_empty())
            .unwrap_or(false);

    let (auto_color, auto_hex) =
        evaluate_dispatch_color(is_hold, new_vid, new_did, &new_pickup, has_contact);
    let final_color_status = if req.is_hold_keep.is_some() {
        auto_color.to_string()
    } else {
        req.dispatch_color_status
            .unwrap_or_else(|| auto_color.to_string())
    };

    let (upd_p_lat, upd_p_lng) = match (req.pickup_lat, req.pickup_lng) {
        (Some(la), Some(ln)) => (Some(la), Some(ln)),
        _ => match req.pickup_address.as_deref() {
            Some(pa) => match resolve_saved_coords(&state.db, pa).await {
                Some((la, ln)) => (Some(la), Some(ln)),
                None => (None, None),
            },
            None => (None, None),
        },
    };
    let (upd_d_lat, upd_d_lng) = match (req.dropoff_lat, req.dropoff_lng) {
        (Some(la), Some(ln)) => (Some(la), Some(ln)),
        _ => match req.dropoff_address.as_deref() {
            Some(da) => match resolve_saved_coords(&state.db, da).await {
                Some((la, ln)) => (Some(la), Some(ln)),
                None => (None, None),
            },
            None => (None, None),
        },
    };

    let enriched_stops = match req.itinerary_stops.clone() {
        Some(raw) => Some(enrich_itinerary_stops_coords(&state.db, raw).await),
        None => None,
    };

    sqlx::query(
        r#"
        UPDATE dispatch_trips
        SET scheduled_start = $1,
            scheduled_end = $2,
            vehicle_id = $3,
            driver_id = $4,
            primary_passenger_id = $5,
            passenger_contact_phone = $6,
            booking_code = COALESCE($7, booking_code),
            dispatch_color_status = $8,
            color_tag = $9,
            status = COALESCE($10, status),
            actual_km = COALESCE($11, actual_km),
            title = COALESCE($12, title),
            pickup_address = $13,
            dropoff_address = COALESCE($14, dropoff_address),
            payment_mode = COALESCE($15, payment_mode),
            cash_collect_vnd = COALESCE($16, cash_collect_vnd),
            itinerary_stops = COALESCE($17, itinerary_stops),
            notes = COALESCE($18, notes),
            trip_category = COALESCE($20, trip_category),
            guest_name = COALESCE($21, guest_name),
            guest_company = COALESCE($22, guest_company),
            guest_phone = COALESCE($23, guest_phone),
            guest_email = COALESCE($35, guest_email),
            guest_lang = COALESCE($36, guest_lang),
            flight_code = COALESCE($24, flight_code),
            welcome_sign_text = COALESCE($25, welcome_sign_text),
            required_language = COALESCE($26, required_language),
            required_equipment = COALESCE($27, required_equipment),
            pickup_lat = COALESCE($28, pickup_lat),
            pickup_lng = COALESCE($29, pickup_lng),
            dropoff_lat = COALESCE($30, dropoff_lat),
            dropoff_lng = COALESCE($31, dropoff_lng),
            is_backup_driver = $32,
            replaced_driver_id = $33,
            backup_reason = $34,
            actual_start = CASE WHEN $10 = 'IN_PROGRESS' AND actual_start IS NULL THEN NOW() ELSE actual_start END,
            actual_end = CASE WHEN $10 = 'COMPLETED' THEN NOW() ELSE actual_end END
        WHERE id = $19
        "#,
    )
    .bind(new_start)
    .bind(new_end)
    .bind(new_vid)
    .bind(new_did)
    .bind(new_pid)
    .bind(new_phone)
    .bind(&req.booking_code)
    .bind(&final_color_status)
    .bind(auto_hex)
    .bind(&req.status)
    .bind(req.actual_km)
    .bind(&req.title)
    .bind(&new_pickup)
    .bind(&req.dropoff_address)
    .bind(&req.payment_mode)
    .bind(req.cash_collect_vnd)
    .bind(&enriched_stops)
    .bind(&req.notes)
    .bind(id)
    .bind(&req.trip_category)
    .bind(&req.guest_name)
    .bind(&req.guest_company)
    .bind(&req.guest_phone)
    .bind(&req.flight_code)
    .bind(&req.welcome_sign_text)
    .bind(&req.required_language)
    .bind(&req.required_equipment)
    .bind(upd_p_lat)
    .bind(upd_p_lng)
    .bind(upd_d_lat)
    .bind(upd_d_lng)
    .bind(next_is_backup_driver)
    .bind(next_replaced_driver_id)
    .bind(&next_backup_reason)
    .bind(req.guest_email.as_deref().map(str::trim).filter(|s| !s.is_empty()))
    .bind(req.guest_lang.as_deref().map(str::trim).filter(|s| !s.is_empty()))
    .execute(&state.db)
    .await?;

    ensure_trip_chat_room_members(
        &state.db,
        auth.company_id,
        id,
        new_vid,
        new_did,
        new_pid,
        req.title.as_deref().unwrap_or(&current.title),
        req.booking_code.as_deref().unwrap_or("TRIP"),
        auth.user_id,
    )
    .await;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "UPDATED",
        "trip_id": id,
        "status": req.status,
        "dispatch_color_status": final_color_status
    })));

    let final_title = req.title.as_deref().unwrap_or(&current.title);
    let mut recips = Vec::new();
    if let Some(d) = new_did {
        recips.push(d);
    }
    if let Some(p) = new_pid {
        recips.push(p);
    }
    let notify_mgrs = matches!(auth.role.as_str(), "DRIVER" | "CUSTOMER" | "PASSENGER")
        || matches!(req.status.as_deref(), Some("DEPARTED" | "ARRIVED_PICKUP" | "IN_PROGRESS" | "COMPLETED" | "CANCELLED" | "NOT_EXECUTED"));

    let (cat, sev, t_vi, t_en, t_ja, b_vi, b_en, b_ja) = match req.status.as_deref() {
        Some("DEPARTED") => (
            "DRIVER_STATUS",
            "INFO",
            format!("🚘 Tài xế đã xuất phát: {}", final_title),
            format!("🚘 Driver departed: {}", final_title),
            format!("🚘 運転手が出発しました: {}", final_title),
            format!("Xe đang trên đường tới điểm đón '{}'.", new_pickup),
            format!("Driver is en route to pickup '{}'.", new_pickup),
            format!("乗車地点「{}」へ向かっています。", new_pickup),
        ),
        Some("ARRIVED_PICKUP") => (
            "DRIVER_STATUS",
            "SUCCESS",
            format!("📍 Xe đã đến điểm đón: {}", final_title),
            format!("📍 Driver arrived at pickup: {}", final_title),
            format!("📍 乗車地点に到着しました: {}", final_title),
            format!("Tài xế đã có mặt tại điểm đón '{}'.", new_pickup),
            format!("Your driver has arrived at '{}'.", new_pickup),
            format!("運転手が「{}」に到着しました。", new_pickup),
        ),
        Some("IN_PROGRESS") => (
            "DRIVER_STATUS",
            "INFO",
            format!("🛣️ Bắt đầu hành trình: {}", final_title),
            format!("🛣️ Trip started: {}", final_title),
            format!("🛣️ 運行開始: {}", final_title),
            format!("Chuyến '{}' đang di chuyển tới '{}'.", final_title, req.dropoff_address.as_deref().unwrap_or(&current.dropoff_address)),
            format!("Trip '{}' is now en route to '{}'.", final_title, req.dropoff_address.as_deref().unwrap_or(&current.dropoff_address)),
            format!("「{}」は目的地へ向けて走行中です。", final_title),
        ),
        Some("COMPLETED") => (
            "DRIVER_STATUS",
            "SUCCESS",
            format!("🏁 Hoàn thành chuyến: {}", final_title),
            format!("🏁 Trip completed: {}", final_title),
            format!("🏁 運行完了: {}", final_title),
            format!("Chuyến '{}' đã hoàn tất an toàn.", final_title),
            format!("Trip '{}' has been completed safely.", final_title),
            format!("「{}」は無事に完了しました。", final_title),
        ),
        Some("CANCELLED") => (
            "DISPATCH",
            "WARNING",
            format!("❌ Chuyến đã hủy: {}", final_title),
            format!("❌ Trip cancelled: {}", final_title),
            format!("❌ 配車キャンセル: {}", final_title),
            format!("Chuyến '{}' đã bị hủy.", final_title),
            format!("Trip '{}' has been cancelled.", final_title),
            format!("「{}」はキャンセルされました。", final_title),
        ),
        Some("NOT_EXECUTED") => (
            "DISPATCH",
            "WARNING",
            format!("⏹️ Không thực hiện chuyến: {}", final_title),
            format!("⏹️ Trip marked Not Executed: {}", final_title),
            format!("⏹️ 未実施へ変更: {}", final_title),
            format!("Chuyến '{}' đã chuyển sang trạng thái Không thực hiện.", final_title),
            format!("Trip '{}' was marked as Not Executed.", final_title),
            format!("「{}」は未実施ステータスに更新されました。", final_title),
        ),
        _ => (
            "DISPATCH",
            if next_is_backup_driver { "WARNING" } else { "INFO" },
            format!("✏️ Cập nhật điều phối: {}", final_title),
            format!("✏️ Dispatch updated: {}", final_title),
            format!("✏️ 配車更新: {}", final_title),
            format!("Thông tin chuyến '{}' lúc {} đã được cập nhật.", final_title, new_start.format("%d/%m %H:%M")),
            format!("Details for '{}' at {} have been updated.", final_title, new_start.format("%d/%m %H:%M")),
            format!("「{}」（{}）の内容が更新されました。", final_title, new_start.format("%d/%m %H:%M")),
        ),
    };

    let payload = NotificationPayload {
        company_id: auth.company_id,
        sender_user_id: Some(auth.user_id),
        sender_role: Some(auth.role.clone()),
        category: cat.to_string(),
        severity: sev.to_string(),
        title_vi: t_vi,
        title_en: t_en,
        title_ja: t_ja,
        body_vi: b_vi,
        body_en: b_en,
        body_ja: b_ja,
        entity_type: Some("dispatch_trip".to_string()),
        entity_id: Some(id),
        action_url: Some("/dispatch".to_string()),
        meta_json: json!({ "trip_id": id, "status": req.status }),
        exclude_sender: true,
    };
    if notify_mgrs {
        notifier::notify_users_and_managers(&state, recips, auth.company_id, payload).await;
    } else {
        notifier::notify_users(&state, recips, payload).await;
    }
    if next_is_backup_driver && req.driver_id.is_some() && req.driver_id != current.driver_id {
        spawn_backup_bu_email(
            &state,
            id,
            "—".to_string(),
            "—".to_string(),
            next_backup_reason.unwrap_or_else(|| "Điều chỉnh tài xế thay thế (BU)".to_string()),
        );
    }

    Ok(Json(json!({ "success": true, "dispatch_color_status": final_color_status })))
}

#[derive(Deserialize)]
pub struct DeleteTripQuery {
    pub scope: Option<String>, // single (default) | future_series
}

/// Deletes a single trip or an entire recurring future series starting from this trip.
pub async fn delete_trip(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Query(q): Query<DeleteTripQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let existing: Option<(Option<Uuid>, DateTime<Utc>, Option<Uuid>, String)> = sqlx::query_as(
        "SELECT recurrence_rule_id, scheduled_start, primary_passenger_id, status FROM dispatch_trips WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await?;

    let Some((rec_rule_id, sched_start, owner_pid, cur_status)) = existing else {
        return Err(AppError::NotFound("Trip not found".to_string()));
    };

    if auth.role == "PASSENGER" {
        if owner_pid != Some(auth.user_id) || cur_status != "SCHEDULED" {
            return Err(AppError::Forbidden(
                "Passengers can only delete their own scheduled trips".to_string(),
            ));
        }
    } else {
        auth.require_manager()?;
    }

    let deleted_count = if q.scope.as_deref() == Some("future_series") && rec_rule_id.is_some() {
        let res = sqlx::query(
            "DELETE FROM dispatch_trips WHERE recurrence_rule_id = $1 AND scheduled_start >= $2",
        )
        .bind(rec_rule_id)
        .bind(sched_start)
        .execute(&state.db)
        .await?;
        res.rows_affected()
    } else {
        let res = sqlx::query("DELETE FROM dispatch_trips WHERE id = $1")
            .bind(id)
            .execute(&state.db)
            .await?;
        res.rows_affected()
    };

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "DELETED",
        "trip_id": id,
        "deleted_count": deleted_count
    })));

    Ok(Json(json!({
        "success": true,
        "data": {
            "deleted_count": deleted_count
        }
    })))
}

/// Generates recurring future occurrences cloned from an existing trip (Google Calendar-style repeat).
pub async fn repeat_existing_trip(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(rec): Json<RecurrenceInput>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;

    let freq = rec.frequency.trim().to_uppercase();
    if freq == "NONE" || freq.is_empty() {
        return Ok(Json(json!({
            "success": true,
            "data": { "created_count": 0, "skipped_conflict_count": 0 }
        })));
    }

    let src = sqlx::query_as::<_, DispatchTripDto>(&format!(
        "{} WHERE t.id = $1",
        TRIP_SELECT_SQL
    ))
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Trip not found".to_string()))?;

    let ict = chrono::FixedOffset::east_opt(7 * 3600).unwrap();
    let duration = src.scheduled_end - src.scheduled_start;
    let start_local_date = src.scheduled_start.with_timezone(&ict).date_naive();
    let until = rec
        .until_date
        .unwrap_or_else(|| start_local_date + Duration::days(14));
    let skip_holidays = rec.skip_holidays.unwrap_or(true);
    let skip_conflicts = rec.skip_conflicts.unwrap_or(false);
    let default_wd = src
        .scheduled_start
        .with_timezone(&ict)
        .weekday()
        .number_from_monday() as i32;
    let days = rec.days_of_week.clone().unwrap_or_else(|| match freq.as_str() {
        "WEEKDAYS" => vec![1, 2, 3, 4, 5],
        "MON_SAT" => vec![1, 2, 3, 4, 5, 6],
        "WEEKLY" => vec![default_wd],
        _ => vec![1, 2, 3, 4, 5],
    });

    let rule_id: Uuid = match src.recurrence_rule_id {
        Some(existing_rule) => {
            let _ = sqlx::query(
                "UPDATE recurrence_rules SET frequency = $1, days_of_week = $2, until_date = $3, skip_holidays = $4 WHERE id = $5",
            )
            .bind(&freq)
            .bind(&days)
            .bind(until)
            .bind(skip_holidays)
            .bind(existing_rule)
            .execute(&state.db)
            .await;
            existing_rule
        }
        None => {
            let new_rule: Uuid = sqlx::query_scalar(
                r#"
                INSERT INTO recurrence_rules (frequency, days_of_week, until_date, skip_holidays, created_by)
                VALUES ($1, $2, $3, $4, $5)
                RETURNING id
                "#,
            )
            .bind(&freq)
            .bind(&days)
            .bind(until)
            .bind(skip_holidays)
            .bind(auth.user_id)
            .fetch_one(&state.db)
            .await?;

            sqlx::query("UPDATE dispatch_trips SET recurrence_rule_id = $1 WHERE id = $2")
                .bind(new_rule)
                .bind(id)
                .execute(&state.db)
                .await?;
            new_rule
        }
    };

    let holidays: Vec<NaiveDate> = if skip_holidays {
        sqlx::query_scalar("SELECT holiday_date FROM holidays")
            .fetch_all(&state.db)
            .await?
    } else {
        vec![]
    };

    // Start from the next calendar day after src.scheduled_start
    let mut cursor = src.scheduled_start + Duration::days(1);
    let mut safety = 0;
    let mut candidate_windows: Vec<(DateTime<Utc>, DateTime<Utc>)> = Vec::new();

    while cursor.with_timezone(&ict).date_naive() <= until && safety < 185 {
        safety += 1;
        let local_dt = cursor.with_timezone(&ict);
        let local_date = local_dt.date_naive();
        let iso_wd = local_dt.weekday().number_from_monday() as i32;
        let matches = match freq.as_str() {
            "DAILY" => true,
            "WEEKDAYS" => (1..=5).contains(&iso_wd),
            "MON_SAT" => (1..=6).contains(&iso_wd),
            "WEEKLY" | "CUSTOM" => days.contains(&iso_wd),
            _ => false,
        };
        if matches && !holidays.contains(&local_date) {
            candidate_windows.push((cursor, cursor + duration));
        }
        cursor += Duration::days(1);
    }

    let rep_ctx_str = format!(
        "{} {} {} {}",
        src.title,
        src.pickup_address,
        src.dropoff_address,
        src.guest_company.as_deref().unwrap_or("")
    );
    let rep_extra = AssignmentExtraCtx {
        is_hold: src.dispatch_color_status == "HOLD_ORANGE",
        required_language: src.required_language.as_deref(),
        required_equipment: src.required_equipment.as_deref(),
        client_text_context: Some(rep_ctx_str.as_str()),
    };

    let mut verified_windows: Vec<(DateTime<Utc>, DateTime<Utc>)> = Vec::new();
    let mut skipped_conflict_count: usize = 0;

    for (win_s, win_e) in candidate_windows {
        if let Some(reason) = validate_assignment_and_conflicts(
            &state.db,
            src.vehicle_id,
            src.driver_id,
            src.primary_passenger_id,
            src.guest_name.as_deref(),
            src.passenger_contact_phone.as_deref(),
            win_s,
            win_e,
            None,
            rep_extra,
        )
        .await?
        {
            if skip_conflicts {
                skipped_conflict_count += 1;
                continue;
            }
            return Err(AppError::conflict_i18n(reason.vi, reason.en, reason.ja));
        }
        verified_windows.push((win_s, win_e));
    }

    let mut created_ids: Vec<Uuid> = Vec::new();
    for (win_s, win_e) in verified_windows {
        let code = format!(
            "TRP-{}",
            &Uuid::new_v4().to_string().replace('-', "")[..8].to_uppercase()
        );
        let new_id: Uuid = sqlx::query_scalar(
            r#"
            INSERT INTO dispatch_trips (
                trip_code, booking_code, company_id, recurrence_rule_id,
                vehicle_id, driver_id, primary_passenger_id, passenger_contact_phone,
                is_backup_vehicle, trip_category, title, scheduled_start, scheduled_end,
                pickup_address, pickup_lat, pickup_lng, dropoff_address, dropoff_lat, dropoff_lng,
                estimated_km, guest_name, guest_company, guest_phone, flight_code, welcome_sign_text,
                status, dispatch_color_status, customer_notified, customer_notified_at,
                payment_mode, cash_collect_vnd, required_language, required_equipment, itinerary_stops,
                color_tag, notes, created_by
            )
            VALUES (
                $1, $2, $3, $4,
                $5, $6, $7, $8,
                $9, $10, $11, $12, $13,
                $14, $15, $16, $17, $18, $19,
                $20, $21, $22, $23, $24, $25,
                'SCHEDULED', $26, $27, CASE WHEN $27 THEN NOW() ELSE NULL END,
                $28, $29, $30, $31, $32,
                $33, $34, $35
            )
            RETURNING id
            "#,
        )
        .bind(&code)
        .bind(&src.booking_code)
        .bind(src.company_id)
        .bind(rule_id)
        .bind(src.vehicle_id)
        .bind(src.driver_id)
        .bind(src.primary_passenger_id)
        .bind(&src.passenger_contact_phone)
        .bind(src.is_backup_vehicle)
        .bind(&src.trip_category)
        .bind(&src.title)
        .bind(win_s)
        .bind(win_e)
        .bind(&src.pickup_address)
        .bind(src.pickup_lat)
        .bind(src.pickup_lng)
        .bind(&src.dropoff_address)
        .bind(src.dropoff_lat)
        .bind(src.dropoff_lng)
        .bind(src.estimated_km)
        .bind(&src.guest_name)
        .bind(&src.guest_company)
        .bind(&src.guest_phone)
        .bind(&src.flight_code)
        .bind(&src.welcome_sign_text)
        .bind(&src.dispatch_color_status)
        .bind(src.customer_notified)
        .bind(&src.payment_mode)
        .bind(src.cash_collect_vnd)
        .bind(&src.required_language)
        .bind(&src.required_equipment)
        .bind(&src.itinerary_stops)
        .bind(&src.color_tag)
        .bind(&src.notes)
        .bind(auth.user_id)
        .fetch_one(&state.db)
        .await?;
        created_ids.push(new_id);
    }

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "REPEATED",
        "source_trip_id": id,
        "created_count": created_ids.len()
    })));

    Ok(Json(json!({
        "success": true,
        "data": {
            "created_count": created_ids.len(),
            "skipped_conflict_count": skipped_conflict_count,
            "trip_ids": created_ids
        }
    })))
}

#[derive(Deserialize)]
pub struct SwapBackupReq {
    pub backup_vehicle_id: Uuid,
    pub backup_driver_id: Option<Uuid>,
    pub reason: String,
    pub notify_customer_now: Option<bool>,
}

/// 1-Click Backup (`BU`) Vehicle & Driver Swap + Auto Customer Notification `(m)`.
pub async fn swap_backup(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(trip_id): Path<Uuid>,
    Json(req): Json<SwapBackupReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;

    let trip: (
        Option<Uuid>,
        Option<Uuid>,
        Option<Uuid>,
        DateTime<Utc>,
        DateTime<Utc>,
        String,
        String,
        String,
        Option<Uuid>,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
    ) = sqlx::query_as(
        r#"
        SELECT vehicle_id, driver_id, company_id, scheduled_start, scheduled_end, title,
               pickup_address, dropoff_address, primary_passenger_id,
               passenger_contact_phone, guest_phone, guest_company,
               required_language, required_equipment
        FROM dispatch_trips
        WHERE id = $1
        "#,
    )
    .bind(trip_id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Trip not found".to_string()))?;

    if trip.0 == Some(req.backup_vehicle_id) {
        return Err(AppError::bad_request_i18n(
            "Xe dự phòng (BU) phải khác với xe đang được phân công hiện tại",
            "Backup vehicle (BU) must be different from the currently assigned vehicle",
            "予備車両（BU）には現在割り当て中の車両とは別の車両を選択してください",
        ));
    }

    let backup_drv = if req.backup_driver_id.is_some() {
        req.backup_driver_id
    } else {
        sqlx::query_scalar("SELECT fixed_driver_id FROM vehicles WHERE id = $1")
            .bind(req.backup_vehicle_id)
            .fetch_optional(&state.db)
            .await?
            .flatten()
            .or(trip.1)
    };

    let swap_ctx_str = format!(
        "{} {} {} {}",
        trip.5,
        trip.6,
        trip.7,
        trip.11.as_deref().unwrap_or("")
    );

    if let Some(conflict) = validate_assignment_and_conflicts(
        &state.db,
        Some(req.backup_vehicle_id),
        backup_drv,
        None,
        None,
        None,
        trip.3,
        trip.4,
        Some(trip_id),
        AssignmentExtraCtx {
            is_hold: false,
            required_language: trip.12.as_deref(),
            required_equipment: trip.13.as_deref(),
            client_text_context: Some(swap_ctx_str.as_str()),
        },
    )
    .await?
    {
        return Err(AppError::conflict_i18n(
            conflict.vi,
            conflict.en,
            conflict.ja,
        ));
    }

    let new_plate: String =
        sqlx::query_scalar("SELECT plate_number FROM vehicles WHERE id = $1")
            .bind(req.backup_vehicle_id)
            .fetch_one(&state.db)
            .await?;

    let notify_now = req.notify_customer_now.unwrap_or(true);
    let has_contact = trip.8.is_some()
        || trip.9.as_deref().map(|s| !s.trim().is_empty()).unwrap_or(false)
        || trip.10.as_deref().map(|s| !s.trim().is_empty()).unwrap_or(false);
    let (next_color_status, next_color_hex) = evaluate_dispatch_color(
        false,
        Some(req.backup_vehicle_id),
        backup_drv,
        &trip.6,
        has_contact,
    );

    sqlx::query(
        r#"
        UPDATE dispatch_trips
        SET replaced_vehicle_id = COALESCE(replaced_vehicle_id, vehicle_id),
            replaced_driver_id = CASE WHEN $2::uuid IS NOT NULL AND $2 <> driver_id THEN COALESCE(replaced_driver_id, driver_id) ELSE replaced_driver_id END,
            vehicle_id = $1,
            driver_id = COALESCE($2, driver_id),
            is_backup_vehicle = TRUE,
            is_backup_driver = ($2 IS NOT NULL AND $2 <> driver_id),
            backup_reason = $3,
            customer_notified = CASE WHEN $4 THEN TRUE ELSE customer_notified END,
            customer_notified_at = CASE WHEN $4 THEN NOW() ELSE customer_notified_at END,
            dispatch_color_status = $6,
            color_tag = $7
        WHERE id = $5
        "#,
    )
    .bind(req.backup_vehicle_id)
    .bind(backup_drv)
    .bind(req.reason.trim())
    .bind(notify_now)
    .bind(trip_id)
    .bind(next_color_status)
    .bind(next_color_hex)
    .execute(&state.db)
    .await?;

    ensure_trip_chat_room_members(
        &state.db,
        trip.2,
        trip_id,
        Some(req.backup_vehicle_id),
        backup_drv,
        trip.8,
        &trip.5,
        "BU",
        auth.user_id,
    )
    .await;

    let alert_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO alerts (
            company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
            title_vi, title_en, title_ja,
            message_vi, message_en, message_ja
        )
        VALUES ($1, $2, $3, $4, 'BACKUP_SWAPPED', 'INFO', $5, $6, $7, $8, $9, $10)
        RETURNING id
        "#,
    )
    .bind(trip.2)
    .bind(req.backup_vehicle_id)
    .bind(backup_drv)
    .bind(trip_id)
    .bind(format!("Đã đổi sang Xe dự phòng (BU) {} (m)", new_plate))
    .bind(format!("Swapped to Backup Vehicle (BU) {} (m)", new_plate))
    .bind(format!("予備車両（BU）{} へ変更・連絡済 (m)", new_plate))
    .bind(format!("Chuyến '{}' chuyển sang xe dự phòng {}. Lý do: {}", trip.5, new_plate, req.reason))
    .bind(format!("Trip '{}' moved to backup vehicle {}. Reason: {}", trip.5, new_plate, req.reason))
    .bind(format!("「{}」は予備車両 {} へ変更されました。理由：{}", trip.5, new_plate, req.reason))
    .fetch_one(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::AlertTriggered(json!({
        "alert_id": alert_id,
        "alert_type": "BACKUP_SWAPPED",
        "plate": new_plate
    })));
    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "BACKUP_SWAPPED",
        "trip_id": trip_id
    })));

    let mut recips = Vec::new();
    if let Some(d) = backup_drv {
        recips.push(d);
    }
    if let Some(old_d) = trip.1 {
        recips.push(old_d);
    }
    if let Some(p) = trip.8 {
        recips.push(p);
    }
    notifier::notify_users(
        &state,
        recips,
        NotificationPayload {
            company_id: trip.2,
            sender_user_id: Some(auth.user_id),
            sender_role: Some(auth.role.clone()),
            category: "DISPATCH".to_string(),
            severity: "WARNING".to_string(),
            title_vi: format!("🔄 Đổi xe dự phòng {} (BU)", new_plate),
            title_en: format!("🔄 Swapped to Backup Vehicle {} (BU)", new_plate),
            title_ja: format!("🔄 予備車両 {}（BU）に変更", new_plate),
            body_vi: format!("Chuyến '{}' chuyển sang xe {}. Lý do: {}", trip.5, new_plate, req.reason),
            body_en: format!("Trip '{}' moved to vehicle {}. Reason: {}", trip.5, new_plate, req.reason),
            body_ja: format!("「{}」は車両 {} に変更されました。理由：{}", trip.5, new_plate, req.reason),
            entity_type: Some("dispatch_trip".to_string()),
            entity_id: Some(trip_id),
            action_url: Some("/dispatch".to_string()),
            meta_json: json!({ "trip_id": trip_id, "plate": new_plate }),
            exclude_sender: true,
        },
    )
    .await;

    let old_driver_name: String = if let Some(od) = trip.1 {
        sqlx::query_scalar::<_, String>("SELECT full_name FROM users WHERE id = $1")
            .bind(od)
            .fetch_optional(&state.db)
            .await
            .ok()
            .flatten()
            .unwrap_or_else(|| "—".to_string())
    } else {
        "—".to_string()
    };
    let old_plate: String = if let Some(ov) = trip.0 {
        sqlx::query_scalar::<_, String>("SELECT plate_number FROM vehicles WHERE id = $1")
            .bind(ov)
            .fetch_optional(&state.db)
            .await
            .ok()
            .flatten()
            .unwrap_or_else(|| "—".to_string())
    } else {
        "—".to_string()
    };

    if notify_now {
        spawn_backup_bu_email(
            &state,
            trip_id,
            old_driver_name,
            old_plate,
            req.reason.trim().to_string(),
        );
    }

    Ok(Json(json!({
        "success": true,
        "backup_plate": new_plate,
        "customer_notified": notify_now
    })))
}

/// Replaces typing manual `(m)` in Excel: notifies passenger & stamps `customer_notified = TRUE`!
pub async fn notify_customer_m(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(trip_id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;

    sqlx::query(
        r#"
        UPDATE dispatch_trips
        SET customer_notified = TRUE,
            customer_notified_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(trip_id)
    .execute(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "CUSTOMER_NOTIFIED_M",
        "trip_id": trip_id
    })));

    if let Ok(Some((cid, drv_id, pax_id, title, sched_start, plate, drv_name))) = sqlx::query_as::<
        _,
        (
            Option<Uuid>,
            Option<Uuid>,
            Option<Uuid>,
            String,
            DateTime<Utc>,
            Option<String>,
            Option<String>,
        ),
    >(
        r#"
        SELECT t.company_id, t.driver_id, t.primary_passenger_id, t.title, t.scheduled_start,
               v.plate_number, u.full_name
        FROM dispatch_trips t
        LEFT JOIN vehicles v ON v.id = t.vehicle_id
        LEFT JOIN users u ON u.id = t.driver_id
        WHERE t.id = $1
        "#,
    )
    .bind(trip_id)
    .fetch_optional(&state.db)
    .await
    {
        let mut recips = Vec::new();
        if let Some(p) = pax_id {
            recips.push(p);
        }
        if let Some(d) = drv_id {
            recips.push(d);
        }
        let start_lbl = sched_start.format("%d/%m %H:%M").to_string();
        let plate_lbl = plate.as_deref().unwrap_or("—");
        let drv_lbl = drv_name.as_deref().unwrap_or("—");
        notifier::notify_users(
            &state,
            recips,
            NotificationPayload {
                company_id: cid,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "DISPATCH".to_string(),
                severity: "SUCCESS".to_string(),
                title_vi: format!("✉️ Xác nhận lịch xe: {}", title),
                title_en: format!("✉️ Trip Confirmed: {}", title),
                title_ja: format!("✉️ 配車確定通知: {}", title),
                body_vi: format!("Điều phối báo khách chuyến '{}' lúc {} • Xe {} • TX {}.", title, start_lbl, plate_lbl, drv_lbl),
                body_en: format!("Dispatch confirmed '{}' at {} • Vehicle {} • Driver {}.", title, start_lbl, plate_lbl, drv_lbl),
                body_ja: format!("配車確定：「{}」{} 出発 • 車両 {} • 運転手 {}。", title, start_lbl, plate_lbl, drv_lbl),
                entity_type: Some("dispatch_trip".to_string()),
                entity_id: Some(trip_id),
                action_url: Some("/dispatch".to_string()),
                meta_json: json!({ "trip_id": trip_id, "notified_m": true }),
                exclude_sender: true,
            },
        )
        .await;
    }

    spawn_dispatch_m_email(&state, trip_id);

    Ok(Json(json!({
        "success": true,
        "customer_notified": true
    })))
}

// ============================================================================
// Resource Blocks: REPAIR, REGISTRY, ENGINE_WARMUP (Nổ máy), DRIVER_LEAVE, CUSTOMER_NOT_USING
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct ResourceBlockDto {
    pub id: Uuid,
    pub vehicle_id: Option<Uuid>,
    pub vehicle_plate: Option<String>,
    pub driver_id: Option<Uuid>,
    pub driver_name: Option<String>,
    pub block_type: String,
    pub start_time: DateTime<Utc>,
    pub end_time: DateTime<Utc>,
    pub title: String,
    pub note: Option<String>,
}

#[derive(Deserialize)]
pub struct BlockQuery {
    pub from: Option<DateTime<Utc>>,
    pub to: Option<DateTime<Utc>>,
}

pub async fn list_resource_blocks(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(q): Query<BlockQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let from = q.from.unwrap_or_else(|| Utc::now() - Duration::days(15));
    let to = q.to.unwrap_or_else(|| Utc::now() + Duration::days(35));

    let rows = sqlx::query_as::<_, ResourceBlockDto>(
        r#"
        SELECT
            rb.id, rb.vehicle_id, v.plate_number AS vehicle_plate,
            rb.driver_id, u.full_name AS driver_name,
            rb.block_type, rb.start_time, rb.end_time, rb.title, rb.note
        FROM resource_blocks rb
        LEFT JOIN vehicles v ON v.id = rb.vehicle_id
        LEFT JOIN users u ON u.id = rb.driver_id
        WHERE rb.end_time >= $1 AND rb.start_time <= $2
        ORDER BY rb.start_time ASC
        "#,
    )
    .bind(from)
    .bind(to)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize)]
pub struct CreateResourceBlockReq {
    pub vehicle_id: Option<Uuid>,
    pub driver_id: Option<Uuid>,
    pub block_type: String, // REPAIR | REGISTRY | CLEAN_REPAINT | ENGINE_WARMUP | DRIVER_LEAVE | CUSTOMER_NOT_USING
    pub start_time: DateTime<Utc>,
    pub end_time: DateTime<Utc>,
    pub title: String,
    pub note: Option<String>,
}

pub async fn create_resource_block(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateResourceBlockReq>,
) -> AppResult<Json<serde_json::Value>> {
    let btype = req.block_type.trim().to_uppercase();
    if !matches!(
        btype.as_str(),
        "REPAIR" | "REGISTRY" | "CLEAN_REPAINT" | "ENGINE_WARMUP" | "DRIVER_LEAVE" | "CUSTOMER_NOT_USING"
    ) {
        return Err(AppError::BadRequest("Invalid resource block_type".to_string()));
    }

    if req.end_time <= req.start_time {
        return Err(AppError::bad_request_i18n(
            "Thời gian kết thúc khóa tài nguyên phải lớn hơn thời gian bắt đầu",
            "Resource block end time must be after start time",
            "ブロック終了日時は開始日時より後に設定してください",
        ));
    }

    if btype == "DRIVER_LEAVE" {
        if req.driver_id.is_none() {
            return Err(AppError::bad_request_i18n(
                "Vui lòng chọn Lái xe đăng ký nghỉ phép",
                "Please select a Driver for DRIVER_LEAVE block",
                "休暇登録する運転手を選択してください",
            ));
        }
    } else if req.vehicle_id.is_none() {
        return Err(AppError::bad_request_i18n(
            "Vui lòng chọn Xe áp dụng trạng thái tài nguyên",
            "Please select a Vehicle for this resource block",
            "対象車両を選択してください",
        ));
    }

    // Allow PASSENGER to report `CUSTOMER_NOT_USING` ("Khách tháng báo không dùng xe") directly from Customer App!
    if auth.role == "PASSENGER" && btype != "CUSTOMER_NOT_USING" {
        return Err(AppError::Forbidden(
            "Passengers can only submit CUSTOMER_NOT_USING schedules".to_string(),
        ));
    }

    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO resource_blocks (vehicle_id, driver_id, block_type, start_time, end_time, title, note, created_by)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        RETURNING id
        "#,
    )
    .bind(req.vehicle_id)
    .bind(req.driver_id)
    .bind(&btype)
    .bind(req.start_time)
    .bind(req.end_time)
    .bind(req.title.trim())
    .bind(&req.note)
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    // Check if any already-scheduled trips overlap this maintenance/leave block so Dispatcher gets warned to swap BU!
    let affected_trip_codes: Vec<String> = if matches!(btype.as_str(), "REPAIR" | "REGISTRY" | "CLEAN_REPAINT") {
        sqlx::query_scalar(
            r#"
            SELECT COALESCE(booking_code, trip_code)
            FROM dispatch_trips
            WHERE vehicle_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND scheduled_start < $3
              AND scheduled_end > $2
            ORDER BY scheduled_start ASC
            "#,
        )
        .bind(req.vehicle_id)
        .bind(req.start_time)
        .bind(req.end_time)
        .fetch_all(&state.db)
        .await?
    } else if btype == "DRIVER_LEAVE" {
        sqlx::query_scalar(
            r#"
            SELECT COALESCE(booking_code, trip_code)
            FROM dispatch_trips
            WHERE driver_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND scheduled_start < $3
              AND scheduled_end > $2
            ORDER BY scheduled_start ASC
            "#,
        )
        .bind(req.driver_id)
        .bind(req.start_time)
        .bind(req.end_time)
        .fetch_all(&state.db)
        .await?
    } else {
        Vec::new()
    };

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "BLOCK_CREATED",
        "block_id": id,
        "block_type": btype,
        "affected_trips_count": affected_trip_codes.len()
    })));

    if btype == "CUSTOMER_NOT_USING" {
        let mut explicit = Vec::new();
        if let Some(vid) = req.vehicle_id {
            if let Ok(Some(drv)) = sqlx::query_scalar::<_, Option<Uuid>>(
                "SELECT fixed_driver_id FROM vehicles WHERE id = $1",
            )
            .bind(vid)
            .fetch_optional(&state.db)
            .await
            {
                if let Some(d) = drv {
                    explicit.push(d);
                }
            }
        }
        notifier::notify_users_and_managers(
            &state,
            explicit,
            auth.company_id,
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "CUSTOMER_REQUEST".to_string(),
                severity: "INFO".to_string(),
                title_vi: format!("🔓 Khách báo không dùng xe: {}", req.title.trim()),
                title_en: format!("🔓 Vehicle Released by Customer: {}", req.title.trim()),
                title_ja: format!("🔓 顧客の車両不使用通知: {}", req.title.trim()),
                body_vi: format!("Khung giờ {} → {} đã mở trống để điều phối dùng ghép chuyến.", req.start_time.format("%d/%m %H:%M"), req.end_time.format("%H:%M")),
                body_en: format!("Slot {} → {} is now released for dispatch.", req.start_time.format("%d/%m %H:%M"), req.end_time.format("%H:%M")),
                body_ja: format!("時間帯 {} → {} が解放され、共用配車が可能になりました。", req.start_time.format("%d/%m %H:%M"), req.end_time.format("%H:%M")),
                entity_type: Some("resource_block".to_string()),
                entity_id: Some(id),
                action_url: Some("/dispatch".to_string()),
                meta_json: json!({ "block_id": id, "block_type": btype }),
                exclude_sender: true,
            },
        )
        .await;
    } else if !affected_trip_codes.is_empty() {
        notifier::notify_managers(
            &state,
            auth.company_id,
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "DISPATCH".to_string(),
                severity: "WARNING".to_string(),
                title_vi: format!("⚠️ Lịch khóa '{}' trùng {} chuyến!", req.title.trim(), affected_trip_codes.len()),
                title_en: format!("⚠️ Block '{}' overlaps {} trips!", req.title.trim(), affected_trip_codes.len()),
                title_ja: format!("⚠️ 「{}」が {} 件の配車と重複！", req.title.trim(), affected_trip_codes.len()),
                body_vi: format!("Các mã chuyến cần đổi BU: {}", affected_trip_codes.join(", ")),
                body_en: format!("Affected trips needing backup swap: {}", affected_trip_codes.join(", ")),
                body_ja: format!("予備車調整が必要な配車: {}", affected_trip_codes.join(", ")),
                entity_type: Some("resource_block".to_string()),
                entity_id: Some(id),
                action_url: Some("/dispatch".to_string()),
                meta_json: json!({ "block_id": id, "affected": affected_trip_codes }),
                exclude_sender: false,
            },
        )
        .await;
    }

    Ok(Json(json!({
        "success": true,
        "data": {
            "id": id,
            "affected_trips_count": affected_trip_codes.len(),
            "affected_trip_codes": affected_trip_codes
        }
    })))
}

pub async fn delete_resource_block(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;

    sqlx::query("DELETE FROM resource_blocks WHERE id = $1")
        .bind(id)
        .execute(&state.db)
        .await?;
    Ok(Json(json!({ "success": true })))
}

#[derive(Deserialize)]
pub struct SharedSlotsQuery {
    pub vehicle_id: Option<Uuid>,
    pub date: Option<NaiveDate>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct SharedMemberDto {
    pub user_id: Uuid,
    pub full_name: String,
    pub phone: Option<String>,
    pub job_title: Option<String>,
}

pub async fn get_shared_vehicle_slots(
    State(state): State<AppState>,
    auth: AuthUser,
    Query(q): Query<SharedSlotsQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let target_date = q.date.unwrap_or_else(|| Utc::now().date_naive());

    let vid = match q.vehicle_id {
        Some(v) => v,
        None => {
            let from_profile: Option<Uuid> = sqlx::query_scalar(
                "SELECT dedicated_vehicle_id FROM passenger_profiles WHERE user_id = $1",
            )
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?
            .flatten();

            match from_profile {
                Some(v) => v,
                None => sqlx::query_scalar(
                    "SELECT id FROM vehicles WHERE vehicle_category = 'POOL' ORDER BY code ASC LIMIT 1",
                )
                .fetch_one(&state.db)
                .await?,
            }
        }
    };

    let sql = format!(
        r#"
        {}
        WHERE t.vehicle_id = $1
          AND t.scheduled_start::date = $2
          AND t.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
        ORDER BY t.scheduled_start ASC
        "#,
        TRIP_SELECT_SQL
    );

    let booked_slots = sqlx::query_as::<_, DispatchTripDto>(&sql)
        .bind(vid)
        .bind(target_date)
        .fetch_all(&state.db)
        .await?;

    let members = sqlx::query_as::<_, SharedMemberDto>(
        r#"
        SELECT u.id AS user_id, u.full_name, u.phone, pp.job_title
        FROM vehicle_shared_members vsm
        INNER JOIN users u ON u.id = vsm.user_id
        LEFT JOIN passenger_profiles pp ON pp.user_id = u.id
        WHERE vsm.vehicle_id = $1
        ORDER BY u.full_name ASC
        "#,
    )
    .bind(vid)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "vehicle_id": vid,
            "date": target_date,
            "shared_members": members,
            "booked_slots": booked_slots
        }
    })))
}

// ============================================================================
// Smart Dispatch Recommendations, Conflict Pre-Check & Sequential Free-Slot Engine
// ============================================================================
#[derive(Deserialize)]
pub struct RecommendQuery {
    pub start: DateTime<Utc>,
    pub end: DateTime<Utc>,
    pub min_seats: Option<i32>,
    pub branch: Option<String>,
    pub required_lang: Option<String>,
    pub required_equipment: Option<String>,
    pub client_context: Option<String>,
    pub is_hold: Option<bool>,
    pub exclude_trip_id: Option<Uuid>,
    pub selected_vehicle_id: Option<Uuid>,
    pub selected_driver_id: Option<Uuid>,
    pub selected_passenger_id: Option<Uuid>,
    pub guest_name: Option<String>,
    pub passenger_phone: Option<String>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct RecommendedVehicleDto {
    pub id: Uuid,
    pub code: String,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub vehicle_category: String,
    pub seat_capacity: i32,
    pub branch_code: String,
    pub equipments: Vec<String>,
    pub fixed_driver_id: Option<Uuid>,
    pub fixed_driver_name: Option<String>,
    pub fixed_driver_license: Option<String>,
    pub fixed_driver_available: bool,
    pub released_by_customer: bool,
    pub today_trips_count: i64,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct RecommendedDriverDto {
    pub user_id: Uuid,
    pub employee_code: String,
    pub full_name: String,
    pub phone: Option<String>,
    pub driver_type: String,
    pub branch_code: String,
    pub license_class: String,
    pub safety_score: i32,
    pub spoken_languages: Vec<String>,
    pub fixed_vehicle_id: Option<Uuid>,
    pub fixed_vehicle_plate: Option<String>,
    pub lang_matched: bool,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct VehicleDayBusyItem {
    pub kind: String, // TRIP | BLOCK
    pub label: String,
    pub start_time: DateTime<Utc>,
    pub end_time: DateTime<Utc>,
    pub color_status: String,
}

pub async fn get_dispatch_recommendations(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(q): Query<RecommendQuery>,
) -> AppResult<Json<serde_json::Value>> {
    if q.end <= q.start {
        return Ok(Json(json!({
            "success": true,
            "data": {
                "conflict_check": {
                    "ok": false,
                    "vi": "Giờ kết thúc phải sau giờ bắt đầu",
                    "en": "End time must be after start time",
                    "ja": "終了時刻は開始時刻より後に設定してください"
                },
                "available_vehicles": [],
                "available_drivers": [],
                "vehicle_day_slots": [],
                "suggested_free_slots": []
            }
        })));
    }

    // 1. Pre-check conflicts if vehicle, driver, or customer/passenger is selected
    let conflict_check = match validate_assignment_and_conflicts(
        &state.db,
        q.selected_vehicle_id,
        q.selected_driver_id,
        q.selected_passenger_id,
        q.guest_name.as_deref(),
        q.passenger_phone.as_deref(),
        q.start,
        q.end,
        q.exclude_trip_id,
        AssignmentExtraCtx {
            is_hold: q.is_hold.unwrap_or(false),
            required_language: q.required_lang.as_deref(),
            required_equipment: q.required_equipment.as_deref(),
            client_text_context: q.client_context.as_deref(),
        },
    )
    .await
    {
        Ok(None) => json!({ "ok": true }),
        Ok(Some(c)) => json!({
            "ok": false,
            "vi": c.vi,
            "en": c.en,
            "ja": c.ja
        }),
        Err(AppError::Localized { vi, en, ja, .. }) => json!({
            "ok": false,
            "vi": vi,
            "en": en,
            "ja": ja
        }),
        Err(e) => return Err(e),
    };

    let min_seats = q.min_seats.unwrap_or(4);
    let branch = q.branch.as_deref().filter(|s| !s.trim().is_empty());

    // Determine effective seat requirement for driver license filtering
    let mut effective_seats = min_seats;
    if let Some(vid) = q.selected_vehicle_id {
        if let Some(vs) = sqlx::query_scalar::<_, i32>("SELECT seat_capacity FROM vehicles WHERE id = $1")
            .bind(vid)
            .fetch_optional(&state.db)
            .await?
        {
            if vs > effective_seats {
                effective_seats = vs;
            }
        }
    }

    // 2. Query top available vehicles in [q.start, q.end]
    let available_vehicles = sqlx::query_as::<_, RecommendedVehicleDto>(
        r#"
        SELECT
            v.id, v.code, v.plate_number, v.brand, v.model,
            v.vehicle_category, v.seat_capacity, v.branch_code, v.equipments,
            v.fixed_driver_id,
            du.full_name AS fixed_driver_name,
            dp.license_class AS fixed_driver_license,
            CASE
                WHEN v.fixed_driver_id IS NULL THEN FALSE
                WHEN EXISTS (
                    SELECT 1 FROM dispatch_trips dt
                    WHERE dt.driver_id = v.fixed_driver_id
                      AND dt.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                      AND ($3::uuid IS NULL OR dt.id <> $3)
                      AND dt.scheduled_start < $2 AND dt.scheduled_end > $1
                ) THEN FALSE
                WHEN EXISTS (
                    SELECT 1 FROM resource_blocks rb
                    WHERE rb.driver_id = v.fixed_driver_id
                      AND rb.block_type = 'DRIVER_LEAVE'
                      AND rb.start_time < $2 AND rb.end_time > $1
                ) THEN FALSE
                ELSE TRUE
            END AS fixed_driver_available,
            EXISTS (
                SELECT 1 FROM resource_blocks rb
                WHERE rb.vehicle_id = v.id
                  AND rb.block_type = 'CUSTOMER_NOT_USING'
                  AND rb.start_time <= $1 AND rb.end_time >= $2
            ) AS released_by_customer,
            (
                SELECT COUNT(*) FROM dispatch_trips dt2
                WHERE dt2.vehicle_id = v.id
                  AND dt2.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                  AND dt2.scheduled_start::date = $1::date
            ) AS today_trips_count
        FROM vehicles v
        LEFT JOIN users du ON du.id = v.fixed_driver_id
        LEFT JOIN driver_profiles dp ON dp.user_id = v.fixed_driver_id
        WHERE v.status NOT IN ('MAINTENANCE', 'INACTIVE')
          AND (v.inspection_expiry IS NULL OR v.inspection_expiry >= ($1 AT TIME ZONE 'Asia/Ho_Chi_Minh')::date)
          AND v.seat_capacity >= $4
          AND ($5::text IS NULL OR v.branch_code = $5)
          AND NOT EXISTS (
              SELECT 1 FROM dispatch_trips dt
              WHERE dt.vehicle_id = v.id
                AND dt.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                AND ($3::uuid IS NULL OR dt.id <> $3)
                AND dt.scheduled_start < $2 AND dt.scheduled_end > $1
          )
          AND NOT EXISTS (
              SELECT 1 FROM resource_blocks rb
              WHERE rb.vehicle_id = v.id
                AND rb.block_type IN ('REPAIR', 'REGISTRY', 'CLEAN_REPAINT')
                AND rb.start_time < $2 AND rb.end_time > $1
          )
        ORDER BY
            released_by_customer DESC,
            CASE v.vehicle_category
                WHEN 'POOL' THEN 1
                WHEN 'BACKUP' THEN 2
                ELSE 3
            END ASC,
            v.seat_capacity ASC,
            today_trips_count ASC,
            v.code ASC
        LIMIT 8
        "#,
    )
    .bind(q.start)
    .bind(q.end)
    .bind(q.exclude_trip_id)
    .bind(min_seats)
    .bind(branch)
    .fetch_all(&state.db)
    .await?;

    let req_lang = q
        .required_lang
        .as_deref()
        .map(|s| s.trim().to_lowercase())
        .filter(|s| !s.is_empty());

    // 3. Query top available & license-compatible drivers in [q.start, q.end]
    let available_drivers = sqlx::query_as::<_, RecommendedDriverDto>(
        r#"
        SELECT
            u.id AS user_id,
            dp.employee_code,
            u.full_name,
            u.phone,
            dp.driver_type,
            dp.branch_code,
            dp.license_class,
            dp.safety_score,
            dp.spoken_languages,
            fv.id AS fixed_vehicle_id,
            fv.plate_number AS fixed_vehicle_plate,
            CASE
                WHEN $6::text IS NOT NULL AND $6 = ANY(dp.spoken_languages) THEN TRUE
                ELSE FALSE
            END AS lang_matched
        FROM driver_profiles dp
        INNER JOIN users u ON u.id = dp.user_id
        LEFT JOIN vehicles fv ON fv.fixed_driver_id = u.id
        WHERE u.is_active = TRUE
          AND dp.license_expiry >= ($1 AT TIME ZONE 'Asia/Ho_Chi_Minh')::date
          AND ($5::text IS NULL OR dp.branch_code = $5)
          AND (
              $4 <= 9
              OR ($4 <= 30 AND UPPER(dp.license_class) IN ('D', 'D2', 'E'))
              OR UPPER(dp.license_class) = 'E'
          )
          AND ($6::text IS NULL OR $6 = ANY(dp.spoken_languages))
          AND NOT EXISTS (
              SELECT 1 FROM dispatch_trips dt
              WHERE dt.driver_id = u.id
                AND dt.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                AND ($3::uuid IS NULL OR dt.id <> $3)
                AND dt.scheduled_start < $2 AND dt.scheduled_end > $1
          )
          AND NOT EXISTS (
              SELECT 1 FROM resource_blocks rb
              WHERE rb.driver_id = u.id
                AND rb.block_type = 'DRIVER_LEAVE'
                AND rb.start_time < $2 AND rb.end_time > $1
          )
        ORDER BY
            lang_matched DESC,
            CASE dp.driver_type WHEN 'SPARE_DRIVER' THEN 1 ELSE 2 END ASC,
            dp.safety_score DESC,
            dp.employee_code ASC
        LIMIT 8
        "#,
    )
    .bind(q.start)
    .bind(q.end)
    .bind(q.exclude_trip_id)
    .bind(effective_seats)
    .bind(branch)
    .bind(req_lang)
    .fetch_all(&state.db)
    .await?;

    // 4. If a vehicle is selected, return its day busy schedule + 1-click sequential free slots (07:00..20:00 ICT)
    let mut vehicle_day_slots: Vec<VehicleDayBusyItem> = Vec::new();
    let mut suggested_free_slots: Vec<serde_json::Value> = Vec::new();

    if let Some(vid) = q.selected_vehicle_id {
        let ict = chrono::FixedOffset::east_opt(7 * 3600).unwrap();
        let local_date = q.start.with_timezone(&ict).date_naive();
        let day_start_ict = local_date
            .and_hms_opt(0, 0, 0)
            .unwrap()
            .and_local_timezone(ict)
            .unwrap()
            .with_timezone(&Utc);
        let day_end_ict = local_date
            .and_hms_opt(23, 59, 59)
            .unwrap()
            .and_local_timezone(ict)
            .unwrap()
            .with_timezone(&Utc);

        vehicle_day_slots = sqlx::query_as::<_, VehicleDayBusyItem>(
            r#"
            SELECT
                'TRIP'::text AS kind,
                (COALESCE('[' || booking_code || '] ', '') || title) AS label,
                scheduled_start AS start_time,
                scheduled_end AS end_time,
                dispatch_color_status AS color_status
            FROM dispatch_trips
            WHERE vehicle_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
              AND ($4::uuid IS NULL OR id <> $4)
              AND scheduled_end > $2 AND scheduled_start < $3
            UNION ALL
            SELECT
                'BLOCK'::text AS kind,
                ('[' || block_type || '] ' || title) AS label,
                start_time,
                end_time,
                block_type AS color_status
            FROM resource_blocks
            WHERE vehicle_id = $1
              AND block_type <> 'CUSTOMER_NOT_USING'
              AND end_time > $2 AND start_time < $3
            ORDER BY start_time ASC
            "#,
        )
        .bind(vid)
        .bind(day_start_ict)
        .bind(day_end_ict)
        .bind(q.exclude_trip_id)
        .fetch_all(&state.db)
        .await?;

        // Compute clean 1-hour free sequential slots from 07:00 to 19:00 ICT
        for h in 7..19 {
            let slot_s = local_date
                .and_hms_opt(h, 0, 0)
                .unwrap()
                .and_local_timezone(ict)
                .unwrap()
                .with_timezone(&Utc);
            let slot_e = slot_s + Duration::hours(1);
            let overlaps = vehicle_day_slots
                .iter()
                .any(|b| b.start_time < slot_e && b.end_time > slot_s);
            if !overlaps && suggested_free_slots.len() < 8 {
                suggested_free_slots.push(json!({
                    "label": format!("{:02}:00 → {:02}:00", h, h + 1),
                    "start_local": format!("{}T{:02}:00", local_date, h),
                    "end_local": format!("{}T{:02}:00", local_date, h + 1),
                }));
            }
        }
    }

    Ok(Json(json!({
        "success": true,
        "data": {
            "conflict_check": conflict_check,
            "available_vehicles": available_vehicles,
            "available_drivers": available_drivers,
            "vehicle_day_slots": vehicle_day_slots,
            "suggested_free_slots": suggested_free_slots
        }
    })))
}

/// Normalizes sequential multi-stop `itinerary_stops` (`seq = 1..N`, `completed: bool`,
/// and automatic `saved_locations` `(lat, lng)` resolution if coordinates were omitted).
async fn enrich_itinerary_stops_coords(
    db: &sqlx::PgPool,
    raw: serde_json::Value,
) -> serde_json::Value {
    let Some(arr) = raw.as_array() else {
        return json!([]);
    };
    let mut out = Vec::with_capacity(arr.len());
    for item in arr.iter() {
        let Some(obj) = item.as_object() else {
            continue;
        };
        let raw_loc = obj
            .get("location")
            .and_then(|v| v.as_str())
            .or_else(|| obj.get("address").and_then(|v| v.as_str()))
            .unwrap_or("")
            .trim()
            .to_string();
        if raw_loc.is_empty() {
            continue;
        }
        let mut next_obj = obj.clone();
        next_obj.insert("seq".to_string(), json!(out.len() + 1));
        if !next_obj.contains_key("completed") {
            next_obj.insert("completed".to_string(), json!(false));
        }
        let has_coords = next_obj.get("lat").and_then(|v| v.as_f64()).is_some()
            && next_obj.get("lng").and_then(|v| v.as_f64()).is_some();
        if !has_coords {
            if let Some((la, ln)) = resolve_saved_coords(db, &raw_loc).await {
                next_obj.insert("lat".to_string(), json!(la));
                next_obj.insert("lng".to_string(), json!(ln));
            }
        }
        out.push(serde_json::Value::Object(next_obj));
    }
    serde_json::Value::Array(out)
}

#[derive(Deserialize)]
pub struct UpdateStopProgressReq {
    pub seq: usize, // 1-based stop sequence number
    pub completed: bool,
}

/// Strictly enforces sequential visiting order across multi-stop trips (`1 -> 2 -> ... -> N`):
/// Stop `#k` cannot be marked completed before Stop `#(k-1)` is completed.
pub async fn update_trip_stop_progress(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<UpdateStopProgressReq>,
) -> AppResult<Json<serde_json::Value>> {
    let raw_stops: serde_json::Value =
        sqlx::query_scalar("SELECT itinerary_stops FROM dispatch_trips WHERE id = $1")
            .bind(id)
            .fetch_one(&state.db)
            .await?;

    let normalized = enrich_itinerary_stops_coords(&state.db, raw_stops).await;
    let mut arr = normalized.as_array().cloned().unwrap_or_default();

    if req.seq == 0 || req.seq > arr.len() {
        return Err(AppError::bad_request_i18n(
            "Số thứ tự chặng dừng không hợp lệ",
            "Invalid itinerary stop sequence index",
            "経由地の順序番号が無効です",
        ));
    }

    let target_idx = req.seq - 1;
    if req.completed {
        // Check all prior stops 0..target_idx are already completed!
        for prev_i in 0..target_idx {
            let prev_done = arr[prev_i]
                .get("completed")
                .and_then(|v| v.as_bool())
                .unwrap_or(false);
            if !prev_done {
                let must_seq = prev_i + 1;
                return Err(AppError::bad_request_i18n(
                    format!(
                        "Phải đi lần lượt theo thứ tự: Vui lòng hoàn thành Điểm dừng #{} trước Điểm dừng #{}!",
                        must_seq, req.seq
                    ),
                    format!(
                        "Sequential stop order required: Please complete Stop #{} before Stop #{}!",
                        must_seq, req.seq
                    ),
                    format!(
                        "順番通りに走行してください：経由地 #{} の前に経由地 #{} を完了してください！",
                        req.seq, must_seq
                    ),
                ));
            }
        }
        if let Some(obj) = arr[target_idx].as_object_mut() {
            obj.insert("completed".to_string(), json!(true));
            obj.insert("completed_at".to_string(), json!(Utc::now().to_rfc3339()));
        }
    } else {
        // Un-completing target_idx also resets subsequent stops > target_idx to maintain strict sequence
        for i in target_idx..arr.len() {
            if let Some(obj) = arr[i].as_object_mut() {
                obj.insert("completed".to_string(), json!(false));
                obj.remove("completed_at");
            }
        }
    }

    let updated_json = serde_json::Value::Array(arr);
    sqlx::query("UPDATE dispatch_trips SET itinerary_stops = $1 WHERE id = $2")
        .bind(&updated_json)
        .bind(id)
        .execute(&state.db)
        .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "STOP_PROGRESS_UPDATED",
        "trip_id": id,
        "seq": req.seq,
        "completed": req.completed
    })));

    if req.completed {
        if let Ok(Some((cid, pax_id, title))) = sqlx::query_as::<_, (Option<Uuid>, Option<Uuid>, String)>(
            "SELECT company_id, primary_passenger_id, title FROM dispatch_trips WHERE id = $1",
        )
        .bind(id)
        .fetch_optional(&state.db)
        .await
        {
            let mut explicit = Vec::new();
            if let Some(p) = pax_id {
                explicit.push(p);
            }
            notifier::notify_users_and_managers(
                &state,
                explicit,
                cid,
                NotificationPayload {
                    company_id: cid,
                    sender_user_id: Some(auth.user_id),
                    sender_role: Some(auth.role.clone()),
                    category: "DRIVER_STATUS".to_string(),
                    severity: "SUCCESS".to_string(),
                    title_vi: format!("📍 Hoàn thành chặng #{}: {}", req.seq, title),
                    title_en: format!("📍 Waypoint #{} completed: {}", req.seq, title),
                    title_ja: format!("📍 経由地 #{} 完了: {}", req.seq, title),
                    body_vi: format!("Tài xế đã hoàn thành điểm dừng #{} của chuyến '{}'.", req.seq, title),
                    body_en: format!("Driver reached waypoint #{} for '{}'.", req.seq, title),
                    body_ja: format!("「{}」の経由地 #{} を通過しました。", title, req.seq),
                    entity_type: Some("dispatch_trip".to_string()),
                    entity_id: Some(id),
                    action_url: Some("/dispatch".to_string()),
                    meta_json: json!({ "trip_id": id, "seq": req.seq }),
                    exclude_sender: true,
                },
            )
            .await;
        }
    }

    Ok(Json(json!({
        "success": true,
        "data": {
            "itinerary_stops": updated_json
        }
    })))
}

/// Dedicated Mobile & Web Live Trip Tracking Endpoint (`GET /api/v1/dispatch/trips/:id/tracking`).
/// Dynamically resolves coordinates, live vehicle telemetry, trip GPS trail, and direct chat room.
pub async fn get_trip_live_tracking(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    let mut trip = sqlx::query_as::<_, DispatchTripDto>(&format!(
        "{} WHERE t.id = $1",
        TRIP_SELECT_SQL
    ))
    .bind(id)
    .fetch_optional(&state.db)
    .await?
    .ok_or_else(|| AppError::NotFound("Trip not found".to_string()))?;

    // Resolve saved coordinates dynamically if pickup/dropoff lat/lng were omitted
    if trip.pickup_lat.is_none() || trip.pickup_lng.is_none() {
        if let Some((la, ln)) = resolve_saved_coords(&state.db, &trip.pickup_address).await {
            trip.pickup_lat = Some(la);
            trip.pickup_lng = Some(ln);
        }
    }
    if trip.dropoff_lat.is_none() || trip.dropoff_lng.is_none() {
        if let Some((la, ln)) = resolve_saved_coords(&state.db, &trip.dropoff_address).await {
            trip.dropoff_lat = Some(la);
            trip.dropoff_lng = Some(ln);
        }
    }
    trip.itinerary_stops = enrich_itinerary_stops_coords(&state.db, trip.itinerary_stops).await;

    let vehicle = if let Some(vid) = trip.vehicle_id {
        sqlx::query_as::<_, crate::handlers::fleet::LiveVehicleDto>(
            r#"
            SELECT
                v.id, v.code, v.plate_number, v.brand, v.model, v.color,
                v.seat_capacity, v.vehicle_category, v.status,
                c.name AS company_name,
                v.fixed_driver_id, u.full_name AS fixed_driver_name, u.phone AS fixed_driver_phone,
                v.current_odometer_km,
                v.parked_watch_enabled, v.parked_anchor_lat, v.parked_anchor_lng,
                v.last_lat, v.last_lng, v.last_speed_kmh, v.last_heading, v.last_seen_at,
                COALESCE(dm.gps_driven_km, 0.0) AS today_gps_km,
                COALESCE(dm.odometer_driven_km, 0.0) AS today_odo_km,
                COALESCE(dm.total_trips, 0) AS today_trips
            FROM vehicles v
            LEFT JOIN companies c ON c.id = v.company_id
            LEFT JOIN users u ON u.id = v.fixed_driver_id
            LEFT JOIN vehicle_daily_metrics dm ON dm.vehicle_id = v.id AND dm.metric_date = CURRENT_DATE
            WHERE v.id = $1
            "#,
        )
        .bind(vid)
        .fetch_optional(&state.db)
        .await?
    } else {
        None
    };

    // Fetch telemetry points recorded directly for this trip, or within its operational time window
    let mut route_points = sqlx::query_as::<_, crate::handlers::fleet::RoutePointDto>(
        r#"
        SELECT lat, lng, speed_kmh, heading, recorded_at
        FROM vehicle_telemetry_logs
        WHERE trip_id = $1
        ORDER BY recorded_at ASC
        LIMIT 800
        "#,
    )
    .bind(id)
    .fetch_all(&state.db)
    .await?;

    if route_points.is_empty() {
        if let Some(vid) = trip.vehicle_id {
            route_points = sqlx::query_as::<_, crate::handlers::fleet::RoutePointDto>(
                r#"
                SELECT lat, lng, speed_kmh, heading, recorded_at
                FROM vehicle_telemetry_logs
                WHERE vehicle_id = $1
                  AND recorded_at >= ($2 - INTERVAL '2 hours')
                  AND recorded_at <= ($3 + INTERVAL '4 hours')
                ORDER BY recorded_at ASC
                LIMIT 800
                "#,
            )
            .bind(vid)
            .bind(trip.scheduled_start)
            .bind(trip.scheduled_end)
            .fetch_all(&state.db)
            .await?;
        }
    }

    // Resolve or auto-create direct Chat Room for this trip when both Driver & Passenger are assigned
    let mut chat_room_id: Option<Uuid> =
        sqlx::query_scalar("SELECT id FROM chat_rooms WHERE trip_id = $1 ORDER BY created_at DESC LIMIT 1")
            .bind(id)
            .fetch_optional(&state.db)
            .await?;

    if chat_room_id.is_none() {
        if let (Some(drv_id), Some(pas_id)) = (trip.driver_id, trip.primary_passenger_id) {
            if let Ok(new_room) = sqlx::query_scalar::<_, Uuid>(
                r#"
                INSERT INTO chat_rooms (company_id, trip_id, vehicle_id, room_type, name)
                VALUES ($1, $2, $3, 'DIRECT_DRIVER_PASSENGER', $4)
                RETURNING id
                "#,
            )
            .bind(trip.company_id)
            .bind(id)
            .bind(trip.vehicle_id)
            .bind(format!("{} ({})", trip.title, trip.trip_code))
            .fetch_one(&state.db)
            .await
            {
                for uid in [drv_id, pas_id, auth.user_id] {
                    let _ = sqlx::query(
                        "INSERT INTO chat_room_members (room_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING",
                    )
                    .bind(new_room)
                    .bind(uid)
                    .execute(&state.db)
                    .await;
                }
                chat_room_id = Some(new_room);
            }
        }
    }

    Ok(Json(json!({
        "success": true,
        "data": {
            "trip": trip,
            "vehicle": vehicle,
            "route_points": route_points,
            "chat_room_id": chat_room_id
        }
    })))
}

const STANDARD_DATASET_SQL: &str =
    include_str!("../../migrations/013_clean_standard_dispatch_dataset.sql");

/// Purges corrupted/overlapping/synthetic records and seeds the verified conflict-free
/// Standard Dispatch & Master Test Dataset (+07:00 ICT) while preserving Web Admin sessions.
pub async fn reset_standard_dispatch_dataset(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    if auth.role != "SUPER_ADMIN" && auth.role != "DISPATCHER" {
        return Err(AppError::Forbidden(
            "Only SUPER_ADMIN or DISPATCHER can reset the standard dispatch test dataset".to_string(),
        ));
    }

    use sqlx::postgres::{PgConnectOptions, PgPoolOptions};
    use std::str::FromStr;

    if let Ok(direct_opts) = PgConnectOptions::from_str(&state.config.database_url_unpooled) {
        if let Ok(direct_pool) = PgPoolOptions::new()
            .max_connections(1)
            .connect_with(direct_opts)
            .await
        {
            sqlx::raw_sql(STANDARD_DATASET_SQL)
                .execute(&direct_pool)
                .await?;
            let _ = sqlx::query(
                "INSERT INTO _vndrivez_migrations (filename) VALUES ('013_clean_standard_dispatch_dataset.sql') ON CONFLICT DO NOTHING",
            )
            .execute(&direct_pool)
            .await;
            direct_pool.close().await;
        } else {
            sqlx::raw_sql(STANDARD_DATASET_SQL)
                .execute(&state.db)
                .await?;
        }
    } else {
        sqlx::raw_sql(STANDARD_DATASET_SQL)
            .execute(&state.db)
            .await?;
    }

    let trips_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM dispatch_trips")
        .fetch_one(&state.db)
        .await?;
    let blocks_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM resource_blocks")
        .fetch_one(&state.db)
        .await?;
    let vehicles_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM vehicles")
        .fetch_one(&state.db)
        .await?;
    let drivers_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM driver_profiles")
        .fetch_one(&state.db)
        .await?;
    let customers_count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM passenger_profiles")
        .fetch_one(&state.db)
        .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "STANDARD_DATASET_RESET",
        "trips_count": trips_count
    })));

    Ok(Json(json!({
        "success": true,
        "data": {
            "trips_count": trips_count,
            "blocks_count": blocks_count,
            "vehicles_count": vehicles_count,
            "drivers_count": drivers_count,
            "customers_count": customers_count
        }
    })))
}
