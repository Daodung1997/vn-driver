use chrono::{Timelike, Utc};
use serde_json::{json, Value};
use std::time::{Duration, Instant};
use uuid::Uuid;

use crate::{
    error::AppResult,
    state::{AppState, RealtimeEvent},
};

pub fn infer_region_code(lat: f64, lng: f64) -> &'static str {
    if lat < 13.5 {
        if lat > 10.90 && lng < 106.73 {
            "BINHDUONG"
        } else {
            "HCMC"
        }
    } else if lat < 18.5 {
        "DANANG"
    } else if lng >= 106.35 {
        "HAIPHONG"
    } else if lat >= 21.13 && lng >= 105.92 {
        "BACNINH"
    } else {
        "HANOI"
    }
}

pub fn spawn_background_hazard_sync(state: AppState) {
    tokio::spawn(async move {
        // Initial startup sync after 2 seconds
        tokio::time::sleep(Duration::from_secs(2)).await;
        if let Err(e) = run_full_third_party_sync(&state, None).await {
            tracing::warn!("Initial 3rd-party hazard sync warning: {:?}", e);
        } else {
            tracing::info!("Initial 3rd-party Open-Meteo + Traffic + Telemetry sync completed");
        }

        // Periodic sync every 5 minutes (300s)
        let mut ticker = tokio::time::interval(Duration::from_secs(300));
        ticker.tick().await;
        loop {
            ticker.tick().await;
            if let Err(e) = run_full_third_party_sync(&state, None).await {
                tracing::warn!("Periodic 3rd-party hazard sync error: {:?}", e);
            }
        }
    });
}

pub async fn run_full_third_party_sync(
    state: &AppState,
    simulated_rain: Option<(&str, f64)>,
) -> AppResult<Value> {
    let client = reqwest::Client::builder()
        .timeout(Duration::from_secs(8))
        .user_agent("VnDriveZ-Enterprise-Mobility/1.0")
        .build()
        .unwrap_or_else(|_| reqwest::Client::new());

    // Seed env API keys into third_party_provider_configs if present in .env and DB key is empty
    if let Some(ref tk) = state.config.tomtom_api_key {
        let _ = sqlx::query(
            "UPDATE third_party_provider_configs SET api_key = $1, updated_at = NOW() WHERE provider_code = 'TOMTOM_TRAFFIC' AND (api_key IS NULL OR api_key = '')",
        )
        .bind(tk)
        .execute(&state.db)
        .await;
    }
    if let Some(ref hk) = state.config.here_api_key {
        let _ = sqlx::query(
            "UPDATE third_party_provider_configs SET api_key = $1, updated_at = NOW() WHERE provider_code = 'HERE_TRAFFIC' AND (api_key IS NULL OR api_key = '')",
        )
        .bind(hk)
        .execute(&state.db)
        .await;
    }

    let weather_report = sync_open_meteo_hydrology(state, &client, simulated_rain).await?;
    let tomtom_report = sync_tomtom_traffic(state, &client).await?;
    let here_report = sync_here_traffic(state, &client).await?;
    let telemetry_report = sync_telemetry_and_corridors(state).await?;

    // Broadcast subtle fleet update so connected Web Admin maps refresh live
    state.broadcast(RealtimeEvent::DispatchUpdated(json!({
        "kind": "ROAD_HAZARDS_SYNCED",
        "timestamp": Utc::now()
    })));

    Ok(json!({
        "synced_at": Utc::now(),
        "open_meteo_hydro": weather_report,
        "tomtom_traffic": tomtom_report,
        "here_traffic": here_report,
        "fleet_telemetry_auto": telemetry_report,
    }))
}

async fn log_observation_dedup(
    state: &AppState,
    hazard_id: Option<Uuid>,
    region_code: &str,
    corridor_name: &str,
    hazard_type: &str,
    source_provider: &str,
    severity: &str,
    delay_minutes: f64,
    rain_mm: Option<f64>,
    water_depth_cm: Option<f64>,
    speed_kmh: Option<f64>,
    confidence_pct: i32,
) {
    let recent: Option<Uuid> = sqlx::query_scalar(
        r#"
        SELECT id FROM hazard_observation_logs
        WHERE corridor_name = $1
          AND hazard_type = $2
          AND source_provider = $3
          AND observed_at > NOW() - INTERVAL '45 minutes'
        LIMIT 1
        "#,
    )
    .bind(corridor_name)
    .bind(hazard_type)
    .bind(source_provider)
    .fetch_optional(&state.db)
    .await
    .unwrap_or(None);

    if recent.is_none() {
        let _ = sqlx::query(
            r#"
            INSERT INTO hazard_observation_logs (
                hazard_id, region_code, corridor_name, hazard_type, source_provider,
                severity, delay_minutes, rain_mm, water_depth_cm, speed_kmh, confidence_pct
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
            "#,
        )
        .bind(hazard_id)
        .bind(region_code)
        .bind(corridor_name)
        .bind(hazard_type)
        .bind(source_provider)
        .bind(severity)
        .bind(delay_minutes)
        .bind(rain_mm)
        .bind(water_depth_cm)
        .bind(speed_kmh)
        .bind(confidence_pct)
        .execute(&state.db)
        .await;
    }
}

async fn sync_open_meteo_hydrology(
    state: &AppState,
    client: &reqwest::Client,
    simulated_rain: Option<(&str, f64)>,
) -> AppResult<Value> {
    let t0 = Instant::now();
    let enabled: bool = sqlx::query_scalar(
        "SELECT COALESCE(is_enabled, TRUE) FROM third_party_provider_configs WHERE provider_code = 'OPEN_METEO_HYDRO'",
    )
    .fetch_optional(&state.db)
    .await?
    .unwrap_or(true);

    if !enabled {
        return Ok(json!({ "status": "DISABLED" }));
    }

    let regions: Vec<(String, f64, f64)> = sqlx::query_as(
        "SELECT region_code, lat, lng FROM regional_weather_snapshots ORDER BY region_code",
    )
    .fetch_all(&state.db)
    .await?;

    let mut region_rain_map = std::collections::HashMap::<String, (f64, f64, f64)>::new();
    let mut regions_ok = 0_i32;

    for (code, lat, lng) in &regions {
        let mut temp_c = 26.0_f64;
        let mut cur_rain = 0.0_f64;
        let mut rain_1h = 0.0_f64;
        let mut rain_3h = 0.0_f64;
        let mut next_3h = 0.0_f64;
        let mut wcode = 1_i32;

        let url = format!(
            "https://api.open-meteo.com/v1/forecast?latitude={:.4}&longitude={:.4}&current=temperature_2m,precipitation,rain,weather_code&hourly=precipitation&past_hours=3&forecast_hours=3",
            lat, lng
        );

        if let Ok(resp) = client.get(&url).send().await {
            if resp.status().is_success() {
                if let Ok(txt) = resp.text().await {
                    if let Ok(v) = serde_json::from_str::<Value>(&txt) {
                        regions_ok += 1;
                        temp_c = v["current"]["temperature_2m"].as_f64().unwrap_or(26.0);
                        let p = v["current"]["precipitation"].as_f64().unwrap_or(0.0);
                        let r = v["current"]["rain"].as_f64().unwrap_or(p);
                        cur_rain = p.max(r);
                        wcode = v["current"]["weather_code"].as_i64().unwrap_or(0) as i32;

                        if let Some(arr) = v["hourly"]["precipitation"].as_array() {
                            let vals: Vec<f64> = arr.iter().filter_map(|x| x.as_f64()).collect();
                            if vals.len() >= 4 {
                                rain_3h = vals[0..3].iter().sum::<f64>() + cur_rain * 0.5;
                                rain_1h = cur_rain.max(*vals.get(3).unwrap_or(&0.0)).max(*vals.get(2).unwrap_or(&0.0));
                                next_3h = vals.iter().skip(4).take(3).sum::<f64>();
                            } else {
                                rain_1h = cur_rain;
                                rain_3h = cur_rain;
                            }
                        } else {
                            rain_1h = cur_rain;
                            rain_3h = cur_rain;
                        }
                    }
                }
            }
        }

        // Optional hydrological heavy-rain drill trigger requested by Admin for testing
        if let Some((sim_reg, sim_mm)) = simulated_rain {
            if sim_reg.eq_ignore_ascii_case(code) || sim_reg.eq_ignore_ascii_case("ALL") {
                cur_rain = sim_mm;
                rain_1h = sim_mm;
                rain_3h = sim_mm * 1.45;
                next_3h = sim_mm * 0.6;
                wcode = 65; // Heavy rain WMO code
            }
        }

        let risk = if rain_1h >= 28.0 || rain_3h >= 52.0 {
            "CRITICAL"
        } else if rain_1h >= 15.0 || rain_3h >= 28.0 {
            "WARNING"
        } else if rain_1h >= 4.5 || next_3h >= 12.0 || wcode >= 61 {
            "WATCH"
        } else {
            "LOW"
        };

        let _ = sqlx::query(
            r#"
            UPDATE regional_weather_snapshots
            SET temperature_c = $2,
                current_rain_mm = $3,
                rain_1h_mm = $4,
                rain_3h_mm = $5,
                forecast_next_3h_mm = $6,
                weather_code = $7,
                flood_risk_level = $8,
                updated_at = NOW()
            WHERE region_code = $1
            "#,
        )
        .bind(code)
        .bind((temp_c * 10.0).round() / 10.0)
        .bind((cur_rain * 10.0).round() / 10.0)
        .bind((rain_1h * 10.0).round() / 10.0)
        .bind((rain_3h * 10.0).round() / 10.0)
        .bind((next_3h * 10.0).round() / 10.0)
        .bind(wcode)
        .bind(risk)
        .execute(&state.db)
        .await;

        region_rain_map.insert(code.clone(), (rain_1h, rain_3h, next_3h));
    }

    // Evaluate all hydrological flood basins against live Open-Meteo rainfall
    let basins: Vec<(Uuid, String, Option<String>, Option<f64>, bool)> = sqlx::query_as(
        r#"
        SELECT id, region_code, corridor_name, drainage_threshold_mm, is_active
        FROM road_hazards
        WHERE source_provider = 'OPEN_METEO_HYDRO' AND hazard_type = 'FLOODING'
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let mut active_floods = 0_i32;
    for (hid, reg, corr_opt, thresh_opt, was_active) in basins {
        let (r1h, r3h, _next3h) = region_rain_map.get(&reg).copied().unwrap_or((0.0, 0.0, 0.0));
        let threshold = thresh_opt.unwrap_or(20.0);
        let is_flooded = r1h >= threshold * 0.80 || r3h >= threshold * 1.45;

        if is_flooded {
            active_floods += 1;
            let eff_rain = r1h.max(r3h * 0.55);
            let water_cm = ((12.0 + (eff_rain - threshold * 0.65).max(0.0) * 0.85) * 10.0).round() / 10.0;
            let sev = if water_cm >= 24.0 { "HIGH" } else { "WARNING" };
            let penalty = (14.0 + water_cm * 0.42).clamp(15.0, 38.0).round();
            let inc = if was_active { 0 } else { 1 };

            let _ = sqlx::query(
                r#"
                UPDATE road_hazards
                SET is_active = TRUE,
                    resolved_at = NULL,
                    severity = $2,
                    penalty_minutes = $3,
                    rain_mm_1h = $4,
                    rain_mm_3h = $5,
                    estimated_water_cm = $6,
                    occurrence_count = occurrence_count + $7,
                    expires_at = NOW() + INTERVAL '2 hours',
                    last_synced_at = NOW()
                WHERE id = $1
                "#,
            )
            .bind(hid)
            .bind(sev)
            .bind(penalty)
            .bind((r1h * 10.0).round() / 10.0)
            .bind((r3h * 10.0).round() / 10.0)
            .bind(water_cm)
            .bind(inc)
            .execute(&state.db)
            .await;

            let corridor = corr_opt.unwrap_or_else(|| "Điểm trũng ngập đô thị".to_string());
            log_observation_dedup(
                state,
                Some(hid),
                &reg,
                &corridor,
                "FLOODING",
                "OPEN_METEO_HYDRO",
                sev,
                penalty,
                Some(r1h),
                Some(water_cm),
                None,
                96,
            )
            .await;
        } else {
            // Clear hydrological flood warning when Open-Meteo verifies dry weather
            let _ = sqlx::query(
                r#"
                UPDATE road_hazards
                SET is_active = FALSE,
                    resolved_at = COALESCE(resolved_at, NOW()),
                    rain_mm_1h = $2,
                    rain_mm_3h = $3,
                    estimated_water_cm = 0.0,
                    last_synced_at = NOW()
                WHERE id = $1
                "#,
            )
            .bind(hid)
            .bind((r1h * 10.0).round() / 10.0)
            .bind((r3h * 10.0).round() / 10.0)
            .execute(&state.db)
            .await;
        }
    }

    let elapsed_ms = t0.elapsed().as_millis() as i32;
    let status = if regions_ok > 0 { "SUCCESS" } else { "DEGRADED" };
    let note = format!(
        "Open-Meteo đồng bộ {}/{} vùng ({}ms) • {} điểm ngập đang kích hoạt",
        regions_ok,
        regions.len(),
        elapsed_ms,
        active_floods
    );

    let _ = sqlx::query(
        r#"
        UPDATE third_party_provider_configs
        SET last_status = $1, last_message = $2, last_synced_at = NOW(), updated_at = NOW()
        WHERE provider_code = 'OPEN_METEO_HYDRO'
        "#,
    )
    .bind(if regions_ok > 0 { "ACTIVE" } else { "DEGRADED" })
    .bind(&note)
    .execute(&state.db)
    .await;

    let _ = sqlx::query(
        r#"
        INSERT INTO hazard_sync_runs (provider, status, regions_scanned, hazards_synced, latency_ms, summary_note)
        VALUES ('OPEN_METEO_HYDRO', $1, $2, $3, $4, $5)
        "#,
    )
    .bind(status)
    .bind(regions_ok)
    .bind(active_floods)
    .bind(elapsed_ms)
    .bind(&note)
    .execute(&state.db)
    .await;

    Ok(json!({
        "status": status,
        "regions_scanned": regions_ok,
        "active_floods": active_floods,
        "latency_ms": elapsed_ms,
        "note": note
    }))
}

async fn sync_tomtom_traffic(state: &AppState, client: &reqwest::Client) -> AppResult<Value> {
    let t0 = Instant::now();
    let cfg: Option<(bool, Option<String>)> = sqlx::query_as(
        "SELECT is_enabled, api_key FROM third_party_provider_configs WHERE provider_code = 'TOMTOM_TRAFFIC'",
    )
    .fetch_optional(&state.db)
    .await?;

    let (enabled, api_key_opt) = cfg.unwrap_or((true, None));
    if !enabled {
        return Ok(json!({ "status": "DISABLED" }));
    }

    let api_key = match api_key_opt.map(|s| s.trim().to_string()).filter(|s| !s.is_empty()) {
        Some(k) => k,
        None => {
            return Ok(json!({
                "status": "AWAITING_API_KEY",
                "note": "Chưa nhập TOMTOM_API_KEY — Đang dùng Auto-Telemetry & Mô hình lưu lượng đô thị."
            }));
        }
    };

    // Major Vietnam corporate fleet bounding boxes: (region, min_lng, min_lat, max_lng, max_lat)
    let bboxes = [
        ("HANOI", 105.70, 20.94, 105.96, 21.16),
        ("HAIPHONG", 106.60, 20.79, 106.78, 20.93),
        ("HCMC", 106.62, 10.72, 106.82, 10.88),
    ];

    let mut synced_count = 0_i32;
    let mut scanned = 0_i32;
    let mut last_err: Option<String> = None;

    for (reg, min_lng, min_lat, max_lng, max_lat) in bboxes {
        let url = format!(
            "https://api.tomtom.com/traffic/services/5/incidentDetails?key={}&bbox={},{},{},{}&fields=%7Bincidents%7Btype,geometry%7Btype,coordinates%7D,properties%7Bid,iconCategory,magnitudeOfDelay,delay,from,to%7D%7D%7D&language=vi-VN&timeValidityFilter=present",
            api_key, min_lng, min_lat, max_lng, max_lat
        );

        match client.get(&url).send().await {
            Ok(resp) if resp.status().is_success() => {
                scanned += 1;
                if let Ok(txt) = resp.text().await {
                    if let Ok(v) = serde_json::from_str::<Value>(&txt) {
                        if let Some(incidents) = v["incidents"].as_array() {
                            for inc in incidents.iter().take(12) {
                                let props = &inc["properties"];
                                let mag = props["magnitudeOfDelay"].as_i64().unwrap_or(0);
                                if mag < 2 {
                                    continue;
                                }
                                let ext_id = match props["id"].as_str() {
                                    Some(id) if !id.is_empty() => format!("TOMTOM-{}", &id[..id.len().min(48)]),
                                    _ => continue,
                                };

                                // Extract midpoint from LineString or Point
                                let coords_opt = inc["geometry"]["coordinates"].as_array();
                                let (lat, lng) = match coords_opt {
                                    Some(arr) if !arr.is_empty() => {
                                        if arr[0].is_array() {
                                            let mid = &arr[arr.len() / 2];
                                            (
                                                mid[1].as_f64().unwrap_or(0.0),
                                                mid[0].as_f64().unwrap_or(0.0),
                                            )
                                        } else if arr.len() >= 2 {
                                            (
                                                arr[1].as_f64().unwrap_or(0.0),
                                                arr[0].as_f64().unwrap_or(0.0),
                                            )
                                        } else {
                                            continue;
                                        }
                                    }
                                    _ => continue,
                                };
                                if lat.abs() < 1.0 || lng.abs() < 1.0 {
                                    continue;
                                }

                                let icon_cat = props["iconCategory"].as_i64().unwrap_or(6);
                                let htype = if icon_cat == 8 { "FLOODING" } else { "TRAFFIC_JAM" };
                                let sev = if mag >= 3 { "HIGH" } else { "WARNING" };
                                let delay_sec = props["delay"].as_f64().unwrap_or(720.0);
                                let penalty_min = (delay_sec / 60.0).clamp(8.0, 45.0).round();
                                let from_s = props["from"].as_str().unwrap_or("Trục chính");
                                let to_s = props["to"].as_str().unwrap_or("");
                                let corridor = if !to_s.is_empty() {
                                    format!("{} → {}", from_s, to_s)
                                } else {
                                    from_s.to_string()
                                };
                                let title_vi = format!("TomTom Live: {}", corridor);
                                let title_en = format!("TomTom Live Incident: {}", corridor);
                                let title_ja = format!("TomTomリアルタイム交通情報: {}", corridor);

                                let hid: Option<Uuid> = sqlx::query_scalar(
                                    r#"
                                    INSERT INTO road_hazards (
                                        hazard_type, severity, lat, lng, radius_m, penalty_minutes,
                                        title_vi, title_en, title_ja,
                                        advice_vi, advice_en, advice_ja,
                                        source_provider, external_ref, region_code, corridor_name,
                                        confidence_pct, occurrence_count, is_active, expires_at, last_synced_at
                                    )
                                    VALUES (
                                        $1, $2, $3, $4, 620, $5,
                                        $6, $7, $8,
                                        'Dữ liệu TomTom Traffic thời gian thực: Tự động ưu tiên lộ trình tránh đoạn ùn tắc này.',
                                        'TomTom real-time traffic feed: Alternative route prioritized automatically.',
                                        'TomTomリアルタイム渋滞検知：迂回ルートを自動優先します。',
                                        'TOMTOM_TRAFFIC', $9, $10, $11,
                                        97, 1, TRUE, NOW() + INTERVAL '40 minutes', NOW()
                                    )
                                    ON CONFLICT (external_ref) WHERE external_ref IS NOT NULL
                                    DO UPDATE SET
                                        severity = EXCLUDED.severity,
                                        penalty_minutes = EXCLUDED.penalty_minutes,
                                        is_active = TRUE,
                                        resolved_at = NULL,
                                        occurrence_count = road_hazards.occurrence_count + 1,
                                        expires_at = NOW() + INTERVAL '40 minutes',
                                        last_synced_at = NOW()
                                    RETURNING id
                                    "#,
                                )
                                .bind(htype)
                                .bind(sev)
                                .bind(lat)
                                .bind(lng)
                                .bind(penalty_min)
                                .bind(&title_vi)
                                .bind(&title_en)
                                .bind(&title_ja)
                                .bind(&ext_id)
                                .bind(reg)
                                .bind(&corridor)
                                .fetch_optional(&state.db)
                                .await?;

                                synced_count += 1;
                                log_observation_dedup(
                                    state,
                                    hid,
                                    reg,
                                    &corridor,
                                    htype,
                                    "TOMTOM_TRAFFIC",
                                    sev,
                                    penalty_min,
                                    None,
                                    None,
                                    Some(12.0),
                                    97,
                                )
                                .await;
                            }
                        }
                    }
                }
            }
            Ok(resp) => {
                last_err = Some(format!("HTTP {}", resp.status()));
            }
            Err(e) => {
                last_err = Some(e.to_string());
            }
        }
    }

    let elapsed_ms = t0.elapsed().as_millis() as i32;
    let (status, note) = if scanned > 0 {
        (
            "ACTIVE",
            format!(
                "TomTom Traffic v5 đồng bộ {} vùng ({}ms) • {} điểm ùn tắc cập nhật",
                scanned, elapsed_ms, synced_count
            ),
        )
    } else {
        (
            "ERROR",
            format!(
                "Không thể kết nối TomTom API ({}) — Kiểm tra lại TOMTOM_API_KEY.",
                last_err.unwrap_or_else(|| "Auth/Network".to_string())
            ),
        )
    };

    let _ = sqlx::query(
        r#"
        UPDATE third_party_provider_configs
        SET last_status = $1, last_message = $2, last_synced_at = NOW(), updated_at = NOW()
        WHERE provider_code = 'TOMTOM_TRAFFIC'
        "#,
    )
    .bind(status)
    .bind(&note)
    .execute(&state.db)
    .await;

    let _ = sqlx::query(
        r#"
        INSERT INTO hazard_sync_runs (provider, status, regions_scanned, hazards_synced, latency_ms, summary_note)
        VALUES ('TOMTOM_TRAFFIC', $1, $2, $3, $4, $5)
        "#,
    )
    .bind(status)
    .bind(scanned)
    .bind(synced_count)
    .bind(elapsed_ms)
    .bind(&note)
    .execute(&state.db)
    .await;

    Ok(json!({
        "status": status,
        "regions_scanned": scanned,
        "hazards_synced": synced_count,
        "latency_ms": elapsed_ms,
        "note": note
    }))
}

async fn sync_here_traffic(state: &AppState, client: &reqwest::Client) -> AppResult<Value> {
    let t0 = Instant::now();
    let cfg: Option<(bool, Option<String>)> = sqlx::query_as(
        "SELECT is_enabled, api_key FROM third_party_provider_configs WHERE provider_code = 'HERE_TRAFFIC'",
    )
    .fetch_optional(&state.db)
    .await?;

    let (enabled, api_key_opt) = cfg.unwrap_or((true, None));
    if !enabled {
        return Ok(json!({ "status": "DISABLED" }));
    }

    let api_key = match api_key_opt.map(|s| s.trim().to_string()).filter(|s| !s.is_empty()) {
        Some(k) => k,
        None => {
            return Ok(json!({
                "status": "AWAITING_API_KEY",
                "note": "Chưa nhập HERE_API_KEY — Sẵn sàng kết nối gói Freemium 250.000 req/tháng."
            }));
        }
    };

    let url = format!(
        "https://data.traffic.hereapi.com/v7/incidents?in=bbox:105.70,20.94,105.96,21.16&locationReferencing=shape&apiKey={}",
        api_key
    );

    let mut synced = 0_i32;
    let mut ok = false;
    if let Ok(resp) = client.get(&url).send().await {
        if resp.status().is_success() {
            ok = true;
            if let Ok(txt) = resp.text().await {
                if let Ok(v) = serde_json::from_str::<Value>(&txt) {
                    if let Some(results) = v["results"].as_array() {
                        for item in results.iter().take(10) {
                            let id_s = item["incidentDetails"]["id"].as_str().unwrap_or("");
                            if id_s.is_empty() {
                                continue;
                            }
                            let ext_ref = format!("HERE-{}", &id_s[..id_s.len().min(48)]);
                            let desc = item["incidentDetails"]["description"]["value"]
                                .as_str()
                                .unwrap_or("Sự cố giao thông HERE Live");
                            let pt = &item["location"]["shape"]["links"][0]["points"][0];
                            let lat = pt["lat"].as_f64().unwrap_or(0.0);
                            let lng = pt["lng"].as_f64().unwrap_or(0.0);
                            if lat.abs() < 1.0 {
                                continue;
                            }

                            let _ = sqlx::query(
                                r#"
                                INSERT INTO road_hazards (
                                    hazard_type, severity, lat, lng, radius_m, penalty_minutes,
                                    title_vi, title_en, title_ja,
                                    advice_vi, advice_en, advice_ja,
                                    source_provider, external_ref, region_code, corridor_name,
                                    confidence_pct, is_active, expires_at, last_synced_at
                                )
                                VALUES (
                                    'TRAFFIC_JAM', 'WARNING', $1, $2, 600, 14,
                                    $3, $3, $3,
                                    'Dữ liệu HERE Traffic v7: Ưu tiên lộ trình thay thế thông thoáng.',
                                    'HERE Traffic v7 live incident: Prefer alternative route.',
                                    'HERE Traffic v7 渋滞検知：代替ルートを推奨します。',
                                    'HERE_TRAFFIC', $4, 'HANOI', $3,
                                    96, TRUE, NOW() + INTERVAL '40 minutes', NOW()
                                )
                                ON CONFLICT (external_ref) WHERE external_ref IS NOT NULL
                                DO UPDATE SET
                                    is_active = TRUE,
                                    resolved_at = NULL,
                                    occurrence_count = road_hazards.occurrence_count + 1,
                                    expires_at = NOW() + INTERVAL '40 minutes',
                                    last_synced_at = NOW()
                                "#,
                            )
                            .bind(lat)
                            .bind(lng)
                            .bind(desc)
                            .bind(&ext_ref)
                            .execute(&state.db)
                            .await;
                            synced += 1;
                        }
                    }
                }
            }
        }
    }

    let elapsed_ms = t0.elapsed().as_millis() as i32;
    let status = if ok { "ACTIVE" } else { "ERROR" };
    let note = if ok {
        format!("HERE Traffic v7 đồng bộ thành công ({} sự cố, {}ms)", synced, elapsed_ms)
    } else {
        "Lỗi xác thực hoặc kết nối HERE Traffic API v7 — Kiểm tra lại HERE_API_KEY.".to_string()
    };

    let _ = sqlx::query(
        "UPDATE third_party_provider_configs SET last_status = $1, last_message = $2, last_synced_at = NOW(), updated_at = NOW() WHERE provider_code = 'HERE_TRAFFIC'",
    )
    .bind(status)
    .bind(&note)
    .execute(&state.db)
    .await;

    Ok(json!({ "status": status, "hazards_synced": synced, "note": note }))
}

async fn sync_telemetry_and_corridors(state: &AppState) -> AppResult<Value> {
    let t0 = Instant::now();

    // 1. Auto-detect slow-moving ON_TRIP fleet vehicles (< 13.5 km/h while NOT in parked_watch)
    let slow_vehicles: Vec<(Uuid, String, f64, f64, f64)> = sqlx::query_as(
        r#"
        SELECT id, plate_number, last_lat, last_lng, COALESCE(last_speed_kmh, 0)
        FROM vehicles
        WHERE status = 'ON_TRIP'
          AND parked_watch_enabled = FALSE
          AND last_lat IS NOT NULL
          AND last_lng IS NOT NULL
        "#,
    )
    .fetch_all(&state.db)
    .await?;

    let mut auto_probes = 0_i32;
    for (vid, plate, lat, lng, spd) in &slow_vehicles {
        let ext_ref = format!("PROBE-VEH-{}", vid);
        if *spd > 0.5 && *spd < 13.5 {
            auto_probes += 1;
            let reg = infer_region_code(*lat, *lng);
            let corr = format!("Đoạn ùn ứ phát hiện tự động (GPS Probe {})", plate);
            let title_vi = format!("Auto-GPS Probe: Luồng xe chậm {:.0} km/h (quanh xe {})", spd, plate);
            let title_en = format!("Auto-GPS Probe: Slow traffic {:.0} km/h (near {})", spd, plate);
            let title_ja = format!("自動GPSプローブ渋滞検知: {:.0} km/h ({} 周辺)", spd, plate);
            let sev = if *spd < 8.0 { "HIGH" } else { "WARNING" };

            let hid: Option<Uuid> = sqlx::query_scalar(
                r#"
                INSERT INTO road_hazards (
                    hazard_type, severity, lat, lng, radius_m, penalty_minutes,
                    title_vi, title_en, title_ja,
                    advice_vi, advice_en, advice_ja,
                    source_provider, external_ref, region_code, corridor_name,
                    current_speed_kmh, free_flow_speed_kmh, confidence_pct,
                    is_active, expires_at, last_synced_at
                )
                VALUES (
                    'TRAFFIC_JAM', $1, $2, $3, 480, 13,
                    $4, $5, $6,
                    'Phát hiện tự động từ vận tốc GPS thực tế của đội xe (<13.5 km/h). Ưu tiên tuyến vòng thông thoáng.',
                    'Auto-detected via live fleet GPS speed telemetry (<13.5 km/h). Bypass route prioritized.',
                    '稼働車両のGPS低速データ(<13.5 km/h)から自動検知。迂回ルートを推奨。',
                    'FLEET_TELEMETRY_AUTO', $7, $8, $9,
                    $10, 45.0, 91,
                    TRUE, NOW() + INTERVAL '30 minutes', NOW()
                )
                ON CONFLICT (external_ref) WHERE external_ref IS NOT NULL
                DO UPDATE SET
                    lat = EXCLUDED.lat,
                    lng = EXCLUDED.lng,
                    severity = EXCLUDED.severity,
                    current_speed_kmh = EXCLUDED.current_speed_kmh,
                    is_active = TRUE,
                    resolved_at = NULL,
                    occurrence_count = road_hazards.occurrence_count + 1,
                    expires_at = NOW() + INTERVAL '30 minutes',
                    last_synced_at = NOW()
                RETURNING id
                "#,
            )
            .bind(sev)
            .bind(*lat)
            .bind(*lng)
            .bind(&title_vi)
            .bind(&title_en)
            .bind(&title_ja)
            .bind(&ext_ref)
            .bind(reg)
            .bind(&corr)
            .bind(*spd)
            .fetch_optional(&state.db)
            .await?;

            log_observation_dedup(
                state,
                hid,
                reg,
                &corr,
                "TRAFFIC_JAM",
                "FLEET_TELEMETRY_AUTO",
                sev,
                13.0,
                None,
                None,
                Some(*spd),
                91,
            )
            .await;
        } else if *spd >= 24.0 {
            let _ = sqlx::query(
                "UPDATE road_hazards SET is_active = FALSE, resolved_at = NOW() WHERE external_ref = $1 AND is_active = TRUE",
            )
            .bind(&ext_ref)
            .execute(&state.db)
            .await;
        }
    }

    // 2. Time-of-Day Vietnam Urban Traffic Flow Model (UTC+7)
    let vn_hour = (Utc::now().hour() + 7) % 24;
    let is_rush_hour = matches!(vn_hour, 7..=9 | 16..=19);
    let is_daytime = matches!(vn_hour, 6 | 10..=15 | 20..=21);

    let active_corridors: i64 = if is_rush_hour {
        let _ = sqlx::query(
            r#"
            UPDATE road_hazards
            SET is_active = TRUE,
                resolved_at = NULL,
                severity = 'HIGH',
                current_speed_kmh = ROUND((COALESCE(free_flow_speed_kmh, 50.0) * 0.27)::numeric, 1)::double precision,
                penalty_minutes = GREATEST(penalty_minutes, 16.0),
                last_synced_at = NOW()
            WHERE source_provider = 'URBAN_FLOW_MODEL'
            "#,
        )
        .execute(&state.db)
        .await;
        5
    } else if is_daytime {
        let _ = sqlx::query(
            r#"
            UPDATE road_hazards
            SET is_active = TRUE,
                resolved_at = NULL,
                severity = 'WARNING',
                current_speed_kmh = ROUND((COALESCE(free_flow_speed_kmh, 50.0) * 0.46)::numeric, 1)::double precision,
                penalty_minutes = 12.0,
                last_synced_at = NOW()
            WHERE source_provider = 'URBAN_FLOW_MODEL'
            "#,
        )
        .execute(&state.db)
        .await;
        5
    } else {
        // Overnight free-flow (22:00 - 05:59 VN time): clear rush-hour bottleneck warnings
        let _ = sqlx::query(
            r#"
            UPDATE road_hazards
            SET is_active = FALSE,
                resolved_at = COALESCE(resolved_at, NOW()),
                current_speed_kmh = COALESCE(free_flow_speed_kmh, 50.0) * 0.88,
                last_synced_at = NOW()
            WHERE source_provider = 'URBAN_FLOW_MODEL'
            "#,
        )
        .execute(&state.db)
        .await;
        0
    };

    let elapsed_ms = t0.elapsed().as_millis() as i32;
    let note = format!(
        "Quét {} xe đang chạy ({} điểm chậm tự động) & cập nhật lưu lượng khung {}h00 VN ({} trục chính)",
        slow_vehicles.len(),
        auto_probes,
        vn_hour,
        active_corridors
    );

    let _ = sqlx::query(
        "UPDATE third_party_provider_configs SET last_status = 'ACTIVE', last_message = $1, last_synced_at = NOW(), updated_at = NOW() WHERE provider_code = 'FLEET_TELEMETRY_AUTO'",
    )
    .bind(&note)
    .execute(&state.db)
    .await;

    let _ = sqlx::query(
        r#"
        INSERT INTO hazard_sync_runs (provider, status, regions_scanned, hazards_synced, latency_ms, summary_note)
        VALUES ('FLEET_TELEMETRY_AUTO', 'SUCCESS', 4, $1, $2, $3)
        "#,
    )
    .bind(auto_probes + active_corridors as i32)
    .bind(elapsed_ms)
    .bind(&note)
    .execute(&state.db)
    .await;

    Ok(json!({
        "status": "ACTIVE",
        "vehicles_probed": slow_vehicles.len(),
        "auto_slow_probes": auto_probes,
        "active_corridors": active_corridors,
        "vn_hour": vn_hour,
        "note": note
    }))
}
