import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/markers/place_keywords.dart';

/// 지도 키워드 칩과 키워드 시트에서 쓰는 아이콘입니다. 순서는 [placeKeywords]와 같아요.
/// 지도 핀(`MarkerIconService`)에 그려지는 아이콘과 같은 모양을 씁니다.
final Map<String, IconData> mapKeywordIcons = {
  for (final keyword in placeKeywords) keyword: _mapIcon(keyword),
};

IconData _mapIcon(String keyword) => switch (keyword) {
      '카페' => Icons.local_cafe,
      '호텔' => Icons.hotel,
      '사진' => Icons.camera_alt,
      '음식점' => Icons.restaurant,
      // 지도 핀과 같은 그림을 써서 칩과 핀이 서로 다르게 보이지 않게 합니다.
      '전시회' => Icons.image_outlined,
      '자연' => Icons.park_outlined,
      '관광명소' => Icons.account_balance_outlined,
      '쇼핑' => Icons.shopping_bag_outlined,
      '체험' => Icons.local_activity_outlined,
      _ => Icons.place_outlined,
    };

/// 목록·카드·상세 화면에서 쓰는 외곽선 아이콘입니다.
/// '맛집', '숙소', '관광지'처럼 별칭이나 포함 단어도 [canonicalPlaceKeyword]로 맞춰 같은 아이콘을 보여 줘요.
IconData placeKeywordIcon(String? keyword) =>
    switch (canonicalPlaceKeyword(keyword)) {
      '카페' => Icons.coffee_outlined,
      '음식점' => Icons.restaurant_outlined,
      '호텔' => Icons.bed_outlined,
      '사진' => Icons.camera_alt_outlined,
      '전시회' => Icons.image_outlined,
      '관광명소' => Icons.account_balance_outlined,
      '자연' => Icons.park_outlined,
      '쇼핑' => Icons.shopping_bag_outlined,
      '체험' => Icons.local_activity_outlined,
      _ => Icons.place_outlined,
    };

/// 목록의 작은 칸(48pt 이하)에 사진 대신 넣는 카테고리 아이콘입니다.
/// 작은 사진마다 Google 사진 요금이 들지 않도록 외부 요청 없이 그립니다.
class PlaceKeywordThumbnail extends StatelessWidget {
  const PlaceKeywordThumbnail({super.key, this.keyword});
  final String? keyword;

  @override
  Widget build(BuildContext context) => ColoredBox(
      color: TN.surfaceContainerLow,
      child: Center(
          child: Icon(placeKeywordIcon(keyword), size: 22, color: TN.primary)));
}
