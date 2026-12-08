import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

/// Represents an ordered waypoint along a trip: Origin (A), Sequential Stops (1..N), or Destination (B).
class NavWaypoint {
  final String id;
  final int seq; // 0 = Origin A, 1..N = Intermediate Stops, 999 = Final Destination B
  final String badge; // 'A', '1', '2', ..., 'B'
  final String label;
  final String? timeHint;
  final String? note;
  final LatLng point;
  final bool isOrigin;
  final bool isDestination;
  final bool completed;
  final bool isCurrentTarget;

  const NavWaypoint({
    required this.id,
    required this.seq,
    required this.badge,
    required this.label,
    required this.point,
    this.timeHint,
    this.note,
    this.isOrigin = false,
    this.isDestination = false,
    this.completed = false,
    this.isCurrentTarget = false,
  });

  NavWaypoint copyWith({
    bool? completed,
    bool? isCurrentTarget,
  }) {
    return NavWaypoint(
      id: id,
      seq: seq,
      badge: badge,
      label: label,
      point: point,
      timeHint: timeHint,
      note: note,
      isOrigin: isOrigin,
      isDestination: isDestination,
      completed: completed ?? this.completed,
      isCurrentTarget: isCurrentTarget ?? this.isCurrentTarget,
    );
  }
}

/// Active road condition / hazard zone: TRAFFIC_JAM | FLOODING | NARROW_DIFFICULT.
class RoadHazardZone {
  final String id;
  final String hazardType; // TRAFFIC_JAM | FLOODING | NARROW_DIFFICULT
  final String severity; // HIGH | WARNING | MODERATE
  final LatLng center;
  final double radiusMeters;
  final double penaltyMinutes;
  final String titleVi;
  final String titleEn;
  final String titleJa;
  final String adviceVi;
  final String adviceEn;
  final String adviceJa;

  const RoadHazardZone({
    required this.id,
    required this.hazardType,
    required this.severity,
    required this.center,
    required this.radiusMeters,
    required this.penaltyMinutes,
    required this.titleVi,
    required this.titleEn,
    required this.titleJa,
    required this.adviceVi,
    required this.adviceEn,
    required this.adviceJa,
  });

  factory RoadHazardZone.fromJson(Map<String, dynamic> j) {
    return RoadHazardZone(
      id: (j['id'] ?? '').toString(),
      hazardType: (j['hazard_type'] ?? 'TRAFFIC_JAM').toString(),
      severity: (j['severity'] ?? 'WARNING').toString(),
      center: LatLng(
        (j['lat'] as num).toDouble(),
        (j['lng'] as num).toDouble(),
      ),
      radiusMeters: ((j['radius_m'] as num?)?.toDouble() ?? 550.0),
      penaltyMinutes: ((j['penalty_minutes'] as num?)?.toDouble() ?? 12.0),
      titleVi: (j['title_vi'] ?? '').toString(),
      titleEn: (j['title_en'] ?? '').toString(),
      titleJa: (j['title_ja'] ?? '').toString(),
      adviceVi: (j['advice_vi'] ?? '').toString(),
      adviceEn: (j['advice_en'] ?? '').toString(),
      adviceJa: (j['advice_ja'] ?? '').toString(),
    );
  }

  String localizedTitle(String lang) => switch (lang) {
        'en' => titleEn.isNotEmpty ? titleEn : titleVi,
        'ja' => titleJa.isNotEmpty ? titleJa : titleVi,
        _ => titleVi,
      };

  String localizedAdvice(String lang) => switch (lang) {
        'en' => adviceEn.isNotEmpty ? adviceEn : adviceVi,
        'ja' => adviceJa.isNotEmpty ? adviceJa : adviceVi,
        _ => adviceVi,
      };
}

/// Turn-by-turn maneuver step parsed from OSRM `steps=true`.
class TurnStepInstruction {
  final String maneuverType;
  final String modifier;
  final String streetName;
  final double distanceMeters;
  final LatLng location;

  const TurnStepInstruction({
    required this.maneuverType,
    required this.modifier,
    required this.streetName,
    required this.distanceMeters,
    required this.location,
  });

  String _fmtDist() {
    if (distanceMeters >= 1000) {
      return '${(distanceMeters / 1000.0).toStringAsFixed(1)} km';
    }
    return '${(distanceMeters.round().clamp(15, 999))} m';
  }

  String formatInstruction(String lang) {
    final road = streetName.isNotEmpty
        ? streetName
        : switch (lang) {
            'en' => 'main road',
            'ja' => '本線道路',
            _ => 'đường chính',
          };
    final d = _fmtDist();

    if (maneuverType == 'arrive') {
      return switch (lang) {
        'en' => 'Arrive at target stop ($d)',
        'ja' => '目的地・経由地に到着 ($d)',
        _ => 'Tới điểm dừng mục tiêu ($d)',
      };
    }
    if (maneuverType == 'roundabout' || maneuverType == 'rotary') {
      return switch (lang) {
        'en' => 'Enter roundabout onto $road ($d)',
        'ja' => '$d 先、ロータリーから $road へ',
        _ => 'Vào vòng xuyến ra $road ($d)',
      };
    }
    if (modifier.contains('uturn')) {
      return switch (lang) {
        'en' => 'Make a U-turn onto $road ($d)',
        'ja' => '$d 先、Uターンして $road へ',
        _ => 'Quay đầu xe vào $road ($d)',
      };
    }
    if (modifier.contains('left')) {
      final slight = modifier.contains('slight');
      return switch (lang) {
        'en' => '${slight ? "Keep left" : "Turn left"} onto $road ($d)',
        'ja' => '$d 先、$road を${slight ? "左方向" : "左折"}',
        _ => '${slight ? "Chếch trái" : "Rẽ trái"} vào $road ($d)',
      };
    }
    if (modifier.contains('right')) {
      final slight = modifier.contains('slight');
      return switch (lang) {
        'en' => '${slight ? "Keep right" : "Turn right"} onto $road ($d)',
        'ja' => '$d 先、$road を${slight ? "右方向" : "右折"}',
        _ => '${slight ? "Chếch phải" : "Rẽ phải"} vào $road ($d)',
      };
    }
    return switch (lang) {
      'en' => 'Continue straight on $road ($d)',
      'ja' => '$road を直進 ($d)',
      _ => 'Đi thẳng theo $road ($d)',
    };
  }
}

/// One of 2-3 ranked real-road route options evaluated for Traffic Jam, Flooding & Narrow Roads.
class RankedRouteOption {
  final int priorityRank; // 1 = Highest Recommended, 2 = Secondary, 3 = Fallback/Caution
  final List<LatLng> points;
  final double distanceKm;
  final double baseDurationMin;
  final double adjustedDurationMin;
  final double priorityScore;
  final List<String> mainCorridors;
  final List<TurnStepInstruction> steps;
  final List<RoadHazardZone> encounteredHazards;
  final bool hasFlooding;
  final bool hasTrafficJam;
  final bool hasNarrowRoad;
  final bool avoidsHazardsOnAlternatives;

  const RankedRouteOption({
    required this.priorityRank,
    required this.points,
    required this.distanceKm,
    required this.baseDurationMin,
    required this.adjustedDurationMin,
    required this.priorityScore,
    required this.mainCorridors,
    required this.steps,
    required this.encounteredHazards,
    required this.hasFlooding,
    required this.hasTrafficJam,
    required this.hasNarrowRoad,
    this.avoidsHazardsOnAlternatives = false,
  });

  bool get isCleanOptimal => !hasFlooding && !hasTrafficJam && !hasNarrowRoad;

  String priorityTitle(String lang) {
    if (priorityRank == 1) {
      return switch (lang) {
        'en' => '★ Priority #1 • Recommended Optimal',
        'ja' => '★ 優先ルート1 • 最適推奨ルート',
        _ => '★ Ưu tiên 1 • Lộ trình Tối ưu nhất',
      };
    }
    if (priorityRank == 2) {
      return switch (lang) {
        'en' => 'Priority #2 • Alternative Route',
        'ja' => '優先ルート2 • 代替ルート',
        _ => 'Ưu tiên 2 • Tuyến thay thế',
      };
    }
    return switch (lang) {
      'en' => 'Priority #3 • Backup / Caution Route',
      'ja' => '優先ルート3 • 予備・注意ルート',
      _ => 'Ưu tiên 3 • Tuyến dự phòng (Hạn chế)',
    };
  }

  String conditionSummary(String lang) {
    final tags = <String>[];
    if (hasFlooding) {
      tags.add(switch (lang) {
        'en' => '🌊 Flooding risk',
        'ja' => '🌊 冠水注意区間あり',
        _ => '🌊 Qua điểm nguy cơ ngập nước',
      });
    }
    if (hasTrafficJam) {
      tags.add(switch (lang) {
        'en' => '🚦 Heavy traffic',
        'ja' => '🚦 渋滞区間あり',
        _ => '🚦 Có đoạn ùn tắc giao thông',
      });
    }
    if (hasNarrowRoad) {
      tags.add(switch (lang) {
        'en' => '⚠️ Narrow / tight turns',
        'ja' => '⚠️ 狭路・大型車注意',
        _ => '⚠️ Đường nhỏ / cua hẹp khó đi',
      });
    }
    if (tags.isEmpty) {
      if (avoidsHazardsOnAlternatives) {
        return switch (lang) {
          'en' => '✓ Wide arterial • Avoids flooding & congestion',
          'ja' => '✓ 広い幹線道路・冠水/渋滞を回避',
          _ => '✓ Đường lớn dễ đi • Tránh điểm ngập & tắc đường',
        };
      }
      return switch (lang) {
        'en' => '✓ Wide arterial road • Smooth flow',
        'ja' => '✓ 幹線道路・スムーズ走行',
        _ => '✓ Trục đường lớn thông thoáng, dễ di chuyển',
      };
    }
    return tags.join(' • ');
  }
}

/// Real-time assessment of whether the driver is on-route or deviated off-route.
class OffRouteAssessment {
  final bool isOffRoute;
  final double crossTrackMeters;
  final int nearestSegmentIndex;
  final LatLng? rejoinPoint;
  final List<LatLng> returnToRoutePolyline;
  final TurnStepInstruction? returnInstruction;
  final TurnStepInstruction? activeNextStep;

  const OffRouteAssessment({
    required this.isOffRoute,
    required this.crossTrackMeters,
    required this.nearestSegmentIndex,
    this.rejoinPoint,
    this.returnToRoutePolyline = const [],
    this.returnInstruction,
    this.activeNextStep,
  });
}

/// Complete multi-stop navigation plan computed for a vehicle's active trip.
class MultiStopNavigationPlan {
  final List<NavWaypoint> allWaypoints; // A, 1..N, B
  final NavWaypoint? currentTargetWaypoint; // Next unvisited stop in strict order, or B
  final int completedStopsCount;
  final int totalIntermediateStops;
  final List<RankedRouteOption> rankedRoutes; // 1..3 ranked routes

  const MultiStopNavigationPlan({
    required this.allWaypoints,
    required this.currentTargetWaypoint,
    required this.completedStopsCount,
    required this.totalIntermediateStops,
    required this.rankedRoutes,
  });
}

/// Core Smart Navigation Engine for VnDriveZ Driver & Passenger Apps:
/// - Free OpenStreetMap Nominatim geocoding fallback (cached)
/// - Strict sequential multi-stop itinerary routing (A -> 1 -> 2 -> ... -> B)
/// - 2-3 ranked real-road OSRM route candidates scored by Traffic Jam, Flooding, Narrow Roads
/// - Off-route deviation detection (> 75m), return-to-route OSRM guidance & alternate-road adoption
class SmartNavigationEngine {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 8),
      headers: const {'Accept-Language': 'vi,en'},
    ),
  );

  static final Map<String, LatLng?> _geocodeCache = {};

  static double haversineMeters(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = (b.latitude - a.latitude) * math.pi / 180.0;
    final dLng = (b.longitude - a.longitude) * math.pi / 180.0;
    final lat1 = a.latitude * math.pi / 180.0;
    final lat2 = b.latitude * math.pi / 180.0;
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return 2 * r * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  static double bearingDeg(LatLng from, LatLng to) {
    final phi1 = from.latitude * math.pi / 180.0;
    final phi2 = to.latitude * math.pi / 180.0;
    final dLon = (to.longitude - from.longitude) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
    return ((math.atan2(y, x) * 180.0 / math.pi) + 360.0) % 360.0;
  }

  /// Resolves a Vietnamese address string via free OpenStreetMap Nominatim when lat/lng is missing.
  static Future<LatLng?> geocodeVietnamAddress(String? rawAddress) async {
    final q = (rawAddress ?? '').trim();
    if (q.length < 4) return null;
    if (_geocodeCache.containsKey(q)) return _geocodeCache[q];
    try {
      final res = await _dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'format': 'json',
          'limit': '1',
          'countrycodes': 'vn',
          'q': q,
        },
      );
      final list = res.data;
      if (list is List && list.isNotEmpty) {
        final item = list.first as Map<String, dynamic>;
        final lat = double.tryParse(item['lat']?.toString() ?? '');
        final lon = double.tryParse(item['lon']?.toString() ?? '');
        if (lat != null && lon != null) {
          final hit = LatLng(lat, lon);
          _geocodeCache[q] = hit;
          return hit;
        }
      }
    } catch (_) {}
    _geocodeCache[q] = null;
    return null;
  }

  /// Reverse-geocodes a tapped map coordinate via free OpenStreetMap Nominatim into a clean street address.
  static Future<String> reverseGeocodeVietnam(LatLng pt) async {
    try {
      final res = await _dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'jsonv2',
          'lat': pt.latitude.toStringAsFixed(6),
          'lon': pt.longitude.toStringAsFixed(6),
          'zoom': '18',
        },
      );
      final data = res.data;
      if (data is Map) {
        final name = (data['name'] ?? '').toString().trim();
        final disp = (data['display_name'] ?? '').toString().trim();
        if (disp.isNotEmpty) {
          final parts = disp.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(3).join(', ');
          if (name.isNotEmpty && !parts.toLowerCase().contains(name.toLowerCase())) {
            return '$name ($parts)';
          }
          return parts;
        }
      }
    } catch (_) {}
    return 'GPS (${pt.latitude.toStringAsFixed(5)}, ${pt.longitude.toStringAsFixed(5)})';
  }

  /// Parses `active_trip` JSON into strictly ordered sequential waypoints: A -> 1 -> 2 -> ... -> B.
  static Future<List<NavWaypoint>> extractOrderedWaypoints(
    Map<String, dynamic> trip,
  ) async {
    final out = <NavWaypoint>[];

    // 1. Origin A
    double? pLat = (trip['pickup_lat'] as num?)?.toDouble();
    double? pLng = (trip['pickup_lng'] as num?)?.toDouble();
    final pAddr = (trip['pickup_address'] ?? '').toString();
    if (pLat == null || pLng == null) {
      final geo = await geocodeVietnamAddress(pAddr);
      pLat = geo?.latitude;
      pLng = geo?.longitude;
    }
    if (pLat != null && pLng != null) {
      out.add(
        NavWaypoint(
          id: 'ORIGIN',
          seq: 0,
          badge: 'A',
          label: pAddr,
          point: LatLng(pLat, pLng),
          isOrigin: true,
          completed: true,
        ),
      );
    }

    // 2. Intermediate Sequential Stops (1..N)
    final rawStops = trip['itinerary_stops'];
    bool foundFirstPending = false;
    if (rawStops is List) {
      for (int i = 0; i < rawStops.length; i++) {
        final item = rawStops[i];
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        final seq = (m['seq'] as num?)?.toInt() ?? (i + 1);
        final locLabel = (m['location'] ?? m['address'] ?? 'Stop #$seq').toString();
        double? sLat = (m['lat'] as num?)?.toDouble();
        double? sLng = (m['lng'] as num?)?.toDouble();
        if (sLat == null || sLng == null) {
          final geo = await geocodeVietnamAddress(locLabel);
          sLat = geo?.latitude;
          sLng = geo?.longitude;
        }
        if (sLat == null || sLng == null) continue;

        // Deduplicate if stop happens to match Origin A (< 45m) or Destination B (< 45m)
        if (pLat != null &&
            pLng != null &&
            haversineMeters(LatLng(pLat, pLng), LatLng(sLat, sLng)) < 45) {
          continue;
        }
        final dLatCheck = (trip['dropoff_lat'] as num?)?.toDouble();
        final dLngCheck = (trip['dropoff_lng'] as num?)?.toDouble();
        if (dLatCheck != null &&
            dLngCheck != null &&
            haversineMeters(LatLng(dLatCheck, dLngCheck), LatLng(sLat, sLng)) < 45) {
          continue;
        }

        final isDone = m['completed'] == true;
        final isTarget = !isDone && !foundFirstPending;
        if (isTarget) foundFirstPending = true;

        out.add(
          NavWaypoint(
            id: 'STOP_$seq',
            seq: seq,
            badge: '$seq',
            label: locLabel,
            timeHint: m['time']?.toString(),
            note: m['note']?.toString(),
            point: LatLng(sLat, sLng),
            completed: isDone,
            isCurrentTarget: isTarget,
          ),
        );
      }
    }

    // 3. Final Destination B
    double? dLat = (trip['dropoff_lat'] as num?)?.toDouble();
    double? dLng = (trip['dropoff_lng'] as num?)?.toDouble();
    final dAddr = (trip['dropoff_address'] ?? '').toString();
    if (dLat == null || dLng == null) {
      final geo = await geocodeVietnamAddress(dAddr);
      dLat = geo?.latitude;
      dLng = geo?.longitude;
    }
    if (dLat != null && dLng != null) {
      out.add(
        NavWaypoint(
          id: 'DEST',
          seq: 999,
          badge: 'B',
          label: dAddr,
          point: LatLng(dLat, dLng),
          isDestination: true,
          completed: false,
          isCurrentTarget: !foundFirstPending,
        ),
      );
    }

    return out;
  }

  /// Queries OSRM for 1..3 raw route geometries + steps between `waypoints`.
  static Future<List<_RawOsrmRoute>> _queryOsrmRaw(
    List<LatLng> waypoints, {
    bool alternatives = false,
  }) async {
    if (waypoints.length < 2) return const [];
    final coordStr = waypoints
        .map((p) => '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}')
        .join(';');
    final altFlag = (alternatives && waypoints.length == 2) ? '3' : 'false';
    final qs = 'overview=full&geometries=geojson&steps=true&alternatives=$altFlag';
    final urls = [
      'https://router.project-osrm.org/route/v1/driving/$coordStr?$qs',
      'https://routing.openstreetmap.de/routed-car/route/v1/driving/$coordStr?$qs',
    ];

    for (final url in urls) {
      try {
        final res = await _dio.get(url);
        final routes = res.data['routes'] as List<dynamic>?;
        if (routes == null || routes.isEmpty) continue;
        final parsed = <_RawOsrmRoute>[];
        for (final r in routes) {
          final rm = r as Map<String, dynamic>;
          final coordsRaw = rm['geometry']?['coordinates'] as List<dynamic>?;
          if (coordsRaw == null || coordsRaw.length < 2) continue;
          final pts = coordsRaw
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
          final distKm = ((rm['distance'] as num?)?.toDouble() ?? 0.0) / 1000.0;
          final durMin = ((rm['duration'] as num?)?.toDouble() ?? 0.0) / 60.0;

          final steps = <TurnStepInstruction>[];
          final corridors = <String>[];
          int sharpTurnCount = 0;
          bool narrowKeywordDetected = false;

          final legs = rm['legs'] as List<dynamic>? ?? const [];
          for (final leg in legs) {
            final legSteps = (leg as Map<String, dynamic>)['steps'] as List<dynamic>? ?? const [];
            for (final st in legSteps) {
              final sm = st as Map<String, dynamic>;
              final nm = (sm['name'] ?? sm['ref'] ?? '').toString().trim();
              final distM = ((sm['distance'] as num?)?.toDouble() ?? 0.0);
              final man = (sm['maneuver'] as Map<String, dynamic>?) ?? const {};
              final mType = (man['type'] ?? 'continue').toString();
              final mMod = (man['modifier'] ?? 'straight').toString();
              final locArr = man['location'] as List<dynamic>?;
              final loc = (locArr != null && locArr.length >= 2)
                  ? LatLng((locArr[1] as num).toDouble(), (locArr[0] as num).toDouble())
                  : pts.first;

              if (nm.isNotEmpty) {
                final lower = nm.toLowerCase();
                if (lower.contains('ngõ') ||
                    lower.contains('ngách') ||
                    lower.contains('hẻm') ||
                    lower.contains('thôn') ||
                    lower.contains('xóm') ||
                    lower.startsWith('đê ')) {
                  narrowKeywordDetected = true;
                }
                if (distM > 250 && (corridors.isEmpty || corridors.last != nm) && corridors.length < 6) {
                  corridors.add(nm);
                }
              }
              if (mMod.contains('sharp') || mMod.contains('uturn')) {
                sharpTurnCount++;
              }
              if (distM >= 25 || mType == 'arrive') {
                steps.add(
                  TurnStepInstruction(
                    maneuverType: mType,
                    modifier: mMod,
                    streetName: nm,
                    distanceMeters: distM,
                    location: loc,
                  ),
                );
              }
            }
          }

          parsed.add(
            _RawOsrmRoute(
              points: pts,
              distanceKm: distKm,
              durationMin: durMin,
              corridors: corridors,
              steps: steps,
              sharpTurnCount: sharpTurnCount,
              narrowKeywordDetected: narrowKeywordDetected,
            ),
          );
        }
        if (parsed.isNotEmpty) return parsed;
      } catch (_) {}
    }
    return const [];
  }

  static bool _isDistinctGeometry(List<LatLng> a, List<LatLng> b) {
    if (a.length < 2 || b.length < 2) return false;
    final midA = a[a.length ~/ 2];
    final q1A = a[a.length ~/ 3];
    final q2A = a[(a.length * 2) ~/ 3];
    double minMid = double.infinity;
    double minQ1 = double.infinity;
    double minQ2 = double.infinity;
    final step = math.max(1, b.length ~/ 40);
    for (int i = 0; i < b.length; i += step) {
      minMid = math.min(minMid, haversineMeters(midA, b[i]));
      minQ1 = math.min(minQ1, haversineMeters(q1A, b[i]));
      minQ2 = math.min(minQ2, haversineMeters(q2A, b[i]));
    }
    final maxSep = math.max(minMid, math.max(minQ1, minQ2));
    return maxSep > 260.0; // At least 260m real corridor separation
  }

  /// Computes full sequential multi-stop navigation + 2..3 ranked priority routes
  /// evaluated against Traffic Jams, Flooding, and Narrow/Difficult Roads.
  static Future<MultiStopNavigationPlan> computeMultiStopNavigation({
    required LatLng currentPos,
    required Map<String, dynamic>? activeTrip,
    required List<RoadHazardZone> hazards,
    int vehicleSeatCapacity = 7,
  }) async {
    if (activeTrip == null) {
      return const MultiStopNavigationPlan(
        allWaypoints: [],
        currentTargetWaypoint: null,
        completedStopsCount: 0,
        totalIntermediateStops: 0,
        rankedRoutes: [],
      );
    }

    final waypoints = await extractOrderedWaypoints(activeTrip);
    final intermediate = waypoints.where((w) => !w.isOrigin && !w.isDestination).toList();
    final completedCount = intermediate.where((w) => w.completed).length;

    // Strictly sequential remaining waypoints: pending intermediate stops in `seq` order, then B!
    final remainingTargets = waypoints
        .where((w) => !w.isOrigin && !w.completed)
        .toList()
      ..sort((a, b) => a.seq.compareTo(b.seq));

    if (remainingTargets.isEmpty) {
      return MultiStopNavigationPlan(
        allWaypoints: waypoints,
        currentTargetWaypoint: null,
        completedStopsCount: completedCount,
        totalIntermediateStops: intermediate.length,
        rankedRoutes: const [],
      );
    }

    final firstTarget = remainingTargets.first;
    final tailWaypoints = remainingTargets.map((w) => w.point).toList();

    // 1. Fetch primary + native OSRM alternatives for the active leg (currentPos -> firstTarget)
    final firstLegCandidates = <_RawOsrmRoute>[];
    final nativeAlts = await _queryOsrmRaw(
      [currentPos, firstTarget.point],
      alternatives: true,
    );
    firstLegCandidates.addAll(nativeAlts);

    // 2. If OSRM returned < 3 distinct routes and leg > 1.3 km, probe lateral real-road corridors!
    final airMeters = haversineMeters(currentPos, firstTarget.point);
    if (firstLegCandidates.length < 3 && airMeters > 1300) {
      final midLat = (currentPos.latitude + firstTarget.point.latitude) / 2.0;
      final midLng = (currentPos.longitude + firstTarget.point.longitude) / 2.0;
      final dLat = firstTarget.point.latitude - currentPos.latitude;
      final dLng = firstTarget.point.longitude - currentPos.longitude;
      // Perpendicular vector
      final len = math.sqrt(dLat * dLat + dLng * dLng);
      if (len > 0.001) {
        final pLat = -dLng / len;
        final pLng = dLat / len;
        final offsetDeg = (len * 0.24).clamp(0.008, 0.032);

        for (final sign in const [1.0, -1.0]) {
          if (firstLegCandidates.length >= 3) break;
          final via = LatLng(
            midLat + sign * pLat * offsetDeg,
            midLng + sign * pLng * offsetDeg,
          );
          final snappedVia = await snapToNearestRoad(via);
          final alt = await _queryOsrmRaw([
            currentPos,
            snappedVia ?? via,
            firstTarget.point,
          ]);
          if (alt.isNotEmpty) {
            final cand = alt.first;
            // Ensure reasonable detour (< 1.75x primary distance) and genuinely distinct road corridor
            final baseDist = firstLegCandidates.isNotEmpty
                ? firstLegCandidates.first.distanceKm
                : cand.distanceKm;
            final distinct = firstLegCandidates
                .every((ex) => _isDistinctGeometry(ex.points, cand.points));
            if (distinct && cand.distanceKm <= baseDist * 1.75) {
              firstLegCandidates.add(cand);
            }
          }
        }
      }
    }

    // 3. If there are subsequent sequential stops after `firstTarget`, fetch the tail chain once and stitch!
    _RawOsrmRoute? tailRoute;
    if (tailWaypoints.length >= 2) {
      final tailRes = await _queryOsrmRaw(tailWaypoints, alternatives: false);
      if (tailRes.isNotEmpty) tailRoute = tailRes.first;
    }

    final stitchedRaw = <_RawOsrmRoute>[];
    for (final leg in firstLegCandidates.take(3)) {
      if (tailRoute == null) {
        stitchedRaw.add(leg);
      } else {
        stitchedRaw.add(
          _RawOsrmRoute(
            points: [...leg.points, ...tailRoute.points.skip(1)],
            distanceKm: leg.distanceKm + tailRoute.distanceKm,
            durationMin: leg.durationMin + tailRoute.durationMin,
            corridors: {
              ...leg.corridors,
              ...tailRoute.corridors,
            }.take(6).toList(),
            steps: [...leg.steps, ...tailRoute.steps],
            sharpTurnCount: leg.sharpTurnCount + tailRoute.sharpTurnCount,
            narrowKeywordDetected:
                leg.narrowKeywordDetected || tailRoute.narrowKeywordDetected,
          ),
        );
      }
    }

    // 4. Score every candidate route against Traffic Jam, Flooding & Narrow/Difficult Roads
    final scored = <RankedRouteOption>[];
    for (final raw in stitchedRaw) {
      final hitHazards = <RoadHazardZone>[];
      final sampleStep = math.max(1, raw.points.length ~/ 90);
      for (final hz in hazards) {
        for (int i = 0; i < raw.points.length; i += sampleStep) {
          if (haversineMeters(raw.points[i], hz.center) <= hz.radiusMeters) {
            hitHazards.add(hz);
            break;
          }
        }
      }

      final hasFlood = hitHazards.any((h) => h.hazardType == 'FLOODING');
      final hasJam = hitHazards.any((h) => h.hazardType == 'TRAFFIC_JAM');
      final avgSpeedKmh = raw.durationMin > 0.5
          ? (raw.distanceKm / (raw.durationMin / 60.0))
          : 38.0;
      final turnDensity =
          raw.distanceKm > 0.5 ? raw.sharpTurnCount / raw.distanceKm : 0.0;
      final hasNarrow = hitHazards.any((h) => h.hazardType == 'NARROW_DIFFICULT') ||
          raw.narrowKeywordDetected ||
          (avgSpeedKmh < 23.0 && turnDensity > 1.4);

      double penaltyScore = 0.0;
      double delayMinutes = 0.0;
      for (final h in hitHazards) {
        if (h.hazardType == 'FLOODING') {
          penaltyScore += h.penaltyMinutes * 1.9;
          delayMinutes += h.penaltyMinutes * 0.85;
        } else if (h.hazardType == 'TRAFFIC_JAM') {
          penaltyScore += h.penaltyMinutes * 1.25;
          delayMinutes += h.penaltyMinutes;
        } else {
          final coachMult = vehicleSeatCapacity >= 16 ? 1.7 : 1.25;
          penaltyScore += h.penaltyMinutes * coachMult;
          delayMinutes += h.penaltyMinutes * 0.6;
        }
      }
      if (raw.narrowKeywordDetected) {
        penaltyScore += vehicleSeatCapacity >= 16 ? 13.0 : 7.5;
        delayMinutes += 4.0;
      }

      scored.add(
        RankedRouteOption(
          priorityRank: 1,
          points: raw.points,
          distanceKm: raw.distanceKm,
          baseDurationMin: raw.durationMin,
          adjustedDurationMin: raw.durationMin + delayMinutes,
          priorityScore: raw.durationMin + penaltyScore,
          mainCorridors: raw.corridors,
          steps: raw.steps,
          encounteredHazards: hitHazards,
          hasFlooding: hasFlood,
          hasTrafficJam: hasJam,
          hasNarrowRoad: hasNarrow,
        ),
      );
    }

    // Sort ascending by priorityScore (lowest time + risk penalty wins Priority #1!)
    scored.sort((a, b) => a.priorityScore.compareTo(b.priorityScore));
    final anyAltHasHazard =
        scored.skip(1).any((r) => r.hasFlooding || r.hasTrafficJam || r.hasNarrowRoad);

    final ranked = <RankedRouteOption>[];
    for (int i = 0; i < scored.length; i++) {
      final s = scored[i];
      ranked.add(
        RankedRouteOption(
          priorityRank: i + 1,
          points: s.points,
          distanceKm: s.distanceKm,
          baseDurationMin: s.baseDurationMin,
          adjustedDurationMin: s.adjustedDurationMin,
          priorityScore: s.priorityScore,
          mainCorridors: s.mainCorridors,
          steps: s.steps,
          encounteredHazards: s.encounteredHazards,
          hasFlooding: s.hasFlooding,
          hasTrafficJam: s.hasTrafficJam,
          hasNarrowRoad: s.hasNarrowRoad,
          avoidsHazardsOnAlternatives:
              i == 0 && s.isCleanOptimal && anyAltHasHazard,
        ),
      );
    }

    return MultiStopNavigationPlan(
      allWaypoints: waypoints,
      currentTargetWaypoint: firstTarget,
      completedStopsCount: completedCount,
      totalIntermediateStops: intermediate.length,
      rankedRoutes: ranked,
    );
  }

  /// Evaluates exact perpendicular distance from `vehiclePos` to `activeRoute`.
  /// If `> thresholdMeters` (default 75m), computes a real-road OSRM return-to-route connector!
  static Future<OffRouteAssessment> evaluateOffRoute({
    required LatLng vehiclePos,
    required RankedRouteOption? activeRoute,
    double thresholdMeters = 75.0,
  }) async {
    if (activeRoute == null || activeRoute.points.length < 2) {
      return const OffRouteAssessment(
        isOffRoute: false,
        crossTrackMeters: 0,
        nearestSegmentIndex: 0,
      );
    }

    final pts = activeRoute.points;
    double minDistM = double.infinity;
    int bestIdx = 0;

    final cosLat = math.cos(vehiclePos.latitude * math.pi / 180.0);
    const mPerDegLat = 111320.0;
    final mPerDegLng = 111320.0 * cosLat;

    for (int i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final ax = (a.longitude - vehiclePos.longitude) * mPerDegLng;
      final ay = (a.latitude - vehiclePos.latitude) * mPerDegLat;
      final bx = (b.longitude - vehiclePos.longitude) * mPerDegLng;
      final by = (b.latitude - vehiclePos.latitude) * mPerDegLat;
      final dx = bx - ax;
      final dy = by - ay;
      final lenSq = dx * dx + dy * dy;
      double t = 0.0;
      if (lenSq > 0.01) {
        t = (-(ax * dx + ay * dy) / lenSq).clamp(0.0, 1.0);
      }
      final px = ax + t * dx;
      final py = ay + t * dy;
      final d = math.sqrt(px * px + py * py);
      if (d < minDistM) {
        minDistM = d;
        bestIdx = i;
      }
    }

    // Find next turn maneuver ahead of vehicle's current progress
    TurnStepInstruction? nextStep;
    if (activeRoute.steps.isNotEmpty) {
      nextStep = activeRoute.steps.firstWhere(
        (s) => haversineMeters(vehiclePos, s.location) > 35,
        orElse: () => activeRoute.steps.last,
      );
    }

    if (minDistM <= thresholdMeters) {
      return OffRouteAssessment(
        isOffRoute: false,
        crossTrackMeters: minDistM,
        nearestSegmentIndex: bestIdx,
        activeNextStep: nextStep,
      );
    }

    // Off-route detected! Rejoin a forward point (~10 vertices ahead) on the prescribed route
    final rejoinIdx = math.min(pts.length - 1, bestIdx + 10);
    final rejoinPt = pts[rejoinIdx];
    final returnRoutes = await _queryOsrmRaw([vehiclePos, rejoinPt]);
    final returnPoly = returnRoutes.isNotEmpty
        ? returnRoutes.first.points
        : <LatLng>[vehiclePos, rejoinPt];
    final returnStep = (returnRoutes.isNotEmpty && returnRoutes.first.steps.isNotEmpty)
        ? returnRoutes.first.steps.first
        : null;

    return OffRouteAssessment(
      isOffRoute: true,
      crossTrackMeters: minDistM,
      nearestSegmentIndex: bestIdx,
      rejoinPoint: rejoinPt,
      returnToRoutePolyline: returnPoly,
      returnInstruction: returnStep,
      activeNextStep: nextStep,
    );
  }

  /// Snaps an arbitrary coordinate onto the nearest real drivable street via OSRM `/nearest`.
  static Future<LatLng?> snapToNearestRoad(LatLng raw) async {
    try {
      final url =
          'https://router.project-osrm.org/nearest/v1/driving/${raw.longitude.toStringAsFixed(6)},${raw.latitude.toStringAsFixed(6)}?number=1';
      final res = await _dio.get(url);
      final wps = res.data['waypoints'] as List<dynamic>?;
      if (wps != null && wps.isNotEmpty) {
        final loc = (wps.first as Map<String, dynamic>)['location'] as List<dynamic>?;
        if (loc != null && loc.length >= 2) {
          return LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble());
        }
      }
    } catch (_) {}
    return null;
  }

  /// Generates a realistic off-route coordinate ~230m onto a neighboring side street for testing off-route recovery.
  static Future<LatLng> simulateOffRouteSideStreet(
    LatLng currentPos,
    double currentHeadingDeg,
  ) async {
    final turnRad = ((currentHeadingDeg + 82.0) % 360.0) * math.pi / 180.0;
    const distDeg = 0.0023; // ~245m lateral displacement
    final candidate = LatLng(
      currentPos.latitude + math.cos(turnRad) * distDeg,
      currentPos.longitude + math.sin(turnRad) * distDeg,
    );
    final snapped = await snapToNearestRoad(candidate);
    if (snapped != null && haversineMeters(currentPos, snapped) > 105) {
      return snapped;
    }
    return candidate;
  }
}

class _RawOsrmRoute {
  final List<LatLng> points;
  final double distanceKm;
  final double durationMin;
  final List<String> corridors;
  final List<TurnStepInstruction> steps;
  final int sharpTurnCount;
  final bool narrowKeywordDetected;

  const _RawOsrmRoute({
    required this.points,
    required this.distanceKm,
    required this.durationMin,
    required this.corridors,
    required this.steps,
    required this.sharpTurnCount,
    required this.narrowKeywordDetected,
  });
}
