import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/lists/sample_list.dart';
import '../../navigation/app_tab_shell.dart';
import '../../widgets/common/tn_parts.dart';
import '../../widgets/home/home_sample_list.dart' show sampleListSummary;
import '../../widgets/map/map_place_sheets.dart'
    show mapKeywordLabel, mapKeywordTone;
import '../../widgets/places/place_keyword_icon.dart';

/// 리스트가 어떤 모습인지 미리 보여 주는 보기 전용 화면입니다.
/// 장소를 눌러도 상세로 가지 않아 유료 사진이나 장소 정보를 부르지 않습니다.
class SampleListView extends StatelessWidget {
  const SampleListView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TN.canvas,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            const TNSubAppBar(),
            Expanded(
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      TN.pageMargin, 4, TN.pageMargin, 32),
                  children: [
                    const Align(
                        alignment: Alignment.centerLeft,
                        child: TNTag('예시', primary: true)),
                    const SizedBox(height: 8),
                    Semantics(
                        header: true,
                        child: const Text(SampleList.name,
                            style: TN.headlineLg)),
                    const SizedBox(height: 4),
                    Text(sampleListSummary, style: TN.bodyMd),
                    const SizedBox(height: 16),
                    _notice(),
                    const SizedBox(height: 28),
                    Semantics(
                        header: true,
                        child: Text('담긴 장소 ${SampleList.places.length}',
                            style: TN.headlineMd)),
                    const SizedBox(height: 12),
                    _places(),
                    const SizedBox(height: 32),
                    Semantics(
                        header: true,
                        child: const Text('내 리스트로는 이런 걸 할 수 있어요',
                            style: TN.headlineMd)),
                    const SizedBox(height: 16),
                    _feature(Icons.map_outlined, '지도에서 한눈에 보기',
                        '담은 장소를 지도에서 보고 방문 순서를 정해요'),
                    const SizedBox(height: 16),
                    _feature(Icons.person_add_alt_1_outlined, '친구와 함께 만들기',
                        '친구를 초대해 같이 장소를 담아요'),
                    const SizedBox(height: 16),
                    _feature(Icons.event_available_outlined, '한 번에 일정으로 옮기기',
                        '담은 장소를 날짜에 맞춰 넣어요'),
                  ]),
            ),
          ]),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
              color: TN.canvas,
              border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  TN.pageMargin, 12, TN.pageMargin, 12),
              child: FilledButton.icon(
                  onPressed: () => AppTabController.open(context, '/map'),
                  style: tnPrimaryButton(height: 52),
                  icon: const Icon(Icons.place_outlined, size: 20),
                  label: const Text('지도에서 장소 고르기')),
            ),
          ),
        ),
      );

  Widget _notice() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.visibility_outlined,
              size: 18, color: TN.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
              child: Text('둘러보기용이라 내 리스트에 저장되지 않아요.',
                  style: TN.bodyMd.copyWith(fontSize: 13, height: 19 / 13))),
        ]),
      );

  Widget _places() => Container(
        decoration: TN.card(),
        child: Column(children: [
          for (final (index, place) in SampleList.places.indexed) ...[
            if (index > 0)
              const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: TN.cardPadding, vertical: 12),
              child: Row(children: [
                TNThumb(
                    icon: placeKeywordIcon(place.keyword),
                    tone: mapKeywordTone(place.keyword),
                    size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(place.name, style: TN.titleMd),
                        const SizedBox(height: 4),
                        Text(place.note, style: TN.bodySm),
                      ]),
                ),
                const SizedBox(width: 8),
                TNTag(mapKeywordLabel(place.keyword)),
              ]),
            ),
          ],
        ]),
      );

  Widget _feature(IconData icon, String title, String message) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: TN.primary),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TN.titleMd),
            const SizedBox(height: 2),
            Text(message, style: TN.bodySm),
          ]),
        ),
      ]);
}
