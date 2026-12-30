import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/schedule/schedule_browser.dart';

void main() {
  test('같은 날 일정은 날짜를 한 번만 표시합니다', () {
    expect(
        scheduleRange(DateTime(2026, 12, 18, 10), DateTime(2026, 12, 18, 11)),
        '2026.12.18 10:00–11:00');
    expect(scheduleRange(DateTime(2026, 12, 18, 22), DateTime(2026, 12, 19, 1)),
        '2026.12.18 22:00 – 2026.12.19 01:00');
  });

  test('달을 옮겨도 선택한 일을 유지하고 없는 날은 말일로 맞춥니다', () {
    expect(scheduleSameDayIn(DateTime(2027, 1), DateTime(2026, 12, 18)),
        DateTime(2027, 1, 18));
    expect(scheduleSameDayIn(DateTime(2027, 2), DateTime(2027, 1, 31)),
        DateTime(2027, 2, 28));
  });
}
