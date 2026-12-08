import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_client.dart';

class AsyncPickerDisplay {
  final String title;
  final String? subtitle;
  final String? badge;
  final Color? badgeColor;

  const AsyncPickerDisplay({
    required this.title,
    this.subtitle,
    this.badge,
    this.badgeColor,
  });
}

/// Reusable Lazy-Loading, Searchable, 30-Record Infinite-Scrolling Mobile Picker.
/// Zero upfront network requests — fetches page 1 (30 items) only when opened,
/// and automatically loads the next 30 items when scrolling near the bottom.
class AsyncInfinitePickerField extends StatefulWidget {
  final VnDriveZApiClient api;
  final String endpoint; // e.g. '/masters/vehicles', '/masters/locations'
  final String valueKey; // 'id' or 'user_id'
  final String? selectedId;
  final String? initialLabel;
  final String label;
  final String placeholder;
  final String searchHint;
  final IconData leadingIcon;
  final int pageSize;
  final bool allowClear;
  final Map<String, String>? extraQuery;
  final AsyncPickerDisplay Function(Map<String, dynamic> item) formatItem;
  final void Function(String? id, Map<String, dynamic>? rawItem) onSelected;

  const AsyncInfinitePickerField({
    super.key,
    required this.api,
    required this.endpoint,
    required this.label,
    required this.formatItem,
    required this.onSelected,
    this.valueKey = 'id',
    this.selectedId,
    this.initialLabel,
    this.placeholder = '',
    this.searchHint = '',
    this.leadingIcon = Icons.manage_search_rounded,
    this.pageSize = 30,
    this.allowClear = false,
    this.extraQuery,
  });

  @override
  State<AsyncInfinitePickerField> createState() =>
      _AsyncInfinitePickerFieldState();
}

class _AsyncInfinitePickerFieldState extends State<AsyncInfinitePickerField> {
  AsyncPickerDisplay? _cachedDisplay;

  Future<void> _openSheet() async {
    final result = await showModalBottomSheet<_PickerSelectionResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AsyncInfiniteSheet(
        api: widget.api,
        endpoint: widget.endpoint,
        valueKey: widget.valueKey,
        selectedId: widget.selectedId,
        sheetTitle: widget.label,
        searchHint: widget.searchHint,
        pageSize: widget.pageSize,
        allowClear: widget.allowClear,
        extraQuery: widget.extraQuery,
        formatItem: widget.formatItem,
      ),
    );

    if (result != null && mounted) {
      if (result.cleared) {
        setState(() => _cachedDisplay = null);
        widget.onSelected(null, null);
      } else if (result.raw != null) {
        final disp = widget.formatItem(result.raw!);
        setState(() => _cachedDisplay = disp);
        final id = (result.raw![widget.valueKey] ?? result.raw!['id'])
            ?.toString();
        widget.onSelected(id, result.raw);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lc = Localizations.maybeLocaleOf(context)?.languageCode ?? 'vi';
    final defaultPh = switch (lc) {
      'en' => 'Tap to search & select...',
      'ja' => 'タップして検索・選択...',
      _ => 'Chạm để tìm kiếm & chọn...',
    };
    final selectedFallback = switch (lc) {
      'en' => 'Selected',
      'ja' => '選択済み',
      _ => 'Đã chọn mục',
    };
    final primary = Theme.of(context).colorScheme.primary;
    final hasValue = widget.selectedId != null && widget.selectedId!.isNotEmpty;
    final ph = widget.placeholder.isEmpty ? defaultPh : widget.placeholder;
    final displayTitle = _cachedDisplay?.title ??
        (hasValue ? (widget.initialLabel ?? selectedFallback) : ph);

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasValue
              ? primary.withValues(alpha: 0.45)
              : const Color(0xFFCBD5E1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _openSheet,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(widget.leadingIcon, color: primary, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight:
                          hasValue ? FontWeight.w700 : FontWeight.w500,
                      color: hasValue
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
            if (_cachedDisplay?.badge != null && hasValue) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (_cachedDisplay!.badgeColor ?? primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _cachedDisplay!.badge!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: _cachedDisplay!.badgeColor ?? primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF64748B),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _PickerSelectionResult {
  final Map<String, dynamic>? raw;
  final bool cleared;
  const _PickerSelectionResult({this.raw, this.cleared = false});
}

class _AsyncInfiniteSheet extends StatefulWidget {
  final VnDriveZApiClient api;
  final String endpoint;
  final String valueKey;
  final String? selectedId;
  final String sheetTitle;
  final String searchHint;
  final int pageSize;
  final bool allowClear;
  final Map<String, String>? extraQuery;
  final AsyncPickerDisplay Function(Map<String, dynamic> item) formatItem;

  const _AsyncInfiniteSheet({
    required this.api,
    required this.endpoint,
    required this.valueKey,
    required this.selectedId,
    required this.sheetTitle,
    required this.searchHint,
    required this.pageSize,
    required this.allowClear,
    required this.extraQuery,
    required this.formatItem,
  });

  @override
  State<_AsyncInfiniteSheet> createState() => _AsyncInfiniteSheetState();
}

class _AsyncInfiniteSheetState extends State<_AsyncInfiniteSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  Timer? _debounce;

  List<Map<String, dynamic>> _items = [];
  int _page = 1;
  int _total = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _fetchPage(1, append: false);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasMore) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 72) {
      _fetchPage(_page + 1, append: true);
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      _fetchPage(1, append: false);
    });
  }

  Future<void> _fetchPage(int targetPage, {required bool append}) async {
    if (!mounted) return;
    setState(() {
      if (append) {
        _loadingMore = true;
      } else {
        _loading = true;
      }
    });

    try {
      final qp = <String, dynamic>{
        'page': targetPage,
        'limit': widget.pageSize,
      };
      final q = _searchCtrl.text.trim();
      if (q.isNotEmpty) qp['q'] = q;
      if (widget.extraQuery != null) {
        qp.addAll(widget.extraQuery!);
      }

      final res =
          await widget.api.dio.get(widget.endpoint, queryParameters: qp);
      final rawList = (res.data['data'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final meta = res.data['meta'] as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        if (append) {
          final seen = _items
              .map((e) => (e[widget.valueKey] ?? e['id']).toString())
              .toSet();
          for (final r in rawList) {
            final rid = (r[widget.valueKey] ?? r['id']).toString();
            if (!seen.contains(rid)) _items.add(r);
          }
        } else {
          _items = rawList;
        }
        _page = (meta?['page'] as num?)?.toInt() ?? targetPage;
        _total = (meta?['total'] as num?)?.toInt() ?? _items.length;
        _hasMore = meta?['has_more'] == true;
      });
    } catch (_) {
      if (!mounted) return;
      if (!append) setState(() => _items = []);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lc = Localizations.maybeLocaleOf(context)?.languageCode ?? 'vi';
    final defaultSearchHint = switch (lc) {
      'en' => 'Type keyword to filter...',
      'ja' => 'キーワードを入力して絞り込み...',
      _ => 'Gõ từ khóa để tìm kiếm nhanh...',
    };
    final countSummary = switch (lc) {
      'en' => 'Showing ${_items.length} / $_total records (${widget.pageSize}/batch)',
      'ja' => '${_items.length} / $_total 件を表示中（${widget.pageSize}件/回）',
      _ => 'Hiển thị ${_items.length} / $_total bản ghi (${widget.pageSize} mục/lần)',
    };
    final clearTxt = switch (lc) {
      'en' => 'Clear',
      'ja' => '解除',
      _ => 'Bỏ chọn',
    };
    final emptyTxt = switch (lc) {
      'en' => 'No matching records found',
      'ja' => '一致するデータが見つかりません',
      _ => 'Không tìm thấy bản ghi phù hợp',
    };
    final loadingMoreTxt = switch (lc) {
      'en' => 'Loading next ${widget.pageSize} records...',
      'ja' => '次の ${widget.pageSize} 件を読み込み中...',
      _ => 'Đang tải tiếp ${widget.pageSize} bản ghi...',
    };
    final primary = Theme.of(context).colorScheme.primary;
    final height = MediaQuery.of(context).size.height * 0.78;

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: height,
        child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFCBD5E1),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.sheetTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        countSummary,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.allowClear)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      const _PickerSelectionResult(cleared: true),
                    ),
                    child: Text(clearTxt),
                  ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: (_) {
                if (_items.isNotEmpty) {
                  Navigator.of(context).pop(
                    _PickerSelectionResult(raw: _items.first),
                  );
                }
              },
              decoration: InputDecoration(
                hintText: widget.searchHint.isEmpty
                    ? defaultSearchHint
                    : widget.searchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                          _fetchPage(1, append: false);
                        },
                        icon: const Icon(Icons.clear_rounded, size: 18),
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? Center(
                        child: Text(
                          emptyTxt,
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      )
                    : ListView.separated(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        itemCount: _items.length + (_loadingMore ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          if (index >= _items.length) {
                            return Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    loadingMoreTxt,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: primary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          final raw = _items[index];
                          final id = (raw[widget.valueKey] ?? raw['id'])
                              .toString();
                          final selected = id == widget.selectedId;
                          final disp = widget.formatItem(raw);

                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).pop(
                              _PickerSelectionResult(raw: raw),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? primary.withValues(alpha: 0.08)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? primary
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            if (disp.badge != null) ...[
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: (disp.badgeColor ??
                                                          primary)
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  disp.badge!,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: disp.badgeColor ??
                                                        primary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                            Expanded(
                                              child: Text(
                                                disp.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: selected
                                                      ? primary
                                                      : const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (disp.subtitle != null &&
                                            disp.subtitle!.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            disp.subtitle!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: primary,
                                      size: 20,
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
    );
  }
}
