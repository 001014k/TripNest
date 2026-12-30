/// DB의 이름·주소 칸에 Google에서 받은 글자 대신 넣는 장소 ID 표기입니다.
///
/// Google 정책상 가게 이름·주소는 저장할 수 없지만 장소 ID는 기한 없이 저장할
/// 수 있습니다. 화면에 보여 줄 때는 [PlaceTextResolver]가 이름·주소로 바꿉니다.
/// 사용자가 직접 쓴 이름은 이 표기를 쓰지 않고 그대로 저장합니다.
class PlaceReference {
  const PlaceReference._();

  /// 검색한 장소입니다. 이름·주소·좌표가 모두 Google에서 왔습니다.
  static const placePrefix = 'google-place:';

  /// 지도에서 직접 찍은 위치의 주소입니다. 좌표는 사용자가 고른 것입니다.
  static const addressPrefix = 'google-address:';

  static final _pattern =
      RegExp(r'google-(?:place|address):([A-Za-z0-9_-]{4,})');

  static String place(String id) => '$placePrefix$id';
  static String address(String id) => '$addressPrefix$id';

  /// 값 전체가 장소 ID 표기일 때만 그 ID입니다.
  static String? idOf(Object? value) {
    if (value is! String) return null;
    final text = value.trim();
    final match = _pattern.matchAsPrefix(text);
    return match != null && match.end == text.length ? match.group(1) : null;
  }

  static bool isReference(Object? value) => idOf(value) != null;

  /// 검색어 어딘가에 장소 ID 표기가 있으면 그 ID입니다.
  /// 이름이 지도에서 찍은 주소보다 정확하므로 장소 표기를 먼저 고릅니다.
  static String? idIn(String query) {
    final matches = _pattern.allMatches(query);
    if (matches.isEmpty) return null;
    return matches
        .firstWhere((m) => m.group(0)!.startsWith(placePrefix),
            orElse: () => matches.first)
        .group(1);
  }

  /// 이름을 조회하지 않는 곳에서 장소 ID가 그대로 보이지 않게 합니다.
  static String visible(Object? value, {String fallback = ''}) {
    final text = value?.toString() ?? '';
    return text.isEmpty || isReference(text) ? fallback : text;
  }
}
