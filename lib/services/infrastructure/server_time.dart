/// 서버가 보낸 시각을 읽습니다. 읽을 수 없으면 null입니다.
///
/// 저장한 장소·알림·친구 요청·공유 링크의 시각은 UTC로 저장되지만 시간대 표시가
/// 없습니다. DateTime.parse는 이런 값을 휴대폰 시각으로 읽어 한국에서는 9시간
/// 이르게 보이므로, 표시가 없으면 UTC로 읽습니다.
/// 돌려주는 값은 늘 UTC이니 화면에 적을 때는 toLocal()로 바꿔 주세요.
DateTime? parseServerTime(Object? value) {
  final time = DateTime.tryParse(value?.toString() ?? '');
  if (time == null || time.isUtc) return time;
  return DateTime.utc(time.year, time.month, time.day, time.hour, time.minute,
      time.second, time.millisecond, time.microsecond);
}
