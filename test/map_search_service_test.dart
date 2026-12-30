import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/map/map_search_service.dart';

void main() {
  test(
      'HTTP failure does not cache an empty result; successful reads are cached',
      () async {
    var calls = 0;
    final service = MapSearchService(
        apiKey: 'test',
        client: MockClient((request) async {
          calls++;
          if (calls == 1) return http.Response('{}', 503);
          return http.Response(
              '{"places":[{"id":"a","location":{"latitude":37,"longitude":127}},{"id":"b","location":{"latitude":37,"longitude":127}}]}',
              200);
        }));
    await expectLater(service.search('cafe', 37, 127), throwsStateError);
    expect(await service.search('cafe', 37, 127), hasLength(1));
    expect(await service.search('cafe', 37, 127), hasLength(1));
    expect(calls, 2);
    await service.search('cafe', 38, 127);
    expect(calls, 3);
  });
  test('Timeout releases pending cache entry for retry', () async {
    var calls = 0;
    final service = MapSearchService(
        apiKey: 'test',
        timeout: const Duration(milliseconds: 10),
        client: MockClient((_) {
          calls++;
          if (calls == 1) return Completer<http.Response>().future;
          return Future.value(http.Response('{}', 200));
        }));
    await expectLater(
        service.search('a', 0, 0), throwsA(isA<TimeoutException>()));
    expect(await service.search('a', 0, 0), isEmpty);
    expect(calls, 2);
  });
}
