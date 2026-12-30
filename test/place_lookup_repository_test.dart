import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/services/places/places_service.dart';

void main() {
  Map<String, dynamic> place(String id) => {
        'id': id,
        'photos': [
          {'name': 'places/$id/photos/one'}
        ],
        'rating': 4.5
      };
  test('thumbnail discovery shares ID with new detail service instances',
      () async {
    var searches = 0;
    var details = 0;
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      if (request.method == 'POST') {
        searches++;
        return http.Response(
            jsonEncode({
              'places': [place('same')]
            }),
            200);
      }
      details++;
      return http.Response(jsonEncode(place('same')), 200);
    }));
    final thumbnail = await repository.lookup(
        'Cafe, Seoul', PlaceLookupRepository.photoFields);
    expect(PlaceLookupRepository.photoUrls(thumbnail), hasLength(1));
    final first = await PlacesService(repository: repository)
        .searchPlaceDetails('cafe seoul');
    final reopened = await PlacesService(repository: repository)
        .searchPlaceDetails('Cafe  Seoul');
    expect(first?['rating'], 4.5);
    expect(PlaceLookupRepository.photoUrls(reopened), hasLength(1));
    expect(searches, 1);
    expect(details, 3); // 방문할 때마다 내용은 새로 받고, 장소 식별 검색은 중복하지 않아요.
  });

  test('concurrent detail calls and photo request share the full response',
      () async {
    var calls = 0;
    final ready = Completer<void>();
    final pending = Completer<http.Response>();
    final repository = PlaceLookupRepository(client: MockClient((request) {
      calls++;
      ready.complete();
      return pending.future;
    }));
    repository.rememberId('one', 'id');
    repository.rememberId('alias', 'id');
    final a = PlacesService(repository: repository).searchPlaceDetails('one');
    final b = PlacesService(repository: repository).searchPlaceDetails('alias');
    await ready.future;
    final photos = repository.lookup('one', PlaceLookupRepository.photoFields);
    pending.complete(http.Response(jsonEncode(place('id')), 200));
    await Future.wait([a, b, photos]);
    expect(calls, 1);
  });

  test('simultaneous cold lookup uses one search and failure can retry',
      () async {
    var calls = 0;
    final repository = PlaceLookupRepository(client: MockClient((_) async {
      calls++;
      await Future<void>.delayed(Duration.zero);
      return calls == 1
          ? http.Response('{}', 503)
          : http.Response(
              jsonEncode({
                'places': [place('id')]
              }),
              200);
    }));
    final a = repository.lookup('same', PlaceLookupRepository.photoFields);
    final b = repository.lookup(' SAME ', PlaceLookupRepository.photoFields);
    await Future.wait([
      expectLater(a, throwsA(isA<PlacesLookupException>())),
      expectLater(b, throwsA(isA<PlacesLookupException>())),
    ]);
    expect(calls, 1);
    expect(await repository.lookup('same', PlaceLookupRepository.photoFields),
        isNotNull);
    expect(calls, 3); // 다시 검색 1회 + 사진 목록 1회
  });

  test('obsolete ID refreshes once and uses the replacement', () async {
    final paths = <String>[];
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path.endsWith('/old')) return http.Response('{}', 404);
      if (request.method == 'POST') {
        return http.Response(
            jsonEncode({
              'places': [place('new')]
            }),
            200);
      }
      return http.Response(jsonEncode(place('new')), 200);
    }));
    repository.rememberId('query', 'old');
    final result =
        await repository.lookup('query', PlaceLookupRepository.detailFields);
    expect(result?['id'], 'new');
    expect(
        paths, ['/v1/places/old', '/v1/places:searchText', '/v1/places/new']);
  });

  test('photo lookup asks Google only for free fields', () async {
    final requests = <http.Request>[];
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      requests.add(request);
      return http.Response(
          jsonEncode(request.method == 'POST'
              ? {
                  'places': [
                    {'id': 'id'}
                  ]
                }
              : place('id')),
          200);
    }));
    await repository.lookup('Cafe Seoul', PlaceLookupRepository.photoFields);
    await repository.lookup('Cafe Seoul', PlaceLookupRepository.photoFields);
    expect(requests.map((r) => r.method), ['POST', 'GET', 'GET']);
    // 아래 값에 항목이 늘어나면 유료 요청으로 바뀝니다.
    expect(requests.first.headers['X-Goog-FieldMask'], 'places.id');
    for (final request in requests.skip(1)) {
      expect(request.url.queryParameters['fields'], 'id,photos');
    }
  });

  test('unknown place stops after the free search', () async {
    var calls = 0;
    final repository = PlaceLookupRepository(client: MockClient((_) async {
      calls++;
      return http.Response('{"places":[]}', 200);
    }));
    expect(await repository.lookup('없는 곳', PlaceLookupRepository.photoFields),
        isNull);
    expect(calls, 1);
  });
}
