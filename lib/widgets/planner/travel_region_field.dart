import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';

/// 자주 찾는 지역을 기기에서 추천합니다. 목록에 없는 지역도 직접 입력할 수 있습니다.
class TravelRegionField extends StatelessWidget {
  const TravelRegionField(
      {super.key,
      required this.controller,
      required this.onChanged,
      this.onSubmitted,
      this.showPopular = false});
  final TextEditingController controller;

  /// 입력과 맞는 지역이 없을 때 인기 지역을 대신 보여줄지 정합니다(테마 여행 시트).
  final bool showPopular;
  static const popular = ['서울 성수동', '부산 해운대', '제주 애월'];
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
          final typed = suggestions(value.text);
          final matches = typed.isNotEmpty || !showPopular
              ? typed
              : popular.where((r) => r != value.text.trim()).toList();
          OutlineInputBorder border(Color color, double width) =>
              OutlineInputBorder(
                  borderRadius: BorderRadius.circular(TN.radiusMd),
                  borderSide: BorderSide(color: color, width: width));
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('여행 지역',
                    style: TextStyle(
                        fontSize: 13,
                        height: 18 / 13,
                        fontWeight: FontWeight.w600,
                        color: TN.onSurface)),
                const SizedBox(height: 8),
                TextField(
                    controller: controller,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.done,
                    style: const TextStyle(fontSize: 15, color: TN.onSurface),
                    decoration: InputDecoration(
                        hintText: '예: 종각, 강릉, 서울 성수동',
                        hintStyle: const TextStyle(color: Color(0xFF6B7276)),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 15),
                        prefixIcon: const Icon(Icons.location_on_outlined,
                            size: 20, color: TN.primary),
                        enabledBorder: border(TN.outlineVariant, 1),
                        focusedBorder: border(TN.primary, 1.5),
                        border: border(TN.outlineVariant, 1))),
                if (matches.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  // 시안처럼 "추천 지역" 이름표 옆에 테두리 칩을 이어 붙여요.
                  Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(right: 2),
                          child: Text('추천 지역', style: TN.labelMd),
                        ),
                        for (final region in matches)
                          Material(
                            color: Colors.white,
                            shape: const StadiumBorder(
                                side: BorderSide(color: TN.outlineVariant)),
                            child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: () {
                                controller.value = TextEditingValue(
                                    text: region,
                                    selection: TextSelection.collapsed(
                                        offset: region.length));
                                onChanged(region);
                                FocusScope.of(context).unfocus();
                              },
                              child: Container(
                                constraints:
                                    const BoxConstraints(minHeight: 30),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(region,
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: TN.onSurfaceVariant)),
                                    ]),
                              ),
                            ),
                          ),
                      ]),
                ],
              ]);
        },
      );
}
