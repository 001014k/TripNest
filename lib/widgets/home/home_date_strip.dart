import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';

class HomeDateStrip extends StatelessWidget {
  const HomeDateStrip(
      {super.key,
      required this.start,
      required this.selected,
      required this.onSelect,
      required this.onPickMonth,
      this.onViewAll,
      this.showHeader = true,
      this.onDark = false,
      this.minimal = false,
      this.pills = false,
      this.trailing,
      this.eventDates = const {}});
  final bool showHeader;
  final bool onDark;

  /// Clean Minimal: 한 화면에 7일을 보여 주고 선택한 날짜를 틸로 채웁니다.
  final bool minimal;

  /// [pills]에서 제목 오른쪽에 놓을 위젯(날씨)입니다.
  final Widget? trailing;

  /// Clean Minimal 홈: "다가오는 일정" 제목 · 월 선택 · 44×68 알약 날짜.
  /// 선택한 날은 틸로 채우고, 일정이 있는 날은 아래 점으로 표시해요.
  final bool pills;

  /// 일정이 있는 날짜(시·분 없이)입니다. [pills]에서 점으로 보여 줘요.
  final Set<DateTime> eventDates;
  final DateTime start, selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onPickMonth;
  final VoidCallback? onViewAll;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  Widget _monthButton() => PopupMenuButton<int>(
        tooltip: '월 선택',
        position: PopupMenuPosition.under,
        color: TN.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusMd),
            side: TN.hairline),
        constraints: const BoxConstraints(minWidth: 112, maxHeight: 320),
        onSelected: onPickMonth,
        itemBuilder: (_) => List.generate(12, (index) {
          final month = index + 1;
          return PopupMenuItem<int>(
              value: month,
              child: Row(children: [
                Expanded(
                    child: Text('$month월',
                        style: TextStyle(
                            color: selected.month == month
                                ? TN.primary
                                : TN.onSurface,
                            fontWeight: selected.month == month
                                ? FontWeight.w600
                                : FontWeight.w400))),
                if (selected.month == month)
                  const Icon(Icons.check_rounded, size: 18, color: TN.primary),
              ]));
        }),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            // 연말에는 다음 해로 넘어가므로 연도까지 보여 줍니다.
            Text('${selected.year}년 ${selected.month}월',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: TN.onSurfaceVariant)),
            const SizedBox(width: 2),
            const Icon(Icons.expand_more_rounded,
                size: 18, color: TN.onSurfaceVariant),
          ]),
        ),
      );

  Widget _pillStrip(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (showHeader)
        // 글자가 커져 한 줄에 들어가지 않으면 날씨를 아래 줄로 내립니다.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                      header: true,
                      child: Text('다가오는 일정',
                          // 좁은 화면에서도 날씨와 한 줄에 놓이게 합니다.
                          style: MediaQuery.sizeOf(context).width < 380
                              ? TN.headlineLg.copyWith(fontSize: 24)
                              : TN.headlineLg)),
                  _monthButton(),
                ]),
            if (trailing != null) trailing!,
          ],
        ),
      SizedBox(
        height: 68 * scale,
        child: ListView.separated(
          key: ValueKey(start),
          scrollDirection: Axis.horizontal,
          itemCount: 31,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final date = DateTime(start.year, start.month, start.day + index);
            final active = DateUtils.isSameDay(date, selected);
            final hasEvent = eventDates.contains(DateUtils.dateOnly(date));
            final weekday = _weekdays[date.weekday - 1];
            final weekdayColor = active
                ? TN.onPrimary
                : date.weekday == DateTime.sunday
                    ? TN.error
                    : date.weekday == DateTime.saturday
                        ? const Color(0xFF3B6EA8)
                        : TN.onSurfaceVariant;
            return Semantics(
              selected: active,
              button: true,
              label:
                  '${date.month}월 ${date.day}일 $weekday요일${hasEvent ? ', 일정 있음' : ''}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onSelect(date),
                child: AnimatedContainer(
                  duration: TN.stateChange,
                  width: 44 * scale,
                  decoration: BoxDecoration(
                    color: active ? TN.primary : TN.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                        color: active ? TN.primary : TN.outlineVariant),
                  ),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(weekday,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: weekdayColor)),
                        const SizedBox(height: 2),
                        Text('${date.day}',
                            style: TN
                                .monoMd(
                                    color: active ? TN.onPrimary : TN.onSurface)
                                .copyWith(fontSize: 16)),
                        const SizedBox(height: 4),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasEvent
                                  ? (active ? TN.onPrimary : TN.primary)
                                  : Colors.transparent),
                        ),
                      ]),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => pills
      ? _pillStrip(context)
      : Column(children: [
          if (showHeader)
            Row(children: [
              Expanded(
                  child: Text('다가오는 일정',
                      style: TextStyle(
                          color: onDark ? Colors.white : null,
                          fontWeight: FontWeight.w600,
                          fontSize: 18))),
              if (onViewAll != null)
                TextButton(
                    onPressed: onViewAll,
                    style: TextButton.styleFrom(
                        foregroundColor: onDark ? Colors.white : null),
                    child: const Text('전체 보기')),
              PopupMenuButton<int>(
                tooltip: '월 선택',
                position: PopupMenuPosition.under,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                constraints:
                    const BoxConstraints(minWidth: 112, maxHeight: 320),
                onSelected: onPickMonth,
                itemBuilder: (_) => List.generate(12, (index) {
                  final month = index + 1;
                  return PopupMenuItem<int>(
                      value: month,
                      child: Row(children: [
                        Expanded(child: Text('$month월')),
                        if (selected.month == month)
                          const Icon(Icons.check, size: 18),
                      ]));
                }),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('${selected.month}월',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: onDark
                                    ? Colors.white
                                    : const Color(0xFF333338))),
                        Icon(Icons.keyboard_arrow_down,
                            size: 17, color: onDark ? Colors.white : null),
                      ])),
                ),
              ),
            ]),
          SizedBox(
              height: (minimal ? 64 : 78) *
                  MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
              child: LayoutBuilder(
                  builder: (context, constraints) => ListView.builder(
                      key: ValueKey(start),
                      scrollDirection: Axis.horizontal,
                      itemCount: 31,
                      itemBuilder: (context, index) {
                        final date = DateTime(
                            start.year, start.month, start.day + index);
                        final active = DateUtils.isSameDay(date, selected);
                        final darkBackground = onDark && !active;
                        final color = minimal
                            ? active
                                ? TN.onPrimary
                                : date.weekday == DateTime.sunday
                                    ? TN.error
                                    : date.weekday == DateTime.saturday
                                        ? const Color(0xFF1565C0)
                                        : TN.onSurface
                            : date.weekday == DateTime.saturday
                                ? (darkBackground
                                    ? const Color(0xFF90CAF9)
                                    : const Color(0xFF1565C0))
                                : date.weekday == DateTime.sunday
                                    ? (darkBackground
                                        ? const Color(0xFFFFABAB)
                                        : const Color(0xFFC62828))
                                    : active
                                        ? const Color(0xFF171719)
                                        : onDark
                                            ? Colors.white
                                            : const Color(0xFF3C3C42);
                        return Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: minimal ? 2 : 4, vertical: 0),
                            child: Semantics(
                                selected: active,
                                button: true,
                                label: '${date.month}월 ${date.day}일',
                                child: Material(
                                    animationDuration: TN.stateChange,
                                    color: minimal
                                        ? active
                                            ? TN.primary
                                            : Colors.transparent
                                        : active
                                            ? Colors.white
                                            : onDark
                                                ? const Color(0xFF575759)
                                                : Colors.transparent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: active && !minimal
                                          ? const BorderSide(
                                              color: Color(0xFFE0E0E5))
                                          : BorderSide.none,
                                    ),
                                    child: InkWell(
                                        onTap: () => onSelect(date),
                                        borderRadius: BorderRadius.circular(22),
                                        child: SizedBox(
                                            width: (minimal
                                                    ? constraints.maxWidth / 7 -
                                                        4
                                                    : constraints.maxWidth / 5 -
                                                        8)
                                                .clamp(32.0, 100.0),
                                            child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                      [
                                                        '월',
                                                        '화',
                                                        '수',
                                                        '목',
                                                        '금',
                                                        '토',
                                                        '일'
                                                      ][date.weekday - 1],
                                                      style: TextStyle(
                                                          fontSize:
                                                              minimal ? 12 : 13,
                                                          fontWeight: minimal
                                                              ? FontWeight.w500
                                                              : null,
                                                          color: color)),
                                                  SizedBox(
                                                      height: minimal ? 2 : 4),
                                                  Text('${date.day}',
                                                      style: TextStyle(
                                                          fontSize:
                                                              minimal ? 17 : 20,
                                                          fontWeight: minimal
                                                              ? FontWeight.w600
                                                              : FontWeight.w700,
                                                          fontFeatures: const [
                                                            FontFeature
                                                                .tabularFigures()
                                                          ],
                                                          color: color)),
                                                ]))))));
                      }))),
        ]);
}
