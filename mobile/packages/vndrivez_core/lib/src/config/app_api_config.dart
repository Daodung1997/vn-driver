/// Shared API & WebSocket configuration for VnDriveZ Mobile Apps (Driver & Customer),
/// matching `web-admin/nuxt.config.ts` runtimeConfig defaults and env overrides.
class AppApiConfig {
  static const String defaultServerOrigin = 'https://vndrivez-api.onrender.com';
  static const String defaultApiBase = '$defaultServerOrigin/api/v1';
  static const String defaultWsUrl = 'wss://vndrivez-api.onrender.com/ws';

  static const String _envApiBase = String.fromEnvironment('API_BASE');
  static const String _envNuxtApiBase =
      String.fromEnvironment('NUXT_PUBLIC_API_BASE');
  static const String _envApiOrigin = String.fromEnvironment('API_ORIGIN');
  static const String _envWsUrl = String.fromEnvironment('WS_URL');
  static const String _envNuxtWsUrl =
      String.fromEnvironment('NUXT_PUBLIC_WS_URL');

  /// Resolved REST API base URL (e.g. `https://vndrivez-api.onrender.com/api/v1`).
  static String get apiBase {
    if (_envApiBase.isNotEmpty) return _normalizeApiBase(_envApiBase);
    if (_envNuxtApiBase.isNotEmpty) return _normalizeApiBase(_envNuxtApiBase);
    if (_envApiOrigin.isNotEmpty) return _normalizeApiBase(_envApiOrigin);
    return defaultApiBase;
  }

  /// Resolved backend origin without `/api/v1` (e.g. `https://vndrivez-api.onrender.com`).
  static String get serverOrigin => _stripApiSuffix(apiBase);

  /// Resolved WebSocket endpoint (e.g. `wss://vndrivez-api.onrender.com/ws`).
  static String get wsUrl {
    if (_envWsUrl.isNotEmpty) return _envWsUrl.trim();
    if (_envNuxtWsUrl.isNotEmpty) return _envNuxtWsUrl.trim();
    return deriveWsUrl(serverOrigin);
  }

  static String deriveWsUrl(String origin) {
    final clean = _stripApiSuffix(origin);
    final wsScheme = clean.startsWith('https://')
        ? clean.replaceFirst('https://', 'wss://')
        : clean.replaceFirst('http://', 'ws://');
    return '$wsScheme/ws';
  }

  static String _stripApiSuffix(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return defaultServerOrigin;
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    return s
        .replaceAll(RegExp(r'/api/v1/?$'), '')
        .replaceAll(RegExp(r'/+$'), '');
  }

  static String _normalizeApiBase(String raw) {
    final origin = _stripApiSuffix(raw);
    return '$origin/api/v1';
  }
}
