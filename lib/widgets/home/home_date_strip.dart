import 'package:flutter/material.dart';

class HomeDateStrip extends StatelessWidget {
  const HomeDateStrip(
      {super.key,
      required this.start,
      required this.selected,
      required this.onSelect,
      required this.onPickMonth,
      this.onViewAll,
      this.showHeader = true,
      this.onDark = false});
  final bool showHeader;
  final bool onDark;
  final DateTime start, selected;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onPickMonth;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) => Column(children: [
        if (showHeader) Row(children: [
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
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            constraints: const BoxConstraints(minWidth: 112, maxHeight: 320),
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
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
            height: 78 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
            child: LayoutBuilder(
                builder: (context, constraints) => ListView.builder(
                    key: ValueKey(start),
                    scrollDirection: Axis.horizontal,
                    itemCount: 31,
                    itemBuilder: (context, index) {
                      final date =
                          DateTime(start.year, start.month, start.day + index);
                      final active = DateUtils.isSameDay(date, selected);
                      final darkBackground = onDark && !active;
                      final color = date.weekday == DateTime.saturday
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
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 0),
                          child: Semantics(
                              selected: active,
                              button: true,
                              label: '${date.month}월 ${date.day}일',
                              child: Material(
                                  color: active
                                      ? Colors.white
                                      : onDark
                                          ? const Color(0xFF575759)
                                          : Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    side: active
                                        ? const BorderSide(
                                            color: Color(0xFFE0E0E5))
                                        : BorderSide.none,
                                  ),
                                  child: InkWell(
                                      onTap: () => onSelect(date),
                                      borderRadius: BorderRadius.circular(22),
                                      child: SizedBox(
                                          width: (constraints.maxWidth / 5 - 8)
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
                                                        fontSize: 13,
                                                        color: color)),
                                                const SizedBox(height: 4),
                                                Text('${date.day}',
                                                    style: TextStyle(
                                                        fontSize: 20,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: color)),
                                              ]))))));
                    }))),
      ]);
}
