import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../i18n/app_i18n.dart';
import '../services/api_client.dart';
import '../services/realtime_ws_service.dart';

class MultilingualChatView extends StatefulWidget {
  final VnDriveZApiClient api;
  final RealtimeWsService ws;
  final AppI18n i18n;
  final List<String> quickPhrases;
  final String? preferredRoomId;
  final String? preferredTripId;

  const MultilingualChatView({
    super.key,
    required this.api,
    required this.ws,
    required this.i18n,
    required this.quickPhrases,
    this.preferredRoomId,
    this.preferredTripId,
  });

  @override
  State<MultilingualChatView> createState() => _MultilingualChatViewState();
}

class _MultilingualChatViewState extends State<MultilingualChatView> {
  List<dynamic> _rooms = [];
  Map<String, dynamic>? _activeRoom;
  List<dynamic> _messages = [];
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _msgScrollCtrl = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _wsSub;
  bool _loading = true;
  bool _uploadingFile = false;
  Map<String, dynamic>? _pendingAttachment;

  @override
  void initState() {
    super.initState();
    _loadRooms();
    _wsSub = widget.ws.events.listen((evt) {
      if (evt['event'] == 'CHAT_MESSAGE_CREATED') {
        final payload = evt['payload'] ?? evt['data'];
        if (payload is Map &&
            _activeRoom != null &&
            payload['room_id']?.toString() == _activeRoom!['id']?.toString()) {
          _appendMessageDedup(Map<String, dynamic>.from(payload));
        } else if (_activeRoom != null) {
          _loadRooms();
        }
      } else if (evt['event'] == 'WS_RECONNECTED' && _activeRoom != null) {
        _loadMessages(_activeRoom!['id'].toString());
      }
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _ctrl.dispose();
    _msgScrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MultilingualChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.preferredTripId != null &&
        widget.preferredTripId != oldWidget.preferredTripId) {
      _ensureAndActivateTripRoom(widget.preferredTripId!);
      return;
    }
    if (widget.preferredRoomId != null &&
        widget.preferredRoomId != oldWidget.preferredRoomId) {
      _activatePreferredOrReload(widget.preferredRoomId!);
    }
  }

  Future<void> _ensureAndActivateTripRoom(String tripId) async {
    final ensured = await widget.api.ensureTripChatRoom(tripId);
    await _loadRooms(overrideRoomId: ensured?['id']?.toString());
  }

  Future<void> _activatePreferredOrReload(String targetId) async {
    for (final r in _rooms) {
      final rm = r as Map<String, dynamic>;
      if (rm['id']?.toString() == targetId) {
        await _selectRoom(rm);
        return;
      }
    }
    await _loadRooms(overrideRoomId: targetId);
  }

  Future<void> _loadRooms({String? overrideRoomId}) async {
    try {
      String? targetRoomId = overrideRoomId ?? widget.preferredRoomId;
      if (targetRoomId == null && widget.preferredTripId != null) {
        final ens = await widget.api.ensureTripChatRoom(widget.preferredTripId!);
        targetRoomId = ens?['id']?.toString();
      }
      final res = await widget.api.dio.get('/chat/rooms');
      final list = res.data['data'] as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _rooms = list;
        _loading = false;
      });
      if (targetRoomId != null) {
        for (final r in list) {
          final rm = r as Map<String, dynamic>;
          if (rm['id']?.toString() == targetRoomId) {
            _selectRoom(rm);
            return;
          }
        }
      }
      if (_activeRoom == null && list.isNotEmpty) {
        _selectRoom(list.first as Map<String, dynamic>);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectRoom(Map<String, dynamic> room) async {
    setState(() => _activeRoom = room);
    await _loadMessages(room['id'] as String);
  }

  Future<void> _loadMessages(String roomId) async {
    try {
      final res = await widget.api.dio.get('/chat/rooms/$roomId/messages');
      if (!mounted) return;
      setState(() {
        _messages = res.data['data'] as List<dynamic>;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_msgScrollCtrl.hasClients) {
          _msgScrollCtrl.jumpTo(_msgScrollCtrl.position.maxScrollExtent);
        }
      });
    } catch (_) {}
  }

  Future<void> _pickAndUploadChatAttachment({required bool imagesOnly}) async {
    if (_activeRoom == null || _uploadingFile) return;
    setState(() => _uploadingFile = true);
    try {
      final uploaded = await widget.api.pickAndUploadToS3(
        imagesOnly: imagesOnly,
        category: 'CHAT_ATTACHMENT',
        entityType: 'chat_rooms',
        entityId: _activeRoom!['id']?.toString(),
      );
      if (uploaded != null && mounted) {
        setState(() => _pendingAttachment = uploaded);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              widget.i18n.tr(
                '⚠️ Không thể tải tệp lên S3. Vui lòng thử lại.',
                '⚠️ Could not upload file to S3. Please try again.',
                '⚠️ S3へのファイルアップロードに失敗しました。',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingFile = false);
    }
  }

  void _appendMessageDedup(Map<String, dynamic> msg) {
    final mid = msg['id']?.toString();
    if (mid == null || !mounted) return;
    if (_messages.any((x) => (x as Map)['id']?.toString() == mid)) return;
    setState(() {
      _messages = [..._messages, msg];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_msgScrollCtrl.hasClients) {
        _msgScrollCtrl.jumpTo(_msgScrollCtrl.position.maxScrollExtent);
      }
    });
  }

  Future<void> _shareCurrentLocationPin() async {
    if (_activeRoom == null) return;
    double lat = (_activeRoom!['pickup_lat'] as num?)?.toDouble() ?? 21.0285;
    double lng = (_activeRoom!['pickup_lng'] as num?)?.toDouble() ?? 105.8542;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 3),
        ),
      );
      lat = pos.latitude;
      lng = pos.longitude;
    } catch (_) {}
    final locText = widget.i18n.tr(
      '📍 Vị trí điểm đón hiện tại: https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}',
      '📍 Current pickup location: https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}',
      '📍 現在のお迎え位置: https://maps.google.com/?q=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}',
    );
    await _send(locText, lat: lat, lng: lng);
  }

  Future<void> _send(String text, {double? lat, double? lng}) async {
    final trimmed = text.trim();
    final att = _pendingAttachment;
    if ((trimmed.isEmpty && att == null) || _activeRoom == null) return;
    _ctrl.clear();
    if (att != null) {
      setState(() => _pendingAttachment = null);
    }
    final roomId = _activeRoom!['id'] as String;
    final isImg = att != null &&
        (att['is_image'] == true ||
            (att['content_type']?.toString().startsWith('image/') ?? false));
    final res = await widget.api.dio.post('/chat/rooms/$roomId/messages', data: {
      'text': trimmed,
      'message_type': att != null
          ? (isImg ? 'IMAGE' : 'FILE')
          : (lat != null ? 'LOCATION' : 'TEXT'),
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (att != null) 'attachment_url': att['url'],
      if (att != null) 'attachment_name': att['name'],
      if (att != null) 'attachment_mime': att['content_type'],
      if (att != null) 'attachment_size': att['size_bytes'],
    });
    final msgData = res.data['data'];
    if (msgData is Map) {
      _appendMessageDedup(Map<String, dynamic>.from(msgData));
    } else {
      await _loadMessages(roomId);
    }
  }

  bool _isImageMsg(Map<String, dynamic> msg) {
    if (msg['message_type'] == 'IMAGE') return true;
    final mime = msg['attachment_mime']?.toString() ?? '';
    if (mime.startsWith('image/')) return true;
    final name = (msg['attachment_name'] ?? msg['attachment_url'] ?? '')
        .toString()
        .toLowerCase();
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp') ||
        name.endsWith('.gif');
  }

  bool _shouldShowTextBubble(Map<String, dynamic> msg) {
    final url = msg['attachment_url']?.toString() ?? '';
    if (url.isEmpty) return true;
    final orig = (msg['original_text'] ?? '').toString().trim();
    final attName = (msg['attachment_name'] ?? '').toString();
    if (orig.isEmpty || orig == '📷 $attName' || orig == '📎 $attName') {
      return false;
    }
    return true;
  }

  String _fmtBytes(dynamic raw) {
    final b = (raw as num?)?.toInt() ?? 0;
    if (b <= 0) return 'S3';
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  void _openImageDialog(String imageUrl, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Stack(
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.network(imageUrl, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.white),
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _translatedText(Map<String, dynamic> msg) {
    switch (widget.i18n.lang) {
      case 'ja':
        return (msg['text_ja'] ?? msg['original_text']).toString();
      case 'en':
        return (msg['text_en'] ?? msg['original_text']).toString();
      default:
        return (msg['text_vi'] ?? msg['original_text']).toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_rooms.isEmpty) {
      return Center(
        child: Text(
          widget.i18n.tr(
            'Chưa có phòng hội thoại nào.',
            'No conversation channels yet.',
            'チャットルームがまだありません。',
          ),
          style: const TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }

    final myId = widget.api.currentUser?['id'];

    return Column(
      children: [
        // Compact Room Selector Strip
        Container(
          color: Colors.white,
          height: 42,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: _rooms.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final r = _rooms[idx] as Map<String, dynamic>;
              final selected = _activeRoom?['id'] == r['id'];
              final plate = r['vehicle_plate']?.toString();
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _selectRoom(r),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? primary : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.translate_rounded,
                        size: 13.5,
                        color: selected ? Colors.white : primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        plate != null ? '$plate • ${r['name']}' : r['name'].toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: selected
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // Compact Per-Trip Context Banner (Spec §1.1 #3: Route + Quick Phone Copy/Call)
        if (_activeRoom != null &&
            (_activeRoom!['pickup_address'] != null ||
                _activeRoom!['driver_phone'] != null ||
                _activeRoom!['passenger_phone'] != null))
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: const BoxDecoration(
              color: Color(0xFFEFF6FF),
              border: Border(
                bottom: BorderSide(color: Color(0xFFBFDBFE)),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.route_rounded,
                  size: 15,
                  color: Color(0xFF1D4ED8),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      if (_activeRoom!['trip_code'] != null)
                        '[${_activeRoom!['trip_code']}]',
                      if (_activeRoom!['pickup_address'] != null)
                        '${_activeRoom!['pickup_address']} → ${_activeRoom!['dropoff_address'] ?? ''}',
                    ].join(' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                ),
                Builder(
                  builder: (ctx) {
                    final myRole =
                        widget.api.currentUser?['role']?.toString() ?? '';
                    final peerPhone = (myRole == 'DRIVER'
                            ? _activeRoom!['passenger_phone']
                            : _activeRoom!['driver_phone'])
                        ?.toString()
                        .trim();
                    if (peerPhone == null || peerPhone.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: peerPhone));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                            content: Text('📞 $peerPhone (Copied)'),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF93C5FD)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.phone_in_talk_rounded,
                              size: 12.5,
                              color: Color(0xFF1D4ED8),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              peerPhone,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

        // Messages Stream
        Expanded(
          child: ListView.builder(
            controller: _msgScrollCtrl,
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            itemBuilder: (context, idx) {
              final m = _messages[idx] as Map<String, dynamic>;
              final isMe = m['sender_id'] == myId;
              final origLang = (m['original_lang'] ?? 'vi').toString();
              final senderName = (m['sender_name'] ?? 'User').toString();

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment:
                      isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (!isMe) ...[
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: primary.withValues(alpha: 0.14),
                        child: Text(
                          senderName.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? primary : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft: Radius.circular(isMe ? 18 : 4),
                            bottomRight: Radius.circular(isMe ? 4 : 18),
                          ),
                          border: isMe
                              ? null
                              : Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x060F172A),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$senderName • ${origLang.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isMe
                                    ? Colors.white.withValues(alpha: 0.75)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            if ((m['attachment_url']?.toString() ?? '')
                                .isNotEmpty) ...[
                              Builder(
                                builder: (_) {
                                  final fullUrl = widget.api.resolveMediaUrl(
                                    m['attachment_url']?.toString(),
                                  );
                                  final attName =
                                      (m['attachment_name'] ?? 'S3 File')
                                          .toString();
                                  if (_isImageMsg(m) && fullUrl.isNotEmpty) {
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: GestureDetector(
                                        onTap: () =>
                                            _openImageDialog(fullUrl, attName),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Image.network(
                                            fullUrl,
                                            height: 170,
                                            width: 240,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Container(
                                              padding: const EdgeInsets.all(10),
                                              color: const Color(0xFFF1F5F9),
                                              child: Text('📷 $attName'),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMe
                                          ? Colors.black.withValues(alpha: 0.16)
                                          : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.insert_drive_file_rounded,
                                          size: 18,
                                          color: isMe ? Colors.white : primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                attName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: isMe
                                                      ? Colors.white
                                                      : const Color(0xFF0F172A),
                                                ),
                                              ),
                                              Text(
                                                '${_fmtBytes(m['attachment_size'])} • AWS S3',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: isMe
                                                      ? Colors.white70
                                                      : const Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                            if (_shouldShowTextBubble(m))
                              Text(
                                _translatedText(m),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                  color: isMe
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                            if (_shouldShowTextBubble(m) &&
                                origLang != widget.i18n.lang) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isMe
                                      ? Colors.black.withValues(alpha: 0.14)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '🌐 ${m['original_text']}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isMe
                                        ? Colors.white.withValues(alpha: 0.88)
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),

        // Quick Phrase Pills + Capsule Composer
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          padding: const EdgeInsets.only(top: 8),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.quickPhrases.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, i) => InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _send(widget.quickPhrases[i]),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          widget.quickPhrases[i],
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_pendingAttachment != null)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _pendingAttachment!['is_image'] == true
                              ? Icons.image_rounded
                              : Icons.attach_file_rounded,
                          size: 17,
                          color: primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_pendingAttachment!['name']} (${_fmtBytes(_pendingAttachment!['size_bytes'])} • S3)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () =>
                              setState(() => _pendingAttachment = null),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 17,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: widget.i18n.tr(
                          'Gửi Ảnh lên S3',
                          'Upload Photo to S3',
                          '画像をS3へ送信',
                        ),
                        onPressed: _uploadingFile
                            ? null
                            : () => _pickAndUploadChatAttachment(
                                  imagesOnly: true,
                                ),
                        icon: Icon(
                          Icons.photo_library_outlined,
                          color: primary,
                          size: 21,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: widget.i18n.tr(
                          'Đính kèm Tệp / Tài liệu S3',
                          'Attach File to S3',
                          'ファイルをS3へ添付',
                        ),
                        onPressed: _uploadingFile
                            ? null
                            : () => _pickAndUploadChatAttachment(
                                  imagesOnly: false,
                                ),
                        icon: _uploadingFile
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                Icons.attach_file_rounded,
                                color: primary,
                                size: 21,
                              ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: widget.i18n.tr(
                          'Gửi Vị trí GPS hiện tại',
                          'Share Live GPS Location',
                          '現在地GPSピンを送信',
                        ),
                        onPressed: _shareCurrentLocationPin,
                        icon: Icon(
                          Icons.my_location_rounded,
                          color: primary,
                          size: 20,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          decoration: InputDecoration(
                            hintText: _pendingAttachment != null
                                ? widget.i18n.tr(
                                    'Nhập chú thích hoặc bấm Gửi...',
                                    'Add caption or tap Send...',
                                    'コメントまたはそのまま送信...',
                                  )
                                : widget.i18n.tr(
                                    'Nhập tin nhắn (VI / EN / 日本語)...',
                                    'Type a message (Auto-translated VI/EN/JA)...',
                                    'メッセージを入力（VI / EN / 日本語 自動翻訳）...',
                                  ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                          ),
                          onSubmitted: _send,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: primary,
                          minimumSize: const Size(44, 44),
                        ),
                        onPressed: () => _send(_ctrl.text),
                        icon: const Icon(Icons.send_rounded, size: 19),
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
  }
}
