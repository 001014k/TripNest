import '../home/home_skeleton.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart' show HapticFeedback;
import '../../design/tripnest_tokens.dart';
import '../../design/app_springs.dart';
import '../../models/schedule/schedule_model.dart';
// 시간만 바꾼 일정 만들기는 모델로 옮겼고, 기존 import도 그대로 동작하도록 내보냅니다.
export '../../models/schedule/schedule_model.dart' show scheduleWithTimes;

String scheduleTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
String scheduleDateTime(DateTime value) =>
    '${value.year}.${value.month}.${value.day} ${scheduleTime(value)}';

/// 같은 날이면 날짜를 한 번만 씁니다. 예) 2026.12.18 10:00–11:00
String scheduleRange(DateTime start, DateTime end) =>
    DateUtils.isSameDay(start, end)
        ? '${scheduleDateTime(start)}–${scheduleTime(end)}'
        : '${scheduleDateTime(start)} – ${scheduleDateTime(end)}';

/// 달을 옮길 때 선택한 일(day)을 유지하고, 없는 날이면 말일로 맞춥니다.
DateTime scheduleSameDayIn(DateTime month, DateTime day) => DateTime(
    month.year,
    month.month,
    math.min(day.day, DateUtils.getDaysInMonth(month.year, month.month)));
bool scheduleOnDay(ScheduleModel item, DateTime day) =>
    item.startTime
        .toLocal()
        .isBefore(DateTime(day.year, day.month, day.day + 1)) &&
    item.endTime.toLocal().isAfter(DateUtils.dateOnly(day));

/// 일정 색상 선택지. 차트·타임라인에서 구분되도록 밝기 차이가 분명한 색으로 골랐습니다.
const scheduleColors = <(int, String)>[
  (0xFF222222, '기본'),
  (0xFF2F6FED, '파랑'),
  (0xFF1E9E6A, '초록'),
  (0xFFE08A1E, '주황'),
  (0xFFD9485F, '빨강'),
  (0xFF7B5CD6, '보라'),
];

typedef ScheduleTimeChange = Future<bool> Function(
    ScheduleModel item, DateTime start, DateTime end);

enum ScheduleDisplay { day, month, list }

/// 표시와 선택만 담당하며 조회·저장은 기존 화면에서 처리합니다.
class ScheduleBrowser extends StatefulWidget {
  const ScheduleBrowser(
      {super.key,
      required this.date,
      required this.month,
      required this.items,
      required this.onDate,
      required this.onOpen,
      required this.onCreate,
      required this.onRetry,
      this.canEdit,
      this.onTimeChange,
      this.header = const SizedBox.shrink(),
      this.placeTitles = const {},
      this.loading = false,
      this.hasError = false});
  final bool Function(ScheduleModel)? canEdit;
  final ScheduleTimeChange? onTimeChange;
  final Widget header;

  /// 일정에 연결된 장소 ID → 장소 이름
  final Map<String, String> placeTitles;
  final DateTime date, month;
  final List<ScheduleModel> items;
  final ValueChanged<DateTime> onDate, onCreate;
  final ValueChanged<ScheduleModel> onOpen;
  final VoidCallback onRetry;
  final bool loading, hasError;
  @override
  State<ScheduleBrowser> createState() => _ScheduleBrowserState();
}

class _ScheduleBrowserState extends State<ScheduleBrowser> {
  ScheduleDisplay _display = ScheduleDisplay.day;

  void _changeMonth(DateTime month) =>
      widget.onDate(scheduleSameDayIn(month, widget.date));

  String _placeLabel(ScheduleModel item) {
    final id = item.placeId;
    if (id == null) {
      return item.latitude != null ? '지도에서 선택한 위치' : '장소 미지정';
    }
    return widget.placeTitles[id] ?? '저장한 장소';
  }

  static const _weekdays = '월화수목금토일';

  bool get _isToday => DateUtils.isSameDay(widget.date, DateTime.now());

  Widget _todayChip() => Semantics(
        button: true,
        selected: _isToday,
        child: GestureDetector(
          onTap: () => widget.onDate(DateUtils.dateOnly(DateTime.now())),
          child: AnimatedContainer(
            duration: TN.stateChange,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _isToday ? TN.primary : TN.surface,
              borderRadius: BorderRadius.circular(999),
              border:
                  Border.all(color: _isToday ? TN.primary : TN.outlineVariant),
            ),
            child: Text('오늘',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _isToday ? TN.onPrimary : TN.onSurfaceVariant)),
          ),
        ),
      );

  Widget _navRow({Widget? trailing}) {
    final day = _display == ScheduleDisplay.day;
    void move(int step) => day
        ? widget.onDate(DateTime(
            widget.date.year, widget.date.month, widget.date.day + step))
        : _changeMonth(DateTime(widget.month.year, widget.month.month + step));
    return Row(children: [
      IconButton(
          tooltip: '이전 ${day ? '날' : '달'}',
          onPressed: () => move(-1),
          icon: const Icon(Icons.chevron_left_rounded)),
      Flexible(
        child: Text(
            day
                ? '${widget.date.month}월 ${widget.date.day}일 (${_weekdays[widget.date.weekday - 1]})'
                : '${widget.month.year}년 ${widget.month.month}월',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TN.headlineSm),
      ),
      IconButton(
          tooltip: '다음 ${day ? '날' : '달'}',
          onPressed: () => move(1),
          icon: const Icon(Icons.chevron_right_rounded)),
      const Spacer(),
      trailing ?? _todayChip(),
    ]);
  }

  // ── 월 보기 · 목록 보기 ─────────────────────────

  /// 이번 달 안에서 일정이 시작하는 날(이전 달에 시작했다면 1일)입니다.
  DateTime _agendaDay(ScheduleModel item) {
    final start = DateUtils.dateOnly(item.startTime.toLocal());
    final first = DateTime(widget.month.year, widget.month.month);
    return start.isBefore(first) ? first : start;
  }

  String _dayLabel(DateTime day) =>
      '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]})';

  Widget _monthCalendar() {
    final first = DateTime(widget.month.year, widget.month.month);
    final offset = first.weekday - 1; // 월요일 시작
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final count = ((offset + days) / 7).ceil() * 7;
    final today = DateUtils.dateOnly(DateTime.now());
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: TN.card(),
      child: Column(children: [
        Row(children: [
          for (final (i, name) in _weekdays.split('').indexed)
            Expanded(
              child: SizedBox(
                height: 24,
                child: Center(
                  child: Text(name,
                      style: TextStyle(
                          fontSize: 12,
                          color: i == 6
                              ? TN.error
                              : i == 5
                                  ? const Color(0xFF3B6EA8)
                                  : TN.onSurfaceVariant)),
                ),
              ),
            ),
        ]),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: count,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7, mainAxisExtent: 48 * scale),
          itemBuilder: (context, index) {
            final date = DateTime(first.year, first.month, index - offset + 1);
            final inMonth = date.month == first.month;
            final selected = DateUtils.isSameDay(date, widget.date);
            final isToday = DateUtils.isSameDay(date, today);
            final events =
                widget.items.where((e) => scheduleOnDay(e, date)).length;
            final textColor = selected
                ? TN.onPrimary
                : isToday
                    ? TN.primary
                    : inMonth
                        ? TN.onSurface
                        : const Color(0xFF9AA0A4);
            return Semantics(
              button: true,
              selected: selected,
              label:
                  '${date.month}월 ${date.day}일${isToday ? ', 오늘' : ''}${events > 0 ? ', 일정 $events개' : ''}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: Material(
                  color: selected ? TN.primary : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TN.radiusMd),
                    side: isToday && !selected
                        ? const BorderSide(color: TN.primary)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(TN.radiusMd),
                    onTap: () => widget.onDate(date),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(children: [
                        Text('${date.day}',
                            style: TN
                                .monoMd(color: textColor)
                                .copyWith(fontWeight: FontWeight.w500)),
                        const SizedBox(height: 3),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < math.min(events, 3); i++)
                              Container(
                                width: 5,
                                height: 5,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected
                                        ? TN.onPrimary
                                        : inMonth
                                            ? TN.primary
                                            : TN.outlineVariant),
                              ),
                          ],
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ]),
    );
  }

  /// 날짜 · 색 막대 · 제목 · 시간 한 줄입니다.
  Widget _agendaRow(ScheduleModel item, {required bool range}) {
    final day = _agendaDay(item);
    final start = item.startTime.toLocal();
    final end = item.endTime.toLocal();
    final time = range
        ? (DateUtils.isSameDay(start, end)
            ? '${scheduleTime(start)} – ${scheduleTime(end)}'
            : '${scheduleTime(start)} – ${end.month}/${end.day} ${scheduleTime(end)}')
        : scheduleTime(start);
    final together = item.collaboratorIds?.length ?? 0;
    final rest = [
      _placeLabel(item),
      if (together > 0) '$together명과 함께',
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${_dayLabel(day)} ${item.title}, $time, $rest',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => widget.onOpen(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: IntrinsicHeight(
            child: Row(children: [
              SizedBox(
                width: 40,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${day.day}',
                        style: TN.monoMd().copyWith(fontSize: 16)),
                    Text(_weekdays[day.weekday - 1], style: TN.bodySm),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 4,
                decoration: BoxDecoration(
                    color: Color(item.colorValue),
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: time,
                            style: TN
                                .monoMd(color: TN.onSurfaceVariant)
                                .copyWith(
                                    fontSize: 12, fontWeight: FontWeight.w500)),
                        TextSpan(text: ' · $rest'),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TN.bodySm,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: TN.outline),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _agendaCard(List<ScheduleModel> items, {required bool range}) =>
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                const Divider(
                    height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
              _agendaRow(items[i], range: range),
            ],
          ]),
        ),
      );

  Widget _emptyCard() => Container(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: TN.card(),
        child: Column(children: [
          const Icon(Icons.event_available_outlined,
              size: 32, color: TN.outline),
          const SizedBox(height: 8),
          const Text('아직 일정이 없어요.', style: TN.bodyMd),
          const SizedBox(height: 4),
          TextButton.icon(
              onPressed: () => widget.onCreate(DateTime(
                  widget.date.year, widget.date.month, widget.date.day, 11)),
              style: TextButton.styleFrom(foregroundColor: TN.primary),
              icon: const Icon(Icons.add_rounded),
              label: const Text('일정 추가')),
        ]),
      );

  List<Widget> _monthAgenda(List<ScheduleModel> monthItems) => [
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: const Text('이번 달 일정', style: TN.headlineMd))),
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: TN.secondaryContainer,
                borderRadius: BorderRadius.circular(999)),
            child: Text('${monthItems.length}개',
                style: TN.labelMd.copyWith(color: TN.primaryContainer)),
          ),
        ]),
        const SizedBox(height: 8),
        if (monthItems.isEmpty)
          _emptyCard()
        else
          _agendaCard(monthItems, range: false),
      ];

  List<Widget> _listAgenda(List<ScheduleModel> monthItems) {
    if (monthItems.isEmpty) return [const SizedBox(height: 8), _emptyCard()];
    final groups = <DateTime, List<ScheduleModel>>{};
    for (final item in monthItems) {
      groups.putIfAbsent(_agendaDay(item), () => []).add(item);
    }
    final today = DateUtils.dateOnly(DateTime.now());
    return [
      for (final entry in groups.entries) ...[
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
              DateUtils.isSameDay(entry.key, today)
                  ? '오늘 · ${_dayLabel(entry.key)}'
                  : _dayLabel(entry.key),
              style: DateUtils.isSameDay(entry.key, today)
                  ? TN.labelMd
                      .copyWith(color: TN.primary, fontWeight: FontWeight.w600)
                  : TN.labelMd),
        ),
        const SizedBox(height: 8),
        _agendaCard(entry.value, range: true),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items
        .where((e) => scheduleOnDay(e, widget.date))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final monthItems = widget.items
        .where((e) =>
            e.startTime.toLocal().isBefore(
                DateTime(widget.month.year, widget.month.month + 1)) &&
            e.endTime
                .toLocal()
                .isAfter(DateTime(widget.month.year, widget.month.month)))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return ListView(
      key: ValueKey(_display),
      padding: const EdgeInsets.fromLTRB(TN.pageMargin, 12, TN.pageMargin, 120),
      children: [
        widget.header,
        // ── 제목 + 일정 추가 ──
        SizedBox(
          height: 48,
          child: Row(children: [
            Expanded(
                child: Semantics(
                    header: true,
                    child: const Text('일정', style: TN.headlineLg))),
            IconButton(
              tooltip: '일정 추가',
              onPressed: () => widget.onCreate(DateTime(
                  widget.date.year, widget.date.month, widget.date.day, 11)),
              style: IconButton.styleFrom(
                  backgroundColor: TN.surfaceContainerLow,
                  foregroundColor: TN.primary,
                  fixedSize: const Size(44, 44)),
              icon: const Icon(Icons.add_rounded),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        _ScheduleSegmented(
          labels: const ['일', '월', '목록'],
          selected: _display.index,
          onChanged: (index) =>
              setState(() => _display = ScheduleDisplay.values[index]),
        ),
        const SizedBox(height: 12),
        Transform.translate(
            offset: const Offset(-12, 0),
            child: _navRow(
                trailing: _display == ScheduleDisplay.list
                    ? Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child:
                            Text('일정 ${monthItems.length}개', style: TN.labelMd))
                    : null)),
        if (_display == ScheduleDisplay.month) ...[
          const SizedBox(height: 4),
          _monthCalendar(),
        ],
        // 다시 불러오는 동안에도 이전 목록을 유지해 깜빡임을 막고,
        // 얇은 진행 막대만 보여 줍니다. 처음에는 일정 카드 자리를 보여 줘요.
        SizedBox(
            height: 12,
            child: widget.loading && widget.items.isNotEmpty
                ? const Center(
                    child: LinearProgressIndicator(
                        minHeight: 2,
                        color: TN.primary,
                        backgroundColor: Color(0xFFE8E8E9)))
                : null),
        if (widget.loading && widget.items.isEmpty)
          const HomeScheduleSkeleton()
        else if (widget.hasError && !widget.loading)
          Center(
            child: TextButton.icon(
                onPressed: widget.onRetry,
                style: TextButton.styleFrom(foregroundColor: TN.primary),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('일정을 불러오지 못했어요. 다시 시도')),
          )
        else if (_display == ScheduleDisplay.day) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: TN.secondaryContainer,
                    borderRadius: BorderRadius.circular(999)),
                child: Text('일정 ${items.length}개',
                    style: TN.labelMd.copyWith(color: TN.primaryContainer)),
              ),
              const Text('빈 시간은 길게 눌러 추가 · 블록을 끌어 시간 변경', style: TN.bodySm),
            ],
          ),
          const SizedBox(height: 12),
          ScheduleDayTimeline(
              date: widget.date,
              items: items,
              placeTitles: widget.placeTitles,
              onOpen: widget.onOpen,
              onCreate: widget.onCreate,
              canEdit: widget.canEdit,
              onTimeChange: widget.onTimeChange),
        ] else if (_display == ScheduleDisplay.month)
          ..._monthAgenda(monthItems)
        else
          ..._listAgenda(monthItems),
      ],
    );
  }
}

/// 일 · 월 · 목록 보기 전환 (4px 트랙 · 흰 선택 칸)
class _ScheduleSegmented extends StatelessWidget {
  const _ScheduleSegmented(
      {required this.labels, required this.selected, required this.onChanged});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                selected: selected == i,
                button: true,
                label: '${labels[i]} 보기',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: TN.stateChange,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == i ? TN.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: selected == i
                          ? Border.all(color: TN.outlineVariant)
                          : null,
                    ),
                    child: Text(labels[i],
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: selected == i
                                ? TN.onSurface
                                : TN.onSurfaceVariant)),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
}

/// 겹친 일정은 열을 나누고, 날짜 경계를 넘는 일정은 해당 날짜 부분만 표시합니다.
class ScheduleDayTimeline extends StatefulWidget {
  const ScheduleDayTimeline(
      {super.key,
      required this.date,
      required this.items,
      required this.onOpen,
      required this.onCreate,
      this.canEdit,
      this.onTimeChange,
      this.placeTitles = const {}});
  final DateTime date;
  final Map<String, String> placeTitles;
  final List<ScheduleModel> items;
  final ValueChanged<ScheduleModel> onOpen;
  final ValueChanged<DateTime> onCreate;
  final bool Function(ScheduleModel)? canEdit;
  final ScheduleTimeChange? onTimeChange;
  @override
  State<ScheduleDayTimeline> createState() => _ScheduleDayTimelineState();
}

class _ScheduleDayTimelineState extends State<ScheduleDayTimeline> {
  ScheduleModel? _original, _preview;
  bool _resizing = false, _saving = false;
  double _originY = 0;
  DateTime get date => widget.date;
  List<ScheduleModel> get items => widget.items;
  void onOpen(ScheduleModel item) => widget.onOpen(item);
  void onCreate(DateTime value) => widget.onCreate(value);
  String? _placeOf(ScheduleModel item) =>
      item.placeId == null ? null : widget.placeTitles[item.placeId];
  bool _editable(ScheduleModel item) =>
      !_saving &&
      widget.onTimeChange != null &&
      (widget.canEdit?.call(item) ?? false);

  void _begin(ScheduleModel item, double y, bool resize) {
    if (!_editable(item)) return;
    // 잡는 순간 블록이 들려 올라간 것을 손끝으로도 알려 줍니다.
    HapticFeedback.mediumImpact();
    setState(() {
      _original = item;
      _preview = item;
      _originY = y;
      _resizing = resize;
    });
  }

  void _update(double y, double hourHeight) {
    final item = _original;
    if (item == null || _saving) return;
    var delta = (((y - _originY) / hourHeight * 60) / 15).round() * 15;
    final start = item.startTime.toLocal();
    final end = item.endTime.toLocal();
    DateTime nextStart = start, nextEnd;
    if (_resizing) {
      nextEnd = end.add(Duration(minutes: delta));
      final minimum = start.add(const Duration(minutes: 15));
      final maximum = DateTime(date.year, date.month, date.day + 1);
      if (nextEnd.isBefore(minimum)) nextEnd = minimum;
      if (nextEnd.isAfter(maximum)) nextEnd = maximum;
    } else {
      final day = DateUtils.dateOnly(date);
      final visibleMinute =
          start.isBefore(day) ? 0 : start.hour * 60 + start.minute;
      delta = delta.clamp(-visibleMinute, 1425 - visibleMinute);
      nextStart = start.add(Duration(minutes: delta));
      nextEnd = end.add(Duration(minutes: delta));
    }
    final current = _preview;
    if (current != null &&
        current.startTime == nextStart &&
        current.endTime == nextEnd) {
      return;
    }
    // 15분 칸을 넘어갈 때마다 가벼게 딱 맞는 느낌을 줍니다.
    HapticFeedback.selectionClick();
    setState(() => _preview = scheduleWithTimes(item, nextStart, nextEnd));
  }

  void _cancel() {
    if (!_saving) {
      setState(() {
        _original = null;
        _preview = null;
      });
    }
  }

  Future<void> _finish() async {
    final original = _original, preview = _preview;
    if (original == null || preview == null || _saving) return;
    if (original.startTime == preview.startTime &&
        original.endTime == preview.endTime) {
      _cancel();
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _saving = true);
    try {
      await widget.onTimeChange!(original, preview.startTime, preview.endTime);
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _original = null;
          _preview = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hourHeight =
        72.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
    double minute(DateTime time) {
      final local = time.toLocal();
      if (local.isBefore(DateUtils.dateOnly(date))) return 0;
      if (!local.isBefore(DateTime(date.year, date.month, date.day + 1))) {
        return 1440;
      }
      return (local.hour * 60 + local.minute).toDouble();
    }

    final sorted = items
        .map((e) => _preview?.id == e.id ? _preview! : e)
        .where((e) => scheduleOnDay(e, date))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final laneEnds = <double>[];
    final entries =
        <({ScheduleModel item, double top, double height, int lane})>[];
    for (final item in sorted) {
      final top = minute(item.startTime) / 60 * hourHeight;
      final height = math.max(48.0,
          (minute(item.endTime) - minute(item.startTime)) / 60 * hourHeight);
      var lane = laneEnds.indexWhere((end) => end <= top);
      if (lane < 0) {
        lane = laneEnds.length;
        laneEnds.add(0);
      }
      laneEnds[lane] = top + height;
      entries.add((item: item, top: top, height: height, lane: lane));
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final width =
          math.max(constraints.maxWidth, 52.0 + 104 * laneEnds.length);
      final laneWidth = (width - 52) / math.max(1, laneEnds.length);
      return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
              width: width,
              height: 24 * hourHeight + 48,
              child: Stack(children: [
                for (var hour = 0; hour < 24; hour++)
                  Positioned(
                      top: hour * hourHeight,
                      left: 0,
                      right: 0,
                      height: hourHeight,
                      child: Semantics(
                        label: '$hour시 일정 추가',
                        button: true,
                        onTap: () => onCreate(
                            DateTime(date.year, date.month, date.day, hour)),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onLongPress: () => onCreate(
                              DateTime(date.year, date.month, date.day, hour)),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                                border: Border(
                                    top: BorderSide(color: Color(0xFFE8E8E9)))),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: SizedBox(
                                    width: 52,
                                    child: Text(
                                        '${hour.toString().padLeft(2, '0')}:00',
                                        style: TN
                                            .monoMd(color: TN.onSurfaceVariant)
                                            .copyWith(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500))),
                              ),
                            ),
                          ),
                        ),
                      )),
                for (final entry in entries)
                  // 끌는 동안은 손가락을 그대로 따라가고(지연 없음), 놓거나 저장에
                  // 실패해 되돌아갈 때는 튀김 없는 스프링으로 자리를 잡습니다.
                  AnimatedPositioned(
                      key: ValueKey('schedule-position-${entry.item.id}'),
                      duration: reduceMotion ||
                              (_original?.id == entry.item.id && !_saving)
                          ? Duration.zero
                          : AppSpring.standardCurve.settleDuration,
                      curve: AppSpring.standardCurve,
                      top: entry.top,
                      left: 52 + entry.lane * laneWidth,
                      width: laneWidth - 3,
                      height: entry.height,
                      child: GestureDetector(
                        key: ValueKey('schedule-block-${entry.item.id}'),
                        onLongPressStart: _editable(entry.item)
                            ? (d) =>
                                _begin(entry.item, d.globalPosition.dy, false)
                            : null,
                        onLongPressMoveUpdate: (d) =>
                            _update(d.globalPosition.dy, hourHeight),
                        onLongPressEnd: (_) => _finish(),
                        onLongPressCancel: _cancel,
                        child: AnimatedScale(
                          // 옮기는 블록만 살짝 커져 손에 들린 것처럼 보입니다.
                          scale: !reduceMotion &&
                                  _original?.id == entry.item.id &&
                                  !_resizing &&
                                  !_saving
                              ? 1.03
                              : 1,
                          duration: AppSpring.standardCurve.settleDuration,
                          curve: AppSpring.standardCurve,
                          child: Material(
                            // 들어 올린 블록은 그림자가 비치지 않도록 불투명하게 칠합니다.
                            color: Color.alphaBlend(
                                Color(entry.item.colorValue).withValues(
                                    alpha: _preview?.id == entry.item.id
                                        ? .28
                                        : .16),
                                TN.surface),
                            elevation: _original?.id == entry.item.id ? 6 : 0,
                            shadowColor: const Color(0x331A1C1D),
                            animationDuration:
                                AppSpring.standardCurve.settleDuration,
                            borderRadius: BorderRadius.circular(TN.radiusMd),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(children: [
                              Positioned.fill(
                                  child: InkWell(
                                onTap:
                                    _saving ? null : () => onOpen(entry.item),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 8, 12, 18),
                                  child: _BlockLabel(
                                      item: entry.item,
                                      place: _placeOf(entry.item),
                                      height: entry.height),
                                ),
                              )),
                              if (_editable(entry.item) &&
                                  !entry.item.endTime.toLocal().isAfter(
                                      DateTime(
                                          date.year, date.month, date.day + 1)))
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: 22,
                                  child: Semantics(
                                      label: '종료 시간 조절',
                                      child: GestureDetector(
                                        key: ValueKey(
                                            'schedule-resize-${entry.item.id}'),
                                        dragStartBehavior:
                                            DragStartBehavior.down,
                                        behavior: HitTestBehavior.opaque,
                                        onVerticalDragStart: (d) => _begin(
                                            entry.item,
                                            d.globalPosition.dy,
                                            true),
                                        onVerticalDragUpdate: (d) => _update(
                                            d.globalPosition.dy, hourHeight),
                                        onVerticalDragEnd: (_) => _finish(),
                                        onVerticalDragCancel: _cancel,
                                        child: Center(
                                            child: Container(
                                                width: 28,
                                                height: 4,
                                                decoration: BoxDecoration(
                                                    color: Color(
                                                        entry.item.colorValue),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4)))),
                                      )),
                                ),
                              if (_saving && _preview?.id == entry.item.id)
                                const Positioned(
                                    right: 5,
                                    top: 5,
                                    child: SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))),
                            ]),
                          ),
                        ),
                      )),
                if (DateUtils.isSameDay(date, DateTime.now()))
                  Positioned(
                    top: minute(DateTime.now()) / 60 * hourHeight - 1,
                    left: 44,
                    right: 0,
                    height: 8,
                    child: const IgnorePointer(
                      child: ExcludeSemantics(child: _NowLine()),
                    ),
                  ),
              ])));
    });
  }
}

/// 현재 시각을 나타내는 빨간 선입니다.
class _NowLine extends StatelessWidget {
  const _NowLine();

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
              left: 0,
              right: 0,
              top: 3,
              height: 2,
              child: const ColoredBox(color: TN.error)),
          Positioned(
              left: -4,
              top: 0,
              width: 8,
              height: 8,
              child: const DecoratedBox(
                  decoration:
                      BoxDecoration(color: TN.error, shape: BoxShape.circle))),
        ],
      );
}

/// 타임라인 블록 안의 제목 · 시간 · 장소입니다.
class _BlockLabel extends StatelessWidget {
  const _BlockLabel(
      {required this.item, required this.place, required this.height});
  final ScheduleModel item;
  final String? place;
  final double height;

  @override
  Widget build(BuildContext context) {
    final time =
        '${scheduleTime(item.startTime.toLocal())} – ${scheduleTime(item.endTime.toLocal())}';
    final together = item.collaboratorIds?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TN.titleMd.copyWith(fontSize: 14, height: 1.3)),
        if (height >= 56)
          Text(place == null ? time : '$time · $place',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TN.bodySm.copyWith(height: 1.3)),
        if (height >= 100 && together > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              const Icon(Icons.group_outlined,
                  size: 14, color: TN.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('$together명과 함께', style: TN.bodySm),
            ]),
          ),
      ],
    );
  }
}
