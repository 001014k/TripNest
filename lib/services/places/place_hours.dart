/// Google Places는 일요일을 0으로 표시하고 시·분 필드를 구분합니다.
class PlaceHours {
  static const days = ['일요일', '월요일', '화요일', '수요일', '목요일', '금요일', '토요일'];
  static const english = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday'
  ];

  static List<String> weekly(Map<String, dynamic>? hours) => [
        for (final day in [1, 2, 3, 4, 5, 6, 0])
          '${days[day]}\n${forDay(hours, day)}'
      ];

  /// "영업 중 · 오늘 10:00 - 19:00"처럼 오늘 영업 시간을 한 줄로 적습니다.
  /// 영업 시간 정보가 없으면 null입니다.
  static String? todayLabel(Map<String, dynamic>? place) {
    final raw = place?['currentOpeningHours'] ?? place?['regularOpeningHours'];
    if (raw is! Map) return null;
    final hours = Map<String, dynamic>.from(raw);
    final open = hours['openNow'];
    return [
      if (open is bool) open ? '영업 중' : '영업 종료',
      '오늘 ${forDay(hours, DateTime.now().weekday % 7)}',
    ].join(' · ');
  }

  static String forDay(Map<String, dynamic>? hours, int day) {
    if (hours == null) return '영업시간 정보 없음';
    for (final description in (hours['weekdayDescriptions'] as List? ?? [])) {
      final text = description.toString();
      final match = RegExp(
              '^(?:${days[day]}|${english[day]})\\s*[:：]\\s*(.*)\$',
              caseSensitive: false)
          .firstMatch(text);
      if (match != null) return match.group(1)!;
    }
    final periods = hours['periods'] as List?;
    if (periods == null) return '영업시간 정보 없음';
    final intervals = <String>[];
    for (final period in periods) {
      final open = period['open'] as Map?;
      final close = period['close'] as Map?;
      if (open == null) continue;
      if (open['day'] == 0 &&
          open['hour'] == 0 &&
          (open['minute'] ?? 0) == 0 &&
          close == null) {
        return '24시간 영업';
      }
      if (open['day'] != day) continue;
      final start = _time(open);
      if (start == null) continue;
      final end = close == null ? null : _time(close);
      intervals.add(end == null
          ? '$start ~'
          : '$start - ${close!['day'] != day ? '다음날 ' : ''}$end');
    }
    return intervals.isEmpty ? '휴무' : intervals.join(', ');
  }

  static String? _time(Map point) {
    if (point['hour'] is! num) return null;
    return '${point['hour'].toString().padLeft(2, '0')}:${(point['minute'] ?? 0).toString().padLeft(2, '0')}';
  }
}
