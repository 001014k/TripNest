import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/services/infrastructure/server_time.dart';

void main() {
  test('시간대 표시가 없는 서버 시각은 UTC로 읽는다', () {
    // 한국 시각 2027년 1월 2일 오전 8시 30분에 저장한 값입니다.
    final time = parseServerTime('2027-01-01T23:30:00.123456')!;
    expect(time, DateTime.utc(2027, 1, 1, 23, 30, 0, 123, 456));
    final korea = time.add(const Duration(hours: 9));
    expect((korea.month, korea.day, korea.hour), (1, 2, 8));
  });

  test('시간대 표시가 있으면 그대로 따른다', () {
    final expected = DateTime.utc(2027, 1, 1, 23, 30);
    expect(parseServerTime('2027-01-01T23:30:00+00:00'), expected);
    expect(parseServerTime('2027-01-01T23:30:00Z'), expected);
    expect(parseServerTime('2027-01-02T08:30:00+09:00'), expected);
  });

  test('읽을 수 없는 값은 null이다', () {
    expect(parseServerTime(null), isNull);
    expect(parseServerTime('내일'), isNull);
  });

  test('공유 링크는 다음 목록을 불러올 때 서버 시각을 그대로 돌려준다', () {
    final link = SharedLinkModel.fromMap({
      'user_id': 'u',
      'url': 'https://example.test',
      'created_at': '2027-01-01T23:30:00.123456',
    });
    expect(link.createdAt.toIso8601String(), '2027-01-01T23:30:00.123456Z');
  });
}
