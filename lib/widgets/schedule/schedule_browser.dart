import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import '../../design/app_design.dart';
import '../../models/schedule/schedule_model.dart';
import '../common/reference_design.dart';
import '../common/soft_glass_surface.dart';

String scheduleTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
String scheduleDateTime(DateTime value) =>
    '${value.year}.${value.month}.${value.day} ${scheduleTime(value)}';
bool scheduleOnDay(ScheduleModel item, DateTime day) =>
    item.startTime
        .toLocal()
        .isBefore(DateTime(day.year, day.month, day.day + 1)) &&
    item.endTime.toLocal().isAfter(DateUtils.dateOnly(day));

typedef ScheduleTimeChange = Future<bool> Function(
    ScheduleModel item, DateTime start, DateTime end);

ScheduleModel scheduleWithTimes(
        ScheduleModel item, DateTime start, DateTime end) =>
    ScheduleModel(
        id: item.id,
        userId: item.userId,
        title: item.title,
        startTime: start,
        endTime: end,
        revision: item.revision,
        placeId: item.placeId,
        latitude: item.latitude,
        longitude: item.longitude,
        colorValue: item.colorValue,
        collaboratorIds: item.collaboratorIds);

enum ScheduleDisplay { month, day, list }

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
      this.loading = false,
      this.hasError = false});
  final bool Function(ScheduleModel)? canEdit;
  final ScheduleTimeChange? onTimeChange;
  final Widget header;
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
  ScheduleDisplay _display = ScheduleDisplay.month;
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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: [
        widget.header,
        const SizedBox(height: 20),
        Row(children: [
          const Expanded(
              child: Text('일정',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
          TextButton(
              onPressed: () =>
                  widget.onDate(DateUtils.dateOnly(DateTime.now())),
              child: const Text('오늘')),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<ScheduleDisplay>(
          segments: const [
            ButtonSegment(value: ScheduleDisplay.month, label: Text('월')),
            ButtonSegment(value: ScheduleDisplay.day, label: Text('일')),
            ButtonSegment(value: ScheduleDisplay.list, label: Text('목록')),
          ],
          selected: {_display},
          showSelectedIcon: false,
          onSelectionChanged: (value) =>
              setState(() => _display = value.single),
        ),
        const SizedBox(height: 16),
        if (_display == ScheduleDisplay.month)
          SoftGlassSurface(
              child: ReferenceCalendar(
            month: widget.month,
            selected: widget.date,
            eventDays: const {},
            eventDates: {
              for (var i = -6; i < 38; i++)
                if (widget.items.any((e) => scheduleOnDay(
                    e, DateTime(widget.month.year, widget.month.month, i + 1))))
                  DateTime(widget.month.year, widget.month.month, i + 1),
            },
            onSelected: widget.onDate,
            onMonthChanged: widget.onDate,
          ))
        else
          Row(children: [
            IconButton(
                tooltip: '이전 ${_display == ScheduleDisplay.day ? '날' : '달'}',
                onPressed: () => widget.onDate(_display == ScheduleDisplay.day
                    ? DateTime(widget.date.year, widget.date.month,
                        widget.date.day - 1)
                    : DateTime(widget.month.year, widget.month.month - 1)),
                icon: const Icon(Icons.chevron_left)),
            Expanded(
                child: Text(
                    _display == ScheduleDisplay.day
                        ? '${widget.date.month}월 ${widget.date.day}일 (${'월화수목금토일'[widget.date.weekday - 1]})'
                        : '${widget.month.year}년 ${widget.month.month}월',
                    textAlign: TextAlign.center,
                    style: AppDesign.headingSmall)),
            IconButton(
                tooltip: '다음 ${_display == ScheduleDisplay.day ? '날' : '달'}',
                onPressed: () => widget.onDate(_display == ScheduleDisplay.day
                    ? DateTime(widget.date.year, widget.date.month,
                        widget.date.day + 1)
                    : DateTime(widget.month.year, widget.month.month + 1)),
                icon: const Icon(Icons.chevron_right)),
          ]),
        const SizedBox(height: 16),
        if (widget.loading)
          const LinearProgressIndicator()
        else if (widget.hasError)
          TextButton(
              onPressed: widget.onRetry,
              child: const Text('일정을 불러오지 못했어요. 다시 시도'))
        else if (_display == ScheduleDisplay.day) ...[
          const Text(
              '빈 시간은 길게 눌러 추가 · 내 일정은 길게 눌러 이동\n블록 아래 손잡이를 끌어 종료 시간을 바꿀 수 있어요.',
              style: AppDesign.bodySmall),
          const SizedBox(height: 12),
          ScheduleDayTimeline(
              date: widget.date,
              items: items,
              onOpen: widget.onOpen,
              onCreate: widget.onCreate,
              canEdit: widget.canEdit,
              onTimeChange: widget.onTimeChange),
        ] else ...[
          Text(
              _display == ScheduleDisplay.month
                  ? '${widget.date.month}월 ${widget.date.day}일 일정 · ${items.length}개'
                  : '이번 달 일정 · ${monthItems.length}개',
              style: AppDesign.headingSmall),
          const SizedBox(height: 12),
          if ((_display == ScheduleDisplay.month ? items : monthItems).isEmpty)
            Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  const Text('아직 일정이 없어요.'),
                  TextButton.icon(
                      onPressed: () => widget.onCreate(DateTime(
                          widget.date.year,
                          widget.date.month,
                          widget.date.day,
                          11)),
                      icon: const Icon(Icons.add),
                      label: const Text('일정 추가')),
                ])),
          for (final item
              in _display == ScheduleDisplay.month ? items : monthItems)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReferenceCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                        width: 4,
                        height: 48,
                        decoration: BoxDecoration(
                            color: Color(item.colorValue),
                            borderRadius: BorderRadius.circular(4))),
                    title: Text(item.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${scheduleDateTime(item.startTime.toLocal())} – ${scheduleDateTime(item.endTime.toLocal())}\n${item.placeId == null ? '장소 미지정' : '저장된 장소 연결'}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.onOpen(item),
                  ),
                )),
        ],
      ],
    );
  }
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
      this.onTimeChange});
  final DateTime date;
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
  bool _editable(ScheduleModel item) =>
      !_saving &&
      widget.onTimeChange != null &&
      (widget.canEdit?.call(item) ?? false);

  void _begin(ScheduleModel item, double y, bool resize) {
    if (!_editable(item)) return;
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
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                    width: 52,
                                    child: Text(
                                        '${hour.toString().padLeft(2, '0')}:00',
                                        style: AppDesign.caption)),
                                const Expanded(child: Divider(height: 1)),
                              ]),
                        ),
                      )),
                for (final entry in entries)
                  Positioned(
                      key: ValueKey('schedule-position-${entry.item.id}'),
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
                        child: Material(
                          color: Color(entry.item.colorValue).withValues(
                              alpha: _preview?.id == entry.item.id ? .26 : .12),
                          borderRadius: BorderRadius.circular(8),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(children: [
                            Positioned.fill(
                                child: InkWell(
                              onTap: _saving ? null : () => onOpen(entry.item),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(5, 5, 5, 18),
                                decoration: BoxDecoration(
                                    border: Border(
                                        left: BorderSide(
                                            color: Color(entry.item.colorValue),
                                            width: 3))),
                                child: Text(
                                    '${entry.item.title}\n${scheduleTime(entry.item.startTime.toLocal())}–${scheduleTime(entry.item.endTime.toLocal())}',
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: entry.height >= 64 ? 3 : 1,
                                    style: AppDesign.caption.copyWith(
                                        color: AppDesign.primaryText)),
                              ),
                            )),
                            if (_editable(entry.item) &&
                                !entry.item.endTime.toLocal().isAfter(DateTime(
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
                                      dragStartBehavior: DragStartBehavior.down,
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
                      )),
              ])));
    });
  }
}
