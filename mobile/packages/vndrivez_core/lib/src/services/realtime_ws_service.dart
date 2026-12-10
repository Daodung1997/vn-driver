import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Resilient Realtime WebSocket Service with Automatic Exponential-Backoff Reconnect.
class RealtimeWsService {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _reconnectTimer;

  String? _wsUrl;
  String? _token;
  bool _manualDisconnect = false;
  int _retryAttempt = 0;

  final ValueNotifier<bool> connectedNotifier = ValueNotifier<bool>(false);
  final StreamController<Map<String, dynamic>> _eventsCtrl =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventsCtrl.stream;
  bool get isConnected => connectedNotifier.value;

  void connect(String wsUrl, String? token) {
    if (!_manualDisconnect &&
        _wsUrl == wsUrl &&
        _token == token &&
        _channel != null &&
        connectedNotifier.value) {
      return;
    }
    _wsUrl = wsUrl;
    _token = token;
    _manualDisconnect = false;
    _retryAttempt = 0;
    _openSocket();
  }

  void ensureConnected() {
    if (_manualDisconnect || _wsUrl == null || _wsUrl!.isEmpty) return;
    if (_channel == null || !connectedNotifier.value) {
      _retryAttempt = 0;
      _openSocket();
    }
  }

  void updateToken(String? newToken) {
    final changed = _token != newToken;
    _token = newToken;
    if (!_manualDisconnect && _wsUrl != null && (changed || !connectedNotifier.value)) {
      _openSocket();
    }
  }

  void _openSocket() {
    _reconnectTimer?.cancel();
    _sub?.cancel();
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;

    final base = _wsUrl;
    if (base == null || base.isEmpty) return;

    final uri = Uri.parse(
      (_token != null && _token!.isNotEmpty)
          ? '$base?token=${Uri.encodeComponent(_token!)}'
          : base,
    );

    try {
      final ch = WebSocketChannel.connect(uri);
      _channel = ch;

      ch.ready.then((_) {
        if (_channel == ch && !_manualDisconnect) {
          connectedNotifier.value = true;
          _retryAttempt = 0;
        }
      }).catchError((_) {
        if (_channel == ch) {
          connectedNotifier.value = false;
          _scheduleReconnect();
        }
      });

      _sub = ch.stream.listen(
        (raw) {
          _retryAttempt = 0;
          if (!connectedNotifier.value) {
            connectedNotifier.value = true;
          }
          if (raw is String) {
            try {
              final decoded = jsonDecode(raw) as Map<String, dynamic>;
              _eventsCtrl.add(decoded);
            } catch (_) {}
          }
        },
        onError: (_) {
          connectedNotifier.value = false;
          _scheduleReconnect();
        },
        onDone: () {
          connectedNotifier.value = false;
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      connectedNotifier.value = false;
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_manualDisconnect || _wsUrl == null) return;
    _reconnectTimer?.cancel();
    final delayMs = (1500 * (1 << _retryAttempt.clamp(0, 3))).clamp(1500, 12000);
    _retryAttempt = (_retryAttempt + 1).clamp(0, 6);
    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!_manualDisconnect) {
        _openSocket();
        _eventsCtrl.add(const {'event': 'WS_RECONNECTED'});
      }
    });
  }

  void disconnect() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    try {
      _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    connectedNotifier.value = false;
  }

  void dispose() {
    disconnect();
    connectedNotifier.dispose();
    _eventsCtrl.close();
  }
}
