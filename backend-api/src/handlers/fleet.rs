use axum::{
    extract::{Path, Query, State},
    Json,
};
use chrono::{DateTime, NaiveDate, Utc};
use serde::{Deserialize, Serialize};
use serde_json::json;
use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    middleware::auth::AuthUser,
    services::{
        geo::{haversine_km, haversine_meters},
        hazard_sync::{infer_region_code, run_full_third_party_sync},
        notifier::{self, NotificationPayload},
    },
    state::{AppState, RealtimeEvent},
};

#[derive(sqlx::FromRow, Serialize)]
pub struct LiveVehicleDto {
    pub id: Uuid,
    pub code: String,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub color: String,
    pub seat_capacity: i32,
    pub vehicle_category: String,
    pub status: String,
    pub company_name: Option<String>,
    pub fixed_driver_id: Option<Uuid>,
    pub fixed_driver_name: Option<String>,
    pub fixed_driver_phone: Option<String>,
    pub current_odometer_km: f64,
    pub parked_watch_enabled: bool,
    pub parked_anchor_lat: Option<f64>,
    pub parked_anchor_lng: Option<f64>,
    pub last_lat: Option<f64>,
    pub last_lng: Option<f64>,
    pub last_speed_kmh: f64,
    pub last_heading: f64,
    pub last_seen_at: Option<DateTime<Utc>>,
    pub today_gps_km: f64,
    pub today_odo_km: f64,
    pub today_trips: i32,
}

pub async fn get_live_fleet(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let is_passenger = auth.role == "PASSENGER";
    let is_driver = auth.role == "DRIVER";

    let vehicles = sqlx::query_as::<_, LiveVehicleDto>(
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
        WHERE (
            $1::bool = FALSE
            OR ($3::uuid IS NOT NULL AND v.company_id = $3)
            OR EXISTS (SELECT 1 FROM passenger_profiles pp WHERE pp.user_id = $2 AND pp.dedicated_vehicle_id = v.id)
            OR EXISTS (SELECT 1 FROM vehicle_shared_members vsm WHERE vsm.user_id = $2 AND vsm.vehicle_id = v.id)
            OR EXISTS (SELECT 1 FROM dispatch_trips dt WHERE dt.primary_passenger_id = $2 AND dt.vehicle_id = v.id AND dt.status NOT IN ('CANCELLED', 'NOT_EXECUTED'))
        )
        ORDER BY
            CASE WHEN $4::bool = TRUE AND v.fixed_driver_id = $2 THEN 0 ELSE 1 END ASC,
            v.code ASC
        "#,
    )
    .bind(is_passenger)
    .bind(auth.user_id)
    .bind(auth.company_id)
    .bind(is_driver)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": vehicles })))
}

#[derive(Deserialize)]
pub struct TelemetryPingReq {
    pub vehicle_id: Uuid,
    pub trip_id: Option<Uuid>,
    pub lat: f64,
    pub lng: f64,
    pub speed_kmh: Option<f64>,
    pub heading: Option<f64>,
}

/// Processes live GPS coordinates from Driver App, computes incremental Haversine distance,
/// updates daily Km totals, and evaluates Parked Watch & Speeding alert rules in real time.
pub async fn ingest_telemetry(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<TelemetryPingReq>,
) -> AppResult<Json<serde_json::Value>> {
    let speed = req.speed_kmh.unwrap_or(0.0);
    let heading = req.heading.unwrap_or(0.0);

    let prev: (Option<f64>, Option<f64>, bool, Option<f64>, Option<f64>, String, Option<Uuid>) =
        sqlx::query_as(
            r#"
            SELECT last_lat, last_lng, parked_watch_enabled, parked_anchor_lat, parked_anchor_lng, plate_number, company_id
            FROM vehicles
            WHERE id = $1
            "#,
        )
        .bind(req.vehicle_id)
        .fetch_one(&state.db)
        .await?;

    let delta_km = match (prev.0, prev.1) {
        (Some(plat), Some(plng)) => haversine_km(plat, plng, req.lat, req.lng),
        _ => 0.0,
    };

    sqlx::query(
        r#"
        UPDATE vehicles
        SET last_lat = $1,
            last_lng = $2,
            last_speed_kmh = $3,
            last_heading = $4,
            last_seen_at = NOW(),
            current_odometer_km = current_odometer_km + $5
        WHERE id = $6
        "#,
    )
    .bind(req.lat)
    .bind(req.lng)
    .bind(speed)
    .bind(heading)
    .bind(delta_km)
    .bind(req.vehicle_id)
    .execute(&state.db)
    .await?;

    sqlx::query(
        r#"
        INSERT INTO vehicle_telemetry_logs (vehicle_id, driver_id, trip_id, lat, lng, speed_kmh, heading, delta_km)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        "#,
    )
    .bind(req.vehicle_id)
    .bind(auth.user_id)
    .bind(req.trip_id)
    .bind(req.lat)
    .bind(req.lng)
    .bind(speed)
    .bind(heading)
    .bind(delta_km)
    .execute(&state.db)
    .await?;

    let today_gps_km: f64 = sqlx::query_scalar(
        r#"
        INSERT INTO vehicle_daily_metrics (vehicle_id, driver_id, metric_date, gps_driven_km, total_trips)
        VALUES ($1, $2, CURRENT_DATE, $3, 1)
        ON CONFLICT (vehicle_id, metric_date)
        DO UPDATE SET
            gps_driven_km = vehicle_daily_metrics.gps_driven_km + EXCLUDED.gps_driven_km,
            driver_id = EXCLUDED.driver_id
        RETURNING gps_driven_km
        "#,
    )
    .bind(req.vehicle_id)
    .bind(auth.user_id)
    .bind(delta_km)
    .fetch_one(&state.db)
    .await?;

    // Check Parked Watch Breach (> 50m from anchor point)
    if prev.2 {
        if let (Some(alat), Some(alng)) = (prev.3, prev.4) {
            let drift_m = haversine_meters(alat, alng, req.lat, req.lng);
            if drift_m > 50.0 {
                let alert_id: Uuid = sqlx::query_scalar(
                    r#"
                    INSERT INTO alerts (
                        company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
                        title_vi, title_en, title_ja,
                        message_vi, message_en, message_ja,
                        lat, lng
                    )
                    VALUES (
                        $1, $2, $3, $4, 'PARKED_MOVEMENT', 'CRITICAL',
                        $5, $6, $7,
                        $8, $9, $10,
                        $11, $12
                    )
                    RETURNING id
                    "#,
                )
                .bind(prev.6)
                .bind(req.vehicle_id)
                .bind(auth.user_id)
                .bind(req.trip_id)
                .bind(format!("Cảnh báo: Xe {} di chuyển khi đang Đỗ Chờ!", prev.5))
                .bind(format!("Alert: Vehicle {} moved during Parked Watch!", prev.5))
                .bind(format!("警告：駐車監視モード中の車両 {} が移動しました！", prev.5))
                .bind(format!("Xe {} đã dịch chuyển {:.0}m khỏi điểm neo đỗ chờ.", prev.5, drift_m))
                .bind(format!("Vehicle {} moved {:.0}m from its parked anchor.", prev.5, drift_m))
                .bind(format!("車両 {} が待機地点から {:.0}m 移動しました。", prev.5, drift_m))
                .bind(req.lat)
                .bind(req.lng)
                .fetch_one(&state.db)
                .await?;

                state.broadcast(RealtimeEvent::AlertTriggered(json!({
                    "alert_id": alert_id,
                    "vehicle_id": req.vehicle_id,
                    "plate_number": prev.5,
                    "alert_type": "PARKED_MOVEMENT",
                    "severity": "CRITICAL",
                    "drift_meters": drift_m.round()
                })));

                let pax_id: Option<Uuid> = if let Some(tid) = req.trip_id {
                    sqlx::query_scalar("SELECT primary_passenger_id FROM dispatch_trips WHERE id = $1")
                        .bind(tid)
                        .fetch_optional(&state.db)
                        .await
                        .ok()
                        .flatten()
                } else {
                    None
                };
                let mut recipients = Vec::new();
                if let Some(p) = pax_id {
                    recipients.push(p);
                }
                notifier::notify_users_and_managers(
                    &state,
                    recipients,
                    prev.6,
                    NotificationPayload {
                        company_id: prev.6,
                        sender_user_id: Some(auth.user_id),
                        sender_role: Some(auth.role.clone()),
                        category: "SAFETY_ALERT".to_string(),
                        severity: "CRITICAL".to_string(),
                        title_vi: format!("🚨 Xe {} dịch chuyển khi Đỗ Chờ!", prev.5),
                        title_en: format!("🚨 Vehicle {} moved during Parked Watch!", prev.5),
                        title_ja: format!("🚨 駐車監視中の車両 {} が移動しました！", prev.5),
                        body_vi: format!("Xe {} vừa dịch chuyển {:.0}m khỏi điểm neo đỗ chờ.", prev.5, drift_m),
                        body_en: format!("Vehicle {} moved {:.0}m from its parked anchor.", prev.5, drift_m),
                        body_ja: format!("車両 {} が待機地点から {:.0}m 移動しました。", prev.5, drift_m),
                        entity_type: Some("vehicle".to_string()),
                        entity_id: Some(req.vehicle_id),
                        action_url: Some("/fleet".to_string()),
                        meta_json: json!({ "alert_type": "PARKED_MOVEMENT", "plate": prev.5 }),
                        exclude_sender: false,
                    },
                )
                .await;
            }
        }
    }

    // Check Speeding (> 105 km/h)
    if speed > 105.0 {
        let _ = sqlx::query(
            r#"
            INSERT INTO alerts (
                company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
                title_vi, title_en, title_ja,
                message_vi, message_en, message_ja, lat, lng
            )
            VALUES ($1, $2, $3, $4, 'SPEEDING', 'WARNING', $5, $6, $7, $8, $9, $10, $11, $12)
            "#,
        )
        .bind(prev.6)
        .bind(req.vehicle_id)
        .bind(auth.user_id)
        .bind(req.trip_id)
        .bind(format!("Xe {} chạy quá tốc độ ({:.0} km/h)", prev.5, speed))
        .bind(format!("Vehicle {} speeding ({:.0} km/h)", prev.5, speed))
        .bind(format!("車両 {} 速度超過検知 ({:.0} km/h)", prev.5, speed))
        .bind(format!("Ghi nhận tốc độ {:.1} km/h vượt ngưỡng an toàn.", speed))
        .bind(format!("Recorded speed {:.1} km/h exceeding safety threshold.", speed))
        .bind(format!("安全基準を超える {:.1} km/h を検知しました。", speed))
        .bind(req.lat)
        .bind(req.lng)
        .execute(&state.db)
        .await;
    }

    // BR-FLEET-03: Off-Duty Movement Alert (Vehicle moving > 15 km/h while driver OFF_DUTY & no valid trip within ±90m)
    if speed > 15.0 && !prev.2 {
        let is_off_duty: bool = sqlx::query_scalar(
            "SELECT COALESCE((SELECT shift_status = 'OFF_DUTY' FROM driver_profiles WHERE user_id = $1), FALSE)",
        )
        .bind(auth.user_id)
        .fetch_one(&state.db)
        .await
        .unwrap_or(false);

        if is_off_duty {
            let has_nearby_trip: bool = sqlx::query_scalar(
                r#"
                SELECT EXISTS(
                    SELECT 1 FROM dispatch_trips
                    WHERE vehicle_id = $1
                      AND status NOT IN ('CANCELLED', 'NOT_EXECUTED')
                      AND scheduled_start <= NOW() + INTERVAL '90 minutes'
                      AND scheduled_end >= NOW() - INTERVAL '90 minutes'
                )
                "#,
            )
            .bind(req.vehicle_id)
            .fetch_one(&state.db)
            .await
            .unwrap_or(true);

            let recent_off_duty_alert: bool = sqlx::query_scalar(
                r#"
                SELECT EXISTS(
                    SELECT 1 FROM alerts
                    WHERE vehicle_id = $1
                      AND alert_type = 'OFF_DUTY_MOVEMENT'
                      AND created_at > NOW() - INTERVAL '15 minutes'
                )
                "#,
            )
            .bind(req.vehicle_id)
            .fetch_one(&state.db)
            .await
            .unwrap_or(false);

            if !has_nearby_trip && !recent_off_duty_alert {
                if let Ok(aid) = sqlx::query_scalar::<_, Uuid>(
                    r#"
                    INSERT INTO alerts (
                        company_id, vehicle_id, driver_id, alert_type, severity,
                        title_vi, title_en, title_ja,
                        message_vi, message_en, message_ja, lat, lng
                    )
                    VALUES ($1, $2, $3, 'OFF_DUTY_MOVEMENT', 'WARNING', $4, $5, $6, $7, $8, $9, $10, $11)
                    RETURNING id
                    "#,
                )
                .bind(prev.6)
                .bind(req.vehicle_id)
                .bind(auth.user_id)
                .bind(format!("Cảnh báo sử dụng xe ngoài ca trực: {}", prev.5))
                .bind(format!("Off-duty vehicle movement detected: {}", prev.5))
                .bind(format!("勤務外・未配車時の車両移動検知: {}", prev.5))
                .bind(format!("Xe {} di chuyển ({:.0} km/h) khi tài xế đã chốt ca và không có lịch điều phối.", prev.5, speed))
                .bind(format!("Vehicle {} moving ({:.0} km/h) after shift check-out with no scheduled dispatch.", prev.5, speed))
                .bind(format!("退勤打刻後かつ配車予定がない状態で車両 {} が走行中 ({:.0} km/h) です。", prev.5, speed))
                .bind(req.lat)
                .bind(req.lng)
                .fetch_one(&state.db)
                .await
                {
                    state.broadcast(RealtimeEvent::AlertTriggered(json!({
                        "alert_id": aid,
                        "vehicle_id": req.vehicle_id,
                        "plate_number": prev.5,
                        "alert_type": "OFF_DUTY_MOVEMENT",
                        "severity": "WARNING"
                    })));

                    notifier::notify_managers(
                        &state,
                        prev.6,
                        NotificationPayload {
                            company_id: prev.6,
                            sender_user_id: Some(auth.user_id),
                            sender_role: Some(auth.role.clone()),
                            category: "SAFETY_ALERT".to_string(),
                            severity: "WARNING".to_string(),
                            title_vi: format!("⚠️ Xe {} chạy ngoài ca trực!", prev.5),
                            title_en: format!("⚠️ Off-duty movement: {}", prev.5),
                            title_ja: format!("⚠️ 勤務外走行検知: {}", prev.5),
                            body_vi: format!("Xe {} di chuyển ({:.0} km/h) khi tài xế đã chốt ca và không có lịch điều phối.", prev.5, speed),
                            body_en: format!("Vehicle {} moving ({:.0} km/h) after shift check-out with no dispatch.", prev.5, speed),
                            body_ja: format!("退勤後かつ未配車状態で車両 {} が走行中 ({:.0} km/h)。", prev.5, speed),
                            entity_type: Some("vehicle".to_string()),
                            entity_id: Some(req.vehicle_id),
                            action_url: Some("/fleet".to_string()),
                            meta_json: json!({ "alert_type": "OFF_DUTY_MOVEMENT", "plate": prev.5 }),
                            exclude_sender: false,
                        },
                    )
                    .await;
                }
            }
        }
    }

    // Proximity Geofencing Alerts ("Xe sắp đến điểm đón / tới sát điểm đón / sắp tới điểm trả")
    if let Ok(Some(active_trip)) = sqlx::query_as::<
        _,
        (
            Uuid,
            Option<Uuid>,
            Option<Uuid>,
            Option<Uuid>,
            String,
            String,
            Option<f64>,
            Option<f64>,
            Option<f64>,
            Option<f64>,
        ),
    >(
        r#"
        SELECT id, company_id, driver_id, primary_passenger_id, title, status,
               pickup_lat, pickup_lng, dropoff_lat, dropoff_lng
        FROM dispatch_trips
        WHERE vehicle_id = $1
          AND status IN ('SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP', 'IN_PROGRESS')
          AND scheduled_start <= NOW() + INTERVAL '90 minutes'
          AND scheduled_end >= NOW() - INTERVAL '60 minutes'
        ORDER BY scheduled_start ASC
        LIMIT 1
        "#,
    )
    .bind(req.vehicle_id)
    .fetch_optional(&state.db)
    .await
    {
        let (tid, cid, drv_id, pax_id, trip_title, st, p_lat, p_lng, d_lat, d_lng) = active_trip;
        let mut target_users = Vec::new();
        if let Some(p) = pax_id {
            target_users.push(p);
        }
        if let Some(d) = drv_id {
            target_users.push(d);
        }

        if matches!(st.as_str(), "SCHEDULED" | "DEPARTED") {
            if let (Some(plat), Some(plng)) = (p_lat, p_lng) {
                let dist_m = haversine_meters(req.lat, req.lng, plat, plng);
                if dist_m <= 150.0 {
                    notifier::notify_proximity_once(
                        &state,
                        tid,
                        "AT_PICKUP",
                        target_users,
                        cid,
                        NotificationPayload {
                            company_id: cid,
                            sender_user_id: Some(auth.user_id),
                            sender_role: Some(auth.role.clone()),
                            severity: "SUCCESS".to_string(),
                            title_vi: format!("📍 Xe {} đã tới sát điểm đón!", prev.5),
                            title_en: format!("📍 Vehicle {} arrived near pickup!", prev.5),
                            title_ja: format!("📍 車両 {} が乗車地点に到着しました！", prev.5),
                            body_vi: format!("Xe {} đang ở cách điểm đón chuyến '{}' khoảng {:.0}m. Quý khách vui lòng chuẩn bị lên xe.", prev.5, trip_title, dist_m),
                            body_en: format!("Vehicle {} is {:.0}m from pickup for '{}'. Please prepare to board.", prev.5, dist_m, trip_title),
                            body_ja: format!("「{}」の車両 {} は乗車地点から約 {:.0}m です。", trip_title, prev.5, dist_m),
                            action_url: Some("/dispatch".to_string()),
                            meta_json: json!({ "trip_id": tid, "plate": prev.5, "distance_m": dist_m.round() }),
                            ..Default::default()
                        },
                    )
                    .await;
                } else if dist_m <= 650.0 {
                    let eta_min = ((dist_m / 450.0).ceil() as i32).max(1);
                    notifier::notify_proximity_once(
                        &state,
                        tid,
                        "APPROACHING_PICKUP",
                        target_users,
                        cid,
                        NotificationPayload {
                            company_id: cid,
                            sender_user_id: Some(auth.user_id),
                            sender_role: Some(auth.role.clone()),
                            severity: "INFO".to_string(),
                            title_vi: format!("🚘 Xe {} sắp đến điểm đón (~{} phút)", prev.5, eta_min),
                            title_en: format!("🚘 Vehicle {} arriving in ~{} min", prev.5, eta_min),
                            title_ja: format!("🚘 車両 {} がまもなく到着（約{}分）", prev.5, eta_min),
                            body_vi: format!("Xe {} cách điểm đón chuyến '{}' khoảng {:.0}m.", prev.5, trip_title, dist_m),
                            body_en: format!("Vehicle {} is ~{:.0}m away from pickup for '{}'.", prev.5, dist_m, trip_title),
                            body_ja: format!("「{}」の車両 {} が乗車地点まで約 {:.0}m です。", trip_title, prev.5, dist_m),
                            action_url: Some("/dispatch".to_string()),
                            meta_json: json!({ "trip_id": tid, "plate": prev.5, "distance_m": dist_m.round(), "eta_min": eta_min }),
                            ..Default::default()
                        },
                    )
                    .await;
                }
            }
        } else if st == "IN_PROGRESS" {
            if let (Some(dlat), Some(dlng)) = (d_lat, d_lng) {
                let dist_m = haversine_meters(req.lat, req.lng, dlat, dlng);
                if dist_m <= 500.0 {
                    notifier::notify_proximity_once(
                        &state,
                        tid,
                        "APPROACHING_DROPOFF",
                        target_users,
                        cid,
                        NotificationPayload {
                            company_id: cid,
                            sender_user_id: Some(auth.user_id),
                            sender_role: Some(auth.role.clone()),
                            severity: "INFO".to_string(),
                            title_vi: format!("🏁 Xe {} sắp tới điểm trả (~{:.0}m)", prev.5, dist_m),
                            title_en: format!("🏁 Vehicle {} nearing dropoff (~{:.0}m)", prev.5, dist_m),
                            title_ja: format!("🏁 車両 {} が降車地付近（約{:.0}m）", prev.5, dist_m),
                            body_vi: format!("Chuyến '{}' chuẩn bị tới điểm trả khách.", trip_title),
                            body_en: format!("Trip '{}' is approaching the dropoff destination.", trip_title),
                            body_ja: format!("「{}」はまもなく降車地に到着します。", trip_title),
                            action_url: Some("/dispatch".to_string()),
                            meta_json: json!({ "trip_id": tid, "plate": prev.5, "distance_m": dist_m.round() }),
                            ..Default::default()
                        },
                    )
                    .await;
                }
            }
        }
    }

    state.broadcast(RealtimeEvent::VehicleLocationUpdated(json!({
        "vehicle_id": req.vehicle_id,
        "plate_number": prev.5,
        "lat": req.lat,
        "lng": req.lng,
        "speed_kmh": speed,
        "heading": heading,
        "today_gps_km": (today_gps_km * 100.0).round() / 100.0
    })));

    Ok(Json(json!({
        "success": true,
        "data": {
            "delta_km": delta_km,
            "today_gps_km": (today_gps_km * 100.0).round() / 100.0
        }
    })))
}

#[derive(Deserialize)]
pub struct HistoryQuery {
    pub date: Option<NaiveDate>,
    pub trip_id: Option<Uuid>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct DailyMetricDto {
    pub metric_date: NaiveDate,
    pub odometer_start_km: Option<f64>,
    pub odometer_end_km: Option<f64>,
    pub odometer_driven_km: f64,
    pub gps_driven_km: f64,
    pub total_trips: i32,
    pub driving_minutes: i32,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct RoutePointDto {
    pub lat: f64,
    pub lng: f64,
    pub speed_kmh: f64,
    pub heading: f64,
    pub recorded_at: DateTime<Utc>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct ActiveTripRouteDto {
    pub id: Uuid,
    pub title: String,
    pub status: String,
    pub pickup_address: String,
    pub pickup_lat: Option<f64>,
    pub pickup_lng: Option<f64>,
    pub dropoff_address: String,
    pub dropoff_lat: Option<f64>,
    pub dropoff_lng: Option<f64>,
    pub itinerary_stops: serde_json::Value,
}

pub async fn get_vehicle_history(
    State(state): State<AppState>,
    _auth: AuthUser,
    Path(vehicle_id): Path<Uuid>,
    Query(q): Query<HistoryQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let target_date = q.date.unwrap_or_else(|| Utc::now().date_naive());

    let daily_metrics = sqlx::query_as::<_, DailyMetricDto>(
        r#"
        SELECT metric_date, odometer_start_km, odometer_end_km, odometer_driven_km, gps_driven_km, total_trips, driving_minutes
        FROM vehicle_daily_metrics
        WHERE vehicle_id = $1
        ORDER BY metric_date DESC
        LIMIT 14
        "#,
    )
    .bind(vehicle_id)
    .fetch_all(&state.db)
    .await?;

    let route_points = sqlx::query_as::<_, RoutePointDto>(
        r#"
        SELECT lat, lng, speed_kmh, heading, recorded_at
        FROM vehicle_telemetry_logs
        WHERE vehicle_id = $1 AND recorded_at::date = $2
        ORDER BY recorded_at ASC
        LIMIT 1000
        "#,
    )
    .bind(vehicle_id)
    .bind(target_date)
    .fetch_all(&state.db)
    .await?;

    let active_trip = if let Some(tid) = q.trip_id {
        sqlx::query_as::<_, ActiveTripRouteDto>(
            r#"
            SELECT
                id, title, status,
                pickup_address, pickup_lat, pickup_lng,
                dropoff_address, dropoff_lat, dropoff_lng,
                itinerary_stops
            FROM dispatch_trips
            WHERE id = $1
            LIMIT 1
            "#,
        )
        .bind(tid)
        .fetch_optional(&state.db)
        .await?
    } else {
        sqlx::query_as::<_, ActiveTripRouteDto>(
            r#"
            SELECT
                id, title, status,
                pickup_address, pickup_lat, pickup_lng,
                dropoff_address, dropoff_lat, dropoff_lng,
                itinerary_stops
            FROM dispatch_trips
            WHERE vehicle_id = $1
              AND status NOT IN ('CANCELLED', 'NOT_EXECUTED', 'COMPLETED')
            ORDER BY
                CASE status
                    WHEN 'IN_PROGRESS' THEN 1
                    WHEN 'ARRIVED_PICKUP' THEN 2
                    WHEN 'DEPARTED' THEN 3
                    WHEN 'SCHEDULED' THEN 4
                    ELSE 5
                END ASC,
                ABS(EXTRACT(EPOCH FROM (scheduled_start - NOW()))) ASC
            LIMIT 1
            "#,
        )
        .bind(vehicle_id)
        .fetch_optional(&state.db)
        .await?
    };

    Ok(Json(json!({
        "success": true,
        "data": {
            "date": target_date,
            "daily_metrics": daily_metrics,
            "route_points": route_points,
            "active_trip": active_trip
        }
    })))
}

#[derive(Deserialize)]
pub struct ParkedWatchReq {
    pub enabled: bool,
}

pub async fn toggle_parked_watch(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(vehicle_id): Path<Uuid>,
    Json(req): Json<ParkedWatchReq>,
) -> AppResult<Json<serde_json::Value>> {
    if req.enabled {
        sqlx::query(
            r#"
            UPDATE vehicles
            SET parked_watch_enabled = TRUE,
                parked_anchor_lat = last_lat,
                parked_anchor_lng = last_lng,
                parked_watch_by = $1,
                status = 'PARKED_WATCH'
            WHERE id = $2
            "#,
        )
        .bind(auth.user_id)
        .bind(vehicle_id)
        .execute(&state.db)
        .await?;
    } else {
        sqlx::query(
            r#"
            UPDATE vehicles
            SET parked_watch_enabled = FALSE,
                parked_anchor_lat = NULL,
                parked_anchor_lng = NULL,
                parked_watch_by = NULL,
                status = CASE WHEN status = 'PARKED_WATCH' THEN 'AVAILABLE' ELSE status END
            WHERE id = $1
            "#,
        )
        .bind(vehicle_id)
        .execute(&state.db)
        .await?;
    }

    if let Ok(Some((plate, fixed_drv, cid))) = sqlx::query_as::<_, (String, Option<Uuid>, Option<Uuid>)>(
        "SELECT plate_number, fixed_driver_id, company_id FROM vehicles WHERE id = $1",
    )
    .bind(vehicle_id)
    .fetch_optional(&state.db)
    .await
    {
        let mut recips = Vec::new();
        if let Some(d) = fixed_drv {
            recips.push(d);
        }
        notifier::notify_users_and_managers(
            &state,
            recips,
            cid,
            NotificationPayload {
                company_id: cid,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "CUSTOMER_REQUEST".to_string(),
                severity: if req.enabled { "WARNING".to_string() } else { "INFO".to_string() },
                title_vi: if req.enabled {
                    format!("🔒 Bật Cảnh giới Đỗ xe {}", plate)
                } else {
                    format!("🔓 Tắt Cảnh giới Đỗ xe {}", plate)
                },
                title_en: if req.enabled {
                    format!("🔒 Parked Watch enabled: {}", plate)
                } else {
                    format!("🔓 Parked Watch disabled: {}", plate)
                },
                title_ja: if req.enabled {
                    format!("🔒 駐車監視有効: {}", plate)
                } else {
                    format!("🔓 駐車監視解除: {}", plate)
                },
                body_vi: if req.enabled {
                    format!("Khách hàng vừa bật chế độ giám sát đỗ chờ cho xe {}.", plate)
                } else {
                    format!("Khách hàng đã tắt chế độ giám sát đỗ chờ cho xe {}.", plate)
                },
                body_en: if req.enabled {
                    format!("Customer enabled Parked Watch security for vehicle {}.", plate)
                } else {
                    format!("Customer disabled Parked Watch security for vehicle {}.", plate)
                },
                body_ja: if req.enabled {
                    format!("顧客が車両 {} の駐車監視モードを有効にしました。", plate)
                } else {
                    format!("顧客が車両 {} の駐車監視モードを解除しました。", plate)
                },
                entity_type: Some("vehicle".to_string()),
                entity_id: Some(vehicle_id),
                action_url: Some("/fleet".to_string()),
                meta_json: json!({ "vehicle_id": vehicle_id, "enabled": req.enabled }),
                exclude_sender: true,
            },
        )
        .await;
    }

    Ok(Json(json!({
        "success": true,
        "parked_watch_enabled": req.enabled
    })))
}

// ============================================================================
// Alerts & Emergency SOS
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct AlertDto {
    pub id: Uuid,
    pub vehicle_id: Option<Uuid>,
    pub vehicle_plate: Option<String>,
    pub driver_name: Option<String>,
    pub alert_type: String,
    pub severity: String,
    pub title_vi: String,
    pub title_en: String,
    pub title_ja: String,
    pub message_vi: String,
    pub message_en: String,
    pub message_ja: String,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub is_acknowledged: bool,
    pub created_at: DateTime<Utc>,
}

pub async fn list_alerts(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let is_passenger = auth.role == "PASSENGER" || auth.role == "COMPANY_ADMIN";
    let is_driver = auth.role == "DRIVER";

    let rows = sqlx::query_as::<_, AlertDto>(
        r#"
        SELECT
            a.id, a.vehicle_id, v.plate_number AS vehicle_plate,
            u.full_name AS driver_name,
            a.alert_type, a.severity,
            a.title_vi, a.title_en, a.title_ja,
            a.message_vi, a.message_en, a.message_ja,
            a.lat, a.lng, a.is_acknowledged, a.created_at
        FROM alerts a
        LEFT JOIN vehicles v ON v.id = a.vehicle_id
        LEFT JOIN users u ON u.id = a.driver_id
        LEFT JOIN dispatch_trips t ON t.id = a.trip_id
        WHERE (
            ($1::bool = FALSE AND $2::bool = FALSE)
            OR ($1::bool = TRUE AND (
                ($4::uuid IS NOT NULL AND (a.company_id = $4 OR v.company_id = $4))
                OR t.primary_passenger_id = $3
            ))
            OR ($2::bool = TRUE AND (a.driver_id = $3 OR v.fixed_driver_id = $3))
        )
        ORDER BY a.is_acknowledged ASC, a.created_at DESC
        LIMIT 100
        "#,
    )
    .bind(is_passenger)
    .bind(is_driver)
    .bind(auth.user_id)
    .bind(auth.company_id)
    .fetch_all(&state.db)
    .await?;
    Ok(Json(json!({ "success": true, "data": rows })))
}

pub async fn acknowledge_alert(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    sqlx::query(
        "UPDATE alerts SET is_acknowledged = TRUE, acknowledged_by = $1, acknowledged_at = NOW() WHERE id = $2",
    )
    .bind(auth.user_id)
    .bind(id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({ "success": true })))
}

#[derive(Deserialize)]
pub struct SosReq {
    pub vehicle_id: Option<Uuid>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub note: Option<String>,
}

pub async fn trigger_sos(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<SosReq>,
) -> AppResult<Json<serde_json::Value>> {
    let note = req
        .note
        .unwrap_or_else(|| "Yêu cầu hỗ trợ khẩn cấp từ ứng dụng".to_string());

    let alert_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO alerts (
            company_id, vehicle_id, driver_id, alert_type, severity,
            title_vi, title_en, title_ja,
            message_vi, message_en, message_ja,
            lat, lng
        )
        VALUES (
            $1, $2, $3, 'SOS', 'CRITICAL',
            'KHẨN CẤP (SOS): Tín hiệu cầu cứu trực tiếp!',
            'EMERGENCY (SOS): Live assistance requested!',
            '【緊急SOS】アプリから緊急支援要請が送信されました！',
            $4, $4, $4,
            $5, $6
        )
        RETURNING id
        "#,
    )
    .bind(auth.company_id)
    .bind(req.vehicle_id)
    .bind(auth.user_id)
    .bind(&note)
    .bind(req.lat)
    .bind(req.lng)
    .fetch_one(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::AlertTriggered(json!({
        "alert_id": alert_id,
        "alert_type": "SOS",
        "severity": "CRITICAL",
        "note": note
    })));

    let sender_name: String = sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
        .bind(auth.user_id)
        .fetch_optional(&state.db)
        .await?
        .unwrap_or_else(|| "User".to_string());
    notifier::notify_managers(
        &state,
        auth.company_id,
        NotificationPayload {
            company_id: auth.company_id,
            sender_user_id: Some(auth.user_id),
            sender_role: Some(auth.role.clone()),
            category: "SAFETY_ALERT".to_string(),
            severity: "CRITICAL".to_string(),
            title_vi: format!("🆘 KHẨN CẤP (SOS) từ {}", sender_name),
            title_en: format!("🆘 EMERGENCY SOS from {}", sender_name),
            title_ja: format!("🆘 緊急SOS発信: {}", sender_name),
            body_vi: note.clone(),
            body_en: note.clone(),
            body_ja: note.clone(),
            entity_type: Some("alert".to_string()),
            entity_id: Some(alert_id),
            action_url: Some("/fleet".to_string()),
            meta_json: json!({ "alert_type": "SOS", "lat": req.lat, "lng": req.lng }),
            exclude_sender: true,
        },
    )
    .await;

    Ok(Json(json!({ "success": true, "alert_id": alert_id })))
}

// ============================================================================
// Attendance Check-In / Check-Out (Odometer + Selfie) & 1-Tap OT Approval
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct AttendanceDto {
    pub id: Uuid,
    pub driver_id: Uuid,
    pub driver_name: String,
    pub vehicle_id: Option<Uuid>,
    pub vehicle_plate: Option<String>,
    pub passenger_id: Option<Uuid>,
    pub passenger_name: Option<String>,
    pub work_date: NaiveDate,
    pub check_in_at: DateTime<Utc>,
    pub check_out_at: Option<DateTime<Utc>>,
    pub odometer_start_km: Option<f64>,
    pub odometer_end_km: Option<f64>,
    pub working_minutes: i32,
    pub ot_minutes: i32,
    pub usage_type: String,
    pub approval_status: String,
    pub adjustment_reason: Option<String>,
    pub check_in_selfie_url: Option<String>,
    pub check_out_selfie_url: Option<String>,
    pub check_in_lat: Option<f64>,
    pub check_in_lng: Option<f64>,
    pub odo_driven_km: f64,
    pub gps_driven_km: f64,
    pub km_divergence_pct: f64,
    pub is_km_divergent: bool,
}

pub async fn list_attendance(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let is_driver = auth.role == "DRIVER";
    let is_passenger = auth.role == "PASSENGER" || auth.role == "COMPANY_ADMIN";

    let rows = sqlx::query_as::<_, AttendanceDto>(
        r#"
        SELECT
            a.id, a.driver_id, du.full_name AS driver_name,
            a.vehicle_id, v.plate_number AS vehicle_plate,
            a.passenger_id, pu.full_name AS passenger_name,
            a.work_date, a.check_in_at, a.check_out_at,
            a.odometer_start_km, a.odometer_end_km,
            a.working_minutes, a.ot_minutes,
            a.usage_type, a.approval_status, a.adjustment_reason,
            a.check_in_selfie_url,
            a.check_out_selfie_url,
            a.check_in_lat,
            a.check_in_lng,
            ROUND(GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0))::numeric, 1)::double precision AS odo_driven_km,
            ROUND(COALESCE(vdm.gps_driven_km, 0.0)::numeric, 1)::double precision AS gps_driven_km,
            CASE
                WHEN GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0)) > 0.0
                     AND COALESCE(vdm.gps_driven_km, 0.0) > 0.0
                THEN ROUND((
                    ABS(GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0)) - COALESCE(vdm.gps_driven_km, 0.0))
                    / GREATEST(COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0), COALESCE(vdm.gps_driven_km, 0.0), 1.0)
                    * 100.0
                )::numeric, 1)::double precision
                ELSE 0.0
            END AS km_divergence_pct,
            CASE
                WHEN GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0)) >= 5.0
                     AND COALESCE(vdm.gps_driven_km, 0.0) > 0.0
                     AND (
                        ABS(GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0)) - COALESCE(vdm.gps_driven_km, 0.0))
                        / GREATEST(COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0), COALESCE(vdm.gps_driven_km, 0.0), 1.0)
                     ) > 0.08
                THEN TRUE
                ELSE FALSE
            END AS is_km_divergent
        FROM attendance_logs a
        INNER JOIN users du ON du.id = a.driver_id
        LEFT JOIN vehicles v ON v.id = a.vehicle_id
        LEFT JOIN users pu ON pu.id = a.passenger_id
        LEFT JOIN vehicle_daily_metrics vdm ON vdm.vehicle_id = a.vehicle_id AND vdm.metric_date = a.work_date
        WHERE (
            ($1::bool = FALSE AND $2::bool = FALSE)
            OR ($1::bool = TRUE AND a.driver_id = $3)
            OR ($2::bool = TRUE AND (
                a.passenger_id = $3
                OR ($4::uuid IS NOT NULL AND v.company_id = $4)
                OR EXISTS (SELECT 1 FROM passenger_profiles pp WHERE pp.user_id = $3 AND pp.dedicated_vehicle_id = a.vehicle_id)
            ))
        )
        ORDER BY a.work_date DESC, a.check_in_at DESC
        LIMIT 60
        "#,
    )
    .bind(is_driver)
    .bind(is_passenger)
    .bind(auth.user_id)
    .bind(auth.company_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

/// Live Shift & Vehicle Odometer State for Driver App (`GET /api/v1/attendance/active-shift`).
pub async fn get_active_shift(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let active_shift = sqlx::query_as::<_, AttendanceDto>(
        r#"
        SELECT
            a.id, a.driver_id, du.full_name AS driver_name,
            a.vehicle_id, v.plate_number AS vehicle_plate,
            a.passenger_id, pu.full_name AS passenger_name,
            a.work_date, a.check_in_at, a.check_out_at,
            a.odometer_start_km, a.odometer_end_km,
            a.working_minutes, a.ot_minutes,
            a.usage_type, a.approval_status, a.adjustment_reason,
            a.check_in_selfie_url,
            a.check_out_selfie_url,
            a.check_in_lat,
            a.check_in_lng,
            ROUND(GREATEST(0.0, COALESCE(a.odometer_end_km - a.odometer_start_km, vdm.odometer_driven_km, 0.0))::numeric, 1)::double precision AS odo_driven_km,
            ROUND(COALESCE(vdm.gps_driven_km, 0.0)::numeric, 1)::double precision AS gps_driven_km,
            0.0::double precision AS km_divergence_pct,
            FALSE AS is_km_divergent
        FROM attendance_logs a
        INNER JOIN users du ON du.id = a.driver_id
        LEFT JOIN vehicles v ON v.id = a.vehicle_id
        LEFT JOIN users pu ON pu.id = a.passenger_id
        LEFT JOIN vehicle_daily_metrics vdm ON vdm.vehicle_id = a.vehicle_id AND vdm.metric_date = a.work_date
        WHERE a.driver_id = $1 AND a.check_out_at IS NULL
        ORDER BY a.check_in_at DESC
        LIMIT 1
        "#,
    )
    .bind(auth.user_id)
    .fetch_optional(&state.db)
    .await?;

    let shift_status: Option<String> =
        sqlx::query_scalar("SELECT shift_status FROM driver_profiles WHERE user_id = $1")
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "active_shift": active_shift,
            "shift_status": shift_status.unwrap_or_else(|| "OFF_DUTY".to_string())
        }
    })))
}

#[derive(Deserialize)]
pub struct CheckInReq {
    pub vehicle_id: Option<Uuid>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub odometer_start_km: f64,
    pub selfie_url: Option<String>,
}

pub async fn attendance_check_in(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CheckInReq>,
) -> AppResult<Json<serde_json::Value>> {
    let vid = match req.vehicle_id {
        Some(v) => Some(v),
        None => sqlx::query_scalar("SELECT id FROM vehicles WHERE fixed_driver_id = $1 LIMIT 1")
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?,
    };

    let log_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO attendance_logs (driver_id, vehicle_id, work_date, check_in_at, check_in_lat, check_in_lng, check_in_selfie_url, odometer_start_km)
        VALUES ($1, $2, CURRENT_DATE, NOW(), $3, $4, $5, $6)
        RETURNING id
        "#,
    )
    .bind(auth.user_id)
    .bind(vid)
    .bind(req.lat)
    .bind(req.lng)
    .bind(&req.selfie_url)
    .bind(req.odometer_start_km)
    .fetch_one(&state.db)
    .await?;

    sqlx::query("UPDATE driver_profiles SET shift_status = 'ON_DUTY' WHERE user_id = $1")
        .bind(auth.user_id)
        .execute(&state.db)
        .await?;

    if let Some(vehicle_id) = vid {
        sqlx::query(
            r#"
            INSERT INTO vehicle_daily_metrics (vehicle_id, driver_id, metric_date, odometer_start_km)
            VALUES ($1, $2, CURRENT_DATE, $3)
            ON CONFLICT (vehicle_id, metric_date)
            DO UPDATE SET odometer_start_km = COALESCE(vehicle_daily_metrics.odometer_start_km, EXCLUDED.odometer_start_km)
            "#,
        )
        .bind(vehicle_id)
        .bind(auth.user_id)
        .bind(req.odometer_start_km)
        .execute(&state.db)
        .await?;
    }

    Ok(Json(json!({ "success": true, "attendance_id": log_id })))
}

#[derive(Deserialize)]
pub struct CheckOutReq {
    pub attendance_id: Option<Uuid>,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub odometer_end_km: f64,
    pub adjustment_reason: Option<String>,
}

pub async fn attendance_check_out(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CheckOutReq>,
) -> AppResult<Json<serde_json::Value>> {
    let row: Option<(Uuid, Option<Uuid>, DateTime<Utc>, Option<f64>)> = if let Some(aid) =
        req.attendance_id
    {
        sqlx::query_as(
            "SELECT id, vehicle_id, check_in_at, odometer_start_km FROM attendance_logs WHERE id = $1",
        )
        .bind(aid)
        .fetch_optional(&state.db)
        .await?
    } else {
        sqlx::query_as(
            "SELECT id, vehicle_id, check_in_at, odometer_start_km FROM attendance_logs WHERE driver_id = $1 AND check_out_at IS NULL ORDER BY check_in_at DESC LIMIT 1",
        )
        .bind(auth.user_id)
        .fetch_optional(&state.db)
        .await?
    };

    let (aid, vid, check_in_at, odo_start) =
        row.ok_or_else(|| AppError::NotFound("No active shift found to check out".to_string()))?;

    let mins = ((Utc::now() - check_in_at).num_minutes().max(1)) as i32;
    let ot_mins = (mins - 480).max(0);
    let driven = (req.odometer_end_km - odo_start.unwrap_or(req.odometer_end_km)).max(0.0);

    sqlx::query(
        r#"
        UPDATE attendance_logs
        SET check_out_at = NOW(),
            check_out_lat = $1,
            check_out_lng = $2,
            odometer_end_km = $3,
            working_minutes = $4,
            ot_minutes = $5,
            adjustment_reason = COALESCE($6, adjustment_reason)
        WHERE id = $7
        "#,
    )
    .bind(req.lat)
    .bind(req.lng)
    .bind(req.odometer_end_km)
    .bind(mins)
    .bind(ot_mins)
    .bind(&req.adjustment_reason)
    .bind(aid)
    .execute(&state.db)
    .await?;

    sqlx::query("UPDATE driver_profiles SET shift_status = 'OFF_DUTY' WHERE user_id = $1")
        .bind(auth.user_id)
        .execute(&state.db)
        .await?;

    let mut discrepancy_alert = false;
    if let Some(vehicle_id) = vid {
        sqlx::query(
            "UPDATE vehicles SET current_odometer_km = GREATEST(current_odometer_km, $1) WHERE id = $2",
        )
        .bind(req.odometer_end_km)
        .bind(vehicle_id)
        .execute(&state.db)
        .await?;

        sqlx::query(
            r#"
            UPDATE vehicle_daily_metrics
            SET odometer_end_km = $1,
                odometer_driven_km = $2,
                driving_minutes = $3
            WHERE vehicle_id = $4 AND metric_date = CURRENT_DATE
            "#,
        )
        .bind(req.odometer_end_km)
        .bind(driven)
        .bind(mins)
        .bind(vehicle_id)
        .execute(&state.db)
        .await?;

        // G6 / Section 3.7: Dual-Km Reconciliation Guard (> 8% discrepancy between Odometer & GPS Km)
        let gps_info: Option<(f64, String, Option<Uuid>)> = sqlx::query_as(
            r#"
            SELECT COALESCE(m.gps_driven_km, 0), v.plate_number, v.company_id
            FROM vehicles v
            LEFT JOIN vehicle_daily_metrics m ON m.vehicle_id = v.id AND m.metric_date = CURRENT_DATE
            WHERE v.id = $1
            "#,
        )
        .bind(vehicle_id)
        .fetch_optional(&state.db)
        .await?;

        if let Some((gps_km, plate, comp_id)) = gps_info {
            let diff_km = (driven - gps_km).abs();
            let ratio = if gps_km >= 5.0 { diff_km / gps_km } else { 0.0 };
            if ratio > 0.08 && diff_km > 3.0 {
                discrepancy_alert = true;
                let pct = (ratio * 100.0).round();
                if let Ok(aid) = sqlx::query_scalar::<_, Uuid>(
                    r#"
                    INSERT INTO alerts (
                        company_id, vehicle_id, driver_id, alert_type, severity,
                        title_vi, title_en, title_ja,
                        message_vi, message_en, message_ja, lat, lng
                    )
                    VALUES ($1, $2, $3, 'KM_DISCREPANCY', 'WARNING', $4, $5, $6, $7, $8, $9, $10, $11)
                    RETURNING id
                    "#,
                )
                .bind(comp_id)
                .bind(vehicle_id)
                .bind(auth.user_id)
                .bind(format!("Lệch số Km Odometer vs GPS ({:.0}%) xe {}", pct, plate))
                .bind(format!("Odometer vs GPS Km Discrepancy ({:.0}%) on {}", pct, plate))
                .bind(format!("メーター・GPS走行距離差異検知 ({:.0}%) 車両 {}", pct, plate))
                .bind(format!("Chốt ca Odo: {:.1} km vs GPS thực tế: {:.1} km (chênh {:.1} km > ngưỡng 8%). Cần kiểm tra đối soát.", driven, gps_km, diff_km))
                .bind(format!("Shift Odometer: {:.1} km vs GPS: {:.1} km (diff {:.1} km exceeds 8% threshold). Please audit.", driven, gps_km, diff_km))
                .bind(format!("退勤メーター実績 {:.1} km と GPS実績 {:.1} km に {:.1} km（8%超）の差異があります。", driven, gps_km, diff_km))
                .bind(req.lat)
                .bind(req.lng)
                .fetch_one(&state.db)
                .await
                {
                    state.broadcast(RealtimeEvent::AlertTriggered(json!({
                        "alert_id": aid,
                        "vehicle_id": vehicle_id,
                        "plate_number": plate,
                        "alert_type": "KM_DISCREPANCY"
                    })));
                }
            }
        }
    }

    // Section 3.6: Classify Overtime Multiplier (OT3 = 3.0x Holiday, OT2 = 2.0x Weekend, OT1 = 1.5x Weekday)
    let is_holiday: bool = sqlx::query_scalar(
        "SELECT EXISTS(SELECT 1 FROM holidays WHERE holiday_date = CURRENT_DATE AND (company_id IS NULL OR company_id = $1))",
    )
    .bind(auth.company_id)
    .fetch_one(&state.db)
    .await
    .unwrap_or(false);

    let wd = chrono::Datelike::weekday(&Utc::now().date_naive());
    let is_weekend = matches!(wd, chrono::Weekday::Sat | chrono::Weekday::Sun);
    let (ot_tier, ot_multiplier) = if is_holiday {
        ("OT3_HOLIDAY", 3.0)
    } else if is_weekend {
        ("OT2_WEEKEND", 2.0)
    } else {
        ("OT1_WEEKDAY", 1.5)
    };

    if ot_mins > 0 || discrepancy_alert {
        let drv_name: String = sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?
            .unwrap_or_else(|| "Tài xế".to_string());
        notifier::notify_managers(
            &state,
            auth.company_id,
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "APPROVAL".to_string(),
                severity: if discrepancy_alert { "WARNING".to_string() } else { "INFO".to_string() },
                title_vi: format!("⏱️ Chốt ca cần duyệt: {}", drv_name),
                title_en: format!("⏱️ Shift Check-Out Needs Approval: {}", drv_name),
                title_ja: format!("⏱️ 退勤・残業承認待ち: {}", drv_name),
                body_vi: format!("{} vừa chốt ca (OT: {} phút • Odo: {:.1} km{}). Vui lòng kiểm tra duyệt.", drv_name, ot_mins, driven, if discrepancy_alert { " • ⚠️ Lệch GPS" } else { "" }),
                body_en: format!("{} checked out (OT: {} min • Odo: {:.1} km{}). Review required.", drv_name, ot_mins, driven, if discrepancy_alert { " • ⚠️ GPS discrepancy" } else { "" }),
                body_ja: format!("{} が退勤しました（残業 {}分 • {:.1} km）。承認を確認してください。", drv_name, ot_mins, driven),
                entity_type: Some("attendance".to_string()),
                entity_id: Some(aid),
                action_url: Some("/approvals".to_string()),
                meta_json: json!({ "attendance_id": aid, "ot_minutes": ot_mins, "discrepancy": discrepancy_alert }),
                exclude_sender: true,
            },
        )
        .await;
    }

    Ok(Json(json!({
        "success": true,
        "working_minutes": mins,
        "ot_minutes": ot_mins,
        "ot_tier": ot_tier,
        "ot_multiplier": ot_multiplier,
        "odometer_driven_km": driven,
        "km_discrepancy_flagged": discrepancy_alert
    })))
}

#[derive(Deserialize)]
pub struct ApproveAttendanceReq {
    pub decision: String, // APPROVED | REJECTED
    pub usage_type: Option<String>, // BUSINESS | PRIVATE
}

pub async fn approve_attendance(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<ApproveAttendanceReq>,
) -> AppResult<Json<serde_json::Value>> {
    if auth.role == "DRIVER" {
        return Err(AppError::Forbidden(
            "Drivers cannot approve attendance or overtime logs".to_string(),
        ));
    }

    let is_global_mgr = matches!(auth.role.as_str(), "SUPER_ADMIN" | "DISPATCHER");
    let is_company_admin = auth.role == "COMPANY_ADMIN";
    let is_customer = matches!(auth.role.as_str(), "PASSENGER" | "CUSTOMER");

    if !is_global_mgr && !is_company_admin && !is_customer {
        return Err(AppError::Forbidden("Insufficient permission to approve attendance".to_string()));
    }

    let allowed: Option<bool> = sqlx::query_scalar(
        r#"
        SELECT (
            $2::bool = TRUE
            OR ($3::bool = TRUE AND ($4::uuid IS NULL OR v.company_id = $4))
            OR (
                $5::bool = TRUE
                AND (
                    a.passenger_id = $6
                    OR EXISTS (
                        SELECT 1 FROM passenger_profiles pp
                        WHERE pp.user_id = $6 AND pp.dedicated_vehicle_id = a.vehicle_id
                    )
                    OR EXISTS (
                        SELECT 1 FROM dispatch_trips dt
                        WHERE dt.primary_passenger_id = $6
                          AND dt.driver_id = a.driver_id
                          AND (dt.scheduled_start AT TIME ZONE 'Asia/Ho_Chi_Minh')::date = a.work_date
                    )
                )
            )
        )
        FROM attendance_logs a
        LEFT JOIN vehicles v ON v.id = a.vehicle_id
        WHERE a.id = $1
        "#,
    )
    .bind(id)
    .bind(is_global_mgr)
    .bind(is_company_admin)
    .bind(auth.company_id)
    .bind(is_customer)
    .bind(auth.user_id)
    .fetch_optional(&state.db)
    .await?;

    match allowed {
        None => return Err(AppError::NotFound("Attendance record not found".to_string())),
        Some(false) => {
            return Err(AppError::Forbidden(
                "You do not have permission to approve this attendance log".to_string(),
            ))
        }
        Some(true) => {}
    }

    let decision = if req.decision.trim().eq_ignore_ascii_case("REJECTED") {
        "REJECTED"
    } else {
        "APPROVED"
    };

    sqlx::query(
        r#"
        UPDATE attendance_logs
        SET approval_status = $1,
            usage_type = COALESCE($2, usage_type),
            approved_by = $3,
            approved_at = NOW()
        WHERE id = $4
        "#,
    )
    .bind(decision)
    .bind(&req.usage_type)
    .bind(auth.user_id)
    .bind(id)
    .execute(&state.db)
    .await?;

    if let Ok(Some((drv_id, work_dt))) = sqlx::query_as::<_, (Uuid, NaiveDate)>(
        "SELECT driver_id, work_date FROM attendance_logs WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await
    {
        let approved = decision == "APPROVED";
        notifier::notify_users_and_managers(
            &state,
            vec![drv_id],
            auth.company_id,
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "APPROVAL".to_string(),
                severity: if approved { "SUCCESS".to_string() } else { "WARNING".to_string() },
                title_vi: if approved {
                    format!("✅ Đã duyệt ca trực / OT ({})", work_dt)
                } else {
                    format!("❌ Từ chối duyệt ca / OT ({})", work_dt)
                },
                title_en: if approved {
                    format!("✅ Shift / OT Approved ({})", work_dt)
                } else {
                    format!("❌ Shift / OT Rejected ({})", work_dt)
                },
                title_ja: if approved {
                    format!("✅ 勤怠・残業が承認されました ({})", work_dt)
                } else {
                    format!("❌ 勤怠・残業が却下されました ({})", work_dt)
                },
                body_vi: format!("Phiếu chấm công ngày {} đã được xử lý: {}.", work_dt, decision),
                body_en: format!("Attendance record for {} has been {}.", work_dt, decision),
                body_ja: format!("{} の勤怠申請は {} となりました。", work_dt, decision),
                entity_type: Some("attendance".to_string()),
                entity_id: Some(id),
                action_url: Some("/approvals".to_string()),
                meta_json: json!({ "attendance_id": id, "decision": decision }),
                exclude_sender: true,
            },
        )
        .await;
    }

    Ok(Json(json!({ "success": true })))
}

pub async fn approve_all_pending_attendance(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let res = sqlx::query(
        r#"
        UPDATE attendance_logs
        SET approval_status = 'APPROVED',
            approved_by = $1,
            approved_at = NOW()
        WHERE approval_status = 'PENDING'
        "#,
    )
    .bind(auth.user_id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "approved_count": res.rows_affected()
    })))
}

pub async fn acknowledge_all_alerts(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let res = sqlx::query(
        r#"
        UPDATE alerts
        SET is_acknowledged = TRUE,
            acknowledged_by = $1,
            acknowledged_at = NOW()
        WHERE is_acknowledged = FALSE
        "#,
    )
    .bind(auth.user_id)
    .execute(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "acknowledged_count": res.rows_affected()
    })))
}

// ============================================================================
// Road Hazards (3rd-Party Sync: Open-Meteo, TomTom, HERE, Auto-Telemetry & Analytics)
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct RoadHazardDto {
    pub id: Uuid,
    pub hazard_type: String, // TRAFFIC_JAM | FLOODING | NARROW_DIFFICULT
    pub severity: String,    // HIGH | WARNING | MODERATE
    pub lat: f64,
    pub lng: f64,
    pub radius_m: f64,
    pub penalty_minutes: f64,
    pub title_vi: String,
    pub title_en: String,
    pub title_ja: String,
    pub advice_vi: String,
    pub advice_en: String,
    pub advice_ja: String,
    pub source_provider: String,
    pub region_code: String,
    pub corridor_name: Option<String>,
    pub rain_mm_1h: Option<f64>,
    pub rain_mm_3h: Option<f64>,
    pub estimated_water_cm: Option<f64>,
    pub current_speed_kmh: Option<f64>,
    pub free_flow_speed_kmh: Option<f64>,
    pub confidence_pct: i32,
    pub occurrence_count: i32,
    pub is_active: bool,
    pub last_synced_at: DateTime<Utc>,
    pub expires_at: Option<DateTime<Utc>>,
    pub created_at: DateTime<Utc>,
}

#[derive(Deserialize, Default)]
pub struct ListHazardsQuery {
    pub include_inactive: Option<bool>,
    pub region: Option<String>,
}

pub async fn list_road_hazards(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(q): Query<ListHazardsQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let include_inactive = q.include_inactive.unwrap_or(false);
    let region_filter = q
        .region
        .as_deref()
        .map(str::trim)
        .filter(|r| !r.is_empty() && !r.eq_ignore_ascii_case("ALL"))
        .map(str::to_uppercase);

    let rows = sqlx::query_as::<_, RoadHazardDto>(
        r#"
        SELECT
            id, hazard_type, severity, lat, lng, radius_m, penalty_minutes,
            title_vi, title_en, title_ja,
            advice_vi, advice_en, advice_ja,
            source_provider, region_code, corridor_name,
            rain_mm_1h, rain_mm_3h, estimated_water_cm,
            current_speed_kmh, free_flow_speed_kmh,
            confidence_pct, occurrence_count, is_active,
            last_synced_at, expires_at, created_at
        FROM road_hazards
        WHERE ($1 OR (is_active = TRUE AND (expires_at IS NULL OR expires_at > NOW())))
          AND ($2::text IS NULL OR region_code = $2)
        ORDER BY is_active DESC, penalty_minutes DESC, confidence_pct DESC, last_synced_at DESC
        LIMIT 100
        "#,
    )
    .bind(include_inactive)
    .bind(region_filter)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize)]
pub struct ReportRoadHazardReq {
    pub hazard_type: String,
    pub severity: Option<String>,
    pub lat: f64,
    pub lng: f64,
    pub radius_m: Option<f64>,
    pub title: Option<String>,
    pub advice: Option<String>,
    pub corridor_name: Option<String>,
}

pub async fn report_road_hazard(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<ReportRoadHazardReq>,
) -> AppResult<Json<serde_json::Value>> {
    let htype = match req.hazard_type.as_str() {
        "FLOODING" | "NARROW_DIFFICULT" | "TRAFFIC_JAM" => req.hazard_type.clone(),
        _ => "TRAFFIC_JAM".to_string(),
    };
    let sev = req.severity.unwrap_or_else(|| "WARNING".to_string());
    let rad = req.radius_m.unwrap_or(550.0).clamp(150.0, 2500.0);
    let penalty = match htype.as_str() {
        "FLOODING" => 20.0,
        "TRAFFIC_JAM" => 14.0,
        _ => 11.0,
    };

    let is_manager = matches!(
        auth.role.as_str(),
        "SUPER_ADMIN" | "DISPATCHER" | "COMPANY_ADMIN"
    );
    let source_provider = if is_manager {
        "DISPATCHER_PIN"
    } else {
        "DRIVER_REPORT"
    };
    let confidence_pct = if is_manager { 88 } else { 75 };
    let region_code = infer_region_code(req.lat, req.lng);

    let (def_vi, def_en, def_ja, adv_vi, adv_en, adv_ja) = match htype.as_str() {
        "FLOODING" => (
            "Điểm ngập nước báo cáo từ hiện trường",
            "Field-reported waterlogged / flooded road",
            "現場からの冠水・浸水区間リアルタイム報告",
            "Ưu tiên chuyển sang lộ trình đường cao / trục chính để tránh ngập nước.",
            "Switch to higher-elevation arterial route to avoid waterlogged lane.",
            "浸水を避けるため幹線高架・代替優先ルートへ迂回してください。",
        ),
        "NARROW_DIFFICULT" => (
            "Đoạn đường nhỏ hẹp / khó di chuyển cho xe đoàn",
            "Narrow / difficult road segment reported from field",
            "狭路・大型車通行困難区間の報告",
            "Khuyến nghị đi trục đại lộ rộng rãi cho xe 7-45 chỗ.",
            "Recommended wide arterial avenue for 7-45 seat fleet vehicles.",
            "7〜45人乗り車両は広い幹線道路ルートを優先してください。",
        ),
        _ => (
            "Điểm ùn tắc giao thông báo cáo trực tiếp",
            "Live heavy traffic congestion reported from field",
            "リアルタイム渋滞発生区間の報告",
            "Hệ thống tự động hạ độ ưu tiên nhánh này và đề xuất tuyến thay thế nhanh hơn.",
            "Route priority lowered automatically; faster alternative route prioritized.",
            "この区間の優先度を下げ、よりスムーズな代替ルートを優先案内します。",
        ),
    };

    let custom_title = req.title.as_deref().map(str::trim).filter(|s| !s.is_empty());
    let custom_adv = req.advice.as_deref().map(str::trim).filter(|s| !s.is_empty());
    let corridor = req
        .corridor_name
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .or(custom_title)
        .unwrap_or(def_vi);

    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO road_hazards (
            hazard_type, severity, lat, lng, radius_m, penalty_minutes,
            title_vi, title_en, title_ja,
            advice_vi, advice_en, advice_ja,
            source_provider, region_code, corridor_name, confidence_pct,
            reported_by, expires_at, last_synced_at
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, NOW() + INTERVAL '6 hours', NOW())
        RETURNING id
        "#,
    )
    .bind(&htype)
    .bind(&sev)
    .bind(req.lat)
    .bind(req.lng)
    .bind(rad)
    .bind(penalty)
    .bind(custom_title.unwrap_or(def_vi))
    .bind(custom_title.unwrap_or(def_en))
    .bind(custom_title.unwrap_or(def_ja))
    .bind(custom_adv.unwrap_or(adv_vi))
    .bind(custom_adv.unwrap_or(adv_en))
    .bind(custom_adv.unwrap_or(adv_ja))
    .bind(source_provider)
    .bind(region_code)
    .bind(corridor)
    .bind(confidence_pct)
    .bind(auth.user_id)
    .fetch_one(&state.db)
    .await?;

    let _ = sqlx::query(
        r#"
        INSERT INTO hazard_observation_logs (
            hazard_id, region_code, corridor_name, hazard_type, source_provider,
            severity, delay_minutes, confidence_pct
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        "#,
    )
    .bind(id)
    .bind(region_code)
    .bind(corridor)
    .bind(&htype)
    .bind(source_provider)
    .bind(&sev)
    .bind(penalty)
    .bind(confidence_pct)
    .execute(&state.db)
    .await;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "kind": "ROAD_HAZARD_REPORTED",
        "id": id
    })));

    if !is_manager {
        let reporter_name: String = sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
            .bind(auth.user_id)
            .fetch_optional(&state.db)
            .await?
            .unwrap_or_else(|| "Tài xế".to_string());
        notifier::notify_managers(
            &state,
            auth.company_id,
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "SAFETY_ALERT".to_string(),
                severity: "WARNING".to_string(),
                title_vi: format!("🚧 Báo cáo tuyến đường: {}", corridor),
                title_en: format!("🚧 Road Hazard Reported: {}", corridor),
                title_ja: format!("🚧 道路障害報告: {}", corridor),
                body_vi: format!("{} báo cáo {} tại {}.", reporter_name, htype, corridor),
                body_en: format!("{} reported {} at {}.", reporter_name, htype, corridor),
                body_ja: format!("{} が {} を報告しました（{}）。", reporter_name, htype, corridor),
                entity_type: Some("road_hazard".to_string()),
                entity_id: Some(id),
                action_url: Some("/fleet".to_string()),
                meta_json: json!({ "hazard_id": id, "hazard_type": htype }),
                exclude_sender: true,
            },
        )
        .await;
    }

    Ok(Json(json!({ "success": true, "id": id })))
}

#[derive(Deserialize)]
pub struct ResolveHazardReq {
    pub is_active: Option<bool>,
}

pub async fn resolve_road_hazard(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<ResolveHazardReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let active = req.is_active.unwrap_or(false);

    sqlx::query(
        r#"
        UPDATE road_hazards
        SET is_active = $2,
            resolved_at = CASE WHEN $2 THEN NULL ELSE NOW() END,
            expires_at = CASE WHEN $2 THEN NOW() + INTERVAL '4 hours' ELSE expires_at END,
            last_synced_at = NOW()
        WHERE id = $1
        "#,
    )
    .bind(id)
    .bind(active)
    .execute(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "kind": "ROAD_HAZARD_RESOLVED",
        "id": id,
        "is_active": active
    })));

    Ok(Json(json!({ "success": true, "id": id, "is_active": active })))
}

#[derive(Deserialize, Default)]
pub struct TriggerHazardSyncReq {
    pub simulate_rain_region: Option<String>,
    pub rain_mm: Option<f64>,
}

pub async fn trigger_hazard_sync(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<TriggerHazardSyncReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let sim_pair = req
        .simulate_rain_region
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(|reg| (reg, req.rain_mm.unwrap_or(38.0).clamp(0.0, 180.0)));

    let report = run_full_third_party_sync(&state, sim_pair).await?;
    Ok(Json(json!({ "success": true, "data": report })))
}

#[derive(Deserialize)]
pub struct UpdateProviderConfigReq {
    pub provider_code: String,
    pub is_enabled: Option<bool>,
    pub api_key: Option<String>,
}

pub async fn update_hazard_provider_config(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<UpdateProviderConfigReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;

    let clean_key = req
        .api_key
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty() && !s.contains("••••"));

    if let Some(k) = clean_key {
        sqlx::query(
            r#"
            UPDATE third_party_provider_configs
            SET api_key = $2,
                is_enabled = COALESCE($3, is_enabled),
                last_status = 'CONFIGURED',
                updated_at = NOW()
            WHERE provider_code = $1
            "#,
        )
        .bind(&req.provider_code)
        .bind(k)
        .bind(req.is_enabled)
        .execute(&state.db)
        .await?;
    } else if req.api_key.as_deref() == Some("") {
        sqlx::query(
            r#"
            UPDATE third_party_provider_configs
            SET api_key = NULL,
                is_enabled = COALESCE($2, is_enabled),
                last_status = CASE WHEN provider_code IN ('TOMTOM_TRAFFIC', 'HERE_TRAFFIC') THEN 'AWAITING_API_KEY' ELSE last_status END,
                updated_at = NOW()
            WHERE provider_code = $1
            "#,
        )
        .bind(&req.provider_code)
        .bind(req.is_enabled)
        .execute(&state.db)
        .await?;
    } else if let Some(en) = req.is_enabled {
        sqlx::query(
            "UPDATE third_party_provider_configs SET is_enabled = $2, updated_at = NOW() WHERE provider_code = $1",
        )
        .bind(&req.provider_code)
        .bind(en)
        .execute(&state.db)
        .await?;
    }

    let report = run_full_third_party_sync(&state, None).await?;
    Ok(Json(json!({ "success": true, "sync_report": report })))
}

#[derive(Deserialize, Default)]
pub struct HazardAnalyticsQuery {
    pub days: Option<i32>,
    pub region: Option<String>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct WeatherHubDto {
    pub region_code: String,
    pub region_name_vi: String,
    pub region_name_en: String,
    pub region_name_ja: String,
    pub lat: f64,
    pub lng: f64,
    pub temperature_c: f64,
    pub current_rain_mm: f64,
    pub rain_1h_mm: f64,
    pub rain_3h_mm: f64,
    pub forecast_next_3h_mm: f64,
    pub weather_code: i32,
    pub flood_risk_level: String,
    pub updated_at: DateTime<Utc>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct SourceBreakdownDto {
    pub source_provider: String,
    pub obs_count: i64,
    pub avg_confidence_pct: f64,
    pub avg_delay_minutes: f64,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct TopHotspotDto {
    pub corridor_name: String,
    pub region_code: String,
    pub hazard_type: String,
    pub primary_source: String,
    pub total_occurrences: i64,
    pub avg_delay_minutes: f64,
    pub max_water_cm: Option<f64>,
    pub min_speed_kmh: Option<f64>,
    pub avg_confidence_pct: f64,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub currently_active: bool,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct HourlySlotDto {
    pub slot_label: String,
    pub slot_order: i32,
    pub traffic_count: i64,
    pub flood_count: i64,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct DailyTrendDto {
    pub obs_date: NaiveDate,
    pub traffic_count: i64,
    pub flood_count: i64,
}

pub async fn get_road_hazard_analytics(
    State(state): State<AppState>,
    _auth: AuthUser,
    Query(q): Query<HazardAnalyticsQuery>,
) -> AppResult<Json<serde_json::Value>> {
    let days = q.days.unwrap_or(14).clamp(1, 90);
    let region_filter = q
        .region
        .as_deref()
        .map(str::trim)
        .filter(|r| !r.is_empty() && !r.eq_ignore_ascii_case("ALL"))
        .map(str::to_uppercase);

    // 1. Active Live Hazard Counts by Type
    let active_counts: (i64, i64, i64, f64) = sqlx::query_as(
        r#"
        SELECT
            COUNT(*) FILTER (WHERE hazard_type = 'TRAFFIC_JAM'),
            COUNT(*) FILTER (WHERE hazard_type = 'FLOODING'),
            COUNT(*) FILTER (WHERE hazard_type = 'NARROW_DIFFICULT'),
            COALESCE(AVG(confidence_pct::double precision), 93.0)
        FROM road_hazards
        WHERE is_active = TRUE
          AND (expires_at IS NULL OR expires_at > NOW())
          AND ($1::text IS NULL OR region_code = $1)
        "#,
    )
    .bind(&region_filter)
    .fetch_one(&state.db)
    .await?;

    // 2. Source Breakdown over period
    let by_source = sqlx::query_as::<_, SourceBreakdownDto>(
        r#"
        SELECT
            source_provider,
            COUNT(*) AS obs_count,
            ROUND(AVG(confidence_pct::numeric), 1)::double precision AS avg_confidence_pct,
            ROUND(AVG(delay_minutes::numeric), 1)::double precision AS avg_delay_minutes
        FROM hazard_observation_logs
        WHERE observed_at >= NOW() - ($1 || ' days')::interval
          AND ($2::text IS NULL OR region_code = $2)
        GROUP BY source_provider
        ORDER BY obs_count DESC
        "#,
    )
    .bind(days.to_string())
    .bind(&region_filter)
    .fetch_all(&state.db)
    .await?;

    let total_obs: i64 = by_source.iter().map(|x| x.obs_count).sum();
    let driver_obs: i64 = by_source
        .iter()
        .filter(|x| x.source_provider == "DRIVER_REPORT")
        .map(|x| x.obs_count)
        .sum();
    let third_party_share_pct = if total_obs > 0 {
        (((total_obs - driver_obs) as f64 / total_obs as f64) * 1000.0).round() / 10.0
    } else {
        100.0
    };

    // 3. Top Corridors / Hotspots
    let top_hotspots = sqlx::query_as::<_, TopHotspotDto>(
        r#"
        SELECT
            l.corridor_name,
            MAX(l.region_code) AS region_code,
            l.hazard_type,
            (ARRAY_AGG(l.source_provider ORDER BY l.confidence_pct DESC))[1] AS primary_source,
            COUNT(*) AS total_occurrences,
            ROUND(AVG(l.delay_minutes::numeric), 1)::double precision AS avg_delay_minutes,
            MAX(l.water_depth_cm) AS max_water_cm,
            MIN(l.speed_kmh) AS min_speed_kmh,
            ROUND(AVG(l.confidence_pct::numeric), 1)::double precision AS avg_confidence_pct,
            MAX(h.lat) AS lat,
            MAX(h.lng) AS lng,
             COALESCE(BOOL_OR(h.is_active AND (h.expires_at IS NULL OR h.expires_at > NOW())), FALSE) AS currently_active
        FROM hazard_observation_logs l
        LEFT JOIN road_hazards h ON h.corridor_name = l.corridor_name AND h.hazard_type = l.hazard_type
        WHERE l.observed_at >= NOW() - ($1 || ' days')::interval
          AND ($2::text IS NULL OR l.region_code = $2)
        GROUP BY l.corridor_name, l.hazard_type
        ORDER BY currently_active DESC, total_occurrences DESC, avg_delay_minutes DESC
        LIMIT 10
        "#,
    )
    .bind(days.to_string())
    .bind(&region_filter)
    .fetch_all(&state.db)
    .await?;

    // 4. Vietnam Local Time-of-Day Distribution (UTC+7)
    let hourly_distribution = sqlx::query_as::<_, HourlySlotDto>(
        r#"
        SELECT
            slot_label,
            slot_order,
            COUNT(*) FILTER (WHERE hazard_type = 'TRAFFIC_JAM') AS traffic_count,
            COUNT(*) FILTER (WHERE hazard_type = 'FLOODING') AS flood_count
        FROM (
            SELECT
                hazard_type,
                CASE
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 6 AND 9 THEN '06:00–09:30'
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 10 AND 12 THEN '09:30–12:30'
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 13 AND 15 THEN '12:30–16:00'
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 16 AND 19 THEN '16:00–19:30'
                    ELSE '19:30–06:00'
                END AS slot_label,
                CASE
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 6 AND 9 THEN 1
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 10 AND 12 THEN 2
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 13 AND 15 THEN 3
                    WHEN EXTRACT(HOUR FROM (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) BETWEEN 16 AND 19 THEN 4
                    ELSE 5
                END AS slot_order
            FROM hazard_observation_logs
            WHERE observed_at >= NOW() - ($1 || ' days')::interval
              AND ($2::text IS NULL OR region_code = $2)
        ) sub
        GROUP BY slot_label, slot_order
        ORDER BY slot_order ASC
        "#,
    )
    .bind(days.to_string())
    .bind(&region_filter)
    .fetch_all(&state.db)
    .await?;

    // 5. Daily Trend
    let daily_trend = sqlx::query_as::<_, DailyTrendDto>(
        r#"
        SELECT
            (observed_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS obs_date,
            COUNT(*) FILTER (WHERE hazard_type = 'TRAFFIC_JAM') AS traffic_count,
            COUNT(*) FILTER (WHERE hazard_type = 'FLOODING') AS flood_count
        FROM hazard_observation_logs
        WHERE observed_at >= NOW() - ($1 || ' days')::interval
          AND ($2::text IS NULL OR region_code = $2)
        GROUP BY 1
        ORDER BY 1 ASC
        "#,
    )
    .bind(days.to_string())
    .bind(&region_filter)
    .fetch_all(&state.db)
    .await?;

    // 6. Regional Live Open-Meteo Weather Snapshots
    let weather_hubs = sqlx::query_as::<_, WeatherHubDto>(
        r#"
        SELECT
            region_code, region_name_vi, region_name_en, region_name_ja,
            lat, lng, temperature_c, current_rain_mm, rain_1h_mm, rain_3h_mm,
            forecast_next_3h_mm, weather_code, flood_risk_level, updated_at
        FROM regional_weather_snapshots
        ORDER BY CASE region_code
            WHEN 'HANOI' THEN 1
            WHEN 'HAIPHONG' THEN 2
            WHEN 'BACNINH' THEN 3
            WHEN 'HCMC' THEN 4
            WHEN 'BINHDUONG' THEN 5
            ELSE 6
        END
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    // 7. Provider Connector Status (masking raw API keys)
    let raw_providers: Vec<(
        String,
        String,
        String,
        bool,
        Option<String>,
        i32,
        String,
        Option<String>,
        Option<DateTime<Utc>>,
    )> = sqlx::query_as(
        r#"
        SELECT
            provider_code, display_name, category, is_enabled, api_key,
            sync_interval_sec, last_status, last_message, last_synced_at
        FROM third_party_provider_configs
        ORDER BY CASE provider_code
            WHEN 'OPEN_METEO_HYDRO' THEN 1
            WHEN 'TOMTOM_TRAFFIC' THEN 2
            WHEN 'HERE_TRAFFIC' THEN 3
            ELSE 4
        END
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let providers: Vec<serde_json::Value> = raw_providers
        .into_iter()
        .map(|(code, name, cat, en, key_opt, interval, st, msg, synced)| {
            let has_key = key_opt.as_deref().map(|s| !s.trim().is_empty()).unwrap_or(false);
            let masked = key_opt
                .as_deref()
                .filter(|s| s.len() >= 6)
                .map(|s| format!("{}••••{}", &s[..3], &s[s.len() - 3..]))
                .unwrap_or_default();
            json!({
                "provider_code": code,
                "display_name": name,
                "category": cat,
                "is_enabled": en,
                "requires_api_key": code == "TOMTOM_TRAFFIC" || code == "HERE_TRAFFIC",
                "has_api_key": has_key,
                "api_key_masked": masked,
                "sync_interval_sec": interval,
                "last_status": st,
                "last_message": msg,
                "last_synced_at": synced,
            })
        })
        .collect();

    // 8. Recent Sync Audit Runs
    let sync_runs: Vec<(String, String, i32, i32, i32, Option<String>, DateTime<Utc>)> =
        sqlx::query_as(
            r#"
            SELECT provider, status, regions_scanned, hazards_synced, latency_ms, summary_note, synced_at
            FROM hazard_sync_runs
            ORDER BY synced_at DESC
            LIMIT 6
            "#,
        )
        .fetch_all(&state.db)
        .await?;

    let recent_sync_runs: Vec<serde_json::Value> = sync_runs
        .into_iter()
        .map(|(p, st, reg_cnt, hz_cnt, lat_ms, note, ts)| {
            json!({
                "provider": p,
                "status": st,
                "regions_scanned": reg_cnt,
                "hazards_synced": hz_cnt,
                "latency_ms": lat_ms,
                "summary_note": note,
                "synced_at": ts,
            })
        })
        .collect();

    let peak_slot = hourly_distribution
        .iter()
        .max_by_key(|s| s.traffic_count + s.flood_count)
        .map(|s| s.slot_label.clone())
        .unwrap_or_else(|| "16:00–19:30".to_string());

    Ok(Json(json!({
        "success": true,
        "data": {
            "period_days": days,
            "kpi": {
                "active_traffic_count": active_counts.0,
                "active_flood_count": active_counts.1,
                "active_narrow_count": active_counts.2,
                "avg_active_confidence_pct": (active_counts.3 * 10.0).round() / 10.0,
                "total_observations": total_obs,
                "third_party_share_pct": third_party_share_pct,
                "driver_report_share_pct": ((100.0 - third_party_share_pct) * 10.0).round() / 10.0,
                "peak_hour_window": peak_slot,
            },
            "weather_hubs": weather_hubs,
            "providers": providers,
            "by_source": by_source,
            "top_hotspots": top_hotspots,
            "hourly_distribution": hourly_distribution,
            "daily_trend": daily_trend,
            "recent_sync_runs": recent_sync_runs,
        }
    })))
}

#[derive(Deserialize)]
pub struct RouteDeviationReq {
    pub vehicle_id: Uuid,
    pub trip_id: Option<Uuid>,
    pub lat: f64,
    pub lng: f64,
    pub deviation_meters: f64,
    pub action: Option<String>, // "WARNED" | "REROUTED_NEW_ROAD"
}

pub async fn report_route_deviation(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<RouteDeviationReq>,
) -> AppResult<Json<serde_json::Value>> {
    let existing: Option<Uuid> = sqlx::query_scalar(
        r#"
        SELECT id FROM alerts
        WHERE vehicle_id = $1
          AND alert_type = 'ROUTE_DEVIATION'
          AND is_acknowledged = FALSE
          AND created_at > NOW() - INTERVAL '8 minutes'
        LIMIT 1
        "#,
    )
    .bind(req.vehicle_id)
    .fetch_optional(&state.db)
    .await?;

    if let Some(aid) = existing {
        return Ok(Json(json!({ "success": true, "alert_id": aid, "deduplicated": true })));
    }

    let plate: String = sqlx::query_scalar("SELECT plate_number FROM vehicles WHERE id = $1")
        .bind(req.vehicle_id)
        .fetch_optional(&state.db)
        .await?
        .unwrap_or_else(|| "Vehicle".to_string());

    let dev_m = req.deviation_meters.round() as i64;
    let is_reroute = req.action.as_deref() == Some("REROUTED_NEW_ROAD");

    let (t_vi, t_en, t_ja, m_vi, m_en, m_ja) = if is_reroute {
        (
            format!("Xe {} chuyển hướng lộ trình thay thế ({}m)", plate, dev_m),
            format!("Vehicle {} switched to alternate road ({}m)", plate, dev_m),
            format!("車両 {} が代替道路ルートへ変更しました ({}m)", plate, dev_m),
            "Lái xe đã chọn đi hướng đường thay thế và hệ thống đã cập nhật lại chỉ dẫn tối ưu theo các chặng kế tiếp.".to_string(),
            "Driver selected an alternate road and navigation recalculated optimal guidance through sequential stops.".to_string(),
            "運転手が別ルートを選択したため、次の経由地へ向けた最適ルート案内を再計算しました。".to_string(),
        )
    } else {
        (
            format!("Cảnh báo xe {} đi lệch lộ trình quy định ({}m)", plate, dev_m),
            format!("Vehicle {} off-route deviation detected ({}m)", plate, dev_m),
            format!("車両 {} の指定ルート逸脱を検知 ({}m)", plate, dev_m),
            format!("Phát hiện xe lệch {}m khỏi tuyến đường quy định. Đã phát nhắc nhở và hướng dẫn quay lại lộ trình chuẩn trên ứng dụng lái xe.", dev_m),
            format!("Detected {}m deviation from prescribed route. Driver reminded with return-to-route turn guidance.", dev_m),
            format!("指定ルートから {}m の逸脱を検知。運転手アプリに警告と復帰ルート案内を表示しました。", dev_m),
        )
    };

    let alert_id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO alerts (
            company_id, vehicle_id, driver_id, trip_id, alert_type, severity,
            title_vi, title_en, title_ja,
            message_vi, message_en, message_ja,
            lat, lng
        )
        VALUES ($1, $2, $3, $4, 'ROUTE_DEVIATION', 'WARNING', $5, $6, $7, $8, $9, $10, $11, $12)
        RETURNING id
        "#,
    )
    .bind(auth.company_id)
    .bind(req.vehicle_id)
    .bind(auth.user_id)
    .bind(req.trip_id)
    .bind(&t_vi)
    .bind(&t_en)
    .bind(&t_ja)
    .bind(&m_vi)
    .bind(&m_en)
    .bind(&m_ja)
    .bind(req.lat)
    .bind(req.lng)
    .fetch_one(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::AlertTriggered(json!({
        "alert_id": alert_id,
        "vehicle_id": req.vehicle_id,
        "plate_number": plate,
        "alert_type": "ROUTE_DEVIATION",
        "deviation_meters": dev_m
    })));

    notifier::notify_managers(
        &state,
        auth.company_id,
        NotificationPayload {
            company_id: auth.company_id,
            sender_user_id: Some(auth.user_id),
            sender_role: Some(auth.role.clone()),
            category: "SAFETY_ALERT".to_string(),
            severity: "WARNING".to_string(),
            title_vi: format!("🛣️ Xe {} lệch tuyến ({:.0}m)", plate, dev_m),
            title_en: format!("🛣️ Route deviation on {} ({:.0}m)", plate, dev_m),
            title_ja: format!("🛣️ 車両 {} ルート逸脱 ({:.0}m)", plate, dev_m),
            body_vi: m_vi,
            body_en: m_en,
            body_ja: m_ja,
            entity_type: Some("vehicle".to_string()),
            entity_id: Some(req.vehicle_id),
            action_url: Some("/fleet".to_string()),
            meta_json: json!({ "alert_id": alert_id, "deviation_meters": dev_m }),
            exclude_sender: true,
        },
    )
    .await;

    Ok(Json(json!({ "success": true, "alert_id": alert_id })))
}

// ============================================================================
// G10: Trip Expenses (Toll VETC/ePass, Fuel, Parking, Airport Fee) & 1-Tap Approval
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct TripExpenseDto {
    pub id: Uuid,
    pub trip_id: Option<Uuid>,
    pub trip_code: Option<String>,
    pub trip_title: Option<String>,
    pub vehicle_id: Uuid,
    pub vehicle_plate: String,
    pub driver_id: Uuid,
    pub driver_name: String,
    pub expense_type: String,
    pub amount_vnd: f64,
    pub receipt_url: Option<String>,
    pub note: Option<String>,
    pub approval_status: String,
    pub created_at: DateTime<Utc>,
}

pub async fn list_trip_expenses(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let is_driver = auth.role == "DRIVER";
    let rows = sqlx::query_as::<_, TripExpenseDto>(
        r#"
        SELECT
            e.id,
            e.trip_id,
            t.trip_code,
            t.title AS trip_title,
            e.vehicle_id,
            v.plate_number AS vehicle_plate,
            e.driver_id,
            u.full_name AS driver_name,
            e.expense_type,
            e.amount_vnd,
            e.receipt_url,
            e.note,
            e.approval_status,
            e.created_at
        FROM trip_expenses e
        INNER JOIN vehicles v ON v.id = e.vehicle_id
        INNER JOIN users u ON u.id = e.driver_id
        LEFT JOIN dispatch_trips t ON t.id = e.trip_id
        WHERE ($1::bool = FALSE OR e.driver_id = $2)
        ORDER BY
            CASE WHEN e.approval_status = 'PENDING' THEN 0 ELSE 1 END ASC,
            e.created_at DESC
        LIMIT 120
        "#,
    )
    .bind(is_driver)
    .bind(auth.user_id)
    .fetch_all(&state.db)
    .await?;

    Ok(Json(json!({ "success": true, "data": rows })))
}

#[derive(Deserialize)]
pub struct CreateTripExpenseReq {
    pub trip_id: Option<Uuid>,
    pub vehicle_id: Option<Uuid>,
    pub expense_type: String, // TOLL_VETC | FUEL | PARKING | AIRPORT_FEE | OTHER
    pub amount_vnd: f64,
    pub receipt_url: Option<String>,
    pub note: Option<String>,
}

pub async fn create_trip_expense(
    State(state): State<AppState>,
    auth: AuthUser,
    Json(req): Json<CreateTripExpenseReq>,
) -> AppResult<Json<serde_json::Value>> {
    if req.amount_vnd <= 0.0 {
        return Err(AppError::bad_request_i18n(
            "Số tiền chi phí phải lớn hơn 0 VND",
            "Expense amount must be greater than 0 VND",
            "経費金額は 0 VND より大きい値を入力してください",
        ));
    }

    let resolved_vid: Option<Uuid> = match req.vehicle_id {
        Some(v) => Some(v),
        None => {
            sqlx::query_scalar("SELECT id FROM vehicles WHERE fixed_driver_id = $1 LIMIT 1")
                .bind(auth.user_id)
                .fetch_optional(&state.db)
                .await?
        }
    };
    let vid = resolved_vid.ok_or_else(|| {
        AppError::bad_request_i18n(
            "Vui lòng chọn phương tiện phát sinh chi phí",
            "Please select the vehicle associated with this expense",
            "経費が発生した車両を選択してください",
        )
    })?;

    let id: Uuid = sqlx::query_scalar(
        r#"
        INSERT INTO trip_expenses (trip_id, vehicle_id, driver_id, expense_type, amount_vnd, receipt_url, note)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        RETURNING id
        "#,
    )
    .bind(req.trip_id)
    .bind(vid)
    .bind(auth.user_id)
    .bind(req.expense_type.trim())
    .bind(req.amount_vnd)
    .bind(&req.receipt_url)
    .bind(&req.note)
    .fetch_one(&state.db)
    .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "EXPENSE_CREATED",
        "expense_id": id
    })));

    let drv_name: String = sqlx::query_scalar("SELECT full_name FROM users WHERE id = $1")
        .bind(auth.user_id)
        .fetch_optional(&state.db)
        .await?
        .unwrap_or_else(|| "Tài xế".to_string());
    notifier::notify_managers(
        &state,
        auth.company_id,
        NotificationPayload {
            company_id: auth.company_id,
            sender_user_id: Some(auth.user_id),
            sender_role: Some(auth.role.clone()),
            category: "APPROVAL".to_string(),
            severity: "INFO".to_string(),
            title_vi: format!("🧾 Đề xuất duyệt chi phí từ {}", drv_name),
            title_en: format!("🧾 Expense Approval Request from {}", drv_name),
            title_ja: format!("🧾 経費承認申請: {}", drv_name),
            body_vi: format!("Loại: {} • Số tiền: {:.0}đ.", req.expense_type.trim(), req.amount_vnd),
            body_en: format!("Type: {} • Amount: {:.0} VND.", req.expense_type.trim(), req.amount_vnd),
            body_ja: format!("種別: {} • 金額: {:.0} VND。", req.expense_type.trim(), req.amount_vnd),
            entity_type: Some("expense".to_string()),
            entity_id: Some(id),
            action_url: Some("/approvals".to_string()),
            meta_json: json!({ "expense_id": id, "amount_vnd": req.amount_vnd }),
            exclude_sender: true,
        },
    )
    .await;

    Ok(Json(json!({ "success": true, "id": id })))
}

#[derive(Deserialize)]
pub struct DecideExpenseReq {
    pub decision: String, // APPROVED | REJECTED
}

pub async fn approve_trip_expense(
    State(state): State<AppState>,
    auth: AuthUser,
    Path(id): Path<Uuid>,
    Json(req): Json<DecideExpenseReq>,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let status = if req.decision == "REJECTED" { "REJECTED" } else { "APPROVED" };
    sqlx::query("UPDATE trip_expenses SET approval_status = $1 WHERE id = $2")
        .bind(status)
        .bind(id)
        .execute(&state.db)
        .await?;

    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "action": "EXPENSE_DECIDED",
        "expense_id": id,
        "status": status
    })));

    if let Ok(Some((drv_id, exp_type, amt))) = sqlx::query_as::<_, (Uuid, String, f64)>(
        "SELECT driver_id, expense_type, amount_vnd FROM trip_expenses WHERE id = $1",
    )
    .bind(id)
    .fetch_optional(&state.db)
    .await
    {
        let approved = status == "APPROVED";
        notifier::notify_users(
            &state,
            vec![drv_id],
            NotificationPayload {
                company_id: auth.company_id,
                sender_user_id: Some(auth.user_id),
                sender_role: Some(auth.role.clone()),
                category: "APPROVAL".to_string(),
                severity: if approved { "SUCCESS".to_string() } else { "WARNING".to_string() },
                title_vi: if approved {
                    format!("✅ Đã duyệt chi phí {} ({:.0}đ)", exp_type, amt)
                } else {
                    format!("❌ Từ chối chi phí {} ({:.0}đ)", exp_type, amt)
                },
                title_en: if approved {
                    format!("✅ Expense Approved: {} ({:.0} VND)", exp_type, amt)
                } else {
                    format!("❌ Expense Rejected: {} ({:.0} VND)", exp_type, amt)
                },
                title_ja: if approved {
                    format!("✅ 経費が承認されました: {} ({:.0} VND)", exp_type, amt)
                } else {
                    format!("❌ 経費が却下されました: {} ({:.0} VND)", exp_type, amt)
                },
                body_vi: format!("Khoản chi phí {} số tiền {:.0}đ đã được {}.", exp_type, amt, if approved { "duyệt" } else { "từ chối" }),
                body_en: format!("Your {} expense of {:.0} VND has been {}.", exp_type, amt, status),
                body_ja: format!("{} 経費（{:.0} VND）は {} となりました。", exp_type, amt, status),
                entity_type: Some("expense".to_string()),
                entity_id: Some(id),
                action_url: Some("/approvals".to_string()),
                meta_json: json!({ "expense_id": id, "status": status }),
                exclude_sender: true,
            },
        )
        .await;
    }

    Ok(Json(json!({ "success": true, "status": status })))
}

pub async fn approve_all_pending_expenses(
    State(state): State<AppState>,
    auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    auth.require_manager()?;
    let res = sqlx::query("UPDATE trip_expenses SET approval_status = 'APPROVED' WHERE approval_status = 'PENDING'")
        .execute(&state.db)
        .await?;

    Ok(Json(json!({
        "success": true,
        "approved_count": res.rows_affected()
    })))
}

// ============================================================================
// G9 & Section 3.1: Proactive Maintenance/Inspection Watch, Depot Warm-up ("Nổ máy")
// & Monthly Corporate Contract Km Quota / OT Billing Reconciliation
// ============================================================================
#[derive(sqlx::FromRow, Serialize)]
pub struct VehicleComplianceItemDto {
    pub id: Uuid,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub vehicle_category: String,
    pub branch_code: String,
    pub current_odometer_km: f64,
    pub next_maintenance_km: f64,
    pub km_until_maintenance: f64,
    pub inspection_expiry: Option<NaiveDate>,
    pub insurance_expiry: Option<NaiveDate>,
    pub days_until_inspection: Option<i32>,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct IdleBackupVehicleDto {
    pub id: Uuid,
    pub plate_number: String,
    pub brand: String,
    pub model: String,
    pub branch_code: String,
    pub days_idle: i32,
}

#[derive(sqlx::FromRow, Serialize)]
pub struct CompanyQuotaReconcileDto {
    pub id: Uuid,
    pub code: String,
    pub name: String,
    pub monthly_km_quota: f64,
    pub driven_km_month: f64,
    pub over_km: f64,
    pub over_km_rate_vnd: f64,
    pub ot_hours_month: f64,
    pub ot_hourly_rate_vnd: f64,
    pub approved_expenses_vnd: f64,
    pub estimated_extra_charge_vnd: f64,
}

pub async fn get_compliance_and_quota_summary(
    State(state): State<AppState>,
    _auth: AuthUser,
) -> AppResult<Json<serde_json::Value>> {
    let expiring_vehicles = sqlx::query_as::<_, VehicleComplianceItemDto>(
        r#"
        SELECT
            id, plate_number, brand, model, vehicle_category, branch_code,
            current_odometer_km, next_maintenance_km,
            (next_maintenance_km - current_odometer_km) AS km_until_maintenance,
            inspection_expiry, insurance_expiry,
            CASE WHEN inspection_expiry IS NOT NULL THEN (inspection_expiry - CURRENT_DATE)::int ELSE NULL END AS days_until_inspection
        FROM vehicles
        WHERE (inspection_expiry IS NOT NULL AND inspection_expiry <= CURRENT_DATE + 45)
           OR (insurance_expiry IS NOT NULL AND insurance_expiry <= CURRENT_DATE + 45)
           OR (next_maintenance_km - current_odometer_km <= 1500)
        ORDER BY
            COALESCE((inspection_expiry - CURRENT_DATE)::int, 999) ASC,
            (next_maintenance_km - current_odometer_km) ASC
        LIMIT 10
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let idle_backup_vehicles = sqlx::query_as::<_, IdleBackupVehicleDto>(
        r#"
        SELECT
            v.id, v.plate_number, v.brand, v.model, v.branch_code,
            COALESCE(
                (CURRENT_DATE - MAX(t.scheduled_start::date))::int,
                5
            ) AS days_idle
        FROM vehicles v
        LEFT JOIN dispatch_trips t ON t.vehicle_id = v.id AND t.status NOT IN ('CANCELLED', 'NOT_EXECUTED')
        WHERE v.vehicle_category = 'BACKUP'
        GROUP BY v.id
        HAVING COALESCE((CURRENT_DATE - MAX(t.scheduled_start::date))::int, 5) >= 3
        ORDER BY days_idle DESC
        LIMIT 8
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let company_quotas = sqlx::query_as::<_, CompanyQuotaReconcileDto>(
        r#"
        SELECT
            c.id,
            c.code,
            c.name,
            c.monthly_km_quota::float8 AS monthly_km_quota,
            COALESCE(km_sub.driven_km, 0.0)::float8 AS driven_km_month,
            GREATEST(0.0, COALESCE(km_sub.driven_km, 0.0) - c.monthly_km_quota)::float8 AS over_km,
            c.over_km_rate_vnd::float8 AS over_km_rate_vnd,
            COALESCE(ot_sub.ot_hours, 0.0)::float8 AS ot_hours_month,
            c.ot_hourly_rate_vnd::float8 AS ot_hourly_rate_vnd,
            COALESCE(exp_sub.exp_vnd, 0.0)::float8 AS approved_expenses_vnd,
            (
                GREATEST(0.0, COALESCE(km_sub.driven_km, 0.0) - c.monthly_km_quota) * c.over_km_rate_vnd
                + COALESCE(ot_sub.ot_hours, 0.0) * c.ot_hourly_rate_vnd
                + COALESCE(exp_sub.exp_vnd, 0.0)
            )::float8 AS estimated_extra_charge_vnd
        FROM companies c
        LEFT JOIN LATERAL (
            SELECT SUM(GREATEST(m.gps_driven_km, m.odometer_driven_km)) AS driven_km
            FROM vehicle_daily_metrics m
            INNER JOIN vehicles v ON v.id = m.vehicle_id
            WHERE v.company_id = c.id
              AND date_trunc('month', m.metric_date) = date_trunc('month', CURRENT_DATE)
        ) km_sub ON TRUE
        LEFT JOIN LATERAL (
            SELECT SUM(a.ot_minutes)::float8 / 60.0 AS ot_hours
            FROM attendance_logs a
            INNER JOIN vehicles v ON v.id = a.vehicle_id
            WHERE v.company_id = c.id
              AND a.approval_status = 'APPROVED'
              AND date_trunc('month', a.work_date) = date_trunc('month', CURRENT_DATE)
        ) ot_sub ON TRUE
        LEFT JOIN LATERAL (
            SELECT SUM(e.amount_vnd) AS exp_vnd
            FROM trip_expenses e
            INNER JOIN vehicles v ON v.id = e.vehicle_id
            WHERE v.company_id = c.id
              AND e.approval_status = 'APPROVED'
              AND date_trunc('month', e.created_at) = date_trunc('month', CURRENT_DATE)
        ) exp_sub ON TRUE
        WHERE c.company_type = 'RENTAL_CLIENT'
        ORDER BY driven_km_month DESC, c.name ASC
        LIMIT 12
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let (pending_exp_cnt, pending_exp_vnd): (i64, f64) = sqlx::query_as(
        "SELECT COUNT(*), COALESCE(SUM(amount_vnd), 0)::float8 FROM trip_expenses WHERE approval_status = 'PENDING'",
    )
    .fetch_one(&state.db)
    .await?;

    Ok(Json(json!({
        "success": true,
        "data": {
            "pending_expenses_count": pending_exp_cnt,
            "pending_expenses_vnd": pending_exp_vnd,
            "expiring_vehicles": expiring_vehicles,
            "idle_backup_vehicles": idle_backup_vehicles,
            "company_quotas": company_quotas
        }
    })))
}
