import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/lists/list_model.dart';
import '../common/dashed_border.dart';
import '../common/press_scale.dart';
import '../common/tn_parts.dart';
import '../map/map_place_sheets.dart' show mapKeywordLabel, mapKeywordTone;
import '../places/place_keyword_icon.dart';

/// 홈 리스트 카드의 너비와 그림 높이입니다. 빈 자리와 스켈레톤도 함께 씁니다.
const homeListCardWidth = 272.0, homeListCoverHeight = 128.0;

/// 홈의 여행 리스트 카드입니다.
/// 그림 위에는 함께하는 사람을, 아래에는 어떤 장소를 모았는지 보여 줍니다.
class HomeListCard extends StatelessWidget {
  const HomeListCard({super.key, required this.list, required this.onTap});
  final ListModel list;
  final VoidCallback onTap;

  /// '장소 12개 · 관광명소, 카페'
  String get _subtitle {
    final keywords = list.keywords.take(2).map(mapKeywordLabel).join(', ');
    return [
      '장소 ${list.markerCount}개',
      if (keywords.isNotEmpty) keywords,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final people = list.collaboratorCount + 1;
    final keyword = list.keywords.firstOrNull;
    final (background, foreground) = tnToneColors(mapKeywordTone(keyword));
    return SizedBox(
      width: homeListCardWidth,
      child: PressScale(
        child: Semantics(
          button: true,
          label:
              '${list.name}, $_subtitle${people > 1 ? ', $people명' : ''}. 리스트 열기',
          excludeSemantics: true,
          child: Material(
            color: TN.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TN.radiusLg),
                side: TN.hairline),
            child: InkWell(
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 홈을 열 때마다 리스트 수만큼 유료 사진을 부르지 않도록
                  // 사진 대신 종류 아이콘을 보여 줍니다.
                  Container(
                    height: homeListCoverHeight,
                    color: background,
                    child: Stack(children: [
                      Center(
                          child: Icon(placeKeywordIcon(keyword),
                              size: 32, color: foreground)),
                      if (people > 1)
                        Positioned(
                            right: 10, bottom: 10, child: _People(people)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        TN.cardPadding, 12, TN.cardPadding, 14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(list.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.headlineSm),
                          const SizedBox(height: 4),
                          Text(_subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.bodySm.copyWith(fontSize: 13)),
                        ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 함께하는 사람을 세 명까지 겹쳐 보여 줍니다.
class _People extends StatelessWidget {
  const _People(this.count);
  final int count;

  static const _tones = [TNTone.primary, TNTone.warm, TNTone.neutral];

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(1, _tones.length);
    return SizedBox(
      width: 28 + (shown - 1) * 20,
      height: 28,
      child: Stack(children: [
        for (var i = 0; i < shown; i++)
          Positioned(
            left: i * 20.0,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: tnToneColors(_tones[i]).$1,
                  shape: BoxShape.circle,
                  border: Border.all(color: TN.surface, width: 2)),
              child: Icon(Icons.person_rounded,
                  size: 15, color: tnToneColors(_tones[i]).$2),
            ),
          ),
      ]),
    );
  }
}

/// 리스트가 하나도 없을 때, 카드가 들어올 자리를 점선으로 보여 줍니다.
class HomeListEmpty extends StatelessWidget {
  const HomeListEmpty({super.key, required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: homeListCardWidth,
              child: PressScale(
                child: Semantics(
                  button: true,
                  label: '첫 여행 리스트 만들기',
                  excludeSemantics: true,
                  child: DashedCard(
                    color: TN.outlineVariant,
                    background: TN.surface,
                    onTap: onCreate,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 172),
                      child: Padding(
                        padding: const EdgeInsets.all(TN.cardPadding),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const TNLead(Icons.add_rounded,
                                  size: 44,
                                  circle: true,
                                  background: TN.primary,
                                  foreground: TN.onPrimary),
                              const SizedBox(height: 10),
                              Text('첫 여행 리스트 만들기',
                                  textAlign: TextAlign.center,
                                  style:
                                      TN.titleMd.copyWith(color: TN.primary)),
                              const SizedBox(height: 4),
                              const Text('예: 강릉 겨울 바다 여행',
                                  textAlign: TextAlign.center,
                                  style: TN.bodySm),
                            ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const ExcludeSemantics(
              child: SizedBox(
                width: homeListCardWidth,
                child: DashedCard(
                  color: Color(0xFFD9DDE0),
                  strokeWidth: 1,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 34),
                      child: Icon(Icons.luggage_outlined,
                          size: 32, color: TN.outlineVariant),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}
