import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/lists/sample_list.dart';
import '../common/press_scale.dart';
import '../common/tn_parts.dart';
import '../map/map_place_sheets.dart' show mapKeywordLabel, mapKeywordTone;
import '../places/place_keyword_icon.dart';

/// '장소 5개 · 자연, 맛집, 카페'
String get sampleListSummary {
  final keywords = {for (final place in SampleList.places) place.keyword}
      .take(3)
      .map(mapKeywordLabel)
      .join(', ');
  return '장소 ${SampleList.places.length}개 · $keywords';
}

/// 리스트가 하나도 없을 때 홈에 보여 주는 예시 카드와 만들기 버튼입니다.
class HomeSampleList extends StatelessWidget {
  const HomeSampleList(
      {super.key, required this.onBrowse, required this.onCreate});
  final VoidCallback onBrowse, onCreate;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PressScale(
            child: Semantics(
              button: true,
              label: '예시 리스트, ${SampleList.name}, $sampleListSummary. 둘러보기',
              excludeSemantics: true,
              child: Material(
                color: TN.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TN.radiusLg),
                    side: TN.hairline),
                child: InkWell(onTap: onBrowse, child: _content()),
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: onCreate,
              style: tnPrimaryButton(),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('내 리스트 만들기')),
        ]),
      );

  Widget _content() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                TN.cardPadding, 14, TN.cardPadding, 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                TNTag('예시', primary: true),
                SizedBox(width: 8),
                Expanded(
                    child: Text(SampleList.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.headlineSm)),
              ]),
              const SizedBox(height: 4),
              Text(sampleListSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TN.bodySm.copyWith(fontSize: 13)),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (index, place)
                    in SampleList.places.take(3).indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(child: _place(place)),
                ],
              ]),
            ]),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child:
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(
                  child: Text('예시 리스트 둘러보기',
                      style: TN.labelLg
                          .copyWith(fontSize: 13, color: TN.primary))),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded,
                  size: 17, color: TN.primary),
            ]),
          ),
        ],
      );

  Widget _place(SamplePlace place) {
    final (background, foreground) =
        tnToneColors(mapKeywordTone(place.keyword));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
          height: 84,
          width: double.infinity,
          decoration: BoxDecoration(
              color: background, borderRadius: BorderRadius.circular(10)),
          child: Icon(placeKeywordIcon(place.keyword),
              size: 24, color: foreground)),
      const SizedBox(height: 6),
      Text(place.name,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: TN.bodySm),
    ]);
  }
}
