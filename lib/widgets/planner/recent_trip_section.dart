import 'package:fluttertrip/widgets/places/photo_credit.dart';
import 'dart:async';
import '../common/reference_design.dart' show ReferenceCalendar;
import '../common/app_overlays.dart';
import '../places/address_photo_preview.dart';
import 'package:flutter/material.dart';
import '../../models/planner/trip_history_controller.dart';
export '../../models/planner/trip_history_controller.dart';

import '../../design/app_design.dart';
import '../../design/tripnest_tokens.dart';
import '../common/press_scale.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class RecentTripSection extends StatefulWidget {
  const RecentTripSection(
      {super.key,
      required this.latest,
      required this.history,
      required this.loadRecord,
      required this.onSelect,
      this.onNew});
  final VoidCallback? onNew;
  final TripRecord latest;
  final TripHistoryController history;
  final Future<TripRecord> Function(Object id) loadRecord;
  final ValueChanged<TripRecord> onSelect;
  @override
  State<RecentTripSection> createState() => _RecentTripSectionState();
}

class _RecentTripSectionState extends State<RecentTripSection> {
  bool _opening = false;
  Future<void> _openLatest() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final record = await widget.loadRecord(widget.latest['id']);
      if (mounted) widget.onSelect(record);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('기록을 열지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('최근 여행 계획', style: TN.headlineMd)),
            TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: TN.onSurfaceVariant,
                    textStyle: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500),
                    minimumSize: const Size(48, 40),
                    padding: const EdgeInsets.only(left: 8)),
                onPressed: _opening
                    ? null
                    : () async {
                        final record =
                            await Navigator.of(context, rootNavigator: true)
                                .push<TripRecord>(MaterialPageRoute(
                                    builder: (_) => _TripHistoryScreen(
                                        history: widget.history,
                                        loadRecord: widget.loadRecord,
                                        onNew: widget.onNew)));
                        if (mounted && record != null) widget.onSelect(record);
                      },
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('전체 보기'),
                  Icon(Icons.chevron_right_rounded, size: 16),
                ])),
          ]),
          const SizedBox(height: 8),
          if (_opening)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(
                  color: TN.primary, backgroundColor: Color(0xFFE8E8E9)),
            ),
          _TripRecordCard(record: widget.latest, onTap: _openLatest),
        ],
      );
}

class _TripRecordCard extends StatelessWidget {
  const _TripRecordCard({required this.record, required this.onTap});

  final TripRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final entry = _TripHistoryEntry(record);
    final title = entry.title;
    final date = entry.date;
    final category = entry.category;
    return InkPressScale(
        builder: (context, onHighlight) => Container(
              clipBehavior: Clip.antiAlias,
              decoration: TN.card(),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onHighlightChanged: onHighlight,
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(TN.cardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          if (category != '기타') ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                  color: TN.secondaryContainer,
                                  borderRadius: BorderRadius.circular(999)),
                              child: Text(category,
                                  style: TN.labelMd
                                      .copyWith(color: TN.primaryContainer)),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                                date == null
                                    ? '저장된 추천'
                                    : '${date.month}월 ${date.day}일 · 저장된 추천',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TN.bodySm),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Text(title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TN.headlineSm.copyWith(color: TN.onSurface)),
                        const SizedBox(height: 12),
                        Row(children: [
                          Icon(entry.icon, size: 18, color: TN.outline),
                          const Spacer(),
                          const Text('이어보기',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: TN.primary)),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_rounded,
                              size: 18, color: TN.primary),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ));
  }
}

class _TripHistoryScreen extends StatefulWidget {
  const _TripHistoryScreen(
      {required this.history, required this.loadRecord, this.onNew});
  final VoidCallback? onNew;
  final TripHistoryController history;
  final Future<TripRecord> Function(Object id) loadRecord;
  @override
  State<_TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends State<_TripHistoryScreen> {
  TripHistoryController get history => widget.history;
  List<TripRecord> get _records => history.records;
  bool get _loading => history.loading;
  bool get _failed => history.failed;
  bool get _hasMore => history.hasMore;
  late final ScrollController _scroll;
  late final TextEditingController _search;
  Timer? _debounce;
  bool _opening = false;
  final _deleting = <Object>{};
  bool _oldest = false;
  String _category = '전체';
  List<TripRecord> get _visible {
    final rows = _records
        .where((r) =>
            _category == '전체' || _TripHistoryEntry(r).category == _category)
        .toList();
    rows.sort((a, b) {
      final comparison = (b['created_at']?.toString() ?? '')
          .compareTo(a['created_at']?.toString() ?? '');
      return comparison;
    });
    return _oldest ? rows.reversed.toList() : rows;
  }

  Future<void> _completePages() async {
    while (mounted && history.hasMore && !history.loading) {
      await history.loadMore();
      if (history.failed) break;
    }
  }

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(initialScrollOffset: history.scrollOffset);
    _search = TextEditingController(text: history.search);
    history.addListener(_changed);
    _scroll.addListener(_rememberScroll);
    if (!history.initialized) history.loadMore();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _rememberScroll() {
    history.scrollOffset = _scroll.offset;
  }

  Future<void> _loadMore() => history.loadMore();

  Future<void> _filter({DateTime? since}) async {
    _debounce?.cancel();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await history.refresh(search: _search.text.trim(), since: since);
    if (_category != '전체' || _oldest) await _completePages();
  }

  Future<void> _select(TripRecord record) async {
    if (_opening || _deleting.contains(record['id'])) return;
    setState(() => _opening = true);
    try {
      final detail = await widget.loadRecord(record['id']);
      if (mounted) Navigator.of(context).pop(detail);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('기록을 열지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _delete(TripRecord record) async {
    final id = record['id'];
    if (_opening || _deleting.contains(id)) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => const AppConfirmDialog(
            title: '여행 계획 기록을 삭제할까요?',
            message: '이 기록은 복구할 수 없어요.\n지도에 저장한 장소는 그대로 남아요.',
            confirmLabel: '삭제',
            destructive: true,
            icon: Icons.delete_outline_rounded));
    if (confirmed != true || !mounted) return;
    setState(() => _deleting.add(id));
    try {
      await history.remove(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('삭제하지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(id));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    history.removeListener(_changed);
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final records = _visible;
    return Scaffold(
      backgroundColor: TN.canvas,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                const SizedBox(width: 4),
                IconButton(
                    tooltip: '뒤로 가기',
                    color: TN.onSurface,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20)),
              ]),
            ),
            Expanded(
                child: RefreshIndicator(
              color: TN.primary,
              onRefresh: () => _filter(since: history.since),
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    TN.pageMargin, 4, TN.pageMargin, 32),
                children: [
                  const Text('나의 여행 추천', style: TN.headlineLg),
                  const SizedBox(height: 4),
                  const Text('저장한 여행 계획을 다시 이어보세요.', style: TN.bodyMd),
                  const SizedBox(height: 20),
                  _retentionNotice(),
                  const SizedBox(height: 12),
                  _searchField(),
                  const SizedBox(height: 12),
                  _filters(),
                  const SizedBox(height: 12),
                  if (_opening)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: LinearProgressIndicator(
                          color: TN.primary,
                          backgroundColor: Color(0xFFE8E8E9)),
                    ),
                  if (records.isNotEmpty) ...[
                    Row(children: [
                      Expanded(
                          child: Text('기록 ${records.length}개',
                              style: TN.labelMd)),
                      _sortMenu(),
                    ]),
                    const SizedBox(height: 4),
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: TN.card(),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(children: [
                          for (var i = 0; i < records.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Color(0xFFE8E8E9)),
                            _historyRow(records[i], highlight: i == 0),
                          ],
                        ]),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildFooter(),
                  if (records.isEmpty && _records.isNotEmpty && !_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('선택한 분류의 기록이 없어요.',
                          textAlign: TextAlign.center, style: TN.bodyMd),
                    ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  /// 보관 정책 안내입니다. 누르면 자세한 정책을 보여줘요.
  Widget _retentionNotice() => Material(
        color: TN.surfaceContainerLow,
        borderRadius: BorderRadius.circular(TN.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(TN.radiusMd),
          onTap: _showRetentionPolicy,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.inventory_2_outlined, size: 18, color: TN.primary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                    '최근 계획 1개와 이전 기록 10개를 보관해요. 새 계획을 저장하면 가장 오래된 기록이 자동 삭제돼요.',
                    style: TN.bodySm),
              ),
            ]),
          ),
        ),
      );

  void _showRetentionPolicy() {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AppSheet(
        title: '여행 계획 보관 정책',
        footer: FilledButton(
          onPressed: () => Navigator.pop(sheetContext),
          style: FilledButton.styleFrom(
              backgroundColor: TN.primary,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TN.radiusMd))),
          child: const Text('확인'),
        ),
        children: [
          for (final item in [
            (Icons.history_rounded, '최근 계획 1개와 이전 기록 10개를 보관해요.'),
            (Icons.auto_delete_outlined, '새 계획 저장이 완료되면 오래된 기록부터 자동 삭제돼요.'),
            (Icons.info_outline_rounded, '삭제된 AI 기록은 복구할 수 없어요.'),
            (Icons.map_outlined, '지도에 따로 저장한 장소는 그대로 유지돼요.'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(item.$1, size: 20, color: TN.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(item.$2,
                        style: TN.bodyMd.copyWith(color: TN.onSurface))),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _searchField() => SizedBox(
        height: 44,
        child: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14, color: TN.onSurface),
          decoration: InputDecoration(
            hintText: '지역·제목·테마 검색',
            hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF6B7276)),
            prefixIcon: const Icon(Icons.search_rounded,
                size: 20, color: TN.onSurfaceVariant),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: TN.outlineVariant)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: TN.primary, width: 1.5)),
          ),
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 350),
                () => _filter(since: history.since));
          },
          onSubmitted: (_) => _filter(since: history.since),
        ),
      );

  Future<({DateTime? date})?> _pickHistoryDate() {
    final today = DateUtils.dateOnly(DateTime.now());
    var selected = history.since ?? today;
    var month = DateTime(selected.year, selected.month);
    return showAppSheet<({DateTime? date})>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => AppSheet(
          title: '기록 조회 시작일',
          subtitle: '선택한 날짜 이후에 저장한 추천을 보여드려요.',
          footer: Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.pop(sheetContext, (date: null)),
                style: OutlinedButton.styleFrom(
                    foregroundColor: TN.onSurface,
                    side: TN.hairline,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TN.radiusMd))),
                child: const Text('기간 해제'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () =>
                    Navigator.pop(sheetContext, (date: selected)),
                style: FilledButton.styleFrom(
                    backgroundColor: TN.primary,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TN.radiusMd))),
                child: Text('적용 · ${selected.month}/${selected.day} 이후',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
          children: [
            ReferenceCalendar(
              month: month,
              selected: selected,
              firstDate: DateTime(2000),
              lastDate: today,
              activeColor: TN.primary,
              onSelected: (date) => setSheetState(() {
                selected = date;
                month = DateTime(date.year, date.month);
              }),
              onMonthChanged: (date) => setSheetState(() => month = date),
            ),
          ],
        ),
      ),
    );
  }

  ChipThemeData get _chipTheme => ChipThemeData(
        showCheckmark: false,
        backgroundColor: Colors.white,
        selectedColor: TN.primary,
        side: const BorderSide(color: TN.outlineVariant),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w500, color: TN.onSurfaceVariant),
        padding: const EdgeInsets.symmetric(horizontal: 6),
      );

  Widget _filters() {
    final since = history.since;
    return ChipTheme(
      data: _chipTheme,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final item in ['전체', '여행', '스테이', '맛집'])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(item,
                    style: TextStyle(
                        color: _category == item
                            ? Colors.white
                            : TN.onSurfaceVariant)),
                selected: _category == item,
                side: BorderSide(
                    color: _category == item ? TN.primary : TN.outlineVariant),
                onSelected: (_) async {
                  setState(() => _category = item);
                  if (_category != '전체') await _completePages();
                },
              ),
            ),
          ActionChip(
            backgroundColor: since == null ? Colors.white : TN.secondaryContainer,
            side: BorderSide(
                color: since == null ? TN.outlineVariant : TN.primaryContainer),
            label: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(since == null ? '전체 기간' : '${since.month}/${since.day} 이후',
                  style: TextStyle(
                      color: since == null
                          ? TN.onSurfaceVariant
                          : TN.primaryContainer)),
              const SizedBox(width: 2),
              Icon(Icons.expand_more_rounded,
                  size: 18,
                  color: since == null
                      ? TN.onSurfaceVariant
                      : TN.primaryContainer),
            ]),
            onPressed: () async {
              final result = await _pickHistoryDate();
              if (result == null || !mounted) return;
              await _filter(since: result.date);
            },
          ),
        ]),
      ),
    );
  }

  Widget _sortMenu() => PopupMenuButton<bool>(
        tooltip: '기록 정렬',
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        position: PopupMenuPosition.under,
        constraints: const BoxConstraints(minWidth: 140),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd),
            side: TN.hairline),
        onSelected: (value) async {
          setState(() => _oldest = value);
          if (value) await _completePages();
        },
        itemBuilder: (_) => [
          for (final (value, label) in [(false, '최신순'), (true, '오래된순')])
            PopupMenuItem(
              value: value,
              height: 44,
              child: Row(children: [
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              _oldest == value ? FontWeight.w600 : FontWeight.w400,
                          color: _oldest == value ? TN.primary : TN.onSurface)),
                ),
                if (_oldest == value)
                  const Icon(Icons.check_rounded, size: 20, color: TN.primary),
              ]),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_oldest ? '오래된순' : '최신순', style: TN.labelMd),
            const SizedBox(width: 4),
            const Icon(Icons.swap_vert_rounded,
                size: 16, color: TN.onSurfaceVariant),
          ]),
        ),
      );

  Widget _historyRow(TripRecord record, {bool highlight = false}) {
    final entry = _TripHistoryEntry(record);
    final busy = _opening || _deleting.contains(record['id']);
    final date = entry.date;
    final region = entry.region;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 330 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.2;
      return InkWell(
        onTap: busy ? null : () => _select(record),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: PhotoCreditScope(
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(TN.radiusMd),
                child: SizedBox(
                    width: 48,
                    height: 48,
                    child: _HistoryPhoto(
                        key: ValueKey(record['id']),
                        record: record,
                        scroll: _scroll,
                        height: 48)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        if (entry.category != '기타') ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: highlight
                                    ? TN.secondaryContainer
                                    : TN.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(999)),
                            child: Text(entry.category,
                                style: TN.labelMd.copyWith(
                                    color: highlight
                                        ? TN.primaryContainer
                                        : TN.onSurfaceVariant)),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                              date == null
                                  ? '저장된 추천'
                                  : '${date.month}월 ${date.day}일',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.bodySm),
                        ),
                      ]),
                      const SizedBox(height: 4),
                      Text(entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.titleMd),
                      if (region != null)
                        Text('지역: $region',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.bodySm),
                      const PhotoCredit(reserveSpace: false),
                    ]),
              ),
              if (wide) ...[
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: busy ? null : () => _select(record),
                  style: FilledButton.styleFrom(
                      backgroundColor: TN.surfaceContainerLow,
disabledBackgroundColor: TN.surfaceContainerLow,
disabledForegroundColor: TN.outline,
                      foregroundColor: TN.primary,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                      shape: const StadiumBorder()),
                  child: const Text('이어보기'),
                ),
              ],
              SizedBox(
                width: 44,
                height: 44,
                child: PopupMenuButton<String>(
                  tooltip: '기록 관리',
                  enabled: !busy,
                  padding: EdgeInsets.zero,
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  position: PopupMenuPosition.under,
                  constraints: const BoxConstraints(minWidth: 184),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      side: TN.hairline),
                  icon: const Icon(Icons.more_vert_rounded,
                      size: 20, color: TN.outline),
                  onSelected: (action) => action == 'open'
                      ? _select(record)
                      : _delete(record),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'open',
                      height: 44,
                      child: Row(children: [
                        Icon(Icons.play_arrow_rounded,
                            size: 20, color: TN.onSurfaceVariant),
                        SizedBox(width: 10),
                        Text('이어보기',
                            style:
                                TextStyle(fontSize: 15, color: TN.onSurface)),
                      ]),
                    ),
                    PopupMenuDivider(height: 9),
                    PopupMenuItem(
                      value: 'delete',
                      height: 44,
                      child: Row(children: [
                        Icon(Icons.delete_outline_rounded,
                            size: 20, color: TN.error),
                        SizedBox(width: 10),
                        Text('기록 삭제',
                            style: TextStyle(fontSize: 15, color: TN.error)),
                      ]),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );
    });
  }

  Widget _buildFooter() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: TN.primary),
        ),
      );
    }
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(children: [
          const Text('여행 계획을 불러오지 못했어요.', style: TN.bodyMd),
          TextButton(
              onPressed: _loadMore,
              style: TextButton.styleFrom(foregroundColor: TN.primary),
              child: const Text('다시 시도')),
        ]),
      );
    }
    if (_records.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
            child: Text(
                history.search.isNotEmpty || history.since != null
                    ? '조건에 맞는 여행 계획이 없어요.'
                    : '저장된 여행 계획이 없어요.',
                style: TN.bodyMd)),
      );
    }
    if (_hasMore) {
      return OutlinedButton(
        onPressed: _loadMore,
        style: OutlinedButton.styleFrom(
            foregroundColor: TN.onSurface,
            side: TN.hairline,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TN.radiusMd))),
        child: const Text('이전 기록 더 보기'),
      );
    }
    return const SizedBox.shrink();
  }
}

class _TripHistoryEntry {
  _TripHistoryEntry(TripRecord record)
      : storedCategory = record['category']?.toString(),
        rawTitle = record['title']?.toString().trim() ?? '',
        date = DateTime.tryParse(record['created_at']?.toString() ?? '')
            ?.toLocal();

  static final _menuTitle = RegExp(r'^메뉴: *([^\r\n]+)');
  static final _region = RegExp(r'^지역: *([^\r\n]+)', multiLine: true);

  final String? storedCategory;
  final String rawTitle;
  final DateTime? date;

  String get title {
    final menu = _menuTitle.firstMatch(rawTitle)?.group(1)?.trim();
    if (menu == null) return rawTitle.isEmpty ? '여행 계획' : rawTitle;
    final details = rawTitle
        .split('\n')
        .where((line) => RegExp(r'^(지역|테마|동행|숙소|분위기|기간):').hasMatch(line))
        .map((line) => line.substring(line.indexOf(':') + 1).trim())
        .where((value) => value.isNotEmpty);
    final summary =
        details.map((value) => value == 'Seoul' ? '서울' : value).join(' · ');
    return summary.isEmpty
        ? menu
        : '$summary · ${menu == '테마 여행' ? '여행' : menu}';
  }

  String get category {
    if (storedCategory != null) return storedCategory!;
    if (title.contains('스테이') || title.contains('숙소')) return '스테이';
    if (title.contains('맛집')) return '맛집';
    if (title.contains('여행') || title.contains('명소')) return '여행';
    return '기타';
  }

  IconData get icon =>
      switch (_menuTitle.firstMatch(rawTitle)?.group(1)?.trim() ?? title) {
        '테마 여행' => Icons.explore_outlined,
        '스테이 & 무드' => Icons.bed_outlined,
        '근처 명소' => Icons.place_outlined,
        '함께하는 여행' => Icons.people_outline_rounded,
        _ => Icons.chat_bubble_outline_rounded,
      };

  /// 제목에 들어 있는 여행 지역(예: 강릉)입니다. 없으면 null 이에요.
  String? get region {
    final value = rawTitle.startsWith('메뉴:')
        ? _region.firstMatch(rawTitle)?.group(1)?.trim()
        : null;
    if (value == null || value.isEmpty) return null;
    return value == 'Seoul' ? '서울' : value;
  }

  String get metadata {
    final region = rawTitle.startsWith('메뉴:')
        ? _region.firstMatch(rawTitle)?.group(1)?.trim()
        : null;
    final savedAt = date;
    final saved = savedAt == null
        ? '저장된 추천'
        : '${savedAt.year}.${savedAt.month.toString().padLeft(2, '0')}.${savedAt.day.toString().padLeft(2, '0')} ${savedAt.hour.toString().padLeft(2, '0')}:${savedAt.minute.toString().padLeft(2, '0')} 저장';
    return region == null
        ? saved
        : '${region == 'Seoul' ? '서울' : region} · $saved';
  }
}

/// 화면에 보이는 기록만 기존 장소 사진 조회 경로로 불러옵니다.
class _HistoryPhoto extends StatefulWidget {
  const _HistoryPhoto(
      {super.key,
      required this.record,
      required this.scroll,
      required this.height});
  final TripRecord record;
  final ScrollController scroll;
  final double height;
  @override
  State<_HistoryPhoto> createState() => _HistoryPhotoState();
}

class _HistoryPhotoState extends State<_HistoryPhoto> {
  bool _visible = false;
  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_checkVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
  }

  void _checkVisible() {
    if (!mounted || _visible) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    if (top < MediaQuery.sizeOf(context).height && top + box.size.height > 0) {
      setState(() => _visible = true);
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_checkVisible);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
    final saved = widget.record['recommendation_data'];
    final first = saved is List && saved.isNotEmpty && saved.first is Map
        ? saved.first as Map
        : const {};
    final title =
        (widget.record['preview_title'] ?? first['title'] ?? '').toString();
    final address =
        (widget.record['preview_address'] ?? first['address'] ?? '').toString();
    if (!_visible || (title.isEmpty && address.isEmpty)) {
      return const ColoredBox(
          color: AppDesign.lightGray,
          child: Center(
              child: Icon(Icons.photo_outlined, color: AppDesign.subtleText)));
    }
    return AddressPhotoPreview(
        address: address, title: title, size: widget.height);
  }
}
