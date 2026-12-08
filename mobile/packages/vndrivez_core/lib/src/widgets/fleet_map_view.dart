import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/smart_navigation_engine.dart';

/// Fetches a 100% free OSRM road-network route between two coordinates so polylines
/// follow real streets, bridges, and highways instead of straight crow-flies lines.
Future<List<LatLng>> fetchOsrmRoadRoute(LatLng from, LatLng to) async {
  final coordStr =
      '${from.longitude.toStringAsFixed(6)},${from.latitude.toStringAsFixed(6)};${to.longitude.toStringAsFixed(6)},${to.latitude.toStringAsFixed(6)}';
  final urls = [
    'https://router.project-osrm.org/route/v1/driving/$coordStr?overview=full&geometries=geojson',
    'https://routing.openstreetmap.de/routed-car/route/v1/driving/$coordStr?overview=full&geometries=geojson',
  ];
  final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 6)));
  for (final url in urls) {
    try {
      final res = await dio.get(url);
      final routes = res.data['routes'] as List<dynamic>?;
      if (routes != null && routes.isNotEmpty) {
        final coords = routes.first['geometry']['coordinates'] as List<dynamic>;
        return coords
            .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
            .toList();
      }
    } catch (_) {}
  }
  return const [];
}

double computeRoadBearingDeg(LatLng from, LatLng to) =>
    SmartNavigationEngine.bearingDeg(from, to);

class FleetVehiclePin {
  final String id;
  final String plateNumber;
  final String category; // FIXED | BACKUP | POOL
  final double lat;
  final double lng;
  final double speedKmh;
  final double heading;
  final double todayKm;
  final bool parkedWatchEnabled;
  final String? driverName;

  const FleetVehiclePin({
    required this.id,
    required this.plateNumber,
    required this.category,
    required this.lat,
    required this.lng,
    required this.speedKmh,
    this.heading = 0.0,
    required this.todayKm,
    this.parkedWatchEnabled = false,
    this.driverName,
  });
}

class _InspectedMapPin {
  final String badge;
  final String title;
  final String subtitle;
  final LatLng point;
  final Color color;

  const _InspectedMapPin({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.point,
    required this.color,
  });
}

class FleetMapView extends StatefulWidget {
  final List<FleetVehiclePin> vehicles;
  final String? selectedVehicleId;
  final List<LatLng> routePolyline;
  final List<LatLng> aheadRoutePolyline;
  final List<RankedRouteOption> rankedRoutes;
  final int selectedRouteIndex;
  final ValueChanged<int>? onSelectRouteIndex;
  final List<NavWaypoint> waypoints;
  final List<RoadHazardZone> hazardZones;
  final List<LatLng> returnToRoutePolyline;
  final bool isOffRoute;
  final LatLng initialCenter;
  final double initialZoom;
  final ValueChanged<FleetVehiclePin>? onSelectVehicle;
  final bool borderless;
  final bool showStatusPill;
  final double topOverlayInset;
  final double bottomOverlayInset;
  final LatLng? pickedCoordinate;
  final ValueChanged<LatLng>? onTapPickCoordinate;

  const FleetMapView({
    super.key,
    required this.vehicles,
    this.selectedVehicleId,
    this.routePolyline = const [],
    this.aheadRoutePolyline = const [],
    this.rankedRoutes = const [],
    this.selectedRouteIndex = 0,
    this.onSelectRouteIndex,
    this.waypoints = const [],
    this.hazardZones = const [],
    this.returnToRoutePolyline = const [],
    this.isOffRoute = false,
    this.initialCenter = const LatLng(21.065, 105.815),
    this.initialZoom = 12.6,
    this.onSelectVehicle,
    this.borderless = false,
    this.showStatusPill = true,
    this.topOverlayInset = 10.0,
    this.bottomOverlayInset = 12.0,
    this.pickedCoordinate,
    this.onTapPickCoordinate,
  });

  @override
  State<FleetMapView> createState() => _FleetMapViewState();
}

class _FleetMapViewState extends State<FleetMapView> {
  final MapController _mapCtrl = MapController();
  bool _mapReady = false;
  bool _showHazards = true;
  bool _followCar = false;
  String? _lastFramedSignature;
  LatLng? _lastCarPos;
  _InspectedMapPin? _inspected;

  Color _carColor(FleetVehiclePin v) {
    if (widget.isOffRoute &&
        (widget.selectedVehicleId == v.id || widget.vehicles.length == 1)) {
      return const Color(0xFFEA580C);
    }
    if (v.parkedWatchEnabled) return const Color(0xFFF59E0B);
    if (v.speedKmh > 2) return const Color(0xFF10B981);
    switch (v.category) {
      case 'FIXED':
        return const Color(0xFF2563EB);
      case 'POOL':
        return const Color(0xFF7C3AED);
      case 'BACKUP':
        return const Color(0xFF0D9488);
      default:
        return const Color(0xFF0F172A);
    }
  }

  List<LatLng> get _activeAheadPoints {
    if (widget.rankedRoutes.isNotEmpty) {
      final idx =
          widget.selectedRouteIndex.clamp(0, widget.rankedRoutes.length - 1);
      return widget.rankedRoutes[idx].points;
    }
    return widget.aheadRoutePolyline;
  }

  FleetVehiclePin? get _selectedCar {
    if (widget.vehicles.isEmpty) return null;
    if (widget.selectedVehicleId != null) {
      for (final v in widget.vehicles) {
        if (v.id == widget.selectedVehicleId) return v;
      }
    }
    return widget.vehicles.first;
  }

  @override
  void didUpdateWidget(covariant FleetMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapReady) return;

    final sig =
        '${widget.selectedVehicleId}_${widget.waypoints.map((w) => '${w.id}:${w.completed}').join(',')}_${widget.rankedRoutes.length}_${widget.selectedRouteIndex}';
    if (sig != _lastFramedSignature) {
      _lastFramedSignature = sig;
      _inspected = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_followCar) _fitActiveRouteBounds();
      });
      return;
    }

    // If Follow-Car Lock is ON, smoothly track the vehicle as new telemetry arrives!
    final car = _selectedCar;
    if (_followCar && car != null) {
      final nextPt = LatLng(car.lat, car.lng);
      if (_lastCarPos == null ||
          SmartNavigationEngine.haversineMeters(_lastCarPos!, nextPt) > 4.0) {
        _lastCarPos = nextPt;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final curZoom = _mapCtrl.camera.zoom.clamp(13.5, 17.5);
            _mapCtrl.move(nextPt, curZoom);
          }
        });
      }
    }
  }

  void _fitActiveRouteBounds() {
    if (!_mapReady) return;
    if (_followCar) setState(() => _followCar = false);
    final pts = <LatLng>[
      ...widget.routePolyline,
      ..._activeAheadPoints,
      ...widget.waypoints.map((w) => w.point),
    ];
    final selCar = _selectedCar;
    if (selCar != null) {
      pts.add(LatLng(selCar.lat, selCar.lng));
    }
    if (widget.pickedCoordinate != null) {
      pts.add(widget.pickedCoordinate!);
    }

    if (pts.length >= 2) {
      try {
        final bounds = LatLngBounds.fromPoints(pts);
        if ((bounds.north - bounds.south).abs() > 0.0004 ||
            (bounds.east - bounds.west).abs() > 0.0004) {
          _mapCtrl.fitCamera(
            CameraFit.bounds(
              bounds: bounds,
              padding: EdgeInsets.fromLTRB(
                36,
                widget.topOverlayInset + 44,
                52,
                widget.bottomOverlayInset + 28,
              ),
              maxZoom: 15.6,
            ),
          );
          return;
        }
      } catch (_) {}
    }
    if (selCar != null) {
      _mapCtrl.move(LatLng(selCar.lat, selCar.lng), 14.4);
    } else if (widget.pickedCoordinate != null) {
      _mapCtrl.move(widget.pickedCoordinate!, 15.2);
    }
  }

  void _toggleFollowSelectedCar() {
    if (!_mapReady) return;
    final c = _selectedCar;
    if (c == null) return;
    final nextFollow = !_followCar;
    setState(() => _followCar = nextFollow);
    if (nextFollow) {
      _lastCarPos = LatLng(c.lat, c.lng);
      _mapCtrl.move(LatLng(c.lat, c.lng), math.max(_mapCtrl.camera.zoom, 15.2));
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final nextZoom = (_mapCtrl.camera.zoom + delta).clamp(5.0, 18.5);
    _mapCtrl.move(_mapCtrl.camera.center, nextZoom);
  }

  (Color, Color, IconData) _hazardVisuals(String type) {
    switch (type) {
      case 'FLOODING':
        return (
          const Color(0x2E0284C7),
          const Color(0xFF0284C7),
          Icons.water_drop_rounded,
        );
      case 'NARROW_DIFFICULT':
        return (
          const Color(0x2ED97706),
          const Color(0xFFB45309),
          Icons.alt_route_rounded,
        );
      default:
        return (
          const Color(0x2EDC2626),
          const Color(0xFFDC2626),
          Icons.traffic_rounded,
        );
    }
  }

  IconData _hazardIcon(String type) {
    switch (type) {
      case 'FLOODING':
        return Icons.water_rounded;
      case 'NARROW_DIFFICULT':
        return Icons.alt_route_rounded;
      default:
        return Icons.traffic_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'vi';
    final aheadPts = _activeAheadPoints;
    final activeIdx = widget.rankedRoutes.isEmpty
        ? 0
        : widget.selectedRouteIndex.clamp(0, widget.rankedRoutes.length - 1);

    final parkedCircles = widget.vehicles
        .where((v) => v.parkedWatchEnabled)
        .map(
          (v) => CircleMarker(
            point: LatLng(v.lat, v.lng),
            radius: 60,
            useRadiusInMeter: true,
            color: const Color(0x28F59E0B),
            borderColor: const Color(0xFFD97706),
            borderStrokeWidth: 1.5,
          ),
        )
        .toList();

    final hazardCircles = _showHazards
        ? widget.hazardZones.map((hz) {
            final vis = _hazardVisuals(hz.hazardType);
            return CircleMarker(
              point: hz.center,
              radius: hz.radiusMeters,
              useRadiusInMeter: true,
              color: vis.$1,
              borderColor: vis.$2.withValues(alpha: 0.72),
              borderStrokeWidth: 1.4,
            );
          }).toList()
        : const <CircleMarker>[];

    final polylines = <Polyline>[];

    // 1. Unselected alternative priority routes (#2, #3)
    if (widget.rankedRoutes.length > 1) {
      for (int i = 0; i < widget.rankedRoutes.length; i++) {
        if (i == activeIdx) continue;
        final opt = widget.rankedRoutes[i];
        if (opt.points.length < 2) continue;
        polylines.add(
          Polyline(
            points: opt.points,
            strokeWidth: 6.4,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        );
        polylines.add(
          Polyline(
            points: opt.points,
            strokeWidth: 4.2,
            color: opt.hasFlooding || opt.hasTrafficJam
                ? const Color(0x9994A3B8)
                : const Color(0xB36366F1),
          ),
        );
      }
    }

    // 2. Driven historical road track (Blue)
    if (widget.routePolyline.length > 1) {
      polylines.add(
        Polyline(
          points: widget.routePolyline,
          strokeWidth: 7.0,
          color: const Color(0x591E3A8A),
        ),
      );
      polylines.add(
        Polyline(
          points: widget.routePolyline,
          strokeWidth: 4.0,
          color: const Color(0xFF2563EB),
        ),
      );
    }

    // 3. Active prescribed sequential route ahead
    if (aheadPts.length > 1) {
      polylines.add(
        Polyline(
          points: aheadPts,
          strokeWidth: 7.4,
          color: Colors.white,
        ),
      );
      polylines.add(
        Polyline(
          points: aheadPts,
          strokeWidth: 4.8,
          color: widget.isOffRoute
              ? const Color(0xFF0D9488)
              : const Color(0xFF059669),
        ),
      );
    }

    // 4. Off-route Return-to-Prescribed-Route OSRM guidance connector
    if (widget.isOffRoute && widget.returnToRoutePolyline.length > 1) {
      polylines.add(
        Polyline(
          points: widget.returnToRoutePolyline,
          strokeWidth: 7.5,
          color: Colors.white,
        ),
      );
      polylines.add(
        Polyline(
          points: widget.returnToRoutePolyline,
          strokeWidth: 4.8,
          color: const Color(0xFFEA580C),
        ),
      );
    }

    final mapStack = Stack(
      children: [
        FlutterMap(
          mapController: _mapCtrl,
          options: MapOptions(
            initialCenter: widget.initialCenter,
            initialZoom: widget.initialZoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
            onMapReady: () {
              _mapReady = true;
              _fitActiveRouteBounds();
            },
            onPositionChanged: (_, hasGesture) {
              if (hasGesture && _followCar) {
                setState(() => _followCar = false);
              }
            },
            onTap: (_, latlng) {
              if (widget.onTapPickCoordinate != null) {
                widget.onTapPickCoordinate!(latlng);
              } else if (_inspected != null) {
                setState(() => _inspected = null);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.vndrivez.mobile',
            ),
            if (parkedCircles.isNotEmpty || hazardCircles.isNotEmpty)
              CircleLayer(circles: [...hazardCircles, ...parkedCircles]),
            if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),

            // Hazard Center Icon Badges (Tap to inspect advice!)
            if (_showHazards && widget.hazardZones.isNotEmpty)
              MarkerLayer(
                markers: widget.hazardZones.map((hz) {
                  final color = _hazardVisuals(hz.hazardType).$2;
                  return Marker(
                    point: hz.center,
                    width: 28,
                    height: 28,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _inspected = _InspectedMapPin(
                            badge: '!',
                            title: hz.localizedTitle(lang),
                            subtitle: hz.localizedAdvice(lang),
                            point: hz.center,
                            color: color,
                          );
                        });
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.8),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          _hazardIcon(hz.hazardType),
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

            // Alternative Route Midpoint Tap Pills (#2, #3)
            if (widget.rankedRoutes.length > 1)
              MarkerLayer(
                markers: [
                  for (int i = 0; i < widget.rankedRoutes.length; i++)
                    if (i != activeIdx &&
                        widget.rankedRoutes[i].points.length > 4)
                      Marker(
                        point: widget.rankedRoutes[i].points[
                            (widget.rankedRoutes[i].points.length *
                                    (i == 1 ? 0.45 : 0.58))
                                .floor()],
                        width: 90,
                        height: 28,
                        child: GestureDetector(
                          onTap: () => widget.onSelectRouteIndex?.call(i),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: const Color(0xFF6366F1),
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x260F172A),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Text(
                              '#${i + 1} • ${widget.rankedRoutes[i].adjustedDurationMin.round()}p',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4338CA),
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),

            // Sequential Waypoint Pins: A -> 1 -> 2 -> ... -> B (Tap to inspect & zoom!)
            if (widget.waypoints.isNotEmpty)
              MarkerLayer(
                markers: widget.waypoints.map((wp) {
                  Color bg;
                  if (wp.isOrigin) {
                    bg = const Color(0xFF2563EB);
                  } else if (wp.isDestination) {
                    bg = const Color(0xFF059669);
                  } else if (wp.completed) {
                    bg = const Color(0xFF0D9488);
                  } else if (wp.isCurrentTarget) {
                    bg = const Color(0xFFD97706);
                  } else {
                    bg = const Color(0xFF475569);
                  }
                  final sz = wp.isCurrentTarget ? 32.0 : 26.0;
                  return Marker(
                    point: wp.point,
                    width: sz + 10,
                    height: sz + 10,
                    child: GestureDetector(
                      onTap: () {
                        final kindTxt = wp.isOrigin
                            ? switch (lang) {
                                'en' => 'Pickup Origin (A)',
                                'ja' => '出発・乗車地 (A)',
                                _ => 'Điểm đón xuất phát (A)',
                              }
                            : wp.isDestination
                                ? switch (lang) {
                                    'en' => 'Final Destination (B)',
                                    'ja' => '最終目的地 (B)',
                                    _ => 'Điểm đến cuối cùng (B)',
                                  }
                                : wp.completed
                                    ? switch (lang) {
                                        'en' => 'Completed Stop #${wp.seq}',
                                        'ja' => '通過済 経由地 #${wp.seq}',
                                        _ => 'Đã đi qua Chặng #${wp.seq}',
                                      }
                                    : switch (lang) {
                                        'en' => 'Target Stop #${wp.seq}',
                                        'ja' => '次の経由地 #${wp.seq}',
                                        _ => 'Điểm dừng Chặng #${wp.seq}',
                                      };
                        setState(() {
                          _inspected = _InspectedMapPin(
                            badge: (!wp.isOrigin &&
                                    !wp.isDestination &&
                                    wp.completed)
                                ? '✓'
                                : wp.badge,
                            title: wp.label,
                            subtitle:
                                '$kindTxt${wp.timeHint != null ? " • ${wp.timeHint}" : ""}',
                            point: wp.point,
                            color: bg,
                          );
                        });
                      },
                      child: Center(
                        child: Container(
                          width: sz,
                          height: sz,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: wp.isCurrentTarget ? 2.5 : 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: bg.withValues(alpha: 0.45),
                                blurRadius: wp.isCurrentTarget ? 8 : 4,
                              ),
                            ],
                          ),
                          child: Text(
                            (!wp.isOrigin && !wp.isDestination && wp.completed)
                                ? '✓'
                                : wp.badge,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: wp.isCurrentTarget ? 11.5 : 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

            // Picked Coordinate Marker (When user taps on map to choose Pickup/Dropoff)
            if (widget.pickedCoordinate != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: widget.pickedCoordinate!,
                    width: 44,
                    height: 44,
                    child: const Icon(
                      Icons.place_rounded,
                      size: 40,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ],
              ),

            // Vehicles Layer (Top-down directional Grab-style cars)
            if (widget.vehicles.isNotEmpty)
              MarkerLayer(
                markers: widget.vehicles.map((v) {
                  final isSelected = widget.selectedVehicleId == v.id ||
                      (widget.selectedVehicleId == null &&
                          widget.vehicles.length == 1);
                  final color = _carColor(v);
                  final angleRad = (v.heading * math.pi) / 180.0;

                  return Marker(
                    point: LatLng(v.lat, v.lng),
                    width: isSelected ? 124 : 40,
                    height: isSelected ? 62 : 40,
                    child: GestureDetector(
                      onTap: () {
                        widget.onSelectVehicle?.call(v);
                        setState(() {
                          _inspected = _InspectedMapPin(
                            badge: '🚘',
                            title: v.plateNumber,
                            subtitle:
                                '${v.speedKmh.toStringAsFixed(0)} km/h • GPS ${v.todayKm.toStringAsFixed(1)} km${v.driverName != null ? " • ${v.driverName}" : ""}',
                            point: LatLng(v.lat, v.lng),
                            color: color,
                          );
                        });
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSelected)
                            Container(
                              margin: const EdgeInsets.only(bottom: 2),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: widget.isOffRoute
                                    ? const Color(0xFF9A3412)
                                    : const Color(0xF20F172A),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: widget.isOffRoute
                                      ? const Color(0xFFFDBA74)
                                      : const Color(0xFF38BDF8),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                v.plateNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              if (isSelected || v.speedKmh > 2)
                                Container(
                                  width: isSelected ? 34 : 28,
                                  height: isSelected ? 34 : 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: color.withValues(alpha: 0.24),
                                  ),
                                ),
                              Transform.rotate(
                                angle: angleRad,
                                child: CustomPaint(
                                  size: Size(
                                    isSelected ? 28 : 23,
                                    isSelected ? 28 : 23,
                                  ),
                                  painter: _TopDownCarPainter(
                                    bodyColor: color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),

        // Top-Left Live GPS & Route Priority Status Pill (optional when parent provides custom HUD)
        if (widget.showStatusPill)
          Positioned(
            top: widget.topOverlayInset,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: widget.isOffRoute
                    ? const Color(0xF0C2410C)
                    : const Color(0xEB0F172A),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: widget.isOffRoute
                          ? const Color(0xFFFDE047)
                          : const Color(0xFF34D399),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.isOffRoute
                        ? switch (lang) {
                            'en' => 'OFF-ROUTE • Return / Re-route active',
                            'ja' => 'ルート逸脱 • 復帰/再検索案内中',
                            _ => 'LỆCH TUYẾN • Đang dẫn đường quay lại',
                          }
                        : widget.rankedRoutes.isNotEmpty
                            ? switch (lang) {
                                'en' =>
                                  'Route #${activeIdx + 1}/${widget.rankedRoutes.length} • ${widget.rankedRoutes[activeIdx].distanceKm.toStringAsFixed(1)} km',
                                'ja' =>
                                  '優先 #${activeIdx + 1}/${widget.rankedRoutes.length} • ${widget.rankedRoutes[activeIdx].distanceKm.toStringAsFixed(1)} km',
                                _ =>
                                  'Ưu tiên #${activeIdx + 1}/${widget.rankedRoutes.length} • ${widget.rankedRoutes[activeIdx].distanceKm.toStringAsFixed(1)} km',
                              }
                            : switch (lang) {
                                'en' => 'GPS Live • ${widget.vehicles.length} cars',
                                'ja' => 'GPS稼働中 • ${widget.vehicles.length} 台',
                                _ => 'GPS Live • ${widget.vehicles.length} xe',
                              },
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Interactive Floating Pin Callout Card (When user taps any Waypoint, Car, or Hazard)
        if (_inspected != null)
          Positioned(
            left: 12,
            right: 58,
            bottom: widget.bottomOverlayInset + 10,
            child: Material(
              color: Colors.white.withValues(alpha: 0.96),
              elevation: 6,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _inspected!.color,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        _inspected!.badge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _inspected!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            _inspected!.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF475569),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: switch (lang) {
                        'en' => 'Zoom to point',
                        'ja' => 'この地点を拡大',
                        _ => 'Phóng tới điểm này',
                      },
                      onPressed: () {
                        if (!_mapReady || _inspected == null) return;
                        setState(() => _followCar = false);
                        _mapCtrl.move(_inspected!.point, 16.2);
                      },
                      icon: const Icon(
                        Icons.center_focus_strong_rounded,
                        size: 18,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _inspected = null),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Right-Side Ergonomic Map Control Rail (+/- Zoom, Follow Car Lock, Fit Route, Toggle Hazards)
        Positioned(
          top: widget.topOverlayInset,
          right: 10,
          child: Column(
            children: [
              _MapMiniButton(
                icon: Icons.add_rounded,
                tooltip: switch (lang) {
                  'en' => 'Zoom in (+)',
                  'ja' => '拡大 (+)',
                  _ => 'Phóng to (+)',
                },
                onTap: () => _zoomBy(1.0),
              ),
              const SizedBox(height: 5),
              _MapMiniButton(
                icon: Icons.remove_rounded,
                tooltip: switch (lang) {
                  'en' => 'Zoom out (−)',
                  'ja' => '縮小 (−)',
                  _ => 'Thu nhỏ (−)',
                },
                onTap: () => _zoomBy(-1.0),
              ),
              const SizedBox(height: 8),
              _MapMiniButton(
                icon: Icons.zoom_out_map_rounded,
                tooltip: switch (lang) {
                  'en' => 'Fit entire route',
                  'ja' => 'ルート全体を表示',
                  _ => 'Căn toàn tuyến',
                },
                onTap: _fitActiveRouteBounds,
              ),
              if (widget.vehicles.isNotEmpty) ...[
                const SizedBox(height: 5),
                _MapMiniButton(
                  icon: _followCar
                      ? Icons.gps_fixed_rounded
                      : Icons.my_location_rounded,
                  active: _followCar,
                  activeColor: const Color(0xFF2563EB),
                  tooltip: switch (lang) {
                    'en' => _followCar
                        ? 'Auto-Following Car (Tap to unlock)'
                        : 'Lock & Follow Car',
                    'ja' => _followCar ? '車両追従ロック中' : '車両を自動追従',
                    _ => _followCar
                        ? 'Đang khóa bám theo xe (Chạm để mở)'
                        : 'Khóa tâm bám theo xe',
                  },
                  onTap: _toggleFollowSelectedCar,
                ),
              ],
              if (widget.hazardZones.isNotEmpty) ...[
                const SizedBox(height: 5),
                _MapMiniButton(
                  icon: Icons.warning_amber_rounded,
                  active: _showHazards,
                  tooltip: switch (lang) {
                    'en' => 'Toggle Traffic / Flood / Narrow Road warnings',
                    'ja' => '渋滞・冠水・狭路エリア表示切替',
                    _ => 'Ẩn/hiện điểm tắc đường • ngập • đường hẹp',
                  },
                  onTap: () => setState(() => _showHazards = !_showHazards),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    if (widget.borderless) {
      return mapStack;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: widget.isOffRoute
              ? const Color(0xFFF97316)
              : const Color(0xFFE2E8F0),
          width: widget.isOffRoute ? 2.0 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: mapStack,
      ),
    );
  }
}

class _MapMiniButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;

  const _MapMiniButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? (activeColor ?? const Color(0xFF0F172A))
        : Colors.white.withValues(alpha: 0.95);
    final fg = active
        ? (activeColor != null ? Colors.white : const Color(0xFFFBBF24))
        : const Color(0xFF0F172A);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        elevation: 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              icon,
              size: 17,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a sleek Grab/GO-Taxi style top-down miniature automobile silhouette.
class _TopDownCarPainter extends CustomPainter {
  final Color bodyColor;
  const _TopDownCarPainter({required this.bodyColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final shadowPaint = Paint()
      ..color = const Color(0x450F172A)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);

    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.23, h * 0.10, w * 0.54, h * 0.80),
      Radius.circular(w * 0.21),
    );
    canvas.drawRRect(bodyRect.shift(const Offset(0, 1.2)), shadowPaint);

    final strokePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final bodyPaint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.fill;

    canvas.drawRRect(bodyRect, bodyPaint);
    canvas.drawRRect(bodyRect, strokePaint);

    final glassPaint = Paint()..color = const Color(0xCC0F172A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.30, h * 0.22, w * 0.40, h * 0.16),
        Radius.circular(w * 0.07),
      ),
      glassPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.32, h * 0.65, w * 0.36, h * 0.12),
        Radius.circular(w * 0.05),
      ),
      glassPaint,
    );

    final lampPaint = Paint()..color = const Color(0xFFFEF08A);
    canvas.drawCircle(Offset(w * 0.33, h * 0.13), w * 0.045, lampPaint);
    canvas.drawCircle(Offset(w * 0.67, h * 0.13), w * 0.045, lampPaint);
  }

  @override
  bool shouldRepaint(covariant _TopDownCarPainter oldDelegate) =>
      oldDelegate.bodyColor != bodyColor;
}
