import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';

/// 홈 날짜 줄 아래에 붙는 일정 카드입니다.
///
/// 위: 고른 날짜 · 일정 수 · 일정 추가
/// 가운데: 일정 [visibleItems]개까지, 없으면 빈 날 안내
/// 아래(헤어라인으로 구분): 일정 전체 보기
class HomeScheduleCard extends StatelessWidget {
  const HomeScheduleCard(
      {super.key,
      required this.dateLabel,
      required this.today,
      required this.count,
      required this.onAdd,
      required this.onViewAll,
      this.finished = false,
      this.children = const []});

  /// 카드에 바로 보여 주는 일정 수입니다. 나머지는 전체 보기에서 봅니다.
  static const visibleItems = 3;

  /// '오늘' 또는 '1월 5일 (화)'입니다.
  final String dateLabel;
  final bool today;

  /// 그날의 일정 수입니다. 오늘이면 아직 끝나지 않은 일정만 셉니다.
  final int count;

  /// 오늘 일정이 있었지만 모두 끝난 상태입니다.
  final bool finished;
  final VoidCallback onAdd, onViewAll;
  final List<Widget> children;

  String get _countLabel => count > 0
      ? '${today ? '남은 일정' : '일정'} $count개'
      : finished
          ? '남은 일정 없음'
          : '일정 없음';

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        child: Material(
          type: MaterialType.transparency,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(),
            if (count > 0) ...children else _empty(),
            const SizedBox(height: 8),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            _footer(),
          ]),
        ),
      );

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(TN.cardPadding, 10, 8, 4),
        child: Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(text: dateLabel, children: [
                const TextSpan(
                    text: ' · ',
                    style: TextStyle(
                        color: TN.outline, fontWeight: FontWeight.w400)),
                TextSpan(
                    text: _countLabel,
                    style: TextStyle(
                        color: count > 0 ? TN.primary : TN.onSurfaceVariant)),
              ]),
              style: TN.titleMd,
            ),
          ),
          TextButton.icon(
              onPressed: onAdd,
              style: TextButton.styleFrom(
                  foregroundColor: TN.primary,
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('일정 추가')),
        ]),
      );

  Widget _empty() => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 104),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: TN.cardPadding),
          child: Row(children: [
            Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TN.radiusMd)),
                child: Icon(
                    finished
                        ? Icons.check_rounded
                        : Icons.calendar_today_outlined,
                    size: 22,
                    color: TN.primary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        finished
                            ? '오늘 일정을 모두 마쳤어요'
                            : today
                                ? '오늘은 일정이 없어요'
                                : '아직 비어 있는 날이에요',
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text(
                        finished
                            ? '지난 일정은 일정 전체 보기에서 볼 수 있어요'
                            : '가고 싶은 곳을 일정으로 남겨 보세요',
                        style: TN.bodySm),
                  ]),
            ),
          ]),
        ),
      );

  Widget _footer() {
    final more = count - visibleItems;
    return TextButton(
      onPressed: onViewAll,
      style: TextButton.styleFrom(
          foregroundColor: TN.onSurfaceVariant,
          minimumSize: const Size.fromHeight(44),
          shape: const RoundedRectangleBorder(),
          textStyle:
              const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
            child: Text(more > 0 ? '외 $more개 더 · 일정 전체 보기' : '일정 전체 보기')),
        const SizedBox(width: 2),
        const Icon(Icons.chevron_right_rounded, size: 17, color: TN.outline),
      ]),
    );
  }
}
