import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/markers/place_keywords.dart';
import '../common/dashed_border.dart';
import '../common/press_scale.dart';
import '../common/tn_parts.dart';
import '../map/map_place_sheets.dart' show mapKeywordLabel;

/// 홈의 작은 장소 칸에 쓰는 '카페 · 성동구'입니다.
/// 알 수 없는 쪽은 빼고, 둘 다 모르면 빈 글자입니다.
String homePlaceSubtitle(String keyword, String address) {
  final known = canonicalPlaceKeyword(keyword);
  return [
    if (known != null) mapKeywordLabel(known),
    if (homePlaceDistrict(address) case final district?) district,
  ].join(' · ');
}

/// 국내 주소에서 시·군·구를 고릅니다. 세종처럼 구가 없으면 시 이름을 줍니다.
/// 국내 주소로 보이지 않으면 null입니다.
String? homePlaceDistrict(String address) {
  final words = address
      .split(RegExp(r'[\s,]+'))
      .where((word) => word.isNotEmpty && word != '대한민국')
      .toList();
  if (words.length > 1 && RegExp(r'^[가-힣]+[시군구]$').hasMatch(words[1])) {
    return words[1];
  }
  final first = words.firstOrNull;
  if (first == null || !RegExp(r'^[가-힣]+[시군구]$').hasMatch(first)) {
    return null;
  }
  return first.replaceFirst(RegExp(r'(특별자치시|특별시|광역시)$'), '시');
}

/// 아직 저장한 것이 없을 때 시작하는 방법을 알려 주는 점선 줄입니다.
class HomeSavedStartRow extends StatelessWidget {
  /// 지도에서 장소를 직접 고르는 길입니다.
  const HomeSavedStartRow.places({super.key, required this.onTap})
      : icon = Icons.place_outlined,
        tone = TNTone.primary,
        title = '지도에서 장소 고르기',
        message = '마음에 드는 곳을 직접 눌러 저장해요';

  /// 글 링크를 넣어 장소를 찾는 길입니다.
  const HomeSavedStartRow.links({super.key, required this.onTap})
      : icon = Icons.link_rounded,
        tone = TNTone.warm,
        title = '링크로 장소 찾기',
        message = '인스타·블로그 글을 넣으면 장소를 찾아 줘요';

  final IconData icon;
  final TNTone tone;
  final String title, message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tnToneColors(tone);
    return PressScale(
      child: Semantics(
        button: true,
        label: '$title, $message',
        excludeSemantics: true,
        child: DashedCard(
          color: TN.outlineVariant,
          background: TN.surface,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              TNLead(icon,
                  size: 48, background: background, foreground: foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text(message, style: TN.bodySm),
                    ]),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded,
                  size: 20, color: TN.outline),
            ]),
          ),
        ),
      ),
    );
  }
}
