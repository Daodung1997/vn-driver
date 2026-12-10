import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_api_config.dart';
import 'platform_file_picker.dart';

class VnDriveZApiClient {
  final Dio dio;
  final FlutterSecureStorage storage;
  final Map<String, String> _memFallback = {};
  late String serverOrigin;
  late String baseUrl;
  late String wsUrl;
  String currentLang;
  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshingFuture;
  Map<String, dynamic>? currentUser;

  /// Fired whenever a silent 401 refresh succeeds so WebSocket can reconnect with the new JWT.
  VoidCallback? onTokenRefreshed;

  /// Fired when `/auth/refresh` returns 401/403 (refresh token expired/revoked) so UI can return to Login.
  VoidCallback? onSessionExpired;

  VnDriveZApiClient({
    String? baseUrl,
    String? wsUrl,
    this.currentLang = 'vi',
  })  : dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        )),
        storage = const FlutterSecureStorage() {
    if (baseUrl != null && baseUrl.isNotEmpty) {
      final stripped = baseUrl.replaceAll(RegExp(r'/api/v1/?$'), '');
      _applyServerOrigin(stripped, customBaseUrl: baseUrl, customWsUrl: wsUrl);
    } else {
      // Match web-admin runtimeConfig: always use the deployed Render API by default
      // across iOS, Android, and Web (unless overridden via --dart-define).
      _applyServerOrigin(
        AppApiConfig.serverOrigin,
        customBaseUrl: AppApiConfig.apiBase,
        customWsUrl: wsUrl ?? AppApiConfig.wsUrl,
      );
    }

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['Accept-Language'] = currentLang;
          if (_accessToken != null && _accessToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_accessToken';
          }
          return handler.next(options);
        },
        onError: (err, handler) async {
          final status = err.response?.statusCode;
          final path = err.requestOptions.path;
          final alreadyRetried = err.requestOptions.extra['__retried'] == true;
          final isAuthEndpoint = path.contains('/auth/login') ||
              path.contains('/auth/register') ||
              path.contains('/auth/refresh') ||
              path.contains('/auth/logout') ||
              path.contains('/auth/biometric/');

          if (status == 401 && !alreadyRetried && !isAuthEndpoint) {
            final ok = await refreshAccessToken();
            if (ok && _accessToken != null) {
              final opts = err.requestOptions;
              opts.extra['__retried'] = true;
              opts.headers['Authorization'] = 'Bearer $_accessToken';
              try {
                final retryRes = await dio.fetch(opts);
                return handler.resolve(retryRes);
              } catch (retryErr) {
                if (retryErr is DioException) {
                  return handler.next(retryErr);
                }
              }
            }
          }
          return handler.next(err);
        },
      ),
    );
  }

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  void _applyServerOrigin(
    String rawOrigin, {
    String? customBaseUrl,
    String? customWsUrl,
  }) {
    String clean = rawOrigin.trim();
    if (clean.isEmpty) clean = AppApiConfig.defaultServerOrigin;
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      clean = 'https://$clean';
    }
    clean = clean
        .replaceAll(RegExp(r'/api/v1/?$'), '')
        .replaceAll(RegExp(r'/+$'), '');
    serverOrigin = clean;
    baseUrl = customBaseUrl ?? '$clean/api/v1';
    final wsSchemeOrigin = clean.startsWith('https://')
        ? clean.replaceFirst('https://', 'wss://')
        : clean.replaceFirst('http://', 'ws://');
    wsUrl = customWsUrl ?? '$wsSchemeOrigin/ws';
    dio.options.baseUrl = baseUrl;
  }

  static bool _isLegacyLocalOrigin(String raw) {
    final lower = raw.trim().toLowerCase();
    return lower.contains('127.0.0.1') ||
        lower.contains('localhost') ||
        lower.contains('10.0.2.2') ||
        lower.contains('192.168.') ||
        lower.contains(':8088');
  }

  Future<void> setServerOrigin(String rawOrigin) async {
    _applyServerOrigin(rawOrigin);
    await _safeWrite('vndz_server_origin', serverOrigin);
  }

  Future<void> loadSavedServerOrigin() async {
    final saved = await _safeRead('vndz_server_origin');
    if (saved != null && saved.trim().isNotEmpty) {
      if (_isLegacyLocalOrigin(saved)) {
        await _safeDelete('vndz_server_origin');
        return;
      }
      _applyServerOrigin(saved);
    }
  }

  Future<bool> checkServerHealth() async {
    try {
      final res = await dio.get(
        '/health',
        options: Options(
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Resolves relative `/api/v1/storage/files/...` S3 URLs against the active `serverOrigin`
  /// so images & documents render seamlessly across Web, Physical Wi-Fi Phones, Emulator, and Cloud.
  String resolveMediaUrl(String? rawUrl, {bool download = false}) {
    if (rawUrl == null) return '';
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    String full;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      full = trimmed;
    } else if (trimmed.startsWith('/api/v1/')) {
      full = '$serverOrigin$trimmed';
    } else if (trimmed.startsWith('/')) {
      full = '$baseUrl$trimmed';
    } else {
      return '';
    }
    if (download) {
      return full.contains('?') ? '$full&download=true' : '$full?download=true';
    }
    return full;
  }

  static DioMediaType _inferMediaType(String filename, String? rawMime) {
    if (rawMime != null && rawMime.trim().contains('/')) {
      try {
        return DioMediaType.parse(rawMime.trim());
      } catch (_) {}
    }
    final ext = filename.split('.').last.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => DioMediaType('image', 'jpeg'),
      'png' => DioMediaType('image', 'png'),
      'webp' => DioMediaType('image', 'webp'),
      'gif' => DioMediaType('image', 'gif'),
      'svg' => DioMediaType('image', 'svg+xml'),
      'heic' => DioMediaType('image', 'heic'),
      'pdf' => DioMediaType('application', 'pdf'),
      'csv' => DioMediaType('text', 'csv'),
      'txt' => DioMediaType('text', 'plain'),
      'zip' => DioMediaType('application', 'zip'),
      _ => DioMediaType('application', 'octet-stream'),
    };
  }

  /// Uploads raw file/image bytes directly to S3 via `POST /api/v1/storage/upload`.
  Future<Map<String, dynamic>> uploadBytesToS3({
    required Uint8List bytes,
    required String filename,
    String? mimeType,
    String category = 'GENERAL',
    String? entityType,
    String? entityId,
  }) async {
    final safeName = filename.trim().isNotEmpty ? filename.trim() : 'upload.png';
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: safeName,
        contentType: _inferMediaType(safeName, mimeType),
      ),
      'category': category,
      if (entityType != null && entityType.isNotEmpty) 'entity_type': entityType,
      if (entityId != null && entityId.isNotEmpty) 'entity_id': entityId,
    });
    final res = await dio.post(
      '/storage/upload',
      data: formData,
      options: Options(
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    return Map<String, dynamic>.from(res.data['data'] as Map);
  }

  /// Opens native/web File Picker (Image or Any Document) and uploads directly to S3.
  Future<Map<String, dynamic>?> pickAndUploadToS3({
    bool imagesOnly = false,
    String category = 'GENERAL',
    String? entityType,
    String? entityId,
  }) async {
    final picked = await pickPlatformLocalFile(imagesOnly: imagesOnly);
    if (picked == null || picked.bytes.isEmpty) return null;
    return uploadBytesToS3(
      bytes: picked.bytes,
      filename: picked.name,
      mimeType: picked.mimeType,
      category: category,
      entityType: entityType,
      entityId: entityId,
    );
  }

  Future<String?> _safeRead(String key) async {
    try {
      final val = await storage.read(key: key);
      if (val != null) return val;
    } catch (_) {}
    return _memFallback[key];
  }

  Future<void> _safeWrite(String key, String value) async {
    _memFallback[key] = value;
    try {
      await storage.write(key: key, value: value);
    } catch (_) {}
  }

  Future<void> _safeDelete(String key) async {
    _memFallback.remove(key);
    try {
      await storage.delete(key: key);
    } catch (_) {}
  }

  /// Restores persisted session on app launch / browser reload; if access token is stale,
  /// the first 401 API request automatically rotates via `/auth/refresh`.
  Future<bool> restoreSession() async {
    await loadSavedServerOrigin();
    final tok = await _safeRead('vndz_access_token');
    final rt = await _safeRead('vndz_refresh_token');
    final userRaw = await _safeRead('vndz_user_json');
    if (tok != null && tok.isNotEmpty && userRaw != null && userRaw.isNotEmpty) {
      try {
        _accessToken = tok;
        _refreshToken = rt;
        currentUser = jsonDecode(userRaw) as Map<String, dynamic>;
        return true;
      } catch (_) {}
    }
    return false;
  }

  Future<Map<String, dynamic>> login(
    String identifier,
    String password, {
    String deviceInfo = 'FlutterApp',
  }) async {
    final res = await dio.post('/auth/login', data: {
      'identifier': identifier,
      'password': password,
      'device_info': kIsWeb ? 'FlutterWeb-$deviceInfo' : deviceInfo,
    });
    final data = res.data['data'] as Map<String, dynamic>;
    await _saveSession(data);
    return data;
  }

  /// Fetches the authenticated user's latest profile (including S3 avatar, phone, previous_phone, phone_history)
  /// and syncs local session cache.
  Future<Map<String, dynamic>> fetchMyProfile() async {
    final res = await dio.get('/auth/profile');
    final profile = Map<String, dynamic>.from(res.data['data'] as Map);
    currentUser = profile;
    await _safeWrite('vndz_user_json', jsonEncode(profile));
    return profile;
  }

  /// Updates the authenticated user's self-service profile (S3 avatar, full name, phone, phone note, language).
  /// Backend automatically archives the old phone into `previous_phone` and `phone_history` if changed.
  Future<Map<String, dynamic>> updateMyProfile({
    String? fullName,
    String? phone,
    String? phoneNote,
    String? avatarUrl,
    String? preferredLang,
    String? defaultPickupAddress,
    String? defaultDropoffAddress,
  }) async {
    final payload = <String, dynamic>{
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (phoneNote != null) 'phone_note': phoneNote,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (preferredLang != null) 'preferred_lang': preferredLang,
      if (defaultPickupAddress != null)
        'default_pickup_address': defaultPickupAddress,
      if (defaultDropoffAddress != null)
        'default_dropoff_address': defaultDropoffAddress,
    };
    final res = await dio.patch('/auth/profile', data: payload);
    final profile = Map<String, dynamic>.from(res.data['data'] as Map);
    currentUser = profile;
    await _safeWrite('vndz_user_json', jsonEncode(profile));
    return profile;
  }

  /// Single-flight lock so concurrent 401 responses share one `/auth/refresh` rotation.
  Future<bool> refreshAccessToken() async {
    if (_refreshingFuture != null) {
      return _refreshingFuture!;
    }
    _refreshingFuture = _performRefresh();
    try {
      return await _refreshingFuture!;
    } finally {
      _refreshingFuture = null;
    }
  }

  Future<bool> _performRefresh() async {
    final rt = _refreshToken ?? await _safeRead('vndz_refresh_token');
    if (rt == null || rt.isEmpty) {
      onSessionExpired?.call();
      return false;
    }
    try {
      final plainDio = Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 10),
      ));
      final res = await plainDio.post('/auth/refresh', data: {
        'refresh_token': rt,
        'device_info': kIsWeb ? 'FlutterWeb-AutoRefresh' : 'FlutterApp-AutoRefresh',
      });
      final data = res.data['data'] as Map<String, dynamic>;
      await _saveSession(data);
      onTokenRefreshed?.call();
      return true;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        await _clearLocalSession();
        onSessionExpired?.call();
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> forgotPassword(
    String email, {
    String? lang,
  }) async {
    final res = await dio.post('/auth/forgot-password', data: {
      'email': email,
      if (lang != null && lang.isNotEmpty) 'lang': lang,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> resetPassword({
    required String email,
    required String resetCode,
    required String newPassword,
  }) async {
    await dio.post('/auth/reset-password', data: {
      'email': email,
      'reset_code': resetCode,
      'new_password': newPassword,
    });
  }

  Future<Map<String, dynamic>> sendChangePasswordOtp({String? lang}) async {
    final res = await dio.post('/auth/change-password/send-otp', data: {
      if (lang != null && lang.isNotEmpty) 'lang': lang,
    });
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<void> changePasswordWithOtp({
    required String otpCode,
    required String newPassword,
  }) async {
    await dio.post('/auth/change-password', data: {
      'otp_code': otpCode,
      'new_password': newPassword,
    });
  }

  Future<String> getOrCreateBiometricDeviceId(String appTag) async {
    final existing = await _safeRead('vndz_bio_device_id');
    if (existing != null &&
        existing.trim().isNotEmpty &&
        existing.contains('_') &&
        existing.length >= 24) {
      return existing.trim();
    }
    final rng = Random.secure();
    final bytes = List<int>.generate(12, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final cleanTag =
        appTag.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    final generated = '${cleanTag}_$hex';
    await _safeWrite('vndz_bio_device_id', generated);
    return generated;
  }

  Future<String> enrollBiometric({
    required String deviceId,
    required String deviceName,
  }) async {
    final res = await dio.post('/auth/biometric/enroll', data: {
      'device_id': deviceId,
      'device_name': deviceName,
      'platform': kIsWeb ? 'flutter_web' : 'flutter',
    });
    final bioToken = res.data['data']['biometric_token'] as String;
    await _safeWrite('vndz_bio_device_id', deviceId);
    await _safeWrite('vndz_bio_token', bioToken);
    final bioLabel =
        (currentUser?['email'] ?? currentUser?['phone'] ?? '').toString().trim();
    if (bioLabel.isNotEmpty) {
      await _safeWrite('vndz_bio_account', bioLabel);
    }
    return bioToken;
  }

  Future<Map<String, dynamic>> loginWithStoredBiometric() async {
    final deviceId = await _safeRead('vndz_bio_device_id');
    final bioToken = await _safeRead('vndz_bio_token');
    if (deviceId == null || bioToken == null) {
      throw Exception(
          'Biometric login has not been enrolled on this device yet.');
    }
    final res = await dio.post('/auth/biometric/login', data: {
      'device_id': deviceId,
      'biometric_token': bioToken,
    });
    final data = res.data['data'] as Map<String, dynamic>;
    await _saveSession(data);
    return data;
  }

  Future<bool> hasEnrolledBiometricToken() async {
    final tok = await _safeRead('vndz_bio_token');
    return tok != null && tok.isNotEmpty;
  }

  Future<String?> enrolledBiometricAccount() async {
    final acc = await _safeRead('vndz_bio_account');
    if (acc == null || acc.trim().isEmpty) return null;
    return acc.trim();
  }

  Future<void> clearBiometricEnrollment() async {
    await _safeDelete('vndz_bio_device_id');
    await _safeDelete('vndz_bio_token');
    await _safeDelete('vndz_bio_account');
    await _safeDelete('vndz_bio_app_lock');
  }

  Future<bool> isBiometricAppLockEnabled() async {
    final raw = await _safeRead('vndz_bio_app_lock');
    return raw == 'true';
  }

  Future<void> setBiometricAppLockEnabled(bool enabled) async {
    await _safeWrite('vndz_bio_app_lock', enabled ? 'true' : 'false');
  }

  // =========================================================================
  // Offline GPS Telemetry Ring Buffer (Spec §3.3: Tunnel / Signal-Drop Queue)
  // =========================================================================
  final List<Map<String, dynamic>> _offlineGpsQueue = [];
  bool _flushingGps = false;

  int get pendingOfflineGpsCount => _offlineGpsQueue.length;

  /// Sends GPS telemetry immediately, or buffers up to 120 points when offline
  /// (e.g. inside underground parking / tunnels) and flushes automatically on recovery.
  Future<Map<String, dynamic>?> sendOrBufferTelemetry(
      Map<String, dynamic> payload) async {
    // First attempt to flush any buffered points sequentially
    if (_offlineGpsQueue.isNotEmpty && !_flushingGps) {
      _flushingGps = true;
      try {
        while (_offlineGpsQueue.isNotEmpty) {
          final oldest = _offlineGpsQueue.first;
          await dio.post('/fleet/telemetry', data: oldest);
          _offlineGpsQueue.removeAt(0);
        }
      } catch (_) {
        // Still offline: enqueue current point and return
        _enqueueOfflineGps(payload);
        _flushingGps = false;
        return null;
      }
      _flushingGps = false;
    }

    try {
      final res = await dio.post('/fleet/telemetry', data: payload);
      return res.data['data'] as Map<String, dynamic>?;
    } catch (_) {
      _enqueueOfflineGps(payload);
      return null;
    }
  }

  void _enqueueOfflineGps(Map<String, dynamic> pt) {
    if (_offlineGpsQueue.length >= 120) {
      _offlineGpsQueue.removeAt(0);
    }
    _offlineGpsQueue.add({
      ...pt,
      'queued_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Flushes any buffered offline GPS coordinates upon network/WebSocket recovery.
  Future<void> flushOfflineTelemetryQueue() async {
    if (_offlineGpsQueue.isEmpty || _flushingGps) return;
    _flushingGps = true;
    try {
      while (_offlineGpsQueue.isNotEmpty) {
        final queued = Map<String, dynamic>.from(_offlineGpsQueue.first)
          ..remove('queued_at');
        await dio.post('/fleet/telemetry', data: queued);
        _offlineGpsQueue.removeAt(0);
      }
    } catch (_) {
      // Remain queued until next reconnect/ping
    } finally {
      _flushingGps = false;
    }
  }

  /// Auto-provisions or fetches the dedicated private chat room for a trip (`BR-CHAT-01`).
  Future<Map<String, dynamic>?> ensureTripChatRoom(String tripId) async {
    try {
      final res = await dio.post('/chat/rooms/ensure-trip/$tripId');
      final data = res.data['data'];
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return null;
  }

  /// Fetches active `DEV` and `PRODUCTION` releases for iOS & Android (`DRIVER` / `CUSTOMER`).
  Future<List<Map<String, dynamic>>> fetchLatestAppVersions({
    String? appTarget,
    String? platform,
  }) async {
    try {
      final qp = <String, dynamic>{};
      if (appTarget != null && appTarget.isNotEmpty) {
        qp['app_target'] = appTarget;
      }
      if (platform != null && platform.isNotEmpty) {
        qp['platform'] = platform;
      }
      final res = await dio.get('/app-versions/latest', queryParameters: qp);
      final raw = res.data['data'];
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  Future<Map<String, dynamic>> fetchNotifications({
    int limit = 40,
    int offset = 0,
    bool unreadOnly = false,
    String? readStatus,
    String? category,
    String? severity,
    String? search,
  }) async {
    final qp = <String, dynamic>{
      'limit': limit,
      'offset': offset,
      'unread_only': unreadOnly,
      if (readStatus != null && readStatus.isNotEmpty)
        'read_status': readStatus,
      if (category != null && category.isNotEmpty) 'category': category,
      if (severity != null && severity.isNotEmpty) 'severity': severity,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final res = await dio.get('/notifications', queryParameters: qp);
    return Map<String, dynamic>.from(res.data as Map);
  }

  Future<int> markNotificationRead(String id) async {
    try {
      final res = await dio.post('/notifications/$id/read');
      return (res.data['unread_count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await dio.post('/notifications/read-all');
    } catch (_) {}
  }

  Future<void> sendCustomNotification({
    required String targetMode,
    String? tripId,
    String? recipientUserId,
    String? title,
    required String message,
    String severity = 'INFO',
  }) async {
    await dio.post('/notifications/send', data: {
      'target_mode': targetMode,
      if (tripId != null) 'trip_id': tripId,
      if (recipientUserId != null) 'recipient_user_id': recipientUserId,
      if (title != null) 'title': title,
      'message': message,
      'severity': severity,
    });
  }

  Future<void> _saveSession(Map<String, dynamic> data) async {
    _accessToken = data['access_token'] as String?;
    _refreshToken = data['refresh_token'] as String?;
    currentUser = data['user'] as Map<String, dynamic>?;
    if (_accessToken != null) {
      await _safeWrite('vndz_access_token', _accessToken!);
    }
    if (_refreshToken != null) {
      await _safeWrite('vndz_refresh_token', _refreshToken!);
    }
    if (currentUser != null) {
      await _safeWrite('vndz_user_json', jsonEncode(currentUser));
    }
  }

  Future<void> _clearLocalSession() async {
    _accessToken = null;
    _refreshToken = null;
    currentUser = null;
    await _safeDelete('vndz_access_token');
    await _safeDelete('vndz_refresh_token');
    await _safeDelete('vndz_user_json');
  }

  Future<void> logout() async {
    final rt = _refreshToken ?? await _safeRead('vndz_refresh_token');
    if (rt != null && rt.isNotEmpty) {
      try {
        await dio.post('/auth/logout', data: {'refresh_token': rt});
      } catch (_) {}
    }
    await _clearLocalSession();
  }
}
