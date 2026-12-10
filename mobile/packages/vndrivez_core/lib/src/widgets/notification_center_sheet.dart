import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/app_i18n.dart';
import '../services/api_client.dart';
import '../services/realtime_ws_service.dart';

class NotificationBellButton extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onPressed;
  final String? tooltip;

  const NotificationBellButton({
    super.key,
    required this.unreadCount,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: const EdgeInsets.all(4),
          tooltip: tooltip,
          onPressed: onPressed,
          icon: const Icon(
            Icons.notifications_rounded,
            color: Colors.white,
            size: 19,
          ),
        ),
        if (unreadCount > 0)
          Positioned(
            right: 2,
            top: 2,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String localizedNotifTitle(Map<String, dynamic> n, AppI18n i18n) {
  return switch (i18n.lang) {
    'ja' => (n['title_ja'] ?? n['title_vi'] ?? '').toString(),
    'en' => (n['title_en'] ?? n['title_vi'] ?? '').toString(),
    _ => (n['title_vi'] ?? n['title_en'] ?? '').toString(),
  };
}

String localizedNotifBody(Map<String, dynamic> n, AppI18n i18n) {
  return switch (i18n.lang) {
    'ja' => (n['body_ja'] ?? n['body_vi'] ?? '').toString(),
    'en' => (n['body_en'] ?? n['body_vi'] ?? '').toString(),
    _ => (n['body_vi'] ?? n['body_en'] ?? '').toString(),
  };
}

/// Evaluates incoming `NOTIFICATION_CREATED` WebSocket payload for the current user,
/// plays tactile feedback, shows a rich floating alert banner, and returns true if targeted to this user.
bool handleRealtimeNotificationEvent({
  required BuildContext context,
  required Map<String, dynamic> event,
  required VnDriveZApiClient api,
  required AppI18n i18n,
  required VoidCallback onOpenInbox,
}) {
  if (event['event'] != 'NOTIFICATION_CREATED') return false;
  final raw = event['payload'];
  if (raw is! Map) return false;
  final payload = Map<String, dynamic>.from(raw);
  final myId = api.currentUser?['id']?.toString();
  final recips = (payload['recipient_user_ids'] as List<dynamic>? ?? const [])
      .map((e) => e.toString())
      .toList();
  if (myId == null || !recips.contains(myId)) return false;

  final severity = (payload['severity'] ?? 'INFO').toString().toUpperCase();
  final category = (payload['category'] ?? 'DISPATCH').toString().toUpperCase();
  if (severity == 'CRITICAL' || category == 'PROXIMITY') {
    HapticFeedback.heavyImpact();
  } else {
    HapticFeedback.mediumImpact();
  }

  final title = localizedNotifTitle(payload, i18n);
  final body = localizedNotifBody(payload, i18n);
  final bg = switch (severity) {
    'CRITICAL' => const Color(0xFFBE123C),
    'WARNING' => const Color(0xFFB45309),
    'SUCCESS' => const Color(0xFF047857),
    _ => category == 'PROXIMITY'
        ? const Color(0xFF0F766E)
        : const Color(0xFF1D4ED8),
  };

  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: bg,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 12.5,
                  color: Colors.white,
                ),
              ),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ],
          ),
          action: SnackBarAction(
            label: i18n.tr('Xem', 'View', '表示'),
            textColor: Colors.amberAccent,
            onPressed: onOpenInbox,
          ),
        ),
      );
  }
  return true;
}

Future<void> showNotificationInboxSheet({
  required BuildContext context,
  required VnDriveZApiClient api,
  required AppI18n i18n,
  required bool isDriverApp,
  RealtimeWsService? ws,
  String? activeTripId,
  ValueChanged<int>? onUnreadChanged,
  ValueChanged<Map<String, dynamic>>? onNotificationTap,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFF8FAFC),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _NotificationInboxSheet(
      api: api,
      i18n: i18n,
      isDriverApp: isDriverApp,
      ws: ws,
      activeTripId: activeTripId,
      onUnreadChanged: onUnreadChanged,
      onNotificationTap: onNotificationTap,
    ),
  );
}

class _NotificationInboxSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final AppI18n i18n;
  final bool isDriverApp;
  final RealtimeWsService? ws;
  final String? activeTripId;
  final ValueChanged<int>? onUnreadChanged;
  final ValueChanged<Map<String, dynamic>>? onNotificationTap;

  const _NotificationInboxSheet({
    required this.api,
    required this.i18n,
    required this.isDriverApp,
    this.ws,
    this.activeTripId,
    this.onUnreadChanged,
    this.onNotificationTap,
  });

  @override
  State<_NotificationInboxSheet> createState() =>
      _NotificationInboxSheetState();
}

class _NotificationInboxSheetState extends State<_NotificationInboxSheet> {
  static const int _pageSize = 30;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _categoryCounts = [];
  int _allTotal = 0;
  int _filteredTotal = 0;
  int _unread = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String _filter = 'ALL';
  bool _sending = false;
  String _sendMode = '';
  final _msgCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  StreamSubscription<Map<String, dynamic>>? _wsSub;

  @override
  void initState() {
    super.initState();
    _sendMode = widget.activeTripId != null
        ? (widget.isDriverApp ? 'TRIP_CUSTOMER' : 'TRIP_DRIVER')
        : 'MANAGERS';
    _load(reset: true);
    _wsSub = widget.ws?.events.listen((evt) {
      if (evt['event'] != 'NOTIFICATION_CREATED' || !mounted) return;
      final raw = evt['payload'];
      if (raw is! Map) return;
      final payload = Map<String, dynamic>.from(raw);
      final myId = widget.api.currentUser?['id']?.toString();
      final recips =
          (payload['recipient_user_ids'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
      if (myId == null || !recips.contains(myId)) return;
      final idByUser = payload['id_by_user'];
      final resolvedId =
          (idByUser is Map ? idByUser[myId] : null)?.toString() ??
              (payload['id'] ?? '').toString();
      if (_items.any((n) => n['id']?.toString() == resolvedId)) return;
      final cat = (payload['category'] ?? 'DISPATCH').toString();
      final nextItem = <String, dynamic>{
        'id': resolvedId,
        'category': cat,
        'severity': payload['severity'] ?? 'INFO',
        'title_vi': payload['title_vi'] ?? '',
        'title_en': payload['title_en'] ?? '',
        'title_ja': payload['title_ja'] ?? '',
        'body_vi': payload['body_vi'] ?? '',
        'body_en': payload['body_en'] ?? '',
        'body_ja': payload['body_ja'] ?? '',
        'entity_type': payload['entity_type'],
        'entity_id': payload['entity_id'],
        'action_url': payload['action_url'],
        'meta_json': payload['meta_json'] ?? const {},
        'is_read': false,
        'created_at': payload['created_at'] ?? DateTime.now().toIso8601String(),
      };
      setState(() {
        _unread += 1;
        _allTotal += 1;
        final existingIdx =
            _categoryCounts.indexWhere((c) => c['category'] == cat);
        if (existingIdx >= 0) {
          final prev = Map<String, dynamic>.from(_categoryCounts[existingIdx]);
          prev['total'] = ((prev['total'] as num?)?.toInt() ?? 0) + 1;
          prev['unread'] = ((prev['unread'] as num?)?.toInt() ?? 0) + 1;
          _categoryCounts[existingIdx] = prev;
        } else {
          _categoryCounts = [
            {'category': cat, 'total': 1, 'unread': 1},
            ..._categoryCounts,
          ];
        }
        if (_matchesActiveFilter(nextItem)) {
          _items = [nextItem, ..._items];
          _filteredTotal += 1;
        }
      });
      widget.onUnreadChanged?.call(_unread);
    });
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _searchDebounce?.cancel();
    _msgCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String? _apiCategoryParam() {
    return switch (_filter) {
      'PROXIMITY' => 'PROXIMITY',
      'DISPATCH' => 'DISPATCH,DRIVER_STATUS,CUSTOMER_REQUEST,APPROVAL',
      'ALERT' => 'ALERT,SAFETY_ALERT',
      'CHAT' => 'CHAT',
      _ => null,
    };
  }

  bool _matchesActiveFilter(Map<String, dynamic> n) {
    final cat = (n['category'] ?? '').toString();
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      final hay =
          '${n['title_vi'] ?? ''} ${n['title_en'] ?? ''} ${n['title_ja'] ?? ''} ${n['body_vi'] ?? ''} ${n['body_en'] ?? ''} ${n['body_ja'] ?? ''}'
              .toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return switch (_filter) {
      'UNREAD' => n['is_read'] != true,
      'PROXIMITY' => cat == 'PROXIMITY',
      'DISPATCH' => cat == 'DISPATCH' ||
          cat == 'DRIVER_STATUS' ||
          cat == 'CUSTOMER_REQUEST' ||
          cat == 'APPROVAL',
      'ALERT' => cat == 'ALERT' || cat == 'SAFETY_ALERT',
      'CHAT' => cat == 'CHAT',
      _ => true,
    };
  }

  int _countForCategories(List<String> cats) {
    var sum = 0;
    for (final c in _categoryCounts) {
      if (cats.contains((c['category'] ?? '').toString())) {
        sum += (c['total'] as num?)?.toInt() ?? 0;
      }
    }
    return sum;
  }

  bool get _hasMore => _items.length < _filteredTotal;

  Future<void> _load({bool reset = true}) async {
    if (reset) {
      setState(() => _loading = true);
    } else {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    }
    try {
      final res = await widget.api.fetchNotifications(
        limit: _pageSize,
        offset: reset ? 0 : _items.length,
        readStatus: _filter == 'UNREAD' ? 'UNREAD' : null,
        category: _apiCategoryParam(),
        search: _searchCtrl.text.trim(),
      );
      final raw = res['data'] as List<dynamic>? ?? const [];
      final fetched =
          raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      final uc = (res['unread_count'] as num?)?.toInt() ?? 0;
      final total = (res['total'] as num?)?.toInt() ?? fetched.length;
      final allTotal = (res['all_total'] as num?)?.toInt() ?? total;
      final catCountsRaw = res['category_counts'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _items = reset ? fetched : [..._items, ...fetched];
        _unread = uc;
        _filteredTotal = total;
        _allTotal = allTotal;
        _categoryCounts = catCountsRaw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
        _loadingMore = false;
      });
      widget.onUnreadChanged?.call(uc);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _markAllRead() async {
    setState(() {
      _unread = 0;
      _items = _items.map((e) => {...e, 'is_read': true}).toList();
    });
    widget.onUnreadChanged?.call(0);
    await widget.api.markAllNotificationsRead();
  }

  Future<void> _sendQuickNotice() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.api.sendCustomNotification(
        targetMode: _sendMode,
        tripId: _sendMode.startsWith('TRIP_') ? widget.activeTripId : null,
        message: text,
      );
      _msgCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF047857),
          content: Text(
            widget.i18n.tr(
              '✓ Đã gửi thông báo tức thời!',
              '✓ Notification sent!',
              '✓ 通知を送信しました！',
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFBE123C),
          content: Text(e.toString()),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _load(reset: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.85;
    final quickTargetChoices = <(String, String)>[
      if (widget.activeTripId != null)
        (
          widget.isDriverApp ? 'TRIP_CUSTOMER' : 'TRIP_DRIVER',
          widget.isDriverApp
              ? widget.i18n.tr('Báo Khách chuyến này', 'Notify Passenger', '乗客へ通知')
              : widget.i18n.tr('Báo Tài xế chuyến này', 'Notify Driver', '運転手へ通知'),
        ),
      (
        'MANAGERS',
        widget.i18n.tr('Báo Điều phối / Quản lý', 'Notify Dispatch', '配車管理者へ通知'),
      ),
    ];

    return SizedBox(
      height: maxH,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              children: [
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.notifications_active_rounded,
                        color: Color(0xFF1D4ED8), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.i18n.tr(
                              'Trung tâm Thông báo',
                              'Notification Center',
                              '通知センター',
                            ),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            widget.i18n.tr(
                              '$_unread chưa đọc • Realtime WebSocket',
                              '$_unread unread • Realtime WebSocket',
                              '未読 $_unread 件 • リアルタイム配信',
                            ),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_unread > 0)
                      TextButton.icon(
                        onPressed: _markAllRead,
                        icon: const Icon(Icons.done_all_rounded, size: 16),
                        label: Text(
                          widget.i18n.tr('Đọc hết', 'Read all', '既読'),
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  onSubmitted: (_) => _load(reset: true),
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 8),
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              _load(reset: true);
                            },
                            icon: const Icon(Icons.clear_rounded, size: 16),
                          )
                        : null,
                    hintText: widget.i18n.tr(
                      'Tìm lịch sử thông báo theo từ khóa...',
                      'Search notification history...',
                      '通知履歴を検索...',
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tab in [
                        (
                          'ALL',
                          '${widget.i18n.tr('Tất cả', 'All', 'すべて')} ($_allTotal)'
                        ),
                        (
                          'UNREAD',
                          '${widget.i18n.tr('Chưa đọc', 'Unread', '未読')} ($_unread)'
                        ),
                        (
                          'PROXIMITY',
                          '${widget.i18n.tr('Xe gần đến', 'Arriving', '接近')} (${_countForCategories(['PROXIMITY'])})'
                        ),
                        (
                          'DISPATCH',
                          '${widget.i18n.tr('Điều phối', 'Dispatch', '配車')} (${_countForCategories(['DISPATCH', 'DRIVER_STATUS', 'CUSTOMER_REQUEST', 'APPROVAL'])})'
                        ),
                        (
                          'ALERT',
                          '${widget.i18n.tr('Cảnh báo', 'Alerts', '警告')} (${_countForCategories(['ALERT', 'SAFETY_ALERT'])})'
                        ),
                        (
                          'CHAT',
                          '${widget.i18n.tr('Tin nhắn', 'Chat', 'チャット')} (${_countForCategories(['CHAT'])})'
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(tab.$2,
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700)),
                            selected: _filter == tab.$1,
                            onSelected: (_) {
                              setState(() => _filter = tab.$1);
                              _load(reset: true);
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Quick Bidirectional Send Notice Box
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final choice in quickTargetChoices)
                      ChoiceChip(
                        label: Text(choice.$2,
                            style: const TextStyle(
                                fontSize: 10.5, fontWeight: FontWeight.w700)),
                        selected: _sendMode == choice.$1,
                        onSelected: (_) => setState(() => _sendMode = choice.$1),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        style: const TextStyle(fontSize: 12),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          hintText: widget.isDriverApp
                              ? widget.i18n.tr(
                                  'VD: Xe đang tới sảnh đón / Gặp kẹt xe...',
                                  'E.g. Arriving at lobby / Minor delay...',
                                  '例：ロビー付近に到着します...',
                                )
                              : widget.i18n.tr(
                                  'VD: Chờ tôi 5 phút / Đón ở Cổng B...',
                                  'E.g. Wait 5 min / Pick up at Gate B...',
                                  '例：あと5分で降ります / Bゲートへ...',
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      onPressed: _sending ? null : _sendQuickNotice,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(64, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: _sending
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              widget.i18n.tr('Gửi', 'Send', '送信'),
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w800),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? Center(
                        child: Text(
                          widget.i18n.tr(
                            'Chưa có thông báo nào.',
                            'No notifications yet.',
                            '通知はありません。',
                          ),
                          style: const TextStyle(
                              color: Color(0xFF64748B), fontSize: 12.5),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _load(reset: true),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            if (idx >= _items.length) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: OutlinedButton.icon(
                                    onPressed: _loadingMore
                                        ? null
                                        : () => _load(reset: false),
                                    icon: _loadingMore
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Icon(Icons.history_rounded,
                                            size: 16),
                                    label: Text(
                                      widget.i18n.tr(
                                        'Xem thêm lịch sử (${_items.length}/$_filteredTotal)',
                                        'Load older history (${_items.length}/$_filteredTotal)',
                                        '過去の履歴を読み込む (${_items.length}/$_filteredTotal)',
                                      ),
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ),
                              );
                            }
                            final n = _items[idx];
                            final isRead = n['is_read'] == true;
                            final sev =
                                (n['severity'] ?? 'INFO').toString().toUpperCase();
                            final titleColor = switch (sev) {
                              'CRITICAL' => const Color(0xFFBE123C),
                              'WARNING' => const Color(0xFFB45309),
                              'SUCCESS' => const Color(0xFF047857),
                              _ => const Color(0xFF0F172A),
                            };
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () async {
                                if (!isRead) {
                                  final nid = n['id']?.toString() ?? '';
                                  if (nid.isNotEmpty) {
                                    final newUnread =
                                        await widget.api.markNotificationRead(nid);
                                    if (mounted) {
                                      setState(() {
                                        final pos = _items.indexWhere(
                                            (el) => el['id']?.toString() == nid);
                                        if (pos >= 0) {
                                          _items[pos] = {..._items[pos], 'is_read': true};
                                        }
                                        _unread = newUnread;
                                      });
                                      widget.onUnreadChanged?.call(newUnread);
                                    }
                                  }
                                }
                                if (widget.onNotificationTap != null &&
                                    mounted) {
                                  Navigator.of(context).pop();
                                  widget.onNotificationTap!(n);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isRead
                                      ? Colors.white
                                      : const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isRead
                                        ? const Color(0xFFE2E8F0)
                                        : const Color(0xFF93C5FD),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            localizedNotifTitle(n, widget.i18n),
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: titleColor,
                                            ),
                                          ),
                                        ),
                                        if (!isRead)
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF2563EB),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      localizedNotifBody(n, widget.i18n),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF475569),
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          (n['category'] ?? '').toString(),
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        Text(
                                          _fmtCreated(n['created_at']?.toString()),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Color(0xFF94A3B8),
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
                      ),
          ),
        ],
      ),
    );
  }

  String _fmtCreated(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String p(int v) => v.toString().padLeft(2, '0');
    return '${p(dt.day)}/${p(dt.month)} ${p(dt.hour)}:${p(dt.minute)}';
  }
}
