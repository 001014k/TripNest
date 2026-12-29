/// 장소를 저장하거나 지도에서 거를 때 고를 수 있는 키워드입니다. 화면에 보이는 순서와 같습니다.
/// 아이콘은 화면 쪽(`placeKeywordIcon`, `mapKeywordIcons`)에서 정합니다.
const placeKeywords = <String>[
  '카페',
  '호텔',
  '사진',
  '음식점',
  '전시회',
  '자연',
  '관광명소',
  '쇼핑',
  '체험',
];

/// 저장된 카테고리나 외부 장소 분류를 [placeKeywords] 중 하나로 맞춥니다.
/// '맛집'·'식당' → 음식점, '숙소' → 호텔, '관광지' → 관광명소, '공원' → 자연처럼
/// 별칭과 포함 단어를 한곳에서 처리해, 화면마다 아이콘이나 묶음이 달라지지 않게 합니다.
/// 어느 키워드에도 해당하지 않으면 null입니다.
String? canonicalPlaceKeyword(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return null;
  if (placeKeywords.contains(text)) return text;
  for (final (keyword, words) in _aliases) {
    if (words.any(text.contains)) return keyword;
  }
  return null;
}

// 앞에서부터 먼저 맞는 키워드를 씁니다.
const _aliases = <(String, List<String>)>[
  ('카페', ['카페']),
  ('음식점', ['맛집', '음식', '식당']),
  ('호텔', ['호텔', '숙소']),
  ('전시회', ['전시']),
  ('사진', ['사진']),
  ('관광명소', ['관광', '명소']),
  ('자연', ['자연', '공원']),
  ('쇼핑', ['쇼핑']),
  ('체험', ['체험']),
];

/// 지도 핀에 그릴 그림 이름입니다. 해당하는 키워드가 없으면 기본 핀('place')입니다.
String placeMarkerAsset(String? keyword) =>
    switch (canonicalPlaceKeyword(keyword)) {
      '카페' => 'cafe',
      '호텔' => 'hotel',
      '사진' => 'photo',
      '음식점' => 'restaurant',
      '전시회' => 'exhibition',
      '자연' => 'nature',
      '관광명소' => 'landmark',
      '쇼핑' => 'shopping',
      '체험' => 'activity',
      _ => 'place',
    };
