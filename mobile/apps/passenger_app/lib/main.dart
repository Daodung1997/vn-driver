import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:latlong2/latlong.dart';
import 'package:vndrivez_core/vndrivez_core.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VnDriveZCustomerApp());
}

class VnDriveZCustomerApp extends StatefulWidget {
  const VnDriveZCustomerApp({super.key});

  @override
  State<VnDriveZCustomerApp> createState() => _VnDriveZCustomerAppState();
}

class _VnDriveZCustomerAppState extends State<VnDriveZCustomerApp> {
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
          title: 'VnDriveZ Customer',
          debugShowCheckedModeBanner: false,
          theme: VnDriveZTheme.lightTheme(seedColor: VnDriveZTheme.primaryBlue),
          locale: Locale(_i18n.lang),
          supportedLocales: const [Locale('vi'), Locale('en'), Locale('ja')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MobileWebFrame(
            appBadge: 'VnDriveZ Customer • Ứng dụng Khách hàng',
            accentColor: const Color(0xFF3B82F6),
            brandVariant: VnDriveZBrandVariant.customer,
            child: child ?? const SizedBox.shrink(),
          ),
          home: _authenticated
              ? CustomerHomeShell(
                  api: _api,
                  ws: _ws,
                  i18n: _i18n,
                  onLogout: _onLogout,
                )
              : _appLockPending
                  ? BiometricAppLockScreen(
                      appTitle: 'VnDriveZ Customer',
                      brandVariant: VnDriveZBrandVariant.customer,
                      i18n: _i18n,
                      accountLabel: (_api.currentUser?['email'] ??
                              _api.currentUser?['full_name'])
                          ?.toString(),
                      onUnlock: _unlockAppWithBiometrics,
                      onLogout: _onLogout,
                    )
                  : EnterpriseLoginScreen(
                  appTitle: 'VnDriveZ Customer',
                  brandVariant: VnDriveZBrandVariant.customer,
                  appSubtitle: _i18n.tr(
                    'Đặt khung giờ xe, Giám sát GPS & Số Km ngày, Duyệt OT & Chat dịch tự động (VI/EN/JA)',
                    'Time-Slot Car Booking, Live GPS & Daily Km, 1-Tap OT Approval & Auto-Translated Chat',
                    '時間枠配車予約・リアルタイムGPS＆日次走行距離・残業承認・3言語自動翻訳チャット',
                  ),
                  appIcon: Icons.directions_car_filled_rounded,
                  api: _api,
                  i18n: _i18n,
                  demoCredentials: [
                    DemoCredential(
                      _i18n.tr(
                        'TGĐ Tanaka — 1 mình 1 xe cố định (Executive)',
                        'CEO Tanaka — 1-on-1 Dedicated Vehicle (Executive)',
                        '田中社長 — 役員専属固定車両（1対1）',
                      ),
                      'tanaka@canon-vn.com',
                    ),
                    DemoCredential(
                      _i18n.tr(
                        'NV Phương Lan — Xe chung ca 08:00–09:00',
                        'Staff Phuong Lan — Shared Car Slot 08:00–09:00',
                        'フオン・ラン社員 — 時間枠共用車 08:00–09:00',
                      ),
                      'lan.nguyen@canon-vn.com',
                    ),
                    DemoCredential(
                      _i18n.tr(
                        'NV Hải Nam — Xe chung ca 09:00–10:00',
                        'Staff Hai Nam — Shared Car Slot 09:00–10:00',
                        'ハイ・ナム社員 — 時間枠共用車 09:00–10:00',
                      ),
                      'nam.pham@canon-vn.com',
                    ),
                    DemoCredential(
                      _i18n.tr(
                        'Vũ Quốc Dũng — Công tác lẻ & Đón khách VIP',
                        'Vu Quoc Dung — Business Trip & VIP Guest Pickup',
                        'ズン部長 — 出張・VIP来賓送迎',
                      ),
                      'dung.vu@sumitomo-vn.com',
                    ),
                  ],
                  onAuthenticated: _onAuthSuccess,
                ),
        );
      },
    );
  }
}

class CustomerHomeShell extends StatefulWidget {
  final VnDriveZApiClient api;
  final RealtimeWsService ws;
  final AppI18n i18n;
  final VoidCallback onLogout;

  const CustomerHomeShell({
    super.key,
    required this.api,
    required this.ws,
    required this.i18n,
    required this.onLogout,
  });

  @override
  State<CustomerHomeShell> createState() => _CustomerHomeShellState();
}

class _CustomerHomeShellState extends State<CustomerHomeShell>
    with WidgetsBindingObserver {
  int _tabIndex = 0;
  String _scheduleFilter = 'PRIORITY'; // PRIORITY | TODAY | HISTORY
  bool _mapSheetExpanded = false;
  String? _trackedTripId;
  String? _preferredChatRoomId;
  String? _preferredChatTripId;
  Timer? _wsRefreshDebounce;
  late DateTime _sharedSlotDate;
  Map<String, dynamic>? _sharedPoolVehicle;
  List<dynamic> _myTrips = [];
  List<dynamic> _sharedBookedSlots = [];
  List<dynamic> _fleet = [];
  Map<String, dynamic>? _selectedVehicle;
  Map<String, dynamic>? _activeTrip;
  List<LatLng> _routePoints = [];
  List<RoadHazardZone> _hazardZones = [];
  MultiStopNavigationPlan _navPlan = const MultiStopNavigationPlan(
    allWaypoints: [],
    currentTargetWaypoint: null,
    completedStopsCount: 0,
    totalIntermediateStops: 0,
    rankedRoutes: [],
  );
  int _selectedRouteIndex = 0;
  List<dynamic> _dailyMetrics = [];
  List<dynamic> _alerts = [];
  List<dynamic> _pendingAttendance = [];
  int _unreadNotifCount = 0;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    _sharedSlotDate = DateTime(now.year, now.month, now.day);
    _loadEverything();
    _wsSub = widget.ws.events.listen((evt) {
      final kind = evt['event'];
      if (kind == 'VEHICLE_LOCATION_UPDATED') {
        final payload = evt['payload'] ?? evt['data'];
        if (payload is Map && mounted) {
          final vid = payload['vehicle_id']?.toString();
          if (vid == null) return;
          final lat = (payload['lat'] as num?)?.toDouble();
          final lng = (payload['lng'] as num?)?.toDouble();
          setState(() {
            _fleet = _fleet.map((item) {
              final m = Map<String, dynamic>.from(item as Map);
              if (m['id']?.toString() == vid) {
                return {
                  ...m,
                  if (lat != null) 'last_lat': lat,
                  if (lng != null) 'last_lng': lng,
                  if (payload['speed_kmh'] != null)
                    'last_speed_kmh': payload['speed_kmh'],
                  if (payload['heading'] != null)
                    'last_heading': payload['heading'],
                  if (payload['today_gps_km'] != null)
                    'today_gps_km': payload['today_gps_km'],
                };
              }
              return m;
            }).toList();
            if (_selectedVehicle != null &&
                _selectedVehicle!['id']?.toString() == vid) {
              _selectedVehicle = {
                ..._selectedVehicle!,
                if (lat != null) 'last_lat': lat,
                if (lng != null) 'last_lng': lng,
                if (payload['speed_kmh'] != null)
                  'last_speed_kmh': payload['speed_kmh'],
                if (payload['heading'] != null)
                  'last_heading': payload['heading'],
                if (payload['today_gps_km'] != null)
                  'today_gps_km': payload['today_gps_km'],
              };
              if (lat != null && lng != null) {
                _routePoints = [..._routePoints, LatLng(lat, lng)];
              }
            }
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
          _scheduleWsReload();
        }
      } else if (kind == 'DISPATCH_UPDATED' ||
          kind == 'ALERT_TRIGGERED' ||
          kind == 'WS_RECONNECTED') {
        if (kind == 'WS_RECONNECTED') {
          unawaited(_syncUnreadNotifications());
        }
        _scheduleWsReload();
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
      _scheduleWsReload();
    }
  }

  void _openNotificationCenter() {
    showNotificationInboxSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
      isDriverApp: false,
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
        } else if (cat == 'PROXIMITY' || cat == 'DRIVER_STATUS') {
          if (tid != null) {
            _trackCustomerTrip(tid, switchToMap: true);
          } else {
            setState(() => _tabIndex = 1);
          }
        } else if (cat == 'DISPATCH' || cat == 'CUSTOMER_REQUEST') {
          setState(() => _tabIndex = 0);
        } else if (cat == 'APPROVAL' || cat == 'SAFETY_ALERT') {
          setState(() => _tabIndex = 2);
        }
      },
    );
  }

  void _scheduleWsReload() {
    _wsRefreshDebounce?.cancel();
    _wsRefreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _loadEverything();
      }
    });
  }

  void _copyDriverPhone(String phone, String driverLabel) {
    Clipboard.setData(ClipboardData(text: phone));
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: VnDriveZTheme.primaryBlue,
          duration: const Duration(seconds: 3),
          content: Text(
            widget.i18n.tr(
              '📞 Đã sao chép SĐT $driverLabel: $phone',
              '📞 Copied $driverLabel phone: $phone',
              '📞 $driverLabel の電話番号をコピーしました: $phone',
            ),
          ),
        ),
      );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wsRefreshDebounce?.cancel();
    _wsSub?.cancel();
    super.dispose();
  }

  String _fmtYmd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _reloadSharedSlots({DateTime? date}) async {
    final targetDate = date ?? _sharedSlotDate;
    try {
      final qp = <String, dynamic>{'date': _fmtYmd(targetDate)};
      if (_sharedPoolVehicle != null && _sharedPoolVehicle!['id'] != null) {
        qp['vehicle_id'] = _sharedPoolVehicle!['id'].toString();
      }
      final res = await widget.api.dio.get(
        '/dispatch/shared-slots',
        queryParameters: qp,
      );
      final data = res.data['data'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        _sharedSlotDate = targetDate;
        _sharedBookedSlots = data['booked_slots'] as List<dynamic>? ?? [];
        if (data['pool_vehicle'] is Map) {
          _sharedPoolVehicle =
              Map<String, dynamic>.from(data['pool_vehicle'] as Map);
        }
      });
    } catch (_) {}
  }

  Future<void> _loadEverything() async {
    try {
      final profileFuture =
          widget.api.fetchMyProfile().catchError((_) => <String, dynamic>{});
      final qpSlots = <String, dynamic>{'date': _fmtYmd(_sharedSlotDate)};
      if (_sharedPoolVehicle != null && _sharedPoolVehicle!['id'] != null) {
        qpSlots['vehicle_id'] = _sharedPoolVehicle!['id'].toString();
      }
      final res = await Future.wait([
        widget.api.dio.get('/dispatch/calendar'),
        widget.api.dio.get('/dispatch/shared-slots', queryParameters: qpSlots),
        widget.api.dio.get('/fleet/live'),
        widget.api.dio.get('/fleet/alerts'),
        widget.api.dio.get('/attendance'),
        widget.api.dio.get('/fleet/road-hazards'),
      ]);
      await profileFuture;
      unawaited(_syncUnreadNotifications());

      final trips = res[0].data['data'] as List<dynamic>;
      final slotsData =
          res[1].data['data'] as Map<String, dynamic>? ?? const {};
      final sharedSlots = slotsData['booked_slots'] as List<dynamic>? ?? [];
      final poolCar = slotsData['pool_vehicle'] is Map
          ? Map<String, dynamic>.from(slotsData['pool_vehicle'] as Map)
          : null;
      final fleet = res[2].data['data'] as List<dynamic>;
      final alerts = res[3].data['data'] as List<dynamic>;
      final att = res[4].data['data'] as List<dynamic>;
      final hazardsRaw = res[5].data['data'] as List<dynamic>? ?? const [];
      final hazards = hazardsRaw
          .map((e) => RoadHazardZone.fromJson(e as Map<String, dynamic>))
          .toList();

      final prioritizedTrips = TripScheduleSorter.sortActivePriority(trips);
      String? nextTrackedId = _trackedTripId;
      if (nextTrackedId != null &&
          !trips.any((t) => (t as Map)['id']?.toString() == nextTrackedId)) {
        nextTrackedId = null;
      }
      nextTrackedId ??= prioritizedTrips.isNotEmpty
          ? prioritizedTrips.first['id']?.toString()
          : null;

      final dedicatedId = widget.api.currentUser?['dedicated_vehicle_id'];
      Map<String, dynamic>? targetCar;
      if (_selectedVehicle != null) {
        for (final f in fleet) {
          if ((f as Map<String, dynamic>)['id'] == _selectedVehicle!['id']) {
            targetCar = f;
            break;
          }
        }
      }
      if (targetCar == null && nextTrackedId != null) {
        for (final tr in prioritizedTrips) {
          if (tr['id']?.toString() == nextTrackedId &&
              tr['vehicle_id'] != null) {
            for (final f in fleet) {
              if ((f as Map<String, dynamic>)['id']?.toString() ==
                  tr['vehicle_id'].toString()) {
                targetCar = f;
                break;
              }
            }
            break;
          }
        }
      }
      if (targetCar == null && dedicatedId != null) {
        for (final f in fleet) {
          if ((f as Map<String, dynamic>)['id'] == dedicatedId) {
            targetCar = f;
            break;
          }
        }
      }
      targetCar ??=
          fleet.isNotEmpty ? fleet.first as Map<String, dynamic> : null;

      if (!mounted) return;
      setState(() {
        _myTrips = trips;
        _trackedTripId = nextTrackedId;
        _sharedBookedSlots = sharedSlots;
        _sharedPoolVehicle ??= poolCar;
        _fleet = fleet;
        _selectedVehicle = targetCar;
        _alerts = alerts;
        _pendingAttendance = att;
        _hazardZones = hazards;
      });

      if (nextTrackedId != null) {
        await _trackCustomerTrip(nextTrackedId);
      } else if (targetCar != null) {
        await _loadVehicleHistory(targetCar['id'].toString());
      }
    } catch (_) {}
  }

  /// Tracks a specific customer trip via `GET /api/v1/dispatch/trips/:id/tracking`,
  /// resolving live waypoints, OSRM routes, assigned vehicle telemetry, and chat room ID!
  Future<void> _trackCustomerTrip(
    String tripId, {
    bool switchToMap = false,
    bool switchToChat = false,
  }) async {
    if (switchToMap && mounted) {
      setState(() {
        _trackedTripId = tripId;
        _selectedRouteIndex = 0;
        _tabIndex = 1;
      });
    } else if (switchToChat && mounted) {
      HapticFeedback.selectionClick();
      setState(() {
        _trackedTripId = tripId;
        _preferredChatTripId = tripId;
        _tabIndex = 3;
      });
    }
    try {
      final res = await widget.api.dio.get('/dispatch/trips/$tripId/tracking');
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

      Map<String, dynamic>? car = tripVeh ?? _selectedVehicle;
      List<dynamic> metrics = _dailyMetrics;
      if (tripVeh != null && tripVeh['id'] != null) {
        try {
          final hist = await widget.api.dio.get(
            '/fleet/vehicles/${tripVeh['id']}/history',
            queryParameters: {'trip_id': tripId},
          );
          metrics =
              hist.data['data']['daily_metrics'] as List<dynamic>? ?? metrics;
        } catch (_) {}
      }

      MultiStopNavigationPlan plan = const MultiStopNavigationPlan(
        allWaypoints: [],
        currentTargetWaypoint: null,
        completedStopsCount: 0,
        totalIntermediateStops: 0,
        rankedRoutes: [],
      );

      if (trip != null) {
        if (car != null && car['last_lat'] != null && car['last_lng'] != null) {
          final cur = LatLng(
            (car['last_lat'] as num).toDouble(),
            (car['last_lng'] as num).toDouble(),
          );
          final seats = (car['seat_capacity'] as num?)?.toInt() ?? 7;
          plan = await SmartNavigationEngine.computeMultiStopNavigation(
            currentPos: cur,
            activeTrip: trip,
            hazards: _hazardZones,
            vehicleSeatCapacity: seats,
          );
        } else {
          // Even before a car is assigned, compute road route from Pickup A -> Stops -> Dropoff B!
          final wps = await SmartNavigationEngine.extractOrderedWaypoints(trip);
          if (wps.isNotEmpty) {
            plan = await SmartNavigationEngine.computeMultiStopNavigation(
              currentPos: wps.first.point,
              activeTrip: trip,
              hazards: _hazardZones,
              vehicleSeatCapacity: 7,
            );
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _trackedTripId = tripId;
        if (roomId != null && roomId.isNotEmpty) {
          _preferredChatRoomId = roomId;
        }
        if (tripVeh != null) {
          _selectedVehicle = tripVeh;
        }
        _activeTrip = trip;
        _routePoints = pts;
        _navPlan = plan;
        _selectedRouteIndex = 0;
        _dailyMetrics = metrics;
        if (switchToChat) {
          _tabIndex = 3;
        }
      });
    } catch (_) {
      if (switchToChat && mounted) {
        setState(() => _tabIndex = 3);
      }
    }
  }

  Future<void> _loadVehicleHistory(String vehicleId) async {
    try {
      final qp = _trackedTripId != null ? {'trip_id': _trackedTripId} : null;
      final res = await widget.api.dio.get(
        '/fleet/vehicles/$vehicleId/history',
        queryParameters: qp,
      );
      final pts = (res.data['data']['route_points'] as List<dynamic>)
          .map(
            (p) => LatLng(
              (p['lat'] as num).toDouble(),
              (p['lng'] as num).toDouble(),
            ),
          )
          .toList();
      final metrics = res.data['data']['daily_metrics'] as List<dynamic>;
      final trip = res.data['data']['active_trip'] as Map<String, dynamic>?;
      Map<String, dynamic>? car = _selectedVehicle;
      if (car == null || car['id'].toString() != vehicleId) {
        for (final f in _fleet) {
          if ((f as Map<String, dynamic>)['id'].toString() == vehicleId) {
            car = f;
            break;
          }
        }
      }

      MultiStopNavigationPlan plan = const MultiStopNavigationPlan(
        allWaypoints: [],
        currentTargetWaypoint: null,
        completedStopsCount: 0,
        totalIntermediateStops: 0,
        rankedRoutes: [],
      );
      if (car != null && car['last_lat'] != null && car['last_lng'] != null) {
        final cur = LatLng(
          (car['last_lat'] as num).toDouble(),
          (car['last_lng'] as num).toDouble(),
        );
        final seats = (car['seat_capacity'] as num?)?.toInt() ?? 7;
        plan = await SmartNavigationEngine.computeMultiStopNavigation(
          currentPos: cur,
          activeTrip: trip,
          hazards: _hazardZones,
          vehicleSeatCapacity: seats,
        );
      }
      if (!mounted) return;
      setState(() {
        _routePoints = pts;
        _activeTrip = trip;
        if (trip != null && trip['id'] != null) {
          _trackedTripId = trip['id'].toString();
        }
        _navPlan = plan;
        _selectedRouteIndex = _selectedRouteIndex.clamp(
          0,
          plan.rankedRoutes.isEmpty ? 0 : plan.rankedRoutes.length - 1,
        );
        _dailyMetrics = metrics;
      });
    } catch (_) {}
  }

  Future<void> _toggleParkedWatch() async {
    if (_selectedVehicle == null) return;
    final vid = _selectedVehicle!['id'].toString();
    final current = _selectedVehicle!['parked_watch_enabled'] == true;
    await widget.api.dio.post('/fleet/vehicles/$vid/parked-watch', data: {
      'enabled': !current,
    });
    await _loadEverything();
  }

  Future<void> _approveOt(String id, String decision) async {
    await widget.api.dio.post('/attendance/$id/approve', data: {
      'decision': decision,
    });
    await _loadEverything();
  }

  Future<void> _contactDispatchForBackup() async {
    if (_activeTrip == null) return;
    final tr = _activeTrip!;
    final titleText = (tr['title'] ?? tr['trip_code'] ?? 'Trip').toString();
    try {
      await widget.api.dio.post('/notifications', data: {
        'target_mode': 'MANAGERS',
        'category': 'CUSTOMER_REQUEST',
        'severity': 'WARNING',
        'title': widget.i18n.tr(
          '📞 Khách nhắc Điều phối sắp xếp Xe / Tài xế ($titleText)',
          '📞 Customer Requests Urgent Vehicle/Driver Dispatch ($titleText)',
          '📞 顧客からの配車確認・代替手配リクエスト ($titleText)',
        ),
        'body': widget.i18n.tr(
          'Khách hàng đang chờ thông tin xe/tài xế hoặc xe thay thế (BU) cho chuyến "$titleText". Vui lòng kiểm tra và gán xe trên Điều phối.',
          'Customer is awaiting vehicle/driver or BU substitute assignment for "$titleText".',
          '「$titleText」の車両・代替運転手（BU）の確定をお待ちです。',
        ),
        'trip_id': tr['id'],
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFD97706),
          content: Text(
            widget.i18n.tr(
              '✓ Đã gửi nhắc trực tiếp tới chuông Điều phối Web!',
              '✓ Sent urgent reminder directly to Dispatch Web Bell!',
              '✓ 配車センターへ直接リマインド通知を送信しました！',
            ),
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> _openMonthlyOffScheduleModal() async {
    if (_selectedVehicle == null && _fleet.isEmpty) return;
    final targetVehicle = _selectedVehicle ?? Map<String, dynamic>.from(_fleet.first as Map);
    final vid = targetVehicle['id']?.toString();
    if (vid == null) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDates = <String>{
      _fmtYmd(today.add(const Duration(days: 1))),
    };
    var viewMonth = DateTime(now.year, now.month, 1);
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final firstWeekday = viewMonth.weekday; // 1=Mon..7=Sun
          final daysInMonth = DateTime(viewMonth.year, viewMonth.month + 1, 0).day;
          final cells = <DateTime?>[
            ...List<DateTime?>.filled(firstWeekday - 1, null),
            ...List.generate(daysInMonth, (i) => DateTime(viewMonth.year, viewMonth.month, i + 1)),
          ];
          final sortedDates = selectedDates.toList()..sort();

          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              14,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.beach_access_rounded, color: Color(0xFF059669)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.i18n.tr(
                            'Báo lịch nghỉ dùng xe (Monthly Off Pool)',
                            'Monthly Off Days Schedule',
                            '月間運休日設定 (Monthly Off)',
                          ),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                      ),
                      IconButton(
                        onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Text(
                    '🚘 ${targetVehicle['plate_number'] ?? ''} • ${widget.i18n.tr("Chọn các ngày không dùng xe để Điều phối mở cho khách Spot.", "Tap off-dates to release vehicle into Monthly Off Pool.", "不使用日をタップしてスポット開放に登録します。")}',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => setModalState(() {
                          viewMonth = DateTime(viewMonth.year, viewMonth.month - 1, 1);
                        }),
                      ),
                      Text(
                        '${viewMonth.year}-${viewMonth.month.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: () => setModalState(() {
                          viewMonth = DateTime(viewMonth.year, viewMonth.month + 1, 1);
                        }),
                      ),
                    ],
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      childAspectRatio: 1.2,
                    ),
                    itemCount: cells.length,
                    itemBuilder: (_, idx) {
                      final d = cells[idx];
                      if (d == null) return const SizedBox.shrink();
                      final ymd = _fmtYmd(d);
                      final isPast = d.isBefore(today);
                      final isPicked = selectedDates.contains(ymd);
                      return InkWell(
                        onTap: isPast
                            ? null
                            : () => setModalState(() {
                                  if (isPicked) {
                                    selectedDates.remove(ymd);
                                  } else {
                                    selectedDates.add(ymd);
                                  }
                                }),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isPast
                                ? const Color(0xFFF1F5F9)
                                : isPicked
                                    ? const Color(0xFF059669)
                                    : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isPicked
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isPast
                                  ? const Color(0xFF94A3B8)
                                  : isPicked
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  if (sortedDates.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sortedDates
                          .map((ymd) => InputChip(
                                label: Text(ymd, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                onDeleted: saving
                                    ? null
                                    : () => setModalState(() => selectedDates.remove(ymd)),
                              ))
                          .toList(),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: today.add(const Duration(days: 1)),
                                  firstDate: today,
                                  lastDate: today.add(const Duration(days: 180)),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedDates.add(_fmtYmd(picked)));
                                }
                              },
                        icon: const Icon(Icons.date_range_rounded, size: 16),
                        label: Text(widget.i18n.tr('+ Chọn ngày', '+ Pick Date', '+ 日付追加')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                          onPressed: (saving || selectedDates.isEmpty)
                              ? null
                              : () async {
                                  setModalState(() => saving = true);
                                  try {
                                    for (final ymd in sortedDates) {
                                      final parts = ymd.split('-').map(int.parse).toList();
                                      final start = DateTime(parts[0], parts[1], parts[2], 7, 0);
                                      final end = DateTime(parts[0], parts[1], parts[2], 19, 0);
                                      await widget.api.dio.post('/dispatch/blocks', data: {
                                        'vehicle_id': vid,
                                        'block_type': 'CUSTOMER_NOT_USING',
                                        'start_time': start.toUtc().toIso8601String(),
                                        'end_time': end.toUtc().toIso8601String(),
                                        'title': widget.i18n.tr(
                                          'Khách báo không dùng xe ($ymd)',
                                          'Monthly Off ($ymd)',
                                          '月極運休連絡 ($ymd)',
                                        ),
                                        'note': 'SCR_CUS_005 Monthly Off Pool',
                                      });
                                    }
                                    if (!ctx.mounted) return;
                                    Navigator.of(ctx).pop();
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        behavior: SnackBarBehavior.floating,
                                        backgroundColor: const Color(0xFF059669),
                                        content: Text(
                                          widget.i18n.tr(
                                            '✓ Đã đồng bộ ${sortedDates.length} ngày nghỉ dùng xe lên Điều phối Web!',
                                            '✓ Synced ${sortedDates.length} Monthly Off date(s) to Dispatch!',
                                            '✓ ${sortedDates.length}件の運休日を配車システムへ同期しました！',
                                          ),
                                        ),
                                      ),
                                    );
                                  } catch (_) {
                                    if (ctx.mounted) setModalState(() => saving = false);
                                  }
                                },
                          icon: saving
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_rounded, size: 16),
                          label: Text(widget.i18n.tr('Lưu (${selectedDates.length})', 'Save (${selectedDates.length})', '保存 (${selectedDates.length})')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openBookingSheet({int initialHour = 9, DateTime? initialDate}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _BookSlotBottomSheet(
        api: widget.api,
        i18n: widget.i18n,
        initialVehicle: _sharedPoolVehicle ?? _selectedVehicle,
        initialDate: initialDate ?? _sharedSlotDate,
        initialHour: initialHour,
        onBooked: _loadEverything,
      ),
    );
  }

  AsyncPickerDisplay _formatVehicleOption(Map<String, dynamic> v) {
    final cat = (v['vehicle_category'] ?? 'FIXED').toString();
    final seatsTxt = widget.i18n.tr('chỗ', 'seats', '席');
    return AsyncPickerDisplay(
      title: '${v['plate_number']} (${v['seat_capacity']} $seatsTxt)',
      subtitle:
          '${v['brand']} ${v['model']} • ${v['fixed_driver_name'] ?? widget.i18n.tr('Linh hoạt', 'Flexible', 'フリー')}',
      badge: widget.i18n.te(cat),
      badgeColor: cat == 'POOL'
          ? const Color(0xFF7C3AED)
          : cat == 'BACKUP'
              ? const Color(0xFFD97706)
              : const Color(0xFF1D4ED8),
    );
  }

  Future<void> _openMyProfileSheet() async {
    await showUserProfileEditorSheet(
      context: context,
      api: widget.api,
      i18n: widget.i18n,
      accentColor: VnDriveZTheme.primaryBlue,
      onProfileUpdated: () {
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.api.currentUser;
    final fullName = user?['full_name']?.toString() ?? 'Customer';
    final userPhone = user?['phone']?.toString().trim() ?? '';
    final avatarUrl = user?['avatar_url']?.toString();
    final tier = user?['customer_tier']?.toString() ?? 'PASSENGER';

    return Scaffold(
      floatingActionButton: _tabIndex == 0
          ? SizedBox(
              height: 38,
              child: FloatingActionButton.extended(
                elevation: 2,
                extendedPadding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor: VnDriveZTheme.primaryBlue,
                foregroundColor: Colors.white,
                onPressed: () => _openBookingSheet(),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                label: Text(
                  widget.i18n.t('bookSlot'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          : null,
      body: Column(
        children: [
          // Balanced Executive Royal-Blue Header
          Container(
            padding: EdgeInsets.fromLTRB(
              14,
              MediaQuery.of(context).padding.top + 6,
              10,
              7,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
            ),
            child: Row(
              children: [
                const VnDriveZBrandLogo(
                  variant: VnDriveZBrandVariant.customer,
                  size: 30,
                  showShadow: false,
                ),
                const SizedBox(width: 7),
                UserHeaderAvatar(
                  api: widget.api,
                  fullName: fullName,
                  avatarUrl: avatarUrl,
                  radius: 15,
                  badgeColor: VnDriveZTheme.primaryBlue,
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
                                color: const Color(0xFFFBBF24)
                                    .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: const Color(0xFFFDE68A)
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Text(
                                'CUSTOMER',
                                style: TextStyle(
                                  color: Color(0xFFFEF08A),
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1.5),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                widget.i18n.te(tier),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (userPhone.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  userPhone,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFBFDBFE),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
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
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: const EdgeInsets.all(3),
                  tooltip: widget.i18n.tr(
                    'Cập nhật thông tin cá nhân & Avatar',
                    'Edit Profile & Avatar',
                    'プロフィール・アバター編集',
                  ),
                  onPressed: _openMyProfileSheet,
                  icon: const Icon(
                    Icons.manage_accounts_rounded,
                    color: Colors.white,
                    size: 17.5,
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
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: const EdgeInsets.all(3),
                  onPressed: widget.onLogout,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Colors.white,
                    size: 17.5,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildBookingAndSharedTimelineTab(tier),
                _buildLiveMapAndDailyKmTab(),
                _buildAlertsAndApprovalTab(),
                MultilingualChatView(
                  api: widget.api,
                  ws: widget.ws,
                  i18n: widget.i18n,
                  preferredRoomId: _preferredChatRoomId,
                  preferredTripId: _preferredChatTripId,
                  quickPhrases: [
                    widget.i18n.tr(
                      '5 phút nữa tôi xuống nhé.',
                      'I will come down in 5 minutes.',
                      'ありがとう、あと5分で降ります。',
                    ),
                    widget.i18n.tr(
                      'Tôi đang ra xe ngay bây giờ.',
                      'Heading out to the car right now.',
                      '今すぐ車へ向かいます。',
                    ),
                    widget.i18n.tr(
                      'Hôm nay vui lòng đợi tôi ở bãi đỗ xe nhé.',
                      'Please wait for me at the parking lot today.',
                      '本日は駐車場でお待ちください。',
                    ),
                    widget.i18n.tr(
                      'Cảm ơn bác tài nhiều nhé!',
                      'Thank you very much, driver!',
                      '運転手さん、いつもありがとうございます！',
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
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined, size: 20),
            selectedIcon: const Icon(Icons.calendar_month_rounded, size: 20),
            label: widget.i18n.t('schedule'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.location_on_outlined, size: 20),
            selectedIcon: const Icon(Icons.location_on_rounded, size: 20),
            label: widget.i18n.t('liveMap'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.notifications_active_outlined, size: 20),
            selectedIcon:
                const Icon(Icons.notifications_active_rounded, size: 20),
            label: widget.i18n.t('alerts'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.translate_rounded, size: 20),
            selectedIcon: const Icon(Icons.chat_rounded, size: 20),
            label: widget.i18n.t('chat'),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic>? _occupyingSlotForHour(int hour) {
    final slotStart = DateTime(
      _sharedSlotDate.year,
      _sharedSlotDate.month,
      _sharedSlotDate.day,
      hour,
      0,
    );
    final slotEnd = slotStart.add(const Duration(hours: 1));
    for (final s in _sharedBookedSlots) {
      final m = s as Map<String, dynamic>;
      if (m['status'] == 'CANCELLED' || m['status'] == 'NOT_EXECUTED') continue;
      final st = TripScheduleSorter.parseLocal(m['scheduled_start']);
      final et = TripScheduleSorter.parseLocal(m['scheduled_end']);
      if (st.isBefore(slotEnd) && et.isAfter(slotStart)) return m;
    }
    return null;
  }

  bool _isHourOccupied(int hour) => _occupyingSlotForHour(hour) != null;

  int? _findNextFreeHour(int fromHour) {
    for (int h = fromHour + 1; h <= 17; h++) {
      if (!_isHourOccupied(h)) return h;
    }
    for (int h = 7; h < fromHour; h++) {
      if (!_isHourOccupied(h)) return h;
    }
    return null;
  }

  void _onTapOccupiedSharedSlot(int hour) {
    HapticFeedback.selectionClick();
    final occ = _occupyingSlotForHour(hour);
    final who = (occ?['passenger_name'] ??
            occ?['title'] ??
            widget.i18n.tr('đồng nghiệp', 'colleague', '他社員'))
        .toString();
    final occupiedLabel =
        '${hour.toString().padLeft(2, '0')}h–${(hour + 1).toString().padLeft(2, '0')}h';
    final nextFree = _findNextFreeHour(hour);
    if (nextFree != null) {
      final nextLabel =
          '${nextFree.toString().padLeft(2, '0')}h–${(nextFree + 1).toString().padLeft(2, '0')}h';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF5B21B6),
            duration: const Duration(seconds: 4),
            content: Text(
              widget.i18n.tr(
                '🔒 Khung $occupiedLabel đã đặt ($who) — Đã gợi ý sẵn khung trống kế tiếp $nextLabel!',
                '🔒 Slot $occupiedLabel booked ($who) — Pre-selected next free slot $nextLabel!',
                '🔒 $occupiedLabel は予約済（$who）— 次の空き枠 $nextLabel を自動選択しました！',
              ),
            ),
          ),
        );
      _openBookingSheet(initialHour: nextFree, initialDate: _sharedSlotDate);
    } else {
      final nextDay = _sharedSlotDate.add(const Duration(days: 1));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF5B21B6),
            content: Text(
              widget.i18n.tr(
                '🔒 Khung giờ ngày này đã kín — Đã chuyển gợi ý sang 08h–09h ngày kế tiếp!',
                '🔒 All slots full on this date — Pre-selected 08h–09h next day!',
                '🔒 この日の枠は満枠です — 翌日の 08h–09h を提案しました！',
              ),
            ),
          ),
        );
      _openBookingSheet(initialHour: 8, initialDate: nextDay);
    }
  }

  Future<void> _deleteMyScheduledTrip(Map<String, dynamic> trip) async {
    try {
      await widget.api.dio.delete('/dispatch/trips/${trip['id']}');
      await _loadEverything();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF0F172A),
          content: Text(
            widget.i18n.tr(
              '✓ Đã xóa lịch đặt xe "${trip['title']}"!',
              '✓ Deleted booking "${trip['title']}"!',
              '✓ 予約「${trip['title']}」を削除しました！',
            ),
          ),
        ),
      );
    } catch (_) {}
  }

  Widget _buildCustFilterChip({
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
            color: active ? VnDriveZTheme.primaryBlue : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  active ? VnDriveZTheme.primaryBlue : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: active ? Colors.white : VnDriveZTheme.primaryBlue,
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

  Widget _buildBookingAndSharedTimelineTab(String tier) {
    final hours = List.generate(10, (i) => i + 7); // 07:00 .. 16:00
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final isSlotToday = _fmtYmd(_sharedSlotDate) == _fmtYmd(today);
    final isSlotTomorrow = _fmtYmd(_sharedSlotDate) == _fmtYmd(tomorrow);

    return RefreshIndicator(
      onRefresh: _loadEverything,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 68),
        children: [
          // Compact Single-Row Shared-Pool Time-Slot Strip (Leaves maximum space for Trips!)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.view_timeline_rounded,
                      color: Color(0xFF7C3AED),
                      size: 15,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _sharedPoolVehicle != null
                            ? '${widget.i18n.t('sharedPoolSlots')} • 🚘 ${_sharedPoolVehicle!['plate_number'] ?? ''}'
                            : widget.i18n.t('sharedPoolSlots'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF4C1D95),
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () => _reloadSharedSlots(date: today),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: isSlotToday
                              ? const Color(0xFF7C3AED)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: const Color(0xFFC4B5FD)),
                        ),
                        child: Text(
                          widget.i18n.tr('Hôm nay', 'Today', '本日'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isSlotToday
                                ? Colors.white
                                : const Color(0xFF5B21B6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () => _reloadSharedSlots(date: tomorrow),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: isSlotTomorrow
                              ? const Color(0xFF7C3AED)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: const Color(0xFFC4B5FD)),
                        ),
                        child: Text(
                          widget.i18n.tr('Mai', 'Tmrw', '明日'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isSlotTomorrow
                                ? Colors.white
                                : const Color(0xFF5B21B6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _sharedSlotDate,
                          firstDate: today,
                          lastDate: today.add(const Duration(days: 180)),
                        );
                        if (picked != null) {
                          _reloadSharedSlots(date: picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: const Color(0xFFC4B5FD)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              size: 11.5,
                              color: Color(0xFF6D28D9),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${_sharedSlotDate.day.toString().padLeft(2, '0')}/${_sharedSlotDate.month.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF4C1D95),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 27,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: hours.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 5),
                    itemBuilder: (_, idx) {
                      final h = hours[idx];
                      final occupied = _isHourOccupied(h);
                      final slotLabel =
                          '${h.toString().padLeft(2, '0')}h–${(h + 1).toString().padLeft(2, '0')}h';
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: occupied
                            ? () => _onTapOccupiedSharedSlot(h)
                            : () => _openBookingSheet(
                                  initialHour: h,
                                  initialDate: _sharedSlotDate,
                                ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: occupied
                                ? const Color(0xFFDDD6FE)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: occupied
                                  ? const Color(0xFFC4B5FD)
                                  : const Color(0xFF10B981),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                occupied
                                    ? Icons.lock_clock_rounded
                                    : Icons.add_circle_rounded,
                                size: 11.5,
                                color: occupied
                                    ? const Color(0xFF6D28D9)
                                    : const Color(0xFF059669),
                              ),
                              const SizedBox(width: 3.5),
                              Text(
                                slotLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: occupied
                                      ? const Color(0xFF5B21B6)
                                      : const Color(0xFF065F46),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          if (tier == 'EXECUTIVE_DEDICATED') ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 32,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _openMonthlyOffScheduleModal,
                icon: const Icon(Icons.beach_access_rounded, size: 15),
                label: Text(
                  widget.i18n.tr(
                    'Báo lịch nghỉ dùng xe (Monthly Off)',
                    'Schedule Off Days (Monthly Off Pool)',
                    '月間運休日を設定 (Monthly Off)',
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],

          const SizedBox(height: 8),
          Text(
            widget.i18n.tr(
              'Lịch trình xe của bạn:',
              'Your Trip Schedule:',
              '配車予定一覧：',
            ),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Builder(
            builder: (_) {
              final priorityList =
                  TripScheduleSorter.sortActivePriority(_myTrips);
              final todayList =
                  TripScheduleSorter.filterTodayPriority(_myTrips);
              final historyList = TripScheduleSorter.sortHistory(_myTrips);
              final shownTrips = switch (_scheduleFilter) {
                'TODAY' => todayList,
                'HISTORY' => historyList,
                _ => priorityList,
              };

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _buildCustFilterChip(
                        id: 'PRIORITY',
                        label: widget.i18n.tr(
                          'Ưu tiên & Mới',
                          'Priority & New',
                          '優先・新着',
                        ),
                        count: priorityList.length,
                        icon: Icons.bolt_rounded,
                      ),
                      const SizedBox(width: 6),
                      _buildCustFilterChip(
                        id: 'TODAY',
                        label: widget.i18n.tr('Hôm nay', 'Today', '本日'),
                        count: todayList.length,
                        icon: Icons.today_rounded,
                      ),
                      const SizedBox(width: 6),
                      _buildCustFilterChip(
                        id: 'HISTORY',
                        label: widget.i18n.tr('Lịch sử', 'History', '履歴'),
                        count: historyList.length,
                        icon: Icons.history_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (shownTrips.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 28,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.event_available_rounded,
                            size: 36,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.i18n.tr(
                              'Chưa có chuyến xe nào trong mục này.',
                              'No trips in this filter view yet.',
                              'この区分に該当する配車予定はありません。',
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...shownTrips.map((m) {
                      final tripId = m['id']?.toString() ?? '';
                      final dateStr =
                          TripScheduleSorter.fmtLocalDate(m['scheduled_start']);
                      final st =
                          TripScheduleSorter.fmtLocalTime(m['scheduled_start']);
                      final et =
                          TripScheduleSorter.fmtLocalTime(m['scheduled_end']);
                      final status = (m['status'] ?? 'SCHEDULED').toString();
                      final isToday = TripScheduleSorter.isTripToday(m);
                      final isNew = TripScheduleSorter.isNewlyCreated(m);
                      final isRunning =
                          TripScheduleSorter.isInProgressStatus(status);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: isRunning
                                  ? const Color(0xFF059669)
                                  : isToday
                                      ? VnDriveZTheme.primaryBlue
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
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: VnDriveZTheme.primaryBlue,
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
                                          vertical: 3,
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
                                            '✨ MỚI ĐẶT',
                                            '✨ NEW',
                                            '✨ 新着予約',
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
                                        color: const Color(0xFFDBEAFE),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '$dateStr • $st → $et',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      widget.i18n.te(status),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF059669),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  m['title'].toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Builder(
                                  builder: (_) {
                                    final drvName = (m['driver_name'] ??
                                            widget.i18n.tr(
                                              'Đang phân công',
                                              'Assigning Driver',
                                              '運転手手配中',
                                            ))
                                        .toString();
                                    final drvPhone = (m['driver_phone'] ?? '')
                                        .toString()
                                        .trim();
                                    return Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '🚘 ${m['vehicle_plate'] ?? widget.i18n.tr('Đang xếp xe', 'Assigning Car', '車両手配中')} • 👨‍✈️ $drvName',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF334155),
                                          ),
                                        ),
                                        if (drvPhone.isNotEmpty)
                                          InkWell(
                                            borderRadius:
                                                BorderRadius.circular(99),
                                            onTap: () => _copyDriverPhone(
                                              drvPhone,
                                              drvName,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEFF6FF),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFBFDBFE),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.phone_in_talk_rounded,
                                                    size: 11,
                                                    color: Color(0xFF1D4ED8),
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    drvPhone,
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: Color(0xFF1E40AF),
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
                                const SizedBox(height: 3),
                                Text(
                                  '📍 A: ${m['pickup_address']}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                                if (m['itinerary_stops'] is List &&
                                    (m['itinerary_stops'] as List).isNotEmpty)
                                  for (int si = 0;
                                      si <
                                          (m['itinerary_stops'] as List).length;
                                      si++)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          top: 2, left: 8),
                                      child: Builder(
                                        builder: (_) {
                                          final s = Map<String, dynamic>.from(
                                              (m['itinerary_stops'] as List)[si]
                                                  as Map);
                                          final done = s['completed'] == true;
                                          return Text(
                                            '${done ? "✓" : "•"} ${widget.i18n.tr("Chặng", "Stop", "経由")} #${s['seq'] ?? (si + 1)}: ${s['location'] ?? s['address'] ?? ''}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: done
                                                  ? const Color(0xFF0D9488)
                                                  : const Color(0xFFB45309),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    '🏁 B: ${m['dropoff_address']}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (status == 'SCHEDULED')
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFFDC2626),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        onPressed: () =>
                                            _deleteMyScheduledTrip(m),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 15,
                                        ),
                                        label: Text(
                                          widget.i18n.tr(
                                            'Xóa lịch',
                                            'Delete',
                                            '予約削除',
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () => _trackCustomerTrip(
                                        tripId,
                                        switchToChat: true,
                                      ),
                                      icon: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 14,
                                      ),
                                      label: Text(
                                        widget.i18n.t('chat'),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () => _trackCustomerTrip(
                                        tripId,
                                        switchToMap: true,
                                      ),
                                      icon: const Icon(
                                        Icons.map_rounded,
                                        size: 15,
                                      ),
                                      label: Text(
                                        widget.i18n.tr(
                                          'Theo dõi Bản đồ',
                                          'Track Map',
                                          '地図追跡',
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
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMapAndDailyKmTab() {
    final pins = _fleet
        .where((f) => f['last_lat'] != null && f['last_lng'] != null)
        .map(
          (f) => FleetVehiclePin(
            id: f['id'].toString(),
            plateNumber: f['plate_number'].toString(),
            category: f['vehicle_category'].toString(),
            lat: (f['last_lat'] as num).toDouble(),
            lng: (f['last_lng'] as num).toDouble(),
            speedKmh: ((f['last_speed_kmh'] as num?) ?? 0).toDouble(),
            heading: (f['last_heading'] as num?)?.toDouble() ?? 0.0,
            todayKm: ((f['today_gps_km'] as num?) ?? 0).toDouble(),
            parkedWatchEnabled: f['parked_watch_enabled'] == true,
            driverName: f['fixed_driver_name']?.toString(),
          ),
        )
        .toList();

    final v = _selectedVehicle;
    final activeTrips = TripScheduleSorter.sortActivePriority(_myTrips);
    final curTripId = _activeTrip?['id']?.toString();
    final curStatus = (_activeTrip?['status'] ?? '').toString();
    final activeRoute = _navPlan.rankedRoutes.isNotEmpty
        ? _navPlan.rankedRoutes[_selectedRouteIndex.clamp(
            0,
            _navPlan.rankedRoutes.length - 1,
          )]
        : null;
    final targetWp = _navPlan.currentTargetWaypoint;
    final intermediateStops = _navPlan.allWaypoints
        .where((w) => !w.isOrigin && !w.isDestination)
        .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.of(context).size.height;
        final collapsedHeight =
            96.0.clamp(92.0, (maxH * 0.40).clamp(92.0, 138.0));
        final expandedHeight = (maxH * 0.58).clamp(220.0, 460.0);
        final sheetHeight =
            _mapSheetExpanded ? expandedHeight : collapsedHeight;
        final topInset = activeTrips.isNotEmpty ? 80.0 : 48.0;

        return Stack(
          children: [
            // 1. Full-Screen Interactive Customer Trip & Fleet Map Canvas
            Positioned.fill(
              child: FleetMapView(
                borderless: true,
                showStatusPill: false,
                topOverlayInset: topInset,
                bottomOverlayInset: sheetHeight + 12,
                vehicles: pins,
                selectedVehicleId: v?['id']?.toString(),
                routePolyline: _routePoints,
                rankedRoutes: _navPlan.rankedRoutes,
                selectedRouteIndex: _selectedRouteIndex,
                onSelectRouteIndex: (idx) =>
                    setState(() => _selectedRouteIndex = idx),
                waypoints: _navPlan.allWaypoints,
                hazardZones: _hazardZones,
                initialCenter: v != null && v['last_lat'] != null
                    ? LatLng(
                        (v['last_lat'] as num).toDouble(),
                        (v['last_lng'] as num).toDouble(),
                      )
                    : (_navPlan.allWaypoints.isNotEmpty
                        ? _navPlan.allWaypoints.first.point
                        : const LatLng(21.0285, 105.8542)),
                onSelectVehicle: (pin) {
                  Map<String, dynamic>? found;
                  for (final e in _fleet) {
                    if ((e as Map)['id']?.toString() == pin.id) {
                      found = Map<String, dynamic>.from(e);
                      break;
                    }
                  }
                  if (found != null) {
                    setState(() {
                      _selectedVehicle = found;
                      _trackedTripId = null;
                      _selectedRouteIndex = 0;
                    });
                    _loadVehicleHistory(pin.id);
                  }
                },
              ),
            ),

            // 2. Compact Top Floating My Trips Switcher + Live ETA & Itinerary Status HUD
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
                          final isSelected =
                              tid == (_trackedTripId ?? curTripId);
                          final st = (tr['status'] ?? 'SCHEDULED').toString();
                          final isRunning =
                              TripScheduleSorter.isInProgressStatus(st);
                          final startHm = TripScheduleSorter.fmtLocalTime(
                            tr['scheduled_start']?.toString(),
                          );
                          final label =
                              (tr['trip_code'] ?? tr['title'] ?? 'Trip')
                                  .toString();
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(99),
                              onTap: () => _trackCustomerTrip(tid),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? VnDriveZTheme.primaryBlue
                                      : Colors.white.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: isSelected
                                        ? VnDriveZTheme.primaryBlue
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      gradient: _activeTrip != null
                          ? const LinearGradient(
                              colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: _activeTrip == null
                          ? Colors.white.withValues(alpha: 0.94)
                          : null,
                      borderRadius: BorderRadius.circular(12),
                      border: _activeTrip == null
                          ? Border.all(color: const Color(0xFFE2E8F0))
                          : null,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1E0F172A),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: _activeTrip != null
                        ? Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.route_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_activeTrip!['title'] ?? _activeTrip!['trip_code']} • ${widget.i18n.te(curStatus)}',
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
                                      targetWp != null
                                          ? '${widget.i18n.tr("Kế tiếp", "Next", "次")} [${targetWp.badge}]: ${targetWp.label}'
                                          : '🏁 ${_activeTrip!['dropoff_address'] ?? ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.88),
                                        fontSize: 10,
                                        height: 1.15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (activeRoute != null) ...[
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
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                        fontSize: 9.5,
                                        height: 1.15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          )
                        : Row(
                            children: [
                              const Icon(
                                Icons.my_location_rounded,
                                size: 15,
                                color: Color(0xFF1D4ED8),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  widget.i18n.tr(
                                    'Đang giám sát GPS trực tuyến xe doanh nghiệp.',
                                    'Monitoring live GPS for assigned corporate fleet.',
                                    '契約車両のリアルタイムGPSを監視中。',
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

                  // SCR_CUS_005: Substitute / BU Driver Notice or Contact Dispatch Urgent Reminder
                  if (_activeTrip != null &&
                      (_activeTrip!['is_backup_vehicle'] == true ||
                          _activeTrip!['is_backup_driver'] == true)) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF6EE7B7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.swap_horiz_rounded, size: 15, color: Color(0xFF047857)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.i18n.tr(
                                '🔄 Đã đổi xe/tài xế thay thế (BU): ${_activeTrip!['vehicle_plate'] ?? '—'} • ${_activeTrip!['driver_name'] ?? '—'}',
                                '🔄 Substitute BU assigned: ${_activeTrip!['vehicle_plate'] ?? '—'} • ${_activeTrip!['driver_name'] ?? '—'}',
                                '🔄 代替車両・運転手（BU）手配済：${_activeTrip!['vehicle_plate'] ?? '—'} • ${_activeTrip!['driver_name'] ?? '—'}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (_activeTrip != null &&
                      (_activeTrip!['vehicle_id'] == null ||
                          _activeTrip!['driver_id'] == null ||
                          _activeTrip!['dispatch_color_status'] == 'ALERT_RED')) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDBA74)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, size: 15, color: Color(0xFFD97706)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.i18n.tr(
                                'Điều phối đang sắp xếp xe / tài xế thay thế',
                                'Dispatch is arranging your vehicle / substitute driver',
                                '代替車両・運転手を手配中です',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF9A3412)),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: _contactDispatchForBackup,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEA580C),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                widget.i18n.tr('📞 Nhắc Điều phối', '📞 Contact Dispatch', '📞 配車へ連絡'),
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // 3. Collapsible Grab / Google-Maps Style Customer Bottom Sheet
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
                    // Handle + Live Chauffeur & Vehicle Header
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
                                        v != null
                                            ? '🚘 ${v['plate_number']} • ${v['brand']} ${v['model']}'
                                            : (_activeTrip?['vehicle_plate'] !=
                                                    null
                                                ? '🚘 ${_activeTrip!['vehicle_plate']}'
                                                : widget.i18n.tr(
                                                    'Đang chờ điều phối xếp xe',
                                                    'Awaiting vehicle assignment',
                                                    '配車車両の手配待ち',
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
                                        v != null
                                            ? '👨‍✈️ ${_activeTrip?['driver_name'] ?? v['fixed_driver_name'] ?? widget.i18n.tr("Linh hoạt", "Flexible", "フリー")} • ${v['last_speed_kmh'] ?? 0} km/h • ${((v['today_gps_km'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(1)} km ${widget.i18n.tr("hôm nay", "today", "本日")}'
                                            : widget.i18n.tr(
                                                'Lộ trình A → Điểm dừng → B trên bản đồ',
                                                'Planned route A → Stops → B on map',
                                                '予定ルート（A → 経由地 → B）を表示中',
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

                    // Quick 1-Tap Customer Actions Row
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: VnDriveZTheme.primaryBlue,
                                minimumSize: const Size(0, 31),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              onPressed: () {
                                if (curTripId != null) {
                                  _trackCustomerTrip(
                                    curTripId,
                                    switchToChat: true,
                                  );
                                } else {
                                  setState(() => _tabIndex = 3);
                                }
                              },
                              icon: const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 14,
                              ),
                              label: Text(
                                widget.i18n.tr(
                                  'Chat Tài xế',
                                  'Chat Driver',
                                  '運転手チャット',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                          if (v != null) ...[
                            const SizedBox(width: 5),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor:
                                      v['parked_watch_enabled'] == true
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF0F172A),
                                  side: BorderSide(
                                    color: v['parked_watch_enabled'] == true
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFFCBD5E1),
                                  ),
                                  minimumSize: const Size(0, 31),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                  ),
                                ),
                                onPressed: _toggleParkedWatch,
                                icon: Icon(
                                  v['parked_watch_enabled'] == true
                                      ? Icons.shield_rounded
                                      : Icons.lock_clock_rounded,
                                  size: 14,
                                ),
                                label: Text(
                                  v['parked_watch_enabled'] == true
                                      ? widget.i18n.tr(
                                          'Đang canh xe',
                                          'Guard ON',
                                          '監視中',
                                        )
                                      : widget.i18n.tr(
                                          'Giám sát đỗ',
                                          'Parked Guard',
                                          '駐車監視',
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 5),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              side: const BorderSide(color: Color(0xFF10B981)),
                              minimumSize: const Size(0, 31),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                            ),
                            onPressed: _openMonthlyOffScheduleModal,
                            icon: const Icon(Icons.beach_access_rounded, size: 14),
                            label: Text(
                              widget.i18n.tr('Báo nghỉ xe', 'Off Days', '運休'),
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 5),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: VnDriveZTheme.primaryBlue,
                              side: const BorderSide(
                                color: VnDriveZTheme.primaryBlue,
                              ),
                              minimumSize: const Size(0, 31),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => _openBookingSheet(),
                            icon: const Icon(
                              Icons.add_location_alt_outlined,
                              size: 14,
                            ),
                            label: Text(
                              widget.i18n.tr('Đặt xe', 'Book', '予約'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Expanded Detail Sheet: Vehicle Picker, Sequential Stops, Priority Routes & Daily Km Reconciliation
                    if (_mapSheetExpanded)
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                          children: [
                            if (_fleet.length > 1) ...[
                              AsyncInfinitePickerField(
                                api: widget.api,
                                endpoint: '/masters/vehicles',
                                label: widget.i18n.tr(
                                  'Chuyển xe theo dõi GPS & Số Km',
                                  'Switch Tracked Vehicle',
                                  '追跡車両を切り替え',
                                ),
                                leadingIcon: Icons.directions_car_rounded,
                                selectedId: v?['id']?.toString(),
                                initialLabel: v != null
                                    ? '${v['plate_number']} (${v['brand']} ${v['model']})'
                                    : null,
                                searchHint: widget.i18n.tr(
                                  'Tìm biển số, Camry, Carnival...',
                                  'Search plate, Camry, Carnival...',
                                  'ナンバー、車種で検索...',
                                ),
                                formatItem: _formatVehicleOption,
                                onSelected: (id, raw) {
                                  if (id == null) return;
                                  Map<String, dynamic>? found;
                                  for (final e in _fleet) {
                                    if ((e as Map)['id']?.toString() == id) {
                                      found = Map<String, dynamic>.from(e);
                                      break;
                                    }
                                  }
                                  setState(() {
                                    _selectedVehicle = found ?? raw;
                                    _trackedTripId = null;
                                    _selectedRouteIndex = 0;
                                  });
                                  _loadVehicleHistory(id);
                                },
                              ),
                              const SizedBox(height: 10),
                            ],

                            if (_activeTrip != null &&
                                _navPlan.allWaypoints.isNotEmpty) ...[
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
                                    Text(
                                      '🧭 ${_activeTrip!['title']} (${_navPlan.completedStopsCount}/${intermediateStops.length} ${widget.i18n.tr("chặng dừng", "stops", "経由地")})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    for (final wp in _navPlan.allWaypoints)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 5),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 21,
                                              height: 21,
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
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                wp.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: wp.isCurrentTarget
                                                      ? FontWeight.w800
                                                      : FontWeight.w600,
                                                  color: (!wp.isOrigin &&
                                                          !wp.isDestination &&
                                                          wp.completed)
                                                      ? const Color(0xFF64748B)
                                                      : const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (_navPlan.rankedRoutes.isNotEmpty) ...[
                                      const Divider(height: 16),
                                      Text(
                                        widget.i18n.tr(
                                          'Lộ trình tối ưu theo ưu tiên (Tắc đường • Ngập nước • Đường hẹp):',
                                          'Priority-Ranked Optimal Routes:',
                                          '最適ルート候補（渋滞・冠水・狭路考慮）：',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      for (int ri = 0;
                                          ri < _navPlan.rankedRoutes.length;
                                          ri++)
                                        Builder(
                                          builder: (_) {
                                            final opt =
                                                _navPlan.rankedRoutes[ri];
                                            final sel =
                                                ri == _selectedRouteIndex;
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 6,
                                              ),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                                onTap: () => setState(
                                                  () =>
                                                      _selectedRouteIndex = ri,
                                                ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.all(9),
                                                  decoration: BoxDecoration(
                                                    color: sel
                                                        ? const Color(
                                                            0xFFEFF6FF,
                                                          )
                                                        : Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      11,
                                                    ),
                                                    border: Border.all(
                                                      color: sel
                                                          ? const Color(
                                                              0xFF2563EB,
                                                            )
                                                          : const Color(
                                                              0xFFE2E8F0,
                                                            ),
                                                    ),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .spaceBetween,
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              opt.priorityTitle(
                                                                widget
                                                                    .i18n.lang,
                                                              ),
                                                              style:
                                                                  const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                fontSize: 11.5,
                                                              ),
                                                            ),
                                                          ),
                                                          Text(
                                                            '${opt.distanceKm.toStringAsFixed(1)} km • ~${opt.adjustedDurationMin.round()}p',
                                                            style:
                                                                const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              fontSize: 11,
                                                              color: Color(
                                                                0xFF1D4ED8,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        opt.conditionSummary(
                                                          widget.i18n.lang,
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              opt.isCleanOptimal
                                                                  ? const Color(
                                                                      0xFF059669,
                                                                    )
                                                                  : const Color(
                                                                      0xFFB45309,
                                                                    ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // Daily GPS Km & Odometer Reconciliation Card
                            if (v != null)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        Column(
                                          children: [
                                            Text(
                                              widget.i18n.t('todayKm'),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${((v['today_gps_km'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(1)} km',
                                              style: const TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF059669),
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          width: 1,
                                          height: 32,
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                        Column(
                                          children: [
                                            Text(
                                              widget.i18n.tr(
                                                'Tổng Công-tơ-mét',
                                                'Total Odometer',
                                                '総走行距離メーター',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${((v['current_odometer_km'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(0)} km',
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (_dailyMetrics.isNotEmpty) ...[
                                      const Divider(height: 20),
                                      Text(
                                        widget.i18n.tr(
                                          'Đối soát Km theo ngày (GPS vs Odometer):',
                                          'Daily Driven Km Reconciliation (GPS vs Odo):',
                                          '日次走行距離照合（GPS vs メーター）：',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ..._dailyMetrics.take(5).map((dm) {
                                        final m = dm as Map<String, dynamic>;
                                        final gpsKm =
                                            (m['gps_driven_km'] as num)
                                                .toDouble();
                                        final odoKm =
                                            (m['odometer_driven_km'] as num)
                                                .toDouble();
                                        final ratio =
                                            (gpsKm / 120.0).clamp(0.06, 1.0);
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 7),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    m['metric_date'].toString(),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 11.5,
                                                    ),
                                                  ),
                                                  Text(
                                                    'GPS: ${gpsKm.toStringAsFixed(1)} km • Odo: ${odoKm.toStringAsFixed(1)} km (${m['total_trips']})',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Color(0xFF475569),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                                child: LinearProgressIndicator(
                                                  value: ratio,
                                                  minHeight: 5,
                                                  backgroundColor:
                                                      const Color(0xFFF1F5F9),
                                                  color:
                                                      const Color(0xFF059669),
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

  Widget _buildAlertsAndApprovalTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          widget.i18n.tr(
            'Duyệt Giờ làm & Tăng ca (OT) 1 Chạm:',
            '1-Tap Shift & Overtime (OT) Approval:',
            '勤務・残業（OT）ワンタップ承認：',
          ),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 10),
        ..._pendingAttendance.take(4).map((item) {
          final a = item as Map<String, dynamic>;
          final isPending = a['approval_status'] == 'PENDING';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '👨‍✈️ ${a['driver_name']} (${a['vehicle_plate'] ?? ''}) — ${a['work_date']}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.i18n.tr('Tổng làm', 'Total Shift', '総勤務')}: ${a['working_minutes']}m • OT: ${a['ot_minutes']}m',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                      ),
                    ),
                    if (a['odo_driven_km'] != null ||
                        a['gps_driven_km'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Builder(
                          builder: (_) {
                            final odoKm =
                                ((a['odo_driven_km'] as num?)?.toDouble() ??
                                        0.0)
                                    .toStringAsFixed(1);
                            final gpsKm =
                                ((a['gps_driven_km'] as num?)?.toDouble() ??
                                        0.0)
                                    .toStringAsFixed(1);
                            final divPct =
                                ((a['km_divergence_pct'] as num?)?.toDouble() ??
                                        0.0)
                                    .toStringAsFixed(1);
                            final divergent = a['is_km_divergent'] == true;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: divergent
                                    ? const Color(0xFFFEF2F2)
                                    : const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: divergent
                                      ? const Color(0xFFFECACA)
                                      : const Color(0xFFA7F3D0),
                                ),
                              ),
                              child: Text(
                                divergent
                                    ? widget.i18n.tr(
                                        '⚠️ Đối soát Km: ODO $odoKm km vs GPS $gpsKm km (Lệch $divPct% > 8%)',
                                        '⚠️ Dual-Km: ODO $odoKm km vs GPS $gpsKm km (Drift $divPct% > 8%)',
                                        '⚠️ 距離照合: ODO $odoKm km vs GPS $gpsKm km (乖離 $divPct% > 8%)',
                                      )
                                    : widget.i18n.tr(
                                        '✓ Đối soát Km khớp chuẩn: ODO $odoKm km • GPS $gpsKm km (±$divPct%)',
                                        '✓ Dual-Km Verified: ODO $odoKm km • GPS $gpsKm km (±$divPct%)',
                                        '✓ 距離照合一致: ODO $odoKm km • GPS $gpsKm km (±$divPct%)',
                                      ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: divergent
                                      ? const Color(0xFFB91C1C)
                                      : const Color(0xFF047857),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (a['adjustment_reason'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '📝 ${a['adjustment_reason']}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    if (isPending) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                minimumSize: const Size.fromHeight(42),
                              ),
                              onPressed: () =>
                                  _approveOt(a['id'].toString(), 'APPROVED'),
                              child: Text(widget.i18n.t('approve')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(42),
                              ),
                              onPressed: () =>
                                  _approveOt(a['id'].toString(), 'REJECTED'),
                              child: Text(widget.i18n.t('reject')),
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
        }),
        const SizedBox(height: 16),
        Text(
          widget.i18n.tr(
            'Cảnh báo An ninh & Lộ trình (Alerts):',
            'Security & Route Alerts:',
            'セキュリティ＆運行アラート：',
          ),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 10),
        ..._alerts.map((al) {
          final m = al as Map<String, dynamic>;
          final critical = m['severity'] == 'CRITICAL';
          final title = widget.i18n.lang == 'ja'
              ? m['title_ja']
              : widget.i18n.lang == 'en'
                  ? m['title_en']
                  : m['title_vi'];
          final body = widget.i18n.lang == 'ja'
              ? m['message_ja']
              : widget.i18n.lang == 'en'
                  ? m['message_en']
                  : m['message_vi'];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              color: critical ? const Color(0xFFFEF2F2) : Colors.white,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: critical
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFFEF3C7),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: critical
                        ? const Color(0xFFDC2626)
                        : const Color(0xFFD97706),
                  ),
                ),
                title: Text(
                  title.toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  body.toString(),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _BookSlotBottomSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final AppI18n i18n;
  final Map<String, dynamic>? initialVehicle;
  final DateTime? initialDate;
  final int initialHour;
  final VoidCallback onBooked;

  const _BookSlotBottomSheet({
    required this.api,
    required this.i18n,
    required this.initialVehicle,
    this.initialDate,
    required this.initialHour,
    required this.onBooked,
  });

  @override
  State<_BookSlotBottomSheet> createState() => _BookSlotBottomSheetState();
}

class _BookSlotBottomSheetState extends State<_BookSlotBottomSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _pickupCtrl;
  late final TextEditingController _dropoffCtrl;
  double? _pickupLat;
  double? _pickupLng;
  double? _dropoffLat;
  double? _dropoffLng;
  final List<Map<String, dynamic>> _intermediateStops = [];
  String _category = 'SHARED_POOL';
  String _recurrence = 'NONE';
  late DateTime _bookingDate;
  late int _startHour;
  int _durationHours = 1;
  String? _selectedVehicleId;
  String? _selectedVehicleLabel;
  bool _submitting = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    final baseDate = widget.initialDate ?? DateTime.now();
    _bookingDate = DateTime(baseDate.year, baseDate.month, baseDate.day);
    _startHour = widget.initialHour.clamp(6, 19);

    final user = widget.api.currentUser;
    final defPickup =
        (user?['default_pickup_address']?.toString() ?? '').trim();
    final defDropoff =
        (user?['default_dropoff_address']?.toString() ?? '').trim();
    final tier = (user?['customer_tier']?.toString() ?? '').trim();
    if (tier == 'EXECUTIVE_DEDICATED') {
      _category = 'EXECUTIVE_DEDICATED';
    }

    _titleCtrl = TextEditingController();
    _pickupCtrl = TextEditingController(text: defPickup);
    _dropoffCtrl = TextEditingController(text: defDropoff);

    if (widget.initialVehicle != null) {
      _selectedVehicleId = widget.initialVehicle!['id'].toString();
      _selectedVehicleLabel =
          '${widget.initialVehicle!['plate_number']} (${widget.initialVehicle!['brand']} ${widget.initialVehicle!['model']})';
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPointOnMap({
    required String headerTitle,
    LatLng? currentPoint,
    required void Function(LatLng pt, String address) onPicked,
  }) async {
    final result = await showModalBottomSheet<({LatLng point, String address})>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _MapCoordinatePickerSheet(
        i18n: widget.i18n,
        title: headerTitle,
        initialCoordinate: currentPoint,
        fallbackCenter: widget.initialVehicle?['last_lat'] != null
            ? LatLng(
                (widget.initialVehicle!['last_lat'] as num).toDouble(),
                (widget.initialVehicle!['last_lng'] as num).toDouble(),
              )
            : const LatLng(21.0285, 105.8542),
      ),
    );
    if (result != null && mounted) {
      onPicked(result.point, result.address);
    }
  }

  Future<void> _submit() async {
    final pickupTxt = _pickupCtrl.text.trim();
    final dropoffTxt = _dropoffCtrl.text.trim();
    if (pickupTxt.isEmpty || dropoffTxt.isEmpty) {
      setState(
        () => _err = widget.i18n.tr(
          'Vui lòng nhập hoặc chạm chọn trên Bản đồ Điểm đón (A) và Điểm đến (B)!',
          'Please enter or pick on Map both Pickup (A) and Dropoff (B)!',
          '乗車地 (A) と降車地 (B) を入力するか地図上で選択してください！',
        ),
      );
      return;
    }

    setState(() {
      _err = null;
      _submitting = true;
    });
    final start = DateTime(
      _bookingDate.year,
      _bookingDate.month,
      _bookingDate.day,
      _startHour,
      0,
    );
    final end = start.add(Duration(hours: _durationHours));
    final hStr = _startHour.toString().padLeft(2, '0');
    final eStr =
        ((_startHour + _durationHours) % 24).toString().padLeft(2, '0');
    final autoTitle = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : '[$hStr:00-$eStr:00] ${pickupTxt.split('(').first.trim()} → ${dropoffTxt.split('(').first.trim()}';

    try {
      await widget.api.dio.post('/dispatch/trips', data: {
        'vehicle_id': _selectedVehicleId,
        'trip_category': _category,
        'title': autoTitle,
        'scheduled_start': start.toUtc().toIso8601String(),
        'scheduled_end': end.toUtc().toIso8601String(),
        'pickup_address': pickupTxt,
        'pickup_lat': _pickupLat,
        'pickup_lng': _pickupLng,
        'dropoff_address': dropoffTxt,
        'dropoff_lat': _dropoffLat,
        'dropoff_lng': _dropoffLng,
        'itinerary_stops': [
          for (int i = 0; i < _intermediateStops.length; i++)
            {
              'seq': i + 1,
              'location': _intermediateStops[i]['location'],
              'address': _intermediateStops[i]['address'],
              'lat': _intermediateStops[i]['lat'],
              'lng': _intermediateStops[i]['lng'],
              'completed': false,
            },
        ],
        'recurrence': _recurrence == 'NONE'
            ? null
            : {'frequency': _recurrence, 'skip_holidays': true},
      });
      widget.onBooked();
      if (mounted) Navigator.of(context).pop();
    } on DioException catch (de) {
      String? backendMsg;
      final data = de.response?.data;
      if (data is Map) {
        final errObj = data['error'];
        if (errObj is Map) {
          final i18nMap = errObj['i18n'];
          if (i18nMap is Map && i18nMap[widget.i18n.lang] != null) {
            backendMsg = i18nMap[widget.i18n.lang].toString();
          } else if (errObj['message'] != null) {
            backendMsg = errObj['message'].toString();
          }
        }
      }
      setState(
        () => _err = backendMsg ??
            widget.i18n.tr(
              'Khung giờ này đã có người đặt hoặc trùng lịch!',
              'This time-slot is already occupied or conflicts with another schedule!',
              'この時間枠は既に予約済みまたはスケジュールが重複しています！',
            ),
      );
    } catch (_) {
      setState(
        () => _err = widget.i18n.tr(
          'Khung giờ này đã có người đặt hoặc trùng lịch!',
          'This time-slot is already occupied or conflicts with another schedule!',
          'この時間枠は既に予約済みまたはスケジュールが重複しています！',
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _locTitle(Map<String, dynamic> loc) {
    if (widget.i18n.lang == 'ja') {
      return (loc['name_ja'] ?? loc['name_vi'] ?? '').toString();
    }
    if (widget.i18n.lang == 'en') {
      return (loc['name_en'] ?? loc['name_vi'] ?? '').toString();
    }
    return (loc['name_vi'] ?? '').toString();
  }

  AsyncPickerDisplay _fmtVehicle(Map<String, dynamic> v) => AsyncPickerDisplay(
        title:
            '${v['plate_number']} (${v['seat_capacity']} ${widget.i18n.tr('chỗ', 'seats', '席')})',
        subtitle: '${v['brand']} ${v['model']} • ${v['branch_code']}',
        badge: widget.i18n.te(v['vehicle_category']?.toString()),
      );

  AsyncPickerDisplay _fmtLocation(Map<String, dynamic> loc) =>
      AsyncPickerDisplay(
        title: _locTitle(loc),
        subtitle: loc['address']?.toString(),
        badge: loc['location_type']?.toString(),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Text(
              widget.i18n.tr(
                'Đặt Khung Giờ Xe (Chọn địa điểm hoặc Ghim trên Bản đồ)',
                'Book Vehicle Time-Slot (Directory or Map Pin Picker)',
                '配車時間枠予約（登録地点または地図ピン選択）',
              ),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            if (_err != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _err!,
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

            AsyncInfinitePickerField(
              api: widget.api,
              endpoint: '/masters/vehicles',
              label: widget.i18n.tr(
                'Chọn Xe',
                'Select Vehicle',
                '車両を選択',
              ),
              leadingIcon: Icons.directions_car_filled_rounded,
              selectedId: _selectedVehicleId,
              initialLabel: _selectedVehicleLabel,
              formatItem: _fmtVehicle,
              onSelected: (id, raw) {
                setState(() {
                  _selectedVehicleId = id;
                  if (raw != null) {
                    _selectedVehicleLabel =
                        '${raw['plate_number']} (${raw['brand']} ${raw['model']})';
                  }
                });
              },
            ),
            const SizedBox(height: 10),

            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: InputDecoration(
                labelText: widget.i18n.tr(
                  'Phân nhóm đặt xe',
                  'Booking Category',
                  '配車利用区分',
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 'SHARED_POOL',
                  child: Text(
                    widget.i18n.tr(
                      'Xe dùng chung theo khung giờ (8-9h, 9-10h...)',
                      'Sequential Time-Slot Pool (8-9h, 9-10h...)',
                      '時間枠共用車（8-9時・9-10時…）',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'EXECUTIVE_DEDICATED',
                  child: Text(
                    widget.i18n.tr(
                      'Giám đốc 1-1 cố định',
                      'Executive 1-on-1 Dedicated',
                      '役員専属（1対1）',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'INTERNAL_STAFF',
                  child: Text(
                    widget.i18n.tr(
                      'Nhân viên công tác lẻ',
                      'Staff Business Trip',
                      '社員業務移動',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'EXTERNAL_GUEST',
                  child: Text(
                    widget.i18n.tr(
                      'Đặt xe đón Khách ngoài / VIP',
                      'External VIP / Guest Pickup',
                      '来賓・VIP送迎',
                    ),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _category = v ?? 'SHARED_POOL'),
            ),
            const SizedBox(height: 10),

            // Google Calendar-Style Quick Date + Start Hour + Duration Chips
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '📅 ${_bookingDate.year}-${_bookingDate.month.toString().padLeft(2, '0')}-${_bookingDate.day.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              widget.i18n.tr('Hôm nay', 'Today', '今日'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () {
                              final n = DateTime.now();
                              setState(() => _bookingDate =
                                  DateTime(n.year, n.month, n.day));
                            },
                          ),
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              widget.i18n.tr('Ngày mai', 'Tomorrow', '明日'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () {
                              final tmr =
                                  DateTime.now().add(const Duration(days: 1));
                              setState(() => _bookingDate =
                                  DateTime(tmr.year, tmr.month, tmr.day));
                            },
                          ),
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(
                              Icons.calendar_month_rounded,
                              size: 14,
                            ),
                            label: Text(
                              widget.i18n.tr('Chọn ngày', 'Pick', '日付選択'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _bookingDate,
                                firstDate: DateTime.now()
                                    .subtract(const Duration(days: 1)),
                                lastDate: DateTime.now()
                                    .add(const Duration(days: 180)),
                              );
                              if (picked != null) {
                                setState(() => _bookingDate = picked);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _startHour,
                          decoration: InputDecoration(
                            labelText: widget.i18n.tr(
                              'Giờ xuất phát',
                              'Start Hour',
                              '出発時刻',
                            ),
                          ),
                          items: List.generate(14, (i) => i + 6)
                              .map(
                                (h) => DropdownMenuItem(
                                  value: h,
                                  child: Text(
                                    '${h.toString().padLeft(2, '0')}:00',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (h) => setState(() => _startHour = h ?? 9),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _durationHours,
                          decoration: InputDecoration(
                            labelText: widget.i18n.tr(
                              'Thời lượng',
                              'Duration',
                              '利用時間',
                            ),
                          ),
                          items: [1, 2, 4, 9]
                              .map(
                                (dh) => DropdownMenuItem(
                                  value: dh,
                                  child: Text(
                                    dh == 9
                                        ? widget.i18n.tr(
                                            'Cả ngày (9h)',
                                            'Full Day (9h)',
                                            '終日 (9h)',
                                          )
                                        : '$dh ${widget.i18n.tr('giờ', 'hr', '時間')}',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (dh) =>
                              setState(() => _durationHours = dh ?? 1),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: widget.i18n.tr(
                  'Mục đích chuyến đi (Bỏ trống sẽ tự tạo theo Điểm đón → Điểm đến)',
                  'Trip Purpose (Leave empty to auto-fill from A → B)',
                  '運行目的（空欄の場合は乗車地→降車地から自動生成）',
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tpl in [
                  widget.i18n.tr(
                    'Công tác gặp đối tác',
                    'Client Business Meeting',
                    '取引先訪問',
                  ),
                  widget.i18n.tr(
                    'Di chuyển Nhà máy / KCN',
                    'Factory / Industrial Park',
                    '工場・工業団地移動',
                  ),
                  widget.i18n.tr(
                    'Đón / Tiễn Sân bay Nội Bài',
                    'Noi Bai Airport Transfer',
                    'ノイバイ空港送迎',
                  ),
                  widget.i18n.tr(
                    'Đón khách VIP đối tác',
                    'VIP Guest Pickup',
                    'VIP来賓送迎',
                  ),
                ])
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      tpl,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => setState(() => _titleCtrl.text = tpl),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Pickup (A): Directory Picker + Map Coordinate Picker + Address Input
            Row(
              children: [
                Expanded(
                  child: AsyncInfinitePickerField(
                    api: widget.api,
                    endpoint: '/masters/locations',
                    label: widget.i18n.tr(
                      'Danh bạ Điểm đón (A)',
                      'Pickup Directory (A)',
                      '登録乗車地 (A)',
                    ),
                    leadingIcon: Icons.my_location_rounded,
                    formatItem: _fmtLocation,
                    onSelected: (_, raw) {
                      if (raw != null) {
                        setState(() {
                          _pickupCtrl.text =
                              '${_locTitle(raw)} (${raw['address']})';
                          _pickupLat = (raw['lat'] as num?)?.toDouble();
                          _pickupLng = (raw['lng'] as num?)?.toDouble();
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1D4ED8),
                    side: const BorderSide(color: Color(0xFF93C5FD)),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => _pickPointOnMap(
                    headerTitle: widget.i18n.tr(
                      'Chạm Bản đồ chọn Điểm đón (A)',
                      'Tap Map to Pick Pickup (A)',
                      '地図をタップして乗車地 (A) を選択',
                    ),
                    currentPoint: _pickupLat != null && _pickupLng != null
                        ? LatLng(_pickupLat!, _pickupLng!)
                        : null,
                    onPicked: (pt, addr) {
                      setState(() {
                        _pickupLat = pt.latitude;
                        _pickupLng = pt.longitude;
                        _pickupCtrl.text = addr;
                      });
                    },
                  ),
                  icon: const Icon(Icons.map_outlined, size: 17),
                  label: Text(
                    widget.i18n.tr('Bản đồ', 'Map', '地図'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pickupCtrl,
              onChanged: (_) {
                _pickupLat = null;
                _pickupLng = null;
              },
              decoration: InputDecoration(
                labelText: widget.i18n.tr(
                  'Địa chỉ đón cụ thể (A)',
                  'Pickup Address (A)',
                  '乗車地住所 (A)',
                ),
                hintText: widget.i18n.tr(
                  'Nhập địa chỉ, chọn danh bạ hoặc chạm Bản đồ...',
                  'Type address, pick from directory or tap Map...',
                  '住所を入力、登録地点または地図から選択...',
                ),
                suffixIcon: _pickupLat != null
                    ? const Tooltip(
                        message: 'GPS Verified',
                        child: Icon(
                          Icons.gps_fixed_rounded,
                          size: 17,
                          color: Color(0xFF059669),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),

            // Sequential Intermediate Stops Picker (1 -> 2 -> 3...) with Map Pin option!
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          widget.i18n.tr(
                            'Điểm dừng trung gian lần lượt (Tùy chọn):',
                            'Sequential Intermediate Stops (Optional):',
                            '順次訪問する経由地（任意）：',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _pickPointOnMap(
                          headerTitle: widget.i18n.tr(
                            'Chạm Bản đồ thêm Điểm dừng trung gian',
                            'Tap Map to Add Intermediate Stop',
                            '地図をタップして経由地を追加',
                          ),
                          onPicked: (pt, addr) {
                            setState(() {
                              _intermediateStops.add({
                                'location': addr,
                                'address': addr,
                                'lat': pt.latitude,
                                'lng': pt.longitude,
                              });
                            });
                          },
                        ),
                        icon: const Icon(
                          Icons.add_location_alt_outlined,
                          size: 15,
                        ),
                        label: Text(
                          widget.i18n.tr(
                            '+ Ghim trên Bản đồ',
                            '+ Pin on Map',
                            '+ 地図から追加',
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (int si = 0; si < _intermediateStops.length; si++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 10,
                              backgroundColor: const Color(0xFFD97706),
                              child: Text(
                                '${si + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _intermediateStops[si]['location'].toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (si > 0)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                iconSize: 17,
                                onPressed: () {
                                  setState(() {
                                    final item =
                                        _intermediateStops.removeAt(si);
                                    _intermediateStops.insert(si - 1, item);
                                  });
                                },
                                icon: const Icon(Icons.arrow_upward_rounded),
                              ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 17,
                              color: const Color(0xFFDC2626),
                              onPressed: () {
                                setState(() => _intermediateStops.removeAt(si));
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  AsyncInfinitePickerField(
                    api: widget.api,
                    endpoint: '/masters/locations',
                    label: widget.i18n.tr(
                      '+ Thêm điểm dừng từ Danh bạ',
                      '+ Add Sequential Stop from Directory',
                      '+ 登録地点から経由地を追加',
                    ),
                    leadingIcon: Icons.add_location_alt_rounded,
                    formatItem: _fmtLocation,
                    onSelected: (_, raw) {
                      if (raw != null) {
                        setState(() {
                          _intermediateStops.add({
                            'location': _locTitle(raw),
                            'address': raw['address']?.toString() ?? '',
                            'lat': (raw['lat'] as num?)?.toDouble(),
                            'lng': (raw['lng'] as num?)?.toDouble(),
                          });
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Dropoff (B): Directory Picker + Map Coordinate Picker + Address Input
            Row(
              children: [
                Expanded(
                  child: AsyncInfinitePickerField(
                    api: widget.api,
                    endpoint: '/masters/locations',
                    label: widget.i18n.tr(
                      'Danh bạ Điểm đến (B)',
                      'Dropoff Directory (B)',
                      '登録降車地 (B)',
                    ),
                    leadingIcon: Icons.place_rounded,
                    formatItem: _fmtLocation,
                    onSelected: (_, raw) {
                      if (raw != null) {
                        setState(() {
                          _dropoffCtrl.text =
                              '${_locTitle(raw)} (${raw['address']})';
                          _dropoffLat = (raw['lat'] as num?)?.toDouble();
                          _dropoffLng = (raw['lng'] as num?)?.toDouble();
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF059669),
                    side: const BorderSide(color: Color(0xFF6EE7B7)),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: () => _pickPointOnMap(
                    headerTitle: widget.i18n.tr(
                      'Chạm Bản đồ chọn Điểm đến (B)',
                      'Tap Map to Pick Dropoff (B)',
                      '地図をタップして降車地 (B) を選択',
                    ),
                    currentPoint: _dropoffLat != null && _dropoffLng != null
                        ? LatLng(_dropoffLat!, _dropoffLng!)
                        : null,
                    onPicked: (pt, addr) {
                      setState(() {
                        _dropoffLat = pt.latitude;
                        _dropoffLng = pt.longitude;
                        _dropoffCtrl.text = addr;
                      });
                    },
                  ),
                  icon: const Icon(Icons.map_outlined, size: 17),
                  label: Text(
                    widget.i18n.tr('Bản đồ', 'Map', '地図'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _dropoffCtrl,
              onChanged: (_) {
                _dropoffLat = null;
                _dropoffLng = null;
              },
              decoration: InputDecoration(
                labelText: widget.i18n.tr(
                  'Địa chỉ đến cuối cùng (B)',
                  'Final Dropoff Address (B)',
                  '最終降車地住所 (B)',
                ),
                hintText: widget.i18n.tr(
                  'Nhập địa chỉ đến, chọn danh bạ hoặc chạm Bản đồ...',
                  'Type destination, pick from directory or tap Map...',
                  '目的地を入力、登録地点または地図から選択...',
                ),
                suffixIcon: _dropoffLat != null
                    ? const Tooltip(
                        message: 'GPS Verified',
                        child: Icon(
                          Icons.gps_fixed_rounded,
                          size: 17,
                          color: Color(0xFF059669),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),

            DropdownButtonFormField<String>(
              initialValue: _recurrence,
              decoration: InputDecoration(
                labelText: widget.i18n.tr(
                  'Lặp lại lịch tự động',
                  'Recurring Schedule',
                  '繰り返しスケジュール設定',
                ),
              ),
              items: [
                DropdownMenuItem(
                  value: 'NONE',
                  child:
                      Text(widget.i18n.tr('Không lặp', 'One-time', '繰り返しなし')),
                ),
                DropdownMenuItem(
                  value: 'DAILY',
                  child: Text(widget.i18n.tr('Hàng ngày', 'Daily', '毎日')),
                ),
                DropdownMenuItem(
                  value: 'WEEKDAYS',
                  child: Text(
                    widget.i18n.tr(
                      'Thứ 2 – Thứ 6 (Tự động bỏ qua ngày lễ)',
                      'Mon – Fri (Auto-skip corporate holidays)',
                      '月〜金（祝日を自動スキップ）',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'MON_SAT',
                  child: Text(
                    widget.i18n.tr(
                      'Thứ 2 – Thứ 7',
                      'Mon – Sat',
                      '毎週 月〜土',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: 'WEEKLY',
                  child: Text(
                    widget.i18n.tr(
                      'Hàng tuần cùng thứ',
                      'Weekly on same day',
                      '毎週同じ曜日',
                    ),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _recurrence = v ?? 'NONE'),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                widget.i18n.tr(
                  'Xác nhận Đặt lịch xe',
                  'Confirm Vehicle Booking',
                  '配車予約を確定する',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive Grab/Google-Maps style Tap-on-Map Coordinate & Reverse-Geocoded Address Picker!
class _MapCoordinatePickerSheet extends StatefulWidget {
  final AppI18n i18n;
  final String title;
  final LatLng? initialCoordinate;
  final LatLng fallbackCenter;

  const _MapCoordinatePickerSheet({
    required this.i18n,
    required this.title,
    this.initialCoordinate,
    required this.fallbackCenter,
  });

  @override
  State<_MapCoordinatePickerSheet> createState() =>
      _MapCoordinatePickerSheetState();
}

class _MapCoordinatePickerSheetState extends State<_MapCoordinatePickerSheet> {
  LatLng? _picked;
  String _resolvedAddress = '';
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCoordinate != null) {
      _onTapMap(widget.initialCoordinate!);
    }
  }

  Future<void> _onTapMap(LatLng pt) async {
    setState(() {
      _picked = pt;
      _resolving = true;
      _resolvedAddress =
          '${pt.latitude.toStringAsFixed(5)}, ${pt.longitude.toStringAsFixed(5)}';
    });
    final addr = await SmartNavigationEngine.reverseGeocodeVietnam(pt);
    if (!mounted) return;
    setState(() {
      _resolving = false;
      if (addr.trim().isNotEmpty) {
        _resolvedAddress = addr.trim();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    return SizedBox(
      height: (screenH * 0.82).clamp(360.0, 740.0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.pin_drop_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: FleetMapView(
              borderless: true,
              showStatusPill: false,
              topOverlayInset: 14,
              bottomOverlayInset: 18,
              vehicles: const [],
              initialCenter: widget.initialCoordinate ?? widget.fallbackCenter,
              initialZoom: 14.0,
              pickedCoordinate: _picked,
              onTapPickCoordinate: _onTapMap,
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Color(0x180F172A),
                  blurRadius: 12,
                  offset: Offset(0, -3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (_resolving)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else
                      Icon(
                        _picked != null
                            ? Icons.check_circle_rounded
                            : Icons.touch_app_rounded,
                        size: 17,
                        color: _picked != null
                            ? const Color(0xFF059669)
                            : const Color(0xFF64748B),
                      ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _picked != null
                            ? _resolvedAddress
                            : widget.i18n.tr(
                                'Chạm vào bất kỳ vị trí nào trên bản đồ để ghim tọa độ chính xác...',
                                'Tap anywhere on the map to pin exact GPS coordinates...',
                                '地図上の任意の場所をタップして正確な位置を指定してください...',
                              ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _picked != null
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: _picked != null
                              ? const Color(0xFF0F172A)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _picked == null || _resolving
                      ? null
                      : () => Navigator.of(context).pop((
                            point: _picked!,
                            address: _resolvedAddress,
                          )),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    widget.i18n.tr(
                      'Sử dụng vị trí đã ghim này',
                      'Use This Pinned Location',
                      'このピン留め地点を使用する',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
