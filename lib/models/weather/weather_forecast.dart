class ForecastDay {
  const ForecastDay(
      {required this.date,
      this.condition,
      this.low,
      this.high,
      this.rainProbability,
      this.source});
  final DateTime date;
  final String? condition, source;
  final double? low, high;
  final int? rainProbability;

  /// 날씨나 기온 가운데 하나라도 받았는지입니다.
  bool get hasData => condition != null || low != null || high != null;

  /// 좁은 자리에 쓰는 짧은 날씨 이름입니다.
  /// 중기예보는 '맑음 / 구름많고 비'처럼 길게 와서, 외출에 영향이 큰
  /// 비·눈을 먼저 보여 줍니다. 알 수 없으면 null입니다.
  String? get shortCondition {
    final text = condition;
    if (text == null) return null;
    final rain = text.contains('비') || text.contains('소나기');
    final snow = text.contains('눈');
    if (rain && snow) return '비/눈';
    if (rain) return '비';
    if (snow) return '눈';
    if (text.contains('흐')) return '흐림';
    if (text.contains('구름')) return '구름';
    if (text.contains('맑')) return '맑음';
    return null;
  }
}

/// 고른 날짜의 예보를 지금 어떻게 보여 줄지 나타냅니다.
enum DayForecastStatus {
  loading,

  /// 불러오지 못해 다시 시도할 수 있는 상태입니다.
  failed,

  /// 아직 예보가 나오지 않은 날입니다.
  none,
  ready,
}

class WeeklyWeather {
  const WeeklyWeather(
      {required this.days, required this.midRegion, this.notice});
  final List<ForecastDay> days;
  final String midRegion;
  final String? notice;
}
