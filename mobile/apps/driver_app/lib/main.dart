import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:vndrivez_core/vndrivez_core.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VnDriveZDriverApp());
}

class VnDriveZDriverApp extends StatefulWidget {
  const VnDriveZDriverApp({super.key});

  @override
  State<VnDriveZDriverApp> createState() => _VnDriveZDriverAppState();
}

class _VnDriveZDriverAppState extends State<VnDriveZDriverApp> {
  final AppI18n _i18n = AppI18n();
  final VnDriveZApiClient _api = VnDriveZApiClient(
    baseUrl: AppApiConfig.apiBase,
    wsUrl: AppApiConfig.wsUrl,
  );
  final RealtimeWsService _ws = RealtimeWsService();
  final BiometricAuthHelper _bioHelper = BiometricAuthHelper();
  bool _authenticated = false;
  bool _appLockPending = false;

  @override
  void initState() {
    super.initState();
    _api.onTokenRefreshed = () {
      _ws.updateToken(_api.accessToken);
    };
    _api.onSessionExpired = () {
      _ws.disconnect();
      if (mounted) {
        setState(() {
          _authenticated = false;
          _appLockPending = false;
        });
      }
    };
    _tryRestoreSession();
  }

  Future<void> _tryRestoreSession() async {
    final ok = await _api.restoreSession();
    if (!ok || !mounted) return;
    final lockEnabled = await _api.isBiometricAppLockEnabled();
    final bioSupported = await _bioHelper.isSupported();
    if (lockEnabled && bioSupported) {
      setState(() => _appLockPending = true);
      await _unlockAppWithBiometrics();
      return;
    }
    _onAuthSuccess();
  }

  Future<void> _unlockAppWithBiometrics() async {
    final verified = await _bioHelper.authenticateUser(
      _i18n.t('biometricSignIn'),
    );
    if (verified && mounted) {
      _appLockPending = false;
      _onAuthSuccess();
    }
  }

  void _onAuthSuccess() {
    final prefLang = _api.currentUser?['preferred_lang']?.toString();
    if (prefLang != null) _i18n.setLang(prefLang);
    _ws.connect(_api.wsUrl, _api.accessToken);
    setState(() {
      _appLockPending = false;
      _authenticated = true;
    });
  }

  Future<void> _onLogout() async {
    _ws.disconnect();
    await _api.logout();
    setState(() {
      _appLockPending = false;
      _authenticated = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _i18n,
      builder: (context, _) {
        return MaterialApp(
          title: 'VnDriveZ Driver',
          debugShowCheckedModeBanner: false,
          theme: VnDriveZTheme.lightTheme(seedColor: const Color(0xFF0F766E)),
          locale: Locale(_i18n.lang),
          supportedLocales: const [Locale('vi'), Locale('en'), Locale('ja')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MobileWebFrame(
            appBadge: 'VnDriveZ Driver • Ứng dụng Tài xế',
            accentColor: const Color(0xFF10B981),
            brandVariant: VnDriveZBrandVariant.driver,
            child: child ?? const SizedBox.shrink(),
          ),
          home: _authenticated
              ? DriverHomeShell(
                  api: _api,
                  ws: _ws,
                  i18n: _i18n,
                  onLogout: _onLogout,
                )
              : _appLockPending
                  ? BiometricAppLockScreen(
                      appTitle: 'VnDriveZ Driver',
                      brandVariant: VnDriveZBrandVariant.driver,
                      i18n: _i18n,
                      accountLabel: (_api.currentUser?['email'] ??
                              _api.currentUser?['full_name'])
                          ?.toString(),
                      onUnlock: _unlockAppWithBiometrics,
                      onLogout: _onLogout,
                    )
                  : EnterpriseLoginScreen(
                  appTitle: 'VnDriveZ Driver',
                  brandVariant: VnDriveZBrandVariant.driver,
                  appSubtitle: _i18n.tr(
                    'Khoang điều hành Lái xe Chuyên nghiệp • Dẫn đường Đa chặng, Cảnh báo Lệch tuyến & Chat dịch tự động',
                    'Executive Chauffeur Cockpit • Multi-Stop Navigation, Off-Route Recovery & Auto-Translated Chat',
                    'プロドライバー運行コックピット • 複数経由地ナビ・ルート逸脱検知・3言語自動翻訳チャット',
                  ),
                  appIcon: Icons.local_taxi_rounded,
                  api: _api,
                  i18n: _i18n,
                  demoCredentials: [
                    DemoCredential(
                      _i18n.tr(
                        'TX Hùng — Xe Cố định TGĐ Tanaka (Đa chặng 30K-888.99)',
                        'Driver Hung — Dedicated Car CEO Tanaka (Multi-Stop 30K-888.99)',
                        'フン運転手 — 田中社長専属車両（複数経由地 30K-888.99）',
                      ),
                      'hung.driver@vndrivez.com',
                    ),
                    DemoCredential(
                      _i18n.tr(
                        'TX Tuấn — Xe Dùng chung chia ca nối tiếp (30H-777.55)',
                        'Driver Tuan — Sequential Time-Slot Pool Car (30H-777.55)',
                        'トゥアン運転手 — 時間枠共用車両（順次配車 30H-777.55）',
                      ),
                      'tuan.shared@vndrivez.com',
                    ),
                    DemoCredential(
                      _i18n.tr(
                        'TX Minh — Tài xế Dự phòng VIP Sân bay (30K-999.66)',
                        'Driver Minh — VIP Airport Backup Driver (30K-999.66)',
                        'ミン運転手 — 空港VIP送迎・予備ドライバー（30K-999.66）',
                      ),
                      'minh.backup@vndrivez.com',
                    ),
                  ],
                  onAuthenticated: _onAuthSuccess,
                ),
        );
      },
    );
  }
}

class DriverHomeShell extends StatefulWidget {
  final VnDriveZApiClient api;
  final RealtimeWsService ws;
  final AppI18n i18n;
  final VoidCallback onLogout;

  const DriverHomeShell({
    super.key,
    required this.api,
    required this.ws,
    required this.i18n,
    required this.onLogout,
  });

  @override
  State<DriverHomeShell> createState() => _DriverHomeShellState();
}

class _DriverHomeShellState extends State<DriverHomeShell>
    with WidgetsBindingObserver {
  int _tabIndex = 0;
  String _scheduleFilter = 'PRIORITY'; // PRIORITY | TODAY | HISTORY
  bool _mapSheetExpanded = false;
  String? _trackedTripId;
  String? _preferredChatRoomId;
  String? _preferredChatTripId;
  Timer? _wsRefreshDebounce;
  Map<String, dynamic>? _activeShift;
  List<dynamic> _trips = [];
  List<dynamic> _attendance = [];
  List<dynamic> _expenses = [];
  String _expenseType = 'TOLL_VETC';
  final _expenseAmountCtrl = TextEditingController();
  final _expenseNoteCtrl = TextEditingController();
  String? _uploadedSelfieS3Url;
  String? _uploadedReceiptS3Url;
  String? _uploadedReceiptName;
  bool _uploadingS3Doc = false;
  Map<String, dynamic>? _myVehicle;
  Map<String, dynamic>? _activeTrip;
  List<LatLng> _drivenRoute = [];
  List<RoadHazardZone> _hazardZones = [];

  MultiStopNavigationPlan _navPlan = const MultiStopNavigationPlan(
    allWaypoints: [],
    currentTargetWaypoint: null,
    completedStopsCount: 0,
    totalIntermediateStops: 0,
    rankedRoutes: [],
  );
  int _selectedRouteIndex = 0;
  OffRouteAssessment _offRoute = const OffRouteAssessment(
    isOffRoute: false,
    crossTrackMeters: 0,
    nearestSegmentIndex: 0,
  );
  bool _autoRerouteOnNewRoad = false;
  bool _autoDriving = false;
  bool _liveGpsStreaming = false;
  bool _busyNav = false;
  Timer? _autoDriveTimer;
  StreamSubscription<Position>? _realGpsStreamSub;

  String? _shiftVehicleId;
  String? _shiftVehicleLabel;
  final _odoStartCtrl = TextEditingController();
  final _odoEndCtrl = TextEditingController();
  int _unreadNotifCount = 0;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAll();
    _wsSub = widget.ws.events.listen((evt) {
      final kind = evt['event'];
      if (kind == 'VEHICLE_LOCATION_UPDATED') {
        final payload = evt['payload'] ?? evt['data'];
        if (payload is Map &&
            _myVehicle != null &&
            payload['vehicle_id']?.toString() ==
                _myVehicle!['id']?.toString()) {
          if (!mounted) return;
          setState(() {
            _myVehicle = {
              ..._myVehicle!,
              'last_lat': payload['lat'] ?? _myVehicle!['last_lat'],
              'last_lng': payload['lng'] ?? _myVehicle!['last_lng'],
              'last_speed_kmh':
                  payload['speed_kmh'] ?? _myVehicle!['last_speed_kmh'],
              'last_heading':
                  payload['heading'] ?? _myVehicle!['last_heading'],
              if (payload['today_gps_km'] != null)
                'today_gps_km': payload['today_gps_km'],
            };
          });
        }
      } else if (kind == 'NOTIFICATION_CREATED') {
        if (!mounted) return;
        final hit = handleRealtimeNotificationEvent(
          context: context,
          event: evt,
          api: widget.api,
          i18n: widget.i18n,
          onOpenInbox: _openNotificationCenter,
        );
        if (hit && mounted) {
          setState(() => _unreadNotifCount += 1);
          _scheduleWsRefresh();
        }
      } else if (kind == 'DISPATCH_UPDATED' ||
          kind == 'ALERT_TRIGGERED' ||
          kind == 'WS_RECONNECTED') {
        if (kind == 'WS_RECONNECTED') {
          unawaited(widget.api.flushOfflineTelemetryQueue());
          unawaited(_syncUnreadNotifications());
        }
        _scheduleWsRefresh();
      }
    });
  }

  Future<void> _syncUnreadNotifications() async {
    try {
      final res = await widget.api.fetchNotifications(limit: 1);
      final uc = (res['unread_count'] as num?)?.toInt() ?? 0;
      if (mounted) setState(() => _unreadNotifCount = uc);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.ws.ensureConnected();
      unawaited(_syncUnreadNotifications());
      _scheduleWsRefresh();
    }
  }

  void _openNotificationCenter() {
    showNotificationInboxSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
      isDriverApp: true,
      ws: widget.ws,
      activeTripId: _trackedTripId ?? _activeTrip?['id']?.toString(),
      onUnreadChanged: (c) {
        if (mounted) setState(() => _unreadNotifCount = c);
      },
      onNotificationTap: (n) {
        final cat = (n['category'] ?? '').toString();
        final meta = n['meta_json'];
        final tid = (meta is Map ? meta['trip_id'] : null)?.toString();
        if (cat == 'CHAT') {
          setState(() {
            if (tid != null) _preferredChatTripId = tid;
            _tabIndex = 3;
          });
        } else if (cat == 'PROXIMITY' || cat == 'DISPATCH') {
          setState(() {
            if (tid != null) _trackedTripId = tid;
            _tabIndex = 0;
          });
        } else if (cat == 'APPROVAL') {
          setState(() => _tabIndex = 2);
        }
      },
    );
  }

  void _scheduleWsRefresh() {
    _wsRefreshDebounce?.cancel();
    _wsRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _refreshAll(preserveActiveRouteOnMove: false);
      }
    });
  }

  void _openTripChatInstant(String tripId) {
    HapticFeedback.selectionClick();
    setState(() {
      _trackedTripId = tripId;
      _preferredChatTripId = tripId;
      _tabIndex = 3;
    });
    unawaited(_loadTripTrackingById(tripId));
  }

  void _copyPassengerPhone(String phone, String label) {
    Clipboard.setData(ClipboardData(text: phone));
    HapticFeedback.lightImpact();
    _showToast(
      widget.i18n.tr(
        '📞 Đã sao chép SĐT $label: $phone',
        '📞 Copied $label phone: $phone',
        '📞 $label の電話番号をコピーしました: $phone',
      ),
      bg: const Color(0xFF0F766E),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wsRefreshDebounce?.cancel();
    _autoDriveTimer?.cancel();
    _realGpsStreamSub?.cancel();
    _wsSub?.cancel();
    _odoStartCtrl.dispose();
    _odoEndCtrl.dispose();
    _expenseAmountCtrl.dispose();
    _expenseNoteCtrl.dispose();
    super.dispose();
  }

  RankedRouteOption? get _currentSelectedRoute {
    if (_navPlan.rankedRoutes.isEmpty) return null;
    final idx = _selectedRouteIndex.clamp(0, _navPlan.rankedRoutes.length - 1);
    return _navPlan.rankedRoutes[idx];
  }

  Future<void> _refreshAll({bool preserveActiveRouteOnMove = false}) async {
    try {
      final profileFuture = widget.api
          .fetchMyProfile()
          .catchError((_) => <String, dynamic>{});
      final results = await Future.wait([
        widget.api.dio.get('/dispatch/calendar'),
        widget.api.dio.get('/fleet/live'),
        widget.api.dio.get('/attendance'),
        widget.api.dio.get('/fleet/road-hazards'),
        widget.api.dio.get('/expenses'),
        widget.api.dio.get('/attendance/active-shift'),
      ]);
      await profileFuture;
      unawaited(_syncUnreadNotifications());
      final trips = results[0].data['data'] as List<dynamic>;
      final fleet = results[1].data['data'] as List<dynamic>;
      final att = results[2].data['data'] as List<dynamic>;
      final hazardsRaw = results[3].data['data'] as List<dynamic>? ?? const [];
      final expenses = results[4].data['data'] as List<dynamic>? ?? const [];
      final shiftData =
          results[5].data['data'] as Map<String, dynamic>? ?? const {};
      final activeShift = shiftData['active_shift'] as Map<String, dynamic>?;
      final hazards = hazardsRaw
          .map((e) => RoadHazardZone.fromJson(e as Map<String, dynamic>))
          .toList();

      final prioritizedTrips = TripScheduleSorter.sortActivePriority(trips);

      // Keep or auto-select the #1 highest-priority active/today/newly-created trip for tracking!
      String? nextTrackedId = _trackedTripId;
      if (nextTrackedId != null &&
          !trips.any((t) => (t as Map)['id']?.toString() == nextTrackedId)) {
        nextTrackedId = null;
      }
      nextTrackedId ??= prioritizedTrips.isNotEmpty
          ? prioritizedTrips.first['id']?.toString()
          : null;

      final myId = widget.api.currentUser?['id'];
      final myFixedVehId =
          widget.api.currentUser?['fixed_vehicle_id']?.toString();

      Map<String, dynamic>? findFleetCar(String? id) {
        if (id == null || id.isEmpty) return null;
        for (final item in fleet) {
          final m = item as Map<String, dynamic>;
          if (m['id']?.toString() == id) return m;
        }
        return null;
      }

      Map<String, dynamic>? vehicle = findFleetCar(_shiftVehicleId) ??
          findFleetCar(activeShift?['vehicle_id']?.toString());

      if (vehicle == null && nextTrackedId != null) {
        for (final tr in prioritizedTrips) {
          if (tr['id']?.toString() == nextTrackedId &&
              tr['vehicle_id'] != null) {
            vehicle = findFleetCar(tr['vehicle_id'].toString());
            break;
          }
        }
      }
      vehicle ??= findFleetCar(myFixedVehId);
      if (vehicle == null) {
        for (final item in fleet) {
          final m = item as Map<String, dynamic>;
          if (m['fixed_driver_id'] == myId) {
            vehicle = m;
            break;
          }
        }
      }
      if (vehicle == null) {
        for (final tr in prioritizedTrips) {
          if (tr['vehicle_id'] != null) {
            vehicle = findFleetCar(tr['vehicle_id'].toString());
            if (vehicle != null) break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _trips = trips;
        _activeShift = activeShift;
        _trackedTripId = nextTrackedId;
        _myVehicle = vehicle;
        _hazardZones = hazards;
        if (vehicle != null && _shiftVehicleId == null) {
          _shiftVehicleId = vehicle['id'].toString();
          _shiftVehicleLabel =
              '${vehicle['plate_number']} (${vehicle['brand']} ${vehicle['model']})';
        }
        if (vehicle != null) {
          final curOdo =
              (vehicle['current_odometer_km'] as num?)?.round() ?? 0;
          final gpsToday =
              ((vehicle['today_gps_km'] as num?)?.round() ?? 0).clamp(0, 999);
          if (activeShift != null) {
            final shiftStartOdo =
                (activeShift['odometer_start_km'] as num?)?.round() ?? curOdo;
            _odoStartCtrl.text = '$shiftStartOdo';
            if (_odoEndCtrl.text.isEmpty) {
              _odoEndCtrl.text = '${curOdo > shiftStartOdo ? curOdo : shiftStartOdo + gpsToday}';
            }
          } else if (_odoStartCtrl.text.isEmpty) {
            _odoStartCtrl.text = '$curOdo';
            _odoEndCtrl.text = '${curOdo + gpsToday}';
          }
        }
        _attendance = att;
        _expenses = expenses;
      });

      if (nextTrackedId != null) {
        await _loadTripTrackingById(
          nextTrackedId,
          preserveActiveRoute: preserveActiveRouteOnMove,
        );
      } else if (vehicle != null) {
        await _loadDriverNavigationState(
          vehicle,
          preserveActiveRoute: preserveActiveRouteOnMove,
        );
      }
    } catch (_) {}
  }

  /// Fetches live trip-specific tracking via `GET /api/v1/dispatch/trips/:id/tracking`
  /// so selecting ANY trip (including brand-new trips) tracks that exact route & waypoints!
  Future<void> _loadTripTrackingById(
    String tripId, {
    bool preserveActiveRoute = false,
  }) async {
    try {
      final res =
          await widget.api.dio.get('/dispatch/trips/$tripId/tracking');
      final data = res.data['data'] as Map<String, dynamic>;
      final trip = data['trip'] as Map<String, dynamic>?;
      final tripVeh = data['vehicle'] as Map<String, dynamic>?;
      final roomId = data['chat_room_id']?.toString();
      final pts = (data['route_points'] as List<dynamic>? ?? [])
          .map(
            (p) => LatLng(
              (p['lat'] as num).toDouble(),
              (p['lng'] as num).toDouble(),
            ),
          )
          .toList();

      final v = tripVeh ?? _myVehicle;
      if (roomId != null && roomId.isNotEmpty) {
        _preferredChatRoomId = roomId;
      }
      if (v == null || v['last_lat'] == null || v['last_lng'] == null) {
        // Even if trip has no vehicle assigned yet, extract waypoints so driver can preview A -> Stops -> B!
        final previewWps = trip != null
            ? await SmartNavigationEngine.extractOrderedWaypoints(trip)
            : const <NavWaypoint>[];
        if (!mounted) return;
        setState(() {
          _activeTrip = trip;
          _drivenRoute = pts;
          _navPlan = MultiStopNavigationPlan(
            allWaypoints: previewWps,
            currentTargetWaypoint:
                previewWps.isNotEmpty ? previewWps.last : null,
            completedStopsCount: 0,
            totalIntermediateStops: previewWps
                .where((w) => !w.isOrigin && !w.isDestination)
                .length,
            rankedRoutes: const [],
          );
        });
        return;
      }

      if (tripVeh != null && mounted) {
        setState(() => _myVehicle = tripVeh);
      }
      await _computePlanForVehicleAndTrip(
        v,
        trip,
        pts,
        preserveActiveRoute: preserveActiveRoute,
      );
    } catch (_) {}
  }

  /// Loads historical GPS track + active multi-stop trip, evaluates off-route status,
  /// and computes 2-3 ranked optimal routes (Traffic Jam, Flooding, Narrow Roads).
  Future<void> _loadDriverNavigationState(
    Map<String, dynamic> v, {
    bool preserveActiveRoute = false,
  }) async {
    try {
      final qp = _trackedTripId != null ? {'trip_id': _trackedTripId} : null;
      final hist = await widget.api.dio.get(
        '/fleet/vehicles/${v['id']}/history',
        queryParameters: qp,
      );
      final pts = (hist.data['data']['route_points'] as List<dynamic>? ?? [])
          .map(
            (p) => LatLng(
              (p['lat'] as num).toDouble(),
              (p['lng'] as num).toDouble(),
            ),
          )
          .toList();
      final trip = hist.data['data']['active_trip'] as Map<String, dynamic>?;
      await _computePlanForVehicleAndTrip(
        v,
        trip,
        pts,
        preserveActiveRoute: preserveActiveRoute,
      );
    } catch (_) {}
  }

  Future<void> _computePlanForVehicleAndTrip(
    Map<String, dynamic> v,
    Map<String, dynamic>? trip,
    List<LatLng> pts, {
    bool preserveActiveRoute = false,
  }) async {
    try {
      final hasCoords = v['last_lat'] != null && v['last_lng'] != null;
      if (!hasCoords) {
        if (!mounted) return;
        setState(() {
          _drivenRoute = pts;
          _activeTrip = trip;
        });
        return;
      }

      final cur = LatLng(
        (v['last_lat'] as num).toDouble(),
        (v['last_lng'] as num).toDouble(),
      );
      final seats = (v['seat_capacity'] as num?)?.toInt() ?? 7;

      // If preserving an active route (e.g. driver just moved / turned onto another street),
      // evaluate off-route distance against the existing prescribed route BEFORE overwriting it!
      if (preserveActiveRoute &&
          _currentSelectedRoute != null &&
          _activeTrip != null &&
          trip != null &&
          _activeTrip!['id'] == trip['id']) {
        final check = await SmartNavigationEngine.evaluateOffRoute(
          vehiclePos: cur,
          activeRoute: _currentSelectedRoute,
        );

        if (check.isOffRoute) {
          HapticFeedback.heavyImpact();
          unawaited(_notifyBackendRouteDeviation(v, trip, cur, check.crossTrackMeters,
              _autoRerouteOnNewRoad ? 'REROUTED_NEW_ROAD' : 'WARNED'));

          if (_autoRerouteOnNewRoad) {
            // Driver enabled Auto-Reroute: immediately recalculate optimal routes from the new road!
            final freshPlan =
                await SmartNavigationEngine.computeMultiStopNavigation(
              currentPos: cur,
              activeTrip: trip,
              hazards: _hazardZones,
              vehicleSeatCapacity: seats,
            );
            final freshOff = await SmartNavigationEngine.evaluateOffRoute(
              vehiclePos: cur,
              activeRoute:
                  freshPlan.rankedRoutes.isNotEmpty ? freshPlan.rankedRoutes.first : null,
            );
            if (!mounted) return;
            setState(() {
              _drivenRoute = pts;
              _activeTrip = trip;
              _navPlan = freshPlan;
              _selectedRouteIndex = 0;
              _offRoute = freshOff;
            });
            _showToast(
              widget.i18n.tr(
                '🔄 Phát hiện bạn đi hướng khác — Đã tự động cập nhật lộ trình tối ưu mới!',
                '🔄 Alternate road detected — Automatically recalculated optimal route!',
                '🔄 別ルートの走行を検知 — 現在地から最適ルートを自動再計算しました！',
              ),
              bg: const Color(0xFF0D9488),
            );
            return;
          } else {
            // Keep prescribed route intact and show Off-Route Warning + Orange Return-to-Route guidance!
            if (!mounted) return;
            setState(() {
              _drivenRoute = pts;
              _activeTrip = trip;
              _offRoute = check;
            });
            return;
          }
        }
      }

      // Normal recalculation: compute 2-3 ranked priority routes sequentially through remaining stops
      final plan = await SmartNavigationEngine.computeMultiStopNavigation(
        currentPos: cur,
        activeTrip: trip,
        hazards: _hazardZones,
        vehicleSeatCapacity: seats,
      );
      final nextIdx = _selectedRouteIndex.clamp(
        0,
        plan.rankedRoutes.isEmpty ? 0 : plan.rankedRoutes.length - 1,
      );
      final assessment = await SmartNavigationEngine.evaluateOffRoute(
        vehiclePos: cur,
        activeRoute: plan.rankedRoutes.isNotEmpty ? plan.rankedRoutes[nextIdx] : null,
      );

      if (!mounted) return;
      setState(() {
        _drivenRoute = pts;
        _activeTrip = trip;
        _navPlan = plan;
        _selectedRouteIndex = nextIdx;
        _offRoute = assessment;
      });
    } catch (_) {}
  }

  Future<void> _notifyBackendRouteDeviation(
    Map<String, dynamic> v,
    Map<String, dynamic>? trip,
    LatLng pos,
    double meters,
    String action,
  ) async {
    try {
      await widget.api.dio.post('/fleet/alerts/route-deviation', data: {
        'vehicle_id': v['id'],
        'trip_id': trip?['id'],
        'lat': pos.latitude,
        'lng': pos.longitude,
        'deviation_meters': meters,
        'action': action,
      });
    } catch (_) {}
  }

  void _showToast(String msg, {Color? bg}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: bg,
          duration: const Duration(seconds: 3),
          content: Text(msg),
        ),
      );
  }

  /// Strictly sequential stop completion (Stop #1 -> Stop #2 -> ... -> Final Destination B).
  Future<void> _completeCurrentSequentialStop(NavWaypoint wp, {bool autoTriggered = false}) async {
    if (_activeTrip == null || wp.isOrigin || wp.isDestination) return;
    try {
      await widget.api.dio.post(
        '/dispatch/trips/${_activeTrip!['id']}/stops/progress',
        data: {
          'seq': wp.seq,
          'completed': true,
        },
      );
      HapticFeedback.mediumImpact();
      await _refreshAll(preserveActiveRouteOnMove: false);
      _showToast(
        autoTriggered
            ? widget.i18n.tr(
                '✓ Đã tới Điểm dừng #${wp.seq} (${wp.label}) — Chuyển chỉ dẫn sang điểm kế tiếp!',
                '✓ Reached Stop #${wp.seq} (${wp.label}) — Advancing to next destination!',
                '✓ 経由地 #${wp.seq}（${wp.label}）に到着 — 次の目的地へ案内を切り替えます！',
              )
            : widget.i18n.tr(
                '✓ Đã xác nhận hoàn thành Điểm dừng #${wp.seq}! Đang dẫn đường tới chặng kế tiếp.',
                '✓ Stop #${wp.seq} confirmed! Routing to next sequential waypoint.',
                '✓ 経由地 #${wp.seq} 完了を確認！次の経由地へ案内します。',
              ),
        bg: const Color(0xFF059669),
      );
    } on Exception catch (_) {
      _showToast(
        widget.i18n.tr(
          '⚠️ Cần hoàn thành lần lượt các điểm dừng phía trước theo đúng thứ tự!',
          '⚠️ Please complete earlier stops first in strict sequential order!',
          '⚠️ ルート順序に従い、前の経由地を先に完了してください！',
        ),
        bg: const Color(0xFFD97706),
      );
    }
  }

  /// Driver intentionally took another road -> Recalculate 2-3 optimal routes from current road!
  Future<void> _adoptDriverCurrentAlternateRoad() async {
    if (_myVehicle == null || _busyNav) return;
    setState(() => _busyNav = true);
    try {
      final cur = LatLng(
        (_myVehicle!['last_lat'] as num).toDouble(),
        (_myVehicle!['last_lng'] as num).toDouble(),
      );
      unawaited(
        _notifyBackendRouteDeviation(
          _myVehicle!,
          _activeTrip,
          cur,
          _offRoute.crossTrackMeters,
          'REROUTED_NEW_ROAD',
        ),
      );
      setState(() => _selectedRouteIndex = 0);
      await _loadDriverNavigationState(_myVehicle!, preserveActiveRoute: false);
      _showToast(
        widget.i18n.tr(
          '✓ Đã cập nhật chỉ dẫn tối ưu mới từ đường bạn đang đi (giữ nguyên thứ tự các điểm dừng)!',
          '✓ Recalculated optimal guidance from your current road (preserving stop sequence)!',
          '✓ 現在の走行道路から次の経由地へ最適ルート案内を更新しました！',
        ),
        bg: const Color(0xFF0F766E),
      );
    } finally {
      if (mounted) setState(() => _busyNav = false);
    }
  }

  /// Guides and steps the off-route car along the orange OSRM return-to-route connector back onto the prescribed road.
  Future<void> _stepBackOntoPrescribedRoute() async {
    if (_myVehicle == null || _offRoute.returnToRoutePolyline.length < 2) return;
    final poly = _offRoute.returnToRoutePolyline;
    final idx = poly.length > 5 ? 5 : poly.length - 1;
    final prev = poly[idx - 1];
    final target = poly[idx];
    final hdg = computeRoadBearingDeg(prev, target);

    await widget.api.sendOrBufferTelemetry({
      'vehicle_id': _myVehicle!['id'],
      'trip_id': _activeTrip?['id'],
      'lat': target.latitude,
      'lng': target.longitude,
      'speed_kmh': 42.0,
      'heading': hdg,
    });
    await _refreshAll(preserveActiveRouteOnMove: true);
    if (!_offRoute.isOffRoute) {
      _showToast(
        widget.i18n.tr(
          '✓ Xe đã quay lại đúng lộ trình quy định!',
          '✓ Vehicle rejoined the prescribed route!',
          '✓ 指定ルートへ正常に復帰しました！',
        ),
        bg: const Color(0xFF059669),
      );
    }
  }

  /// Steps vehicle forward strictly along the active route (or return connector if off-route),
  /// automatically checking sequential multi-stop arrival!
  Future<void> _sendGpsTelemetryPing({bool silent = false}) async {
    if (_myVehicle == null) return;
    if (_offRoute.isOffRoute && _offRoute.returnToRoutePolyline.length >= 2) {
      await _stepBackOntoPrescribedRoute();
      return;
    }

    final route = _currentSelectedRoute;
    if (route == null || route.points.length < 2) {
      await _loadDriverNavigationState(_myVehicle!, preserveActiveRoute: false);
    }
    final activePts = _currentSelectedRoute?.points ?? const <LatLng>[];
    if (activePts.length < 2) {
      _stopAutoDrive();
      return;
    }

    final stepIdx = activePts.length > 6 ? 6 : activePts.length - 1;
    final subIndices =
        stepIdx >= 4 ? [stepIdx ~/ 2, stepIdx] : [stepIdx];

    LatLng finalPt = activePts[stepIdx];
    for (final i in subIndices) {
      final p = activePts[i - 1];
      final n = activePts[i];
      finalPt = n;
      final hdg = computeRoadBearingDeg(p, n);
      await widget.api.sendOrBufferTelemetry({
        'vehicle_id': _myVehicle!['id'],
        'trip_id': _activeTrip?['id'],
        'lat': n.latitude,
        'lng': n.longitude,
        'speed_kmh': 52.0,
        'heading': hdg,
      });
    }

    // Check proximity (< 95m) to current sequential target stop!
    final targetWp = _navPlan.currentTargetWaypoint;
    if (targetWp != null &&
        !targetWp.isOrigin &&
        !targetWp.isDestination &&
        SmartNavigationEngine.haversineMeters(finalPt, targetWp.point) < 95) {
      await _completeCurrentSequentialStop(targetWp, autoTriggered: true);
      return;
    }

    await _refreshAll(preserveActiveRouteOnMove: false);
    if (!silent) {
      _showToast(
        widget.i18n.tr(
          'Đã di chuyển dọc lộ trình ưu tiên & cộng dồn Km GPS!',
          'Moved along priority road route & updated daily GPS Km!',
          '優先ルートに沿って走行し、本日のGPS距離を更新しました！',
        ),
      );
    }
  }

  /// Simulates the driver turning ~240m onto a neighboring side street to test Off-Route Warning & Re-routing!
  Future<void> _simulateOffRouteTurn() async {
    if (_myVehicle == null || _busyNav) return;
    _stopAutoDrive();
    setState(() => _busyNav = true);
    try {
      final cur = LatLng(
        ((_myVehicle!['last_lat'] as num?)?.toDouble() ?? 21.0320),
        ((_myVehicle!['last_lng'] as num?)?.toDouble() ?? 105.8143),
      );
      final hdg = ((_myVehicle!['last_heading'] as num?)?.toDouble() ?? 45.0);
      final offPt = await SmartNavigationEngine.simulateOffRouteSideStreet(cur, hdg);
      final newHdg = computeRoadBearingDeg(cur, offPt);

      await widget.api.sendOrBufferTelemetry({
        'vehicle_id': _myVehicle!['id'],
        'trip_id': _activeTrip?['id'],
        'lat': offPt.latitude,
        'lng': offPt.longitude,
        'speed_kmh': 38.0,
        'heading': newHdg,
      });
      await _refreshAll(preserveActiveRouteOnMove: true);
    } finally {
      if (mounted) setState(() => _busyNav = false);
    }
  }

  void _toggleAutoDrive() {
    if (_autoDriving) {
      _stopAutoDrive();
    } else {
      setState(() => _autoDriving = true);
      _sendGpsTelemetryPing(silent: true);
      _autoDriveTimer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
        if (!_autoDriving || !mounted) {
          _stopAutoDrive();
          return;
        }
        _sendGpsTelemetryPing(silent: true);
      });
    }
  }

  void _stopAutoDrive() {
    _autoDriveTimer?.cancel();
    _autoDriveTimer = null;
    if (_autoDriving && mounted) {
      setState(() => _autoDriving = false);
    }
  }

  Future<void> _openReportHazardSheet() async {
    if (_myVehicle == null) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.i18n.tr(
                  'Báo cáo Cản trở Đường bộ & Xếp lại Tuyến Ưu tiên',
                  'Report Road Condition & Re-Rank Optimal Routes',
                  '道路障害を報告して優先ルートを再計算',
                ),
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                widget.i18n.tr(
                  'Hệ thống sẽ ghi nhận điểm cản trở phía trước trên tuyến hiện tại và tự động đẩy tuyến tránh lên Ưu tiên #1:',
                  'Marks the ahead road segment and automatically promotes safer bypass routes to Priority #1:',
                  '前方の障害区間を登録し、回避ルートを優先ルート #1 に自動昇格します：',
                ),
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: const Color(0xFFFEF2F2),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFDC2626),
                  child: Icon(Icons.traffic_rounded, color: Colors.white),
                ),
                title: Text(
                  widget.i18n.tr(
                    '🚦 Tắc đường / Ùn ứ nghiêm trọng phía trước',
                    '🚦 Heavy Traffic Congestion Ahead',
                    '🚦 前方で激しい交通渋滞が発生',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onTap: () => Navigator.pop(ctx, 'TRAFFIC_JAM'),
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: const Color(0xFFF0F9FF),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0284C7),
                  child: Icon(Icons.water_rounded, color: Colors.white),
                ),
                title: Text(
                  widget.i18n.tr(
                    '🌊 Điểm ngập nước / Đọng nước sâu trên đường',
                    '🌊 Flooded / Deep Waterlogged Street',
                    '🌊 道路の冠水・浸水区間あり',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onTap: () => Navigator.pop(ctx, 'FLOODING'),
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                tileColor: const Color(0xFFFFFBEB),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFD97706),
                  child: Icon(Icons.alt_route_rounded, color: Colors.white),
                ),
                title: Text(
                  widget.i18n.tr(
                    '⚠️ Đường nhỏ hẹp / Khó xoay trở xe đoàn',
                    '⚠️ Narrow / Difficult Road Ahead',
                    '⚠️ 道幅狭小・通行困難区間',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                onTap: () => Navigator.pop(ctx, 'NARROW_DIFFICULT'),
              ),
            ],
          ),
        ),
      ),
    );

    if (picked == null) return;
    // Place hazard ~15 vertices ahead on currently selected route so re-ranking immediately avoids it!
    final pts = _currentSelectedRoute?.points ?? const <LatLng>[];
    LatLng hzPt;
    if (pts.length > 12) {
      hzPt = pts[(pts.length * 0.35).floor()];
    } else {
      hzPt = LatLng(
        ((_myVehicle!['last_lat'] as num?)?.toDouble() ?? 21.05),
        ((_myVehicle!['last_lng'] as num?)?.toDouble() ?? 105.81),
      );
    }

    await widget.api.dio.post('/fleet/road-hazards', data: {
      'hazard_type': picked,
      'severity': 'HIGH',
      'lat': hzPt.latitude,
      'lng': hzPt.longitude,
      'radius_m': 550.0,
    });
    setState(() => _selectedRouteIndex = 0);
    await _refreshAll(preserveActiveRouteOnMove: false);
    _showToast(
      widget.i18n.tr(
        '✓ Đã ghi nhận điểm ${widget.i18n.te(picked)} & tự động xếp lại lộ trình Ưu tiên #1 tránh cản trở!',
        '✓ Logged ${widget.i18n.te(picked)} & re-ranked Priority #1 route to bypass it!',
        '✓ ${widget.i18n.te(picked)}を登録し、回避ルートを優先 #1 に再設定しました！',
      ),
      bg: const Color(0xFF0F766E),
    );
  }

  Future<void> _advanceTripStatus(String tripId, String currentStatus) async {
    if (currentStatus == 'IN_PROGRESS') {
      // Enforce all sequential intermediate stops must be completed before finishing trip!
      final unvisited = _navPlan.allWaypoints
          .where((w) => !w.isOrigin && !w.isDestination && !w.completed)
          .toList();
      if (_activeTrip?['id']?.toString() == tripId && unvisited.isNotEmpty) {
        _showToast(
          widget.i18n.tr(
            '⚠️ Còn ${unvisited.length} điểm dừng trung gian (Chặng #${unvisited.first.seq}) chưa đi qua! Vui lòng đi đúng lần lượt.',
            '⚠️ ${unvisited.length} intermediate stop(s) (Stop #${unvisited.first.seq}) still pending! Complete stops in order first.',
            '⚠️ 未完了の経由地が ${unvisited.length} 箇所（経由地 #${unvisited.first.seq}）残っています。順番に完了してください。',
          ),
          bg: const Color(0xFFD97706),
        );
        return;
      }
    }

    final nextStatus = switch (currentStatus) {
      'SCHEDULED' => 'DEPARTED',
      'DEPARTED' => 'ARRIVED_PICKUP',
      'ARRIVED_PICKUP' => 'IN_PROGRESS',
      'IN_PROGRESS' => 'COMPLETED',
      _ => 'COMPLETED',
    };
    await widget.api.dio.patch('/dispatch/trips/$tripId', data: {
      'status': nextStatus,
    });
    await _refreshAll();
  }

  Future<void> _transmitDeviceGpsFix(Position pos, {bool silent = false}) async {
    if (_myVehicle == null) return;
    await widget.api.sendOrBufferTelemetry({
      'vehicle_id': _myVehicle!['id'],
      'trip_id': _activeTrip?['id'],
      'lat': pos.latitude,
      'lng': pos.longitude,
      'speed_kmh': (pos.speed > 0 ? pos.speed * 3.6 : 0.0),
      'heading': (pos.heading >= 0 ? pos.heading : 0.0),
    });

    final targetWp = _navPlan.currentTargetWaypoint;
    if (targetWp != null &&
        !targetWp.isOrigin &&
        !targetWp.isDestination &&
        SmartNavigationEngine.haversineMeters(
              LatLng(pos.latitude, pos.longitude),
              targetWp.point,
            ) <
            95) {
      await _completeCurrentSequentialStop(targetWp, autoTriggered: true);
      return;
    }

    await _refreshAll(preserveActiveRouteOnMove: true);
    if (!silent) {
      _showToast(
        widget.i18n.tr(
          '📡 Đã bật định vị GPS thực tế liên tục (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})!',
          '📡 Live continuous device GPS tracking active (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})!',
          '📡 端末のリアルタイム連続GPS追跡を開始しました (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})！',
        ),
        bg: const Color(0xFF059669),
      );
    }
  }

  void _stopRealDeviceGpsStream() {
    _realGpsStreamSub?.cancel();
    _realGpsStreamSub = null;
    if (_liveGpsStreaming && mounted) {
      setState(() => _liveGpsStreaming = false);
    }
  }

  /// Toggles continuous real device/browser GPS tracking (`Geolocator.getPositionStream`) on Android, iPhone & Web!
  Future<void> _sendRealDeviceGpsPing() async {
    if (_liveGpsStreaming) {
      _stopRealDeviceGpsStream();
      _showToast(
        widget.i18n.tr(
          'Đã tắt luồng GPS thiết bị liên tục.',
          'Stopped continuous device GPS tracking.',
          '端末の連続GPS追跡を停止しました。',
        ),
      );
      return;
    }
    if (_myVehicle == null) return;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showToast(
          widget.i18n.tr(
            '⚠️ Dịch vụ Vị trí (GPS) trên điện thoại đang tắt. Vui lòng bật GPS trong Cài đặt!',
            '⚠️ Device Location Services (GPS) are disabled. Please enable GPS!',
            '⚠️ 端末の位置情報サービス(GPS)がオフになっています。オンにしてください！',
          ),
          bg: const Color(0xFFD97706),
        );
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _showToast(
          widget.i18n.tr(
            '⚠️ Chưa cấp quyền Vị trí GPS cho ứng dụng VnDriveZ Driver.',
            '⚠️ GPS location permission not granted to VnDriveZ Driver.',
            '⚠️ VnDriveZ Driverに位置情報(GPS)権限が許可されていません。',
          ),
          bg: const Color(0xFFD97706),
        );
        return;
      }

      _stopAutoDrive();
      setState(() => _liveGpsStreaming = true);

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 8),
        ),
      );
      await _transmitDeviceGpsFix(pos, silent: false);

      _realGpsStreamSub?.cancel();
      _realGpsStreamSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 12,
        ),
      ).listen(
        (livePos) {
          if (!_liveGpsStreaming || !mounted) return;
          _transmitDeviceGpsFix(livePos, silent: true);
        },
        onError: (_) {
          _stopRealDeviceGpsStream();
        },
      );
    } catch (_) {
      _stopRealDeviceGpsStream();
      _showToast(
        widget.i18n.tr(
          '⚠️ Không đọc được tín hiệu GPS thiết bị (Hãy bật GPS ngoài trời hoặc dùng nút Tự chạy mô phỏng).',
          '⚠️ Unable to acquire device GPS fix (Enable outdoor GPS or use Simulate).',
          '⚠️ 端末のGPS信号を取得できませんでした（GPSを有効にするか自動走行をご利用ください）。',
        ),
        bg: const Color(0xFFD97706),
      );
    }
  }

  Future<void> _triggerEmergencySos() async {
    await widget.api.dio.post('/fleet/alerts/sos', data: {
      'vehicle_id': _myVehicle?['id'],
      'lat': _myVehicle?['last_lat'],
      'lng': _myVehicle?['last_lng'],
      'note': widget.i18n.tr(
        'Lái xe báo sự cố cần hỗ trợ điều phối khẩn cấp!',
        'Driver reported emergency incident requiring dispatch support!',
        '運転手より緊急トラブル発生・配車サポート要請！',
      ),
    });
    _showToast(
      widget.i18n.tr(
        '🚨 Đã phát tín hiệu SOS khẩn cấp tới Trung tâm Điều phối!',
        '🚨 Emergency SOS alert sent to Dispatch Control Center!',
        '🚨 配車管理センターへ緊急SOSを発信しました！',
      ),
      bg: const Color(0xFFDC2626),
    );
  }

  Future<void> _pickShiftSelfieToS3() async {
    if (_uploadingS3Doc) return;
    setState(() => _uploadingS3Doc = true);
    try {
      final uploaded = await widget.api.pickAndUploadToS3(
        imagesOnly: true,
        category: 'ATTENDANCE_SELFIE',
        entityType: 'attendance_logs',
      );
      if (uploaded != null && mounted) {
        setState(() => _uploadedSelfieS3Url = uploaded['url']?.toString());
        _showToast(
          widget.i18n.tr(
            '✓ Đã tải ảnh Selfie vào ca lên AWS S3!',
            '✓ Shift selfie uploaded to AWS S3!',
            '✓ 出勤セルフィー画像をAWS S3へ保存しました！',
          ),
          bg: const Color(0xFF059669),
        );
      }
    } catch (_) {
      _showToast('⚠️ Lỗi tải ảnh lên S3!', bg: const Color(0xFFD97706));
    } finally {
      if (mounted) setState(() => _uploadingS3Doc = false);
    }
  }

  Future<void> _pickExpenseReceiptToS3() async {
    if (_uploadingS3Doc) return;
    setState(() => _uploadingS3Doc = true);
    try {
      final uploaded = await widget.api.pickAndUploadToS3(
        imagesOnly: false,
        category: 'EXPENSE_RECEIPT',
        entityType: 'trip_expenses',
      );
      if (uploaded != null && mounted) {
        setState(() {
          _uploadedReceiptS3Url = uploaded['url']?.toString();
          _uploadedReceiptName = uploaded['name']?.toString();
        });
        _showToast(
          widget.i18n.tr(
            '✓ Đã tải chứng từ hóa đơn lên AWS S3!',
            '✓ Expense receipt uploaded to AWS S3!',
            '✓ 領収書ファイルをAWS S3へ保存しました！',
          ),
          bg: const Color(0xFF1D4ED8),
        );
      }
    } catch (_) {
      _showToast('⚠️ Lỗi tải chứng từ lên S3!', bg: const Color(0xFFD97706));
    } finally {
      if (mounted) setState(() => _uploadingS3Doc = false);
    }
  }

  Future<void> _clockIn() async {
    final fallbackOdo =
        (_myVehicle?['current_odometer_km'] as num?)?.toDouble() ?? 0.0;
    final odo = double.tryParse(_odoStartCtrl.text.trim()) ?? fallbackOdo;
    await widget.api.dio.post('/attendance/check-in', data: {
      'vehicle_id': _shiftVehicleId ?? _myVehicle?['id'],
      'odometer_start_km': odo,
      'lat': _myVehicle?['last_lat'],
      'lng': _myVehicle?['last_lng'],
      'selfie_url': _uploadedSelfieS3Url ?? 'verified_selfie_gps.jpg',
    });
    _odoEndCtrl.clear();
    setState(() => _uploadedSelfieS3Url = null);
    await _refreshAll();
    _showToast(
      widget.i18n.tr(
        '✓ Đã ghi nhận vào ca làm việc (GPS + Odometer)!',
        '✓ Shift clock-in recorded (GPS + Odometer)!',
        '✓ 出勤打刻（GPS＋開始メーター）を記録しました！',
      ),
    );
  }

  Future<void> _clockOut() async {
    final fallbackEnd =
        (_myVehicle?['current_odometer_km'] as num?)?.toDouble() ?? 0.0;
    final odo = double.tryParse(_odoEndCtrl.text.trim()) ?? fallbackEnd;
    final res = await widget.api.dio.post('/attendance/check-out', data: {
      'attendance_id': _activeShift?['id'],
      'odometer_end_km': odo,
      'lat': _myVehicle?['last_lat'],
      'lng': _myVehicle?['last_lng'],
    });
    final tier = res.data['ot_multiplier'] ?? 1.5;
    final drifted = res.data['km_discrepancy_flagged'] == true;
    _odoStartCtrl.clear();
    _odoEndCtrl.clear();
    await _refreshAll();
    _showToast(
      drifted
          ? widget.i18n.tr(
              '⚠️ Đã chốt ca (Hệ số OT ${tier}x) — Phát hiện lệch Km Odo vs GPS > 8%, đã gửi đối soát!',
              '⚠️ Shift closed (OT ${tier}x) — Odo vs GPS drift > 8% flagged for audit!',
              '⚠️ 退勤完了（残業係数 ${tier}x）— メーターとGPSの差異 > 8% を照合申請しました！',
            )
          : widget.i18n.tr(
              '✓ Đã chốt ca & gửi phiếu công-tơ-mét chờ duyệt (Hệ số OT ${tier}x)!',
              '✓ Shift closed & odometer log submitted for approval (OT ${tier}x)!',
              '✓ 退勤打刻＆メーター実績を申請しました（残業係数 ${tier}x）！',
            ),
      bg: drifted ? const Color(0xFFD97706) : const Color(0xFF059669),
    );
  }

  Future<void> _submitTripExpense() async {
    final amt = double.tryParse(_expenseAmountCtrl.text.replaceAll(',', '').trim()) ?? 0;
    if (amt <= 0) return;
    await widget.api.dio.post('/expenses', data: {
      'vehicle_id': _shiftVehicleId ?? _myVehicle?['id'],
      'trip_id': _activeTrip?['id'],
      'expense_type': _expenseType,
      'amount_vnd': amt,
      'receipt_url': _uploadedReceiptS3Url ?? 'driver_app_receipt.jpg',
      'note': _expenseNoteCtrl.text.trim().isEmpty
          ? widget.i18n.te(_expenseType)
          : _expenseNoteCtrl.text.trim(),
    });
    _expenseNoteCtrl.clear();
    setState(() {
      _uploadedReceiptS3Url = null;
      _uploadedReceiptName = null;
    });
    await _refreshAll();
    _showToast(
      widget.i18n.tr(
        '✓ Đã gửi chứng từ chi phí chuyến đi tới Bộ phận Duyệt!',
        '✓ Trip expense receipt submitted for 1-tap approval!',
        '✓ 運行経費（領収書）を承認センターへ送信しました！',
      ),
      bg: const Color(0xFF0F766E),
    );
  }

  AsyncPickerDisplay _formatVehicleItem(Map<String, dynamic> v) {
    final cat = (v['vehicle_category'] ?? 'FIXED').toString();
    final seatsTxt = widget.i18n.tr('chỗ', 'seats', '席');
    return AsyncPickerDisplay(
      title: '${v['plate_number']} (${v['seat_capacity']} $seatsTxt)',
      subtitle: '${v['brand']} ${v['model']} • ${v['branch_code'] ?? 'HANOI'}',
      badge: widget.i18n.te(cat),
      badgeColor: cat == 'BACKUP'
          ? const Color(0xFFD97706)
          : cat == 'POOL'
              ? const Color(0xFF7C3AED)
              : const Color(0xFF0F766E),
    );
  }

  Future<void> _openMyProfileSheet() async {
    await showUserProfileEditorSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
      accentColor: const Color(0xFF0F766E),
      onProfileUpdated: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.api.currentUser;
    final fullName = user?['full_name']?.toString() ?? 'Driver';
    final userPhone = user?['phone']?.toString().trim() ?? '';
    final avatarUrl = user?['avatar_url']?.toString();
    final todayKm =
        ((_myVehicle?['today_gps_km'] as num?)?.toDouble() ?? 0.0)
            .toStringAsFixed(1);
    final totalOdo =
        ((_myVehicle?['current_odometer_km'] as num?)?.toDouble() ?? 0.0)
            .toStringAsFixed(0);

    return Scaffold(
      body: Column(
        children: [
          // Balanced Executive Chauffeur Cockpit Header
          Container(
            padding: EdgeInsets.fromLTRB(
              14,
              MediaQuery.of(context).padding.top + 6,
              10,
              _tabIndex == 0 ? 10 : 7,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF042F2E), Color(0xFF0F766E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const VnDriveZBrandLogo(
                      variant: VnDriveZBrandVariant.driver,
                      size: 30,
                      showShadow: false,
                    ),
                    const SizedBox(width: 7),
                    UserHeaderAvatar(
                      api: widget.api,
                      fullName: fullName,
                      avatarUrl: avatarUrl,
                      radius: 15,
                      badgeColor: const Color(0xFF0D9488),
                      onTap: _openMyProfileSheet,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: InkWell(
                        onTap: _openMyProfileSheet,
                        borderRadius: BorderRadius.circular(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      height: 1.2,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF14B8A6)
                                        .withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: const Color(0xFF5EEAD4)
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: const Text(
                                    'DRIVER',
                                    style: TextStyle(
                                      color: Color(0xFFCCFBF1),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              [
                                if (userPhone.isNotEmpty) userPhone,
                                _myVehicle != null
                                    ? '🚘 ${_myVehicle!['plate_number']}'
                                    : widget.i18n.tr(
                                        'Chưa gán xe',
                                        'No vehicle',
                                        '未割当',
                                      ),
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.tealAccent.shade100,
                                fontSize: 11.5,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    NotificationBellButton(
                      unreadCount: _unreadNotifCount,
                      onPressed: _openNotificationCenter,
                      tooltip: widget.i18n.tr(
                        'Trung tâm thông báo',
                        'Notifications',
                        '通知センター',
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: const EdgeInsets.all(4),
                      tooltip: widget.i18n.tr(
                        'Cập nhật thông tin cá nhân & Avatar',
                        'Edit Profile & Avatar',
                        'プロフィール・アバター編集',
                      ),
                      onPressed: _openMyProfileSheet,
                      icon: const Icon(
                        Icons.manage_accounts_rounded,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                    LanguageSelectorPill(
                      i18n: widget.i18n,
                      darkSurface: true,
                      compact: true,
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: const EdgeInsets.all(4),
                      tooltip: widget.i18n.t('logout'),
                      onPressed: widget.onLogout,
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.white,
                        size: 18.5,
                      ),
                    ),
                  ],
                ),
                if (_tabIndex == 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _CockpitKpiTile(
                        label: widget.i18n.tr(
                          'Chuyến sắp chạy',
                          'Active Trips',
                          '担当運行',
                        ),
                        value:
                            '${TripScheduleSorter.sortActivePriority(_trips).length}',
                        icon: Icons.route_rounded,
                      ),
                      const SizedBox(width: 7),
                      _CockpitKpiTile(
                        label: widget.i18n.tr('Km hôm nay', 'Today Km', '本日走行'),
                        value: '$todayKm km',
                        icon: Icons.trending_up_rounded,
                      ),
                      const SizedBox(width: 7),
                      _CockpitKpiTile(
                        label: widget.i18n.tr('Công-tơ-mét', 'Odometer', '総距離'),
                        value: '$totalOdo km',
                        icon: Icons.speed_rounded,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildScheduleTab(),
                _buildSmartNavigationCockpitTab(),
                _buildAttendanceTab(),
                MultilingualChatView(
                  api: widget.api,
                  ws: widget.ws,
                  i18n: widget.i18n,
                  preferredRoomId: _preferredChatRoomId,
                  preferredTripId: _preferredChatTripId,
                  quickPhrases: [
                    widget.i18n.tr(
                      'Em đã đến điểm đón rồi ạ.',
                      'I have arrived at the pickup point.',
                      'お迎え場所に到着いたしました。',
                    ),
                    widget.i18n.tr(
                      'Xe đang đi tuyến Ưu tiên #1 tránh ngập/tắc, khoảng 5 phút nữa tới ạ.',
                      'Taking Priority #1 route avoiding traffic/flooding, arriving in ~5 min.',
                      '渋滞・冠水を避ける優先ルート1で走行中です。約5分で到着します。',
                    ),
                    widget.i18n.tr(
                      'Em đã hoàn thành điểm dừng trung gian, đang tới chặng kế tiếp ạ.',
                      'Intermediate stop completed, heading to the next stop now.',
                      '経由地を完了し、次の目的地へ向かっております。',
                    ),
                    widget.i18n.tr(
                      'Dạ em đã rõ ạ! Cảm ơn Quý khách.',
                      'Understood, thank you very much!',
                      'かしこまりました！ありがとうございます。',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 56,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) {
          if (i != 1) _stopAutoDrive();
          setState(() => _tabIndex = i);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.event_note_outlined, size: 20),
            selectedIcon: const Icon(Icons.event_note_rounded, size: 20),
            label: widget.i18n.t('schedule'),
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _offRoute.isOffRoute,
              backgroundColor: const Color(0xFFEA580C),
              label: const Text('!'),
              child: const Icon(Icons.navigation_outlined, size: 20),
            ),
            selectedIcon: Badge(
              isLabelVisible: _offRoute.isOffRoute,
              backgroundColor: const Color(0xFFEA580C),
              label: const Text('!'),
              child: const Icon(Icons.navigation_rounded, size: 20),
            ),
            label: widget.i18n.t('liveMap'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.badge_outlined, size: 20),
            selectedIcon: const Icon(Icons.badge_rounded, size: 20),
            label: widget.i18n.t('attendance'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
            selectedIcon: const Icon(Icons.chat_bubble_rounded, size: 20),
            label: widget.i18n.t('chat'),
          ),
        ],
      ),
    );
  }

  int _stepIndexForStatus(String s) => switch (s) {
        'SCHEDULED' => 0,
        'DEPARTED' => 1,
        'ARRIVED_PICKUP' => 2,
        'IN_PROGRESS' => 3,
        'COMPLETED' => 4,
        _ => 0,
      };

  Widget _buildScheduleFilterChip({
    required String id,
    required String label,
    required int count,
    required IconData icon,
  }) {
    final active = _scheduleFilter == id;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _scheduleFilter = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF0F766E) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? const Color(0xFF0F766E) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: active ? Colors.white : const Color(0xFF0F766E),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  '$label ($count)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : const Color(0xFF334155),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleTab() {
    final priorityTrips = TripScheduleSorter.sortActivePriority(_trips);
    final todayTrips = TripScheduleSorter.filterTodayPriority(_trips);
    final historyTrips = TripScheduleSorter.sortHistory(_trips);

    final displayedTrips = switch (_scheduleFilter) {
      'TODAY' => todayTrips,
      'HISTORY' => historyTrips,
      _ => priorityTrips,
    };

    return Column(
      children: [
        // Priority Filter Bar: Prioritizes Running + Today + Newly Created trips at the top!
        Container(
          color: const Color(0xFFF8FAFC),
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: Row(
            children: [
              _buildScheduleFilterChip(
                id: 'PRIORITY',
                label: widget.i18n.tr('Ưu tiên & Mới', 'Priority & New', '優先・新着'),
                count: priorityTrips.length,
                icon: Icons.bolt_rounded,
              ),
              const SizedBox(width: 6),
              _buildScheduleFilterChip(
                id: 'TODAY',
                label: widget.i18n.tr('Hôm nay', 'Today', '本日'),
                count: todayTrips.length,
                icon: Icons.today_rounded,
              ),
              const SizedBox(width: 6),
              _buildScheduleFilterChip(
                id: 'HISTORY',
                label: widget.i18n.tr('Lịch sử', 'History', '履歴'),
                count: historyTrips.length,
                icon: Icons.history_rounded,
              ),
            ],
          ),
        ),
        Expanded(
          child: displayedTrips.isEmpty
              ? RefreshIndicator(
                  onRefresh: _refreshAll,
                  child: ListView(
                    children: [
                      const SizedBox(height: 96),
                      const Icon(
                        Icons.event_available_rounded,
                        size: 46,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          _scheduleFilter == 'TODAY'
                              ? widget.i18n.tr(
                                  'Hôm nay chưa có chuyến phân công.',
                                  'No trips scheduled for today.',
                                  '本日の運行予定はありません。',
                                )
                              : widget.i18n.tr(
                                  'Hiện chưa có chuyến phân công trong mục này.',
                                  'No trips in this view right now.',
                                  '該当する運行予定はありません。',
                                ),
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refreshAll,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 14),
                    itemCount: displayedTrips.length,
                    itemBuilder: (context, idx) {
                      final t = displayedTrips[idx];
                      final startStr =
                          TripScheduleSorter.fmtLocalTime(t['scheduled_start']);
                      final endStr =
                          TripScheduleSorter.fmtLocalTime(t['scheduled_end']);
                      final dateStr =
                          TripScheduleSorter.fmtLocalDate(t['scheduled_start']);
                      final status = t['status'].toString();
                      final isRunning =
                          TripScheduleSorter.isInProgressStatus(status);
                      final isToday = TripScheduleSorter.isTripToday(t);
                      final isNew = TripScheduleSorter.isNewlyCreated(t);
                      final step = _stepIndexForStatus(status);
                      final stops = (t['itinerary_stops'] is List)
                          ? (t['itinerary_stops'] as List<dynamic>)
                          : const <dynamic>[];
                      final bookingCode = t['booking_code']?.toString();

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isRunning
                                  ? const Color(0xFF0F766E)
                                  : isToday
                                      ? const Color(0xFF2563EB)
                                          .withValues(alpha: 0.45)
                                      : const Color(0xFFE2E8F0),
                              width: isRunning ? 1.6 : 1.0,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(11),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Priority Badges Row (Today / Newly Created / Status)
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (isToday &&
                                        status != 'COMPLETED' &&
                                        status != 'CANCELLED' &&
                                        status != 'NOT_EXECUTED')
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2563EB),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          widget.i18n.tr(
                                            '🔥 HÔM NAY',
                                            '🔥 TODAY',
                                            '🔥 本日',
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    if (isNew)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: const Color(0xFFF59E0B),
                                          ),
                                        ),
                                        child: Text(
                                          widget.i18n.tr(
                                            '✨ MỚI TẠO',
                                            '✨ NEW',
                                            '✨ 新着',
                                          ),
                                          style: const TextStyle(
                                            color: Color(0xFFB45309),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCCFBF1),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.schedule_rounded,
                                            size: 13.5,
                                            color: Color(0xFF0F766E),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '$dateStr • $startStr → $endStr',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 11.5,
                                              color: Color(0xFF0F766E),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: status == 'COMPLETED'
                                            ? const Color(0xFFDCFCE7)
                                            : isRunning
                                                ? const Color(0xFFFEF3C7)
                                                : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        widget.i18n.te(status),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: status == 'COMPLETED'
                                              ? const Color(0xFF15803D)
                                              : isRunning
                                                  ? const Color(0xFFB45309)
                                                  : const Color(0xFF334155),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                if (bookingCode != null &&
                                    bookingCode.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '${widget.i18n.tr('Mã HĐ', 'Booking', '予約番号')}: $bookingCode ${t['customer_notified'] == true ? "• ✉️(m)" : ""}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF1D4ED8),
                                      ),
                                    ),
                                  ),
                                Text(
                                  t['title'].toString(),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Builder(
                                  builder: (_) {
                                    final paxName = (t['passenger_name'] ??
                                            t['guest_name'] ??
                                            widget.i18n.tr(
                                              'Khách công ty',
                                              'Corporate Client',
                                              '法人顧客',
                                            ))
                                        .toString();
                                    final paxPhone =
                                        (t['passenger_contact_phone'] ??
                                                t['passenger_phone'] ??
                                                t['guest_phone'] ??
                                                '')
                                            .toString()
                                            .trim();
                                    return Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '👤 $paxName • ${widget.i18n.te(t['trip_category']?.toString())}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                        if (paxPhone.isNotEmpty)
                                          InkWell(
                                            borderRadius:
                                                BorderRadius.circular(99),
                                            onTap: () => _copyPassengerPhone(
                                              paxPhone,
                                              paxName,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFECFDF5),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFA7F3D0),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.phone_in_talk_rounded,
                                                    size: 11,
                                                    color: Color(0xFF059669),
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    paxPhone,
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: Color(0xFF047857),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 11),

                                // Ordered Sequential Route Timeline Box (A -> 1 -> 2 -> B)
                                Container(
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.radio_button_checked_rounded,
                                            size: 15,
                                            color: Color(0xFF2563EB),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'A • ${widget.i18n.tr('Đón', 'Pickup', '乗車地')}: ${t['pickup_address']}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      for (int si = 0;
                                          si < stops.length;
                                          si++) ...[
                                        const SizedBox(height: 6),
                                        Builder(
                                          builder: (_) {
                                            final s = Map<String, dynamic>.from(
                                                stops[si] as Map);
                                            final done =
                                                s['completed'] == true;
                                            final seq = s['seq'] ?? (si + 1);
                                            return Row(
                                              children: [
                                                Container(
                                                  width: 18,
                                                  height: 18,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: done
                                                        ? const Color(
                                                            0xFF0D9488)
                                                        : const Color(
                                                            0xFFD97706),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Text(
                                                    done ? '✓' : '$seq',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    '${widget.i18n.tr('Chặng', 'Stop', '経由')} #$seq ${s['time'] != null ? "(${s['time']})" : ""}: ${s['location'] ?? s['address'] ?? ''}',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      decoration: done
                                                          ? TextDecoration
                                                              .lineThrough
                                                          : null,
                                                      color: done
                                                          ? const Color(
                                                              0xFF64748B)
                                                          : const Color(
                                                              0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on_rounded,
                                            size: 16,
                                            color: Color(0xFF059669),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'B • ${widget.i18n.tr('Điểm cuối', 'Final Dropoff', '最終降車地')}: ${t['dropoff_address']}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                if (t['flight_code'] != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    '✈️ ${widget.i18n.tr('Chuyến bay VIP', 'VIP Flight', 'VIP便名')}: ${t['flight_code']} • ${t['welcome_sign_text'] ?? ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFC2410C),
                                    ),
                                  ),
                                ],

                                if (status != 'COMPLETED' &&
                                    status != 'CANCELLED' &&
                                    status != 'NOT_EXECUTED') ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: List.generate(4, (i) {
                                      final active = i <= step;
                                      return Expanded(
                                        child: Container(
                                          height: 5,
                                          margin: EdgeInsets.only(
                                              right: i < 3 ? 5 : 0),
                                          decoration: BoxDecoration(
                                            color: active
                                                ? const Color(0xFF0F766E)
                                                : const Color(0xFFE2E8F0),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      IconButton.outlined(
                                        tooltip: widget.i18n.t('chat'),
                                        onPressed: () => _openTripChatInstant(
                                          t['id'].toString(),
                                        ),
                                        icon: const Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 17,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () {
                                            final tid = t['id'].toString();
                                            setState(() {
                                              _trackedTripId = tid;
                                              if (t['vehicle_id'] != null) {
                                                _shiftVehicleId =
                                                    t['vehicle_id'].toString();
                                              }
                                              _selectedRouteIndex = 0;
                                              _tabIndex = 1;
                                            });
                                            _loadTripTrackingById(tid);
                                          },
                                          icon: const Icon(
                                            Icons.navigation_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            widget.i18n.tr(
                                              'Chỉ đường',
                                              'Navigate',
                                              'ナビ案内',
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () => _advanceTripStatus(
                                            t['id'].toString(),
                                            status,
                                          ),
                                          icon: const Icon(
                                            Icons.play_arrow_rounded,
                                            size: 17,
                                          ),
                                          label: Text(
                                            switch (status) {
                                              'SCHEDULED' => widget.i18n.tr(
                                                  'Đi đón khách',
                                                  'Depart',
                                                  '迎車出発',
                                                ),
                                              'DEPARTED' => widget.i18n.tr(
                                                  'Đã tới đón',
                                                  'At Pickup',
                                                  '乗車地着',
                                                ),
                                              'ARRIVED_PICKUP' => widget.i18n.tr(
                                                  'Bắt đầu chạy',
                                                  'Start Trip',
                                                  '実車開始',
                                                ),
                                              _ => widget.i18n.tr(
                                                  'Hoàn thành',
                                                  'Complete',
                                                  '運行完了',
                                                ),
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  IconData _maneuverIcon(TurnStepInstruction? st) {
    if (st == null) return Icons.straight_rounded;
    if (st.maneuverType == 'arrive') return Icons.flag_circle_rounded;
    if (st.maneuverType == 'roundabout') return Icons.roundabout_right_rounded;
    if (st.modifier.contains('uturn')) return Icons.u_turn_left_rounded;
    if (st.modifier.contains('left')) return Icons.turn_left_rounded;
    if (st.modifier.contains('right')) return Icons.turn_right_rounded;
    return Icons.straight_rounded;
  }

  String _driverPrimaryActionLabel(String status) {
    return switch (status) {
      'SCHEDULED' => widget.i18n.tr('Đi đón khách', 'Depart Pickup', '迎車出発'),
      'DEPARTED' => widget.i18n.tr('Đã tới đón', 'Arrived Pickup', '迎車地到着'),
      'ARRIVED_PICKUP' =>
        widget.i18n.tr('Bắt đầu chạy', 'Start Trip', '運行開始'),
      'IN_PROGRESS' =>
        widget.i18n.tr('Hoàn thành chuyến', 'Complete Trip', '運行完了'),
      _ => widget.i18n.te(status),
    };
  }

  Widget _buildSmartNavigationCockpitTab() {
    final lang = widget.i18n.lang;
    final v = _myVehicle;
    final driverName = widget.api.currentUser?['full_name']?.toString();
    final pins = v != null && v['last_lat'] != null
        ? [
            FleetVehiclePin(
              id: v['id'].toString(),
              plateNumber: v['plate_number'].toString(),
              category: v['vehicle_category'].toString(),
              lat: (v['last_lat'] as num).toDouble(),
              lng: (v['last_lng'] as num).toDouble(),
              speedKmh: ((v['last_speed_kmh'] as num?) ?? 0).toDouble(),
              heading: (v['last_heading'] as num?)?.toDouble() ?? 0.0,
              todayKm: ((v['today_gps_km'] as num?) ?? 0).toDouble(),
              parkedWatchEnabled: v['parked_watch_enabled'] == true,
              driverName: driverName,
            ),
          ]
        : <FleetVehiclePin>[];

    final activeTrips = TripScheduleSorter.sortActivePriority(_trips);
    final activeRoute = _currentSelectedRoute;
    final targetWp = _navPlan.currentTargetWaypoint;
    final intermediateStops = _navPlan.allWaypoints
        .where((w) => !w.isOrigin && !w.isDestination)
        .toList();
    final curTripId = _activeTrip?['id']?.toString();
    final curStatus = (_activeTrip?['status'] ?? '').toString();
    final hasPendingIntermediateTarget = curStatus == 'IN_PROGRESS' &&
        targetWp != null &&
        !targetWp.isOrigin &&
        !targetWp.isDestination &&
        !targetWp.completed;
    final canAdvanceStatus = curTripId != null &&
        const ['SCHEDULED', 'DEPARTED', 'ARRIVED_PICKUP', 'IN_PROGRESS']
            .contains(curStatus);
    final double? distToTargetM =
        (pins.isNotEmpty && targetWp != null)
            ? SmartNavigationEngine.haversineMeters(
                LatLng(pins.first.lat, pins.first.lng),
                targetWp.point,
              )
            : null;
    final bool isNearTarget = distToTargetM != null &&
        distToTargetM <= 220 &&
        (hasPendingIntermediateTarget ||
            curStatus == 'DEPARTED' ||
            (curStatus == 'IN_PROGRESS' && targetWp?.isDestination == true));
    final int bufferedGps = widget.api.pendingOfflineGpsCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.of(context).size.height;
        final collapsedHeight = (_offRoute.isOffRoute ? 104.0 : 96.0)
            .clamp(92.0, (maxH * 0.40).clamp(92.0, 140.0));
        final expandedHeight = (maxH * 0.56).clamp(210.0, 450.0);
        final sheetHeight =
            _mapSheetExpanded ? expandedHeight : collapsedHeight;
        final topInset = activeTrips.isNotEmpty ? 80.0 : 48.0;

        return Stack(
          children: [
            // 1. Full-Screen Interactive Map Canvas (Zero ListView scroll conflict!)
            Positioned.fill(
              child: FleetMapView(
                borderless: true,
                showStatusPill: false,
                topOverlayInset: topInset,
                bottomOverlayInset: sheetHeight + 12,
                vehicles: pins,
                selectedVehicleId: v?['id']?.toString(),
                routePolyline: _drivenRoute,
                rankedRoutes: _navPlan.rankedRoutes,
                selectedRouteIndex: _selectedRouteIndex,
                onSelectRouteIndex: (idx) async {
                  setState(() => _selectedRouteIndex = idx);
                  if (pins.isNotEmpty && idx < _navPlan.rankedRoutes.length) {
                    final check =
                        await SmartNavigationEngine.evaluateOffRoute(
                      vehiclePos: LatLng(pins.first.lat, pins.first.lng),
                      activeRoute: _navPlan.rankedRoutes[idx],
                    );
                    if (mounted) setState(() => _offRoute = check);
                  }
                },
                waypoints: _navPlan.allWaypoints,
                hazardZones: _hazardZones,
                returnToRoutePolyline: _offRoute.returnToRoutePolyline,
                isOffRoute: _offRoute.isOffRoute,
                initialCenter: pins.isNotEmpty
                    ? LatLng(pins.first.lat, pins.first.lng)
                    : (_navPlan.allWaypoints.isNotEmpty
                        ? _navPlan.allWaypoints.first.point
                        : const LatLng(21.0285, 105.8542)),
              ),
            ),

            // 2. Compact Floating Top Live Trip Switcher + Turn-by-Turn Navigation HUD
            Positioned(
              top: 5,
              left: 8,
              right: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (activeTrips.isNotEmpty)
                    SizedBox(
                      height: 27,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: activeTrips.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 5),
                        itemBuilder: (context, idx) {
                          final tr = activeTrips[idx];
                          final tid = tr['id']?.toString() ?? '';
                          final isSelected = tid == (_trackedTripId ?? curTripId);
                          final st = (tr['status'] ?? 'SCHEDULED').toString();
                          final isRunning = const [
                            'DEPARTED',
                            'ARRIVED_PICKUP',
                            'IN_PROGRESS',
                          ].contains(st);
                          final startHm = TripScheduleSorter.fmtLocalTime(
                            tr['scheduled_start']?.toString(),
                          );
                          final label = (tr['trip_code'] ??
                                  tr['title'] ??
                                  'Trip')
                              .toString();
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: () {
                                _stopAutoDrive();
                                setState(() {
                                  _trackedTripId = tid;
                                  _selectedRouteIndex = 0;
                                });
                                _loadTripTrackingById(tid);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF0F766E)
                                      : Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFF0F766E)
                                        : const Color(0xFFCBD5E1),
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x140F172A),
                                      blurRadius: 5,
                                      offset: Offset(0, 1.5),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isRunning
                                            ? (isSelected
                                                ? const Color(0xFF6EE7B7)
                                                : const Color(0xFF10B981))
                                            : (isSelected
                                                ? Colors.white70
                                                : const Color(0xFF64748B)),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '$startHm • $label',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  if (activeTrips.isNotEmpty) const SizedBox(height: 4),
                  if (_activeTrip != null && activeRoute != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _offRoute.isOffRoute
                              ? const [Color(0xFF9A3412), Color(0xFFEA580C)]
                              : const [Color(0xFF064E3B), Color(0xFF059669)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x220F172A),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _offRoute.isOffRoute
                                  ? Icons.warning_amber_rounded
                                  : _maneuverIcon(_offRoute.activeNextStep),
                              color: Colors.white,
                              size: 17,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _offRoute.isOffRoute
                                      ? widget.i18n.tr(
                                          'LỆCH LỘ TRÌNH (${_offRoute.crossTrackMeters.round()}m)!',
                                          'OFF-ROUTE (${_offRoute.crossTrackMeters.round()}m)!',
                                          'ルート逸脱中 (${_offRoute.crossTrackMeters.round()}m)！',
                                        )
                                      : (_offRoute.activeNextStep
                                              ?.formatInstruction(lang) ??
                                          activeRoute.priorityTitle(lang)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 11.5,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  _offRoute.isOffRoute
                                      ? (_offRoute.returnInstruction != null
                                          ? '${widget.i18n.tr("Quay lại", "Return", "復帰")}: ${_offRoute.returnInstruction!.formatInstruction(lang)}'
                                          : widget.i18n.tr(
                                              'Theo nhánh cam hoặc đổi sang đường đang đi',
                                              'Follow orange path or switch to current road',
                                              'オレンジ線に従うか現在道路で再検索',
                                            ))
                                      : targetWp != null
                                          ? '[${targetWp.badge}] ${targetWp.label}'
                                          : (_activeTrip?['dropoff_address'] ??
                                                  '')
                                              .toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 10,
                                    height: 1.15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${activeRoute.distanceKm.toStringAsFixed(1)} km',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11.5,
                                  height: 1.15,
                                ),
                              ),
                              Text(
                                '~${activeRoute.adjustedDurationMin.round()} ${widget.i18n.tr("phút", "min", "分")}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 9.5,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x120F172A),
                            blurRadius: 6,
                            offset: Offset(0, 1.5),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.satellite_alt_rounded,
                            size: 15,
                            color: Color(0xFF0F766E),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _activeTrip != null
                                  ? '${_activeTrip!['title'] ?? _activeTrip!['trip_code']} • ${widget.i18n.te(curStatus)}'
                                  : widget.i18n.tr(
                                      'Đang chờ phân chuyến — Bản đồ GPS sẵn sàng.',
                                      'Awaiting next trip — Live GPS map ready.',
                                      '配車待機中 — GPSマップ準備完了。',
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isNearTarget && curTripId != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x180F172A),
                            blurRadius: 6,
                            offset: Offset(0, 1.5),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.near_me_rounded,
                            size: 15,
                            color: Color(0xFFB45309),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.i18n.tr(
                                'Đã áp sát điểm đến (${distToTargetM.round()}m) — Xác nhận 1 chạm:',
                                'Within ${distToTargetM.round()}m of target — 1-Tap Confirm:',
                                '目的地まで残り ${distToTargetM.round()}m — ワンタップ確認：',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            height: 24,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD97706),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                if (hasPendingIntermediateTarget) {
                                  _completeCurrentSequentialStop(targetWp);
                                } else {
                                  _advanceTripStatus(curTripId, curStatus);
                                }
                              },
                              child: Text(
                                hasPendingIntermediateTarget
                                    ? widget.i18n.tr(
                                        'Qua Chặng #${targetWp.seq}',
                                        'Done #${targetWp.seq}',
                                        '経由 #${targetWp.seq} 完了',
                                      )
                                    : _driverPrimaryActionLabel(curStatus),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (bufferedGps > 0) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF38BDF8)),
                      ),
                      child: Text(
                        widget.i18n.tr(
                          '📡 Đang lưu đệm $bufferedGps tọa độ GPS ngoại tuyến (sẽ tự đồng bộ khi có mạng)',
                          '📡 Buffering $bufferedGps offline GPS fixes (auto-syncs on reconnect)',
                          '📡 オフラインGPS座標 $bufferedGps 件を一時保存中（通信回復時に自動同期）',
                        ),
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0369A1),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // 3. Collapsible Grab / Google-Maps Style Bottom Sheet
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                height: sheetHeight,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x260F172A),
                      blurRadius: 18,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Sheet Handle + Summary Header
                    InkWell(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                      onTap: () => setState(
                        () => _mapSheetExpanded = !_mapSheetExpanded,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 5, 10, 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 32,
                              height: 3.5,
                              decoration: BoxDecoration(
                                color: const Color(0xFFCBD5E1),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _activeTrip != null
                                            ? '${_activeTrip!['trip_code'] ?? ''} • ${_activeTrip!['title'] ?? ''}'
                                            : (v != null
                                                ? '${v['plate_number']} • ${v['brand']} ${v['model']}'
                                                : widget.i18n.tr(
                                                    'Chưa gán phương tiện ca trực',
                                                    'No shift vehicle assigned',
                                                    '乗務車両未割当',
                                                  )),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 12,
                                          height: 1.15,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        _activeTrip != null
                                            ? '${widget.i18n.te(curStatus)} • ${_navPlan.completedStopsCount}/${intermediateStops.length} ${widget.i18n.tr("điểm dừng", "stops", "経由地")}'
                                            : widget.i18n.tr(
                                                'Chạm Chi tiết để mở danh sách tuyến & GPS',
                                                'Tap Details for routes & GPS tools',
                                                '詳細をタップして優先ルートとGPSを表示',
                                              ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          height: 1.15,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_activeTrip != null)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                      minWidth: 28,
                                      minHeight: 28,
                                    ),
                                    padding: const EdgeInsets.all(2),
                                    tooltip: widget.i18n.tr(
                                      'Chat chuyến đi',
                                      'Trip Chat',
                                      '運行チャット',
                                    ),
                                    onPressed: () {
                                      if (curTripId != null) {
                                        _openTripChatInstant(curTripId);
                                      } else {
                                        setState(() => _tabIndex = 3);
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 16.5,
                                      color: Color(0xFF0F766E),
                                    ),
                                  ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _mapSheetExpanded
                                            ? widget.i18n.tr(
                                                'Thu gọn',
                                                'Collapse',
                                                '閉じる',
                                              )
                                            : widget.i18n.tr(
                                                'Chi tiết',
                                                'Details',
                                                '詳細',
                                              ),
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        _mapSheetExpanded
                                            ? Icons.keyboard_arrow_down_rounded
                                            : Icons.keyboard_arrow_up_rounded,
                                        size: 15,
                                        color: const Color(0xFF0F172A),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Quick Action Strip (Always reachable without blocking the map!)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 5),
                      child: _offRoute.isOffRoute && !_mapSheetExpanded
                          ? Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFC2410C),
                                      side: const BorderSide(
                                        color: Color(0xFFEA580C),
                                      ),
                                      minimumSize: const Size(0, 31),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: _stepBackOntoPrescribedRoute,
                                    icon: const Icon(
                                      Icons.undo_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      widget.i18n.tr(
                                        'Quay lại tuyến',
                                        'Return Route',
                                        '指定線へ復帰',
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F766E),
                                      minimumSize: const Size(0, 31),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: _adoptDriverCurrentAlternateRoad,
                                    icon: const Icon(
                                      Icons.alt_route_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      widget.i18n.tr(
                                        'Theo đường mới',
                                        'Guide New Road',
                                        '現在道路で案内',
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                if (hasPendingIntermediateTarget)
                                  Expanded(
                                    flex: 5,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFD97706),
                                        minimumSize: const Size(0, 31),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: () =>
                                          _completeCurrentSequentialStop(
                                        targetWp,
                                      ),
                                      icon: const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        widget.i18n.tr(
                                          'Qua Chặng #${targetWp.seq}',
                                          'Done Stop #${targetWp.seq}',
                                          '経由地 #${targetWp.seq} 完了',
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  )
                                else if (canAdvanceStatus)
                                  Expanded(
                                    flex: 5,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF0F766E),
                                        minimumSize: const Size(0, 31),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      onPressed: () => _advanceTripStatus(
                                        curTripId,
                                        curStatus,
                                      ),
                                      icon: const Icon(
                                        Icons.navigation_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        _driverPrimaryActionLabel(curStatus),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                if (hasPendingIntermediateTarget ||
                                    canAdvanceStatus)
                                  const SizedBox(width: 5),
                                Expanded(
                                  flex: 4,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _autoDriving
                                          ? const Color(0xFFE11D48)
                                          : const Color(0xFF4F46E5),
                                      side: BorderSide(
                                        color: _autoDriving
                                            ? const Color(0xFFE11D48)
                                            : const Color(0xFF6366F1),
                                      ),
                                      minimumSize: const Size(0, 31),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                      ),
                                    ),
                                    onPressed: _toggleAutoDrive,
                                    icon: Icon(
                                      _autoDriving
                                          ? Icons.pause_circle_filled_rounded
                                          : Icons.play_circle_fill_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      _autoDriving
                                          ? widget.i18n.tr(
                                              'Dừng',
                                              'Pause',
                                              '停止',
                                            )
                                          : widget.i18n.tr(
                                              'Tự chạy',
                                              'Simulate',
                                              '自動走行',
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: _liveGpsStreaming
                                        ? const Color(0xFF059669)
                                        : null,
                                    foregroundColor: _liveGpsStreaming
                                        ? Colors.white
                                        : const Color(0xFF0F766E),
                                    side: const BorderSide(
                                      color: Color(0xFF059669),
                                    ),
                                    minimumSize: const Size(0, 31),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  onPressed: _sendRealDeviceGpsPing,
                                  icon: const Icon(
                                    Icons.gps_fixed_rounded,
                                    size: 14,
                                  ),
                                  label: Text(
                                    _liveGpsStreaming ? 'GPS ON' : 'GPS',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),

                    // Expanded Scrollable Detail Content (Stops, 2-3 Ranked Routes, Simulation & Hazard Tools)
                    if (_mapSheetExpanded)
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                          children: [
                            // Off-Route Dual Recovery Card
                            if (_offRoute.isOffRoute) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFF97316),
                                    width: 1.4,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.wrong_location_rounded,
                                          color: Color(0xFFEA580C),
                                          size: 19,
                                        ),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Text(
                                            widget.i18n.tr(
                                              'Nhắc nhở: Xe đang lệch ${_offRoute.crossTrackMeters.round()}m khỏi đường chỉ dẫn!',
                                              'Reminder: Vehicle is ${_offRoute.crossTrackMeters.round()}m off the prescribed road!',
                                              '警告：指定ルートから ${_offRoute.crossTrackMeters.round()}m 外れています！',
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 12.5,
                                              color: Color(0xFF9A3412),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  const Color(0xFFC2410C),
                                              side: const BorderSide(
                                                color: Color(0xFFEA580C),
                                              ),
                                            ),
                                            onPressed:
                                                _stepBackOntoPrescribedRoute,
                                            icon: const Icon(
                                              Icons.undo_rounded,
                                              size: 16,
                                            ),
                                            label: Text(
                                              widget.i18n.tr(
                                                'Quay lại đường chuẩn',
                                                'Return to Route',
                                                '指定ルートへ復帰',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF0F766E),
                                            ),
                                            onPressed:
                                                _adoptDriverCurrentAlternateRoad,
                                            icon: const Icon(
                                              Icons.alt_route_rounded,
                                              size: 16,
                                            ),
                                            label: Text(
                                              widget.i18n.tr(
                                                'Chỉ dẫn đường đang đi',
                                                'Guide New Road',
                                                '現在道路で再案内',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // Sequential Multi-Stop Stepper (A -> 1..N -> B)
                            if (_navPlan.allWaypoints.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            widget.i18n.tr(
                                              'Thứ tự Điểm đến (${_navPlan.completedStopsCount}/${intermediateStops.length} chặng)',
                                              'Sequential Stops (${_navPlan.completedStopsCount}/${intermediateStops.length})',
                                              '順次訪問ルート（${_navPlan.completedStopsCount}/${intermediateStops.length} 完了）',
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12.5,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              widget.i18n.tr(
                                                'Tự đổi tuyến',
                                                'Auto-reroute',
                                                '自動再検索',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                            Transform.scale(
                                              scale: 0.75,
                                              child: Switch(
                                                value: _autoRerouteOnNewRoad,
                                                onChanged: (val) => setState(
                                                  () => _autoRerouteOnNewRoad =
                                                      val,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    for (final wp in _navPlan.allWaypoints)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            color: wp.isCurrentTarget
                                                ? const Color(0xFFFFFBEB)
                                                : Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(11),
                                            border: Border.all(
                                              color: wp.isCurrentTarget
                                                  ? const Color(0xFFF59E0B)
                                                  : const Color(0xFFE2E8F0),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 22,
                                                height: 22,
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: wp.isOrigin
                                                      ? const Color(0xFF2563EB)
                                                      : wp.isDestination
                                                          ? const Color(
                                                              0xFF059669,
                                                            )
                                                          : wp.completed
                                                              ? const Color(
                                                                  0xFF0D9488,
                                                                )
                                                              : wp.isCurrentTarget
                                                                  ? const Color(
                                                                      0xFFD97706,
                                                                    )
                                                                  : const Color(
                                                                      0xFF64748B,
                                                                    ),
                                                ),
                                                child: Text(
                                                  (!wp.isOrigin &&
                                                          !wp.isDestination &&
                                                          wp.completed)
                                                      ? '✓'
                                                      : wp.badge,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  '${wp.timeHint != null ? "[${wp.timeHint}] " : ""}${wp.label}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                        wp.isCurrentTarget
                                                            ? FontWeight.w800
                                                            : FontWeight.w600,
                                                    decoration: (!wp.isOrigin &&
                                                            !wp.isDestination &&
                                                            wp.completed)
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                    color: (!wp.isOrigin &&
                                                            !wp.isDestination &&
                                                            wp.completed)
                                                        ? const Color(
                                                            0xFF64748B,
                                                          )
                                                        : const Color(
                                                            0xFF0F172A,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                              if (!wp.isOrigin &&
                                                  !wp.isDestination &&
                                                  wp.isCurrentTarget)
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                    backgroundColor:
                                                        const Color(0xFF0F766E),
                                                    foregroundColor:
                                                        Colors.white,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 9,
                                                      vertical: 4,
                                                    ),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                  ),
                                                  onPressed: () =>
                                                      _completeCurrentSequentialStop(
                                                    wp,
                                                  ),
                                                  child: Text(
                                                    widget.i18n.tr(
                                                      'Đã qua',
                                                      'Done',
                                                      '通過済',
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // 2-3 Priority-Ranked Routes
                            if (_navPlan.rankedRoutes.isNotEmpty) ...[
                              Text(
                                widget.i18n.tr(
                                  'Lộ trình Ưu tiên (Tắc đường • Ngập nước • Đường hẹp):',
                                  'Priority-Ranked Routes (Traffic • Flood • Road Width):',
                                  '優先度順ルート提案（渋滞・冠水・狭路考慮）：',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (int ri = 0;
                                  ri < _navPlan.rankedRoutes.length;
                                  ri++)
                                Builder(
                                  builder: (_) {
                                    final opt = _navPlan.rankedRoutes[ri];
                                    final selected = ri == _selectedRouteIndex;
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 7),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(13),
                                        onTap: () async {
                                          setState(
                                            () => _selectedRouteIndex = ri,
                                          );
                                          if (pins.isNotEmpty) {
                                            final check =
                                                await SmartNavigationEngine
                                                    .evaluateOffRoute(
                                              vehiclePos: LatLng(
                                                pins.first.lat,
                                                pins.first.lng,
                                              ),
                                              activeRoute: opt,
                                            );
                                            if (mounted) {
                                              setState(() => _offRoute = check);
                                            }
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? const Color(0xFFECFDF5)
                                                : Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(13),
                                            border: Border.all(
                                              color: selected
                                                  ? const Color(0xFF059669)
                                                  : const Color(0xFFE2E8F0),
                                              width: selected ? 1.6 : 1.0,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      opt.priorityTitle(lang),
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        fontSize: 12,
                                                        color: ri == 0
                                                            ? const Color(
                                                                0xFF065F46,
                                                              )
                                                            : const Color(
                                                                0xFF1E293B,
                                                              ),
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: selected
                                                          ? const Color(
                                                              0xFF059669,
                                                            )
                                                          : const Color(
                                                              0xFFF1F5F9,
                                                            ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        99,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '${opt.distanceKm.toStringAsFixed(1)} km • ~${opt.adjustedDurationMin.round()}m',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: selected
                                                            ? Colors.white
                                                            : const Color(
                                                                0xFF334155,
                                                              ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                opt.conditionSummary(lang),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: opt.isCleanOptimal
                                                      ? const Color(0xFF047857)
                                                      : const Color(0xFFB45309),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              const SizedBox(height: 4),
                            ],

                            // Field GPS, Road Hazard & Emergency Controls
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _sendGpsTelemetryPing(),
                                  icon: const Icon(
                                    Icons.my_location_rounded,
                                    size: 15,
                                  ),
                                  label: Text(
                                    widget.i18n.tr(
                                      'Tiến 1 bước (+Km)',
                                      'Step Route (+Km)',
                                      '順路進行 (+Km)',
                                    ),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFC2410C),
                                    side: const BorderSide(
                                      color: Color(0xFFFB923C),
                                    ),
                                  ),
                                  onPressed: _simulateOffRouteTurn,
                                  icon: const Icon(
                                    Icons.turn_slight_right_rounded,
                                    size: 15,
                                  ),
                                  label: Text(
                                    widget.i18n.tr(
                                      'Test lệch đường',
                                      'Test Off-Route',
                                      '逸脱テスト',
                                    ),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _openReportHazardSheet,
                                  icon: const Icon(
                                    Icons.report_problem_outlined,
                                    size: 15,
                                  ),
                                  label: Text(
                                    widget.i18n.tr(
                                      'Báo tắc / ngập',
                                      'Report Hazard',
                                      '渋滞・冠水報告',
                                    ),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                  ),
                                  onPressed: _triggerEmergencySos,
                                  icon: const Icon(
                                    Icons.sos_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    widget.i18n.tr(
                                      'Phát SOS Khẩn',
                                      'Emergency SOS',
                                      '緊急SOS発信',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAttendanceTab() {
    final onDuty = _activeShift != null;
    final checkInHm = onDuty
        ? TripScheduleSorter.fmtLocalTime(
            _activeShift!['check_in_at']?.toString(),
          )
        : '';
    final startOdo = _activeShift?['odometer_start_km'];
    final liveGpsKm =
        ((_myVehicle?['today_gps_km'] as num?)?.toDouble() ?? 0.0)
            .toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      color: Color(0xFF0F766E),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.i18n.tr(
                          'Thẻ Chấm Công Điện Tử & Đối Soát Công-tơ-mét',
                          'Digital Shift Attendance & Odometer Log',
                          '電子出退勤打刻＆メーター実績報告',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: onDuty
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: onDuty
                          ? const Color(0xFF10B981)
                          : const Color(0xFFCBD5E1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        onDuty
                            ? Icons.radio_button_checked_rounded
                            : Icons.schedule_rounded,
                        size: 16,
                        color: onDuty
                            ? const Color(0xFF059669)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          onDuty
                              ? widget.i18n.tr(
                                  'ĐANG TRỰC CA (Vào lúc $checkInHm • Odo đầu: ${startOdo ?? "-"} km • GPS ngày: $liveGpsKm km)',
                                  'ON DUTY (In at $checkInHm • Start Odo: ${startOdo ?? "-"} km • GPS today: $liveGpsKm km)',
                                  '乗務中 ($checkInHm 出勤 • 開始Odo: ${startOdo ?? "-"} km • 本日GPS: $liveGpsKm km)',
                                )
                              : widget.i18n.tr(
                                  'CHƯA VÀO CA TRỰC — Chọn xe vận hành & xác nhận Odometer thực tế để vào ca.',
                                  'OFF DUTY — Confirm shift vehicle & live odometer to clock in.',
                                  '未出勤 — 乗務車両と現在のメーター値を確認して出勤打刻してください。',
                                ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: onDuty
                                ? const Color(0xFF065F46)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AsyncInfinitePickerField(
                  api: widget.api,
                  endpoint: '/masters/vehicles',
                  label: widget.i18n.tr(
                    'Phương tiện vận hành trong ca',
                    'Shift Vehicle',
                    '乗務車両を選択',
                  ),
                  leadingIcon: Icons.directions_car_filled_rounded,
                  selectedId: _shiftVehicleId,
                  initialLabel: _shiftVehicleLabel,
                  searchHint: widget.i18n.tr(
                    'Tìm biển số xe chính hoặc xe dự phòng BU...',
                    'Search primary or backup (BU) plate...',
                    'ナンバープレート・予備車両(BU)を検索...',
                  ),
                  formatItem: _formatVehicleItem,
                  onSelected: (id, raw) {
                    _stopAutoDrive();
                    setState(() {
                      _shiftVehicleId = id;
                      _selectedRouteIndex = 0;
                      if (raw != null) {
                        _shiftVehicleLabel =
                            '${raw['plate_number']} (${raw['brand']} ${raw['model']})';
                        final curOdo =
                            (raw['current_odometer_km'] as num?)?.round() ?? 0;
                        final gpsKm =
                            ((raw['today_gps_km'] as num?)?.round() ?? 0)
                                .clamp(0, 999);
                        _odoStartCtrl.text = '$curOdo';
                        _odoEndCtrl.text = '${curOdo + gpsKm}';
                      }
                    });
                    _refreshAll();
                  },
                ),
                const SizedBox(height: 14),
                if (!onDuty) ...[
                  TextField(
                    controller: _odoStartCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: widget.i18n.tr(
                        'Số Odometer Đầu ca (Km thực tế trên đồng hồ)',
                        'Start Shift Odometer (Actual Km)',
                        '出勤時メーター値 (実測Km)',
                      ),
                      prefixIcon: const Icon(Icons.speed_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _uploadingS3Doc ? null : _pickShiftSelfieToS3,
                    icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                    label: Text(
                      _uploadedSelfieS3Url != null
                          ? widget.i18n.tr(
                              '✓ Đã đính kèm ảnh Selfie trên S3 (Đổi ảnh)',
                              '✓ Selfie Stored on S3 (Change)',
                              '✓ S3へセルフィー保存済（変更）',
                            )
                          : widget.i18n.tr(
                              '📷 Tải ảnh Selfie xác thực lên S3',
                              '📷 Upload Verification Selfie to S3',
                              '📷 出勤確認セルフィーをS3へアップロード',
                            ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _clockIn,
                    icon: const Icon(Icons.camera_front_rounded),
                    label: Text(widget.i18n.t('checkIn')),
                  ),
                ] else ...[
                  TextField(
                    controller: _odoEndCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: widget.i18n.tr(
                        'Số Odometer Cuối ca (Km chốt ca)',
                        'End Shift Odometer (Closing Km)',
                        '退勤時メーター値 (終了Km)',
                      ),
                      prefixIcon: const Icon(Icons.flag_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                    ),
                    onPressed: _clockOut,
                    icon: const Icon(Icons.task_alt_rounded),
                    label: Text(widget.i18n.t('checkOut')),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // G10: Trip Expense Submission Card (Toll VETC/ePass, Fuel, Parking, Airport Fee)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      color: Color(0xFF1D4ED8),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.i18n.tr(
                          'Kê khai Chi phí Chuyến đi (VETC • Xăng • Đỗ xe)',
                          'Submit Trip Expense (VETC Toll • Fuel • Parking)',
                          '運行立替経費の申請（VETC高速代・給油・駐車場）',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_activeTrip != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${widget.i18n.tr("Gắn với chuyến", "Linked trip", "対象運行")}: ${_activeTrip!['trip_code'] ?? ''} • ${_activeTrip!['title'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _expenseType,
                  decoration: InputDecoration(
                    labelText: widget.i18n.tr(
                      'Loại chi phí phát sinh',
                      'Expense Category',
                      '経費種別',
                    ),
                  ),
                  items: [
                    for (final code in const [
                      'TOLL_VETC',
                      'FUEL',
                      'PARKING',
                      'AIRPORT_FEE',
                    ])
                      DropdownMenuItem(
                        value: code,
                        child: Text(widget.i18n.te(code)),
                      ),
                  ],
                  onChanged: (v) =>
                      setState(() => _expenseType = v ?? 'TOLL_VETC'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _expenseAmountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: widget.i18n.tr(
                      'Số tiền thanh toán (VND)',
                      'Receipt Amount (VND)',
                      '金額 (VND)',
                    ),
                    hintText: 'VD: 35000, 100000...',
                    prefixIcon: const Icon(Icons.payments_outlined),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in const [
                      ('35k', '35000'),
                      ('50k', '50000'),
                      ('100k', '100000'),
                      ('200k', '200000'),
                      ('500k', '500000'),
                    ])
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          '${preset.$1} ₫',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => setState(
                          () => _expenseAmountCtrl.text = preset.$2,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _expenseNoteCtrl,
                  decoration: InputDecoration(
                    labelText: widget.i18n.tr(
                      'Ghi chú trạm thu phí / cây xăng',
                      'Toll station / receipt note',
                      '備考（料金所・給油所名など）',
                    ),
                    prefixIcon: const Icon(Icons.edit_note_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _uploadingS3Doc ? null : _pickExpenseReceiptToS3,
                  icon: const Icon(Icons.attach_file_rounded, size: 17),
                  label: Text(
                    _uploadedReceiptS3Url != null
                        ? '✓ S3: ${_uploadedReceiptName ?? "receipt"}'
                        : widget.i18n.tr(
                            '📎 Đính kèm Ảnh / PDF Hóa đơn lên S3',
                            '📎 Upload Receipt Photo / PDF to S3',
                            '📎 領収書画像・PDFをS3へ添付',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1D4ED8),
                  ),
                  onPressed: _submitTripExpense,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    widget.i18n.tr(
                      'Gửi Phiếu Chi phí Chờ duyệt',
                      'Submit Expense Receipt',
                      '経費領収書を申請する',
                    ),
                  ),
                ),
                if (_expenses.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ..._expenses.take(4).map((ex) {
                    final m = ex as Map<String, dynamic>;
                    final st = (m['approval_status'] ?? 'PENDING').toString();
                    final ok = st == 'APPROVED';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '🧾 ${widget.i18n.te(m['expense_type']?.toString())} • ${(m['amount_vnd'] as num).toStringAsFixed(0)} VND',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            widget.i18n.te(st),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: ok
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          widget.i18n.tr(
            'Lịch sử Bảng công & Trạng thái duyệt OT:',
            'Shift History & Overtime Approval Status:',
            '勤務履歴＆残業承認ステータス：',
          ),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 10),
        ..._attendance.map((item) {
          final a = item as Map<String, dynamic>;
          final st = a['approval_status'].toString();
          final approved = st == 'APPROVED';
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                title: Text(
                  '${a['work_date']} • ${a['working_minutes']}m (OT: ${a['ot_minutes']}m)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  [
                    'Odo: ${a['odometer_start_km'] ?? '-'} → ${a['odometer_end_km'] ?? widget.i18n.tr('Đang trực', 'On Duty', '乗務中')} km',
                    if (a['odo_driven_km'] != null && a['gps_driven_km'] != null)
                      '${a['is_km_divergent'] == true ? "⚠️" : "✓"} ΔOdo ${(a['odo_driven_km'] as num).toStringAsFixed(1)} vs GPS ${(a['gps_driven_km'] as num).toStringAsFixed(1)} km',
                  ].join(' • '),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: approved
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.i18n.te(st),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: approved
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _CockpitKpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _CockpitKpiTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.tealAccent.shade100, size: 15),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 10.5,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
