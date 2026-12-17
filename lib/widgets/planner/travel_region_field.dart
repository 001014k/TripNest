import 'package:flutter/material.dart';
import '../../design/app_design.dart';

/// 자주 찾는 지역을 기기에서 추천합니다. 목록에 없는 지역도 직접 입력할 수 있습니다.
class TravelRegionField extends StatelessWidget {
  const TravelRegionField(
      {super.key,
      required this.controller,
      required this.onChanged,
      this.onSubmitted});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  static const regions = [
    '서울 종각',
    '서울 종로',
    '서울 종로3가',
    '서울 성수동',
    '서울 홍대',
    '서울 연남동',
    '서울 강남',
    '서울 잠실',
    '서울 여의도',
    '서울 익선동',
    '서울 북촌',
    '서울 이태원',
    '서울 망원동',
    '부산 해운대',
    '부산 광안리',
    '부산 서면',
    '인천 송도',
    '인천 영종도',
    '대구 동성로',
    '대전',
    '광주',
    '울산',
    '세종',
    '수원',
    '용인',
    '성남 판교',
    '가평',
    '양평',
    '파주',
    '강릉',
    '속초',
    '양양',
    '춘천',
    '평창',
    '원주',
    '전주',
    '군산',
    '여수',
    '순천',
    '목포',
    '담양',
    '경주',
    '포항',
    '안동',
    '통영',
    '거제',
    '남해',
    '청주',
    '충주',
    '제천',
    '단양',
    '천안',
    '공주',
    '부여',
    '태안',
    '제주 제주시',
    '제주 서귀포',
    '제주 애월',
    '제주 성산',
  ];

  static List<String> suggestions(String query) {
    final value = query.trim().replaceAll(' ', '').toLowerCase();
    if (value.isEmpty) return const [];
    return regions
        .where((region) =>
            region.replaceAll(' ', '').toLowerCase().contains(value) &&
            region != query.trim())
        .take(6)
        .toList();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final matches = suggestions(value.text);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                    controller: controller,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                        labelText: '여행 지역',
                        hintText: '예: 종각, 강릉, 서울 성수동',
                        helperText: '추천 지역을 선택하거나 원하는 지역을 직접 입력하세요.',
                        helperMaxLines: 2,
                        prefixIcon: Icon(Icons.location_on_outlined))),
                if (matches.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('추천 지역', style: AppDesign.caption),
                  Wrap(spacing: 6, children: [
                    for (final region in matches)
                      ActionChip(
                          label: Text(region),
                          onPressed: () {
                            controller.value = TextEditingValue(
                                text: region,
                                selection: TextSelection.collapsed(
                                    offset: region.length));
                            onChanged(region);
                            FocusScope.of(context).unfocus();
                          }),
                  ]),
                ],
              ]);
        },
      );
}
