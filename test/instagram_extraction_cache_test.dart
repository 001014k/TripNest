import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/services/shared_links/instagram_extraction_cache.dart';
import 'package:fluttertrip/models/shared_links/link_place_preview_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const places = [
    LinkPlacePreview(
        url: '', title: '카페', address: '서울', latitude: 37, placeId: 'p1')
  ];
  test('동시 요청과 추적 URL, 재시작은 결과를 재사용하고 계정은 분리한다', () async {
    final cache = InstagramExtractionCache();
    final gate = Completer<List<LinkPlacePreview>>();
    var calls = 0;
    Future<List<LinkPlacePreview>> extract() {
      calls++;
      return gate.future;
    }

    final first =
        cache.get('a', 'https://instagram.com/reel/AbC/?igsh=x', extract);
    final second = cache.get('a', 'https://www.instagram.com/p/AbC/', extract);
    gate.complete(places);
    expect(await first, places);
    expect(await second, places);
    expect(calls, 1);
    // 기기에는 게시물의 장소 이름과 장소 ID만 남는다.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(prefs.getKeys().single),
        '[{"title":"카페","placeId":"p1"}]');
    final persisted = await InstagramExtractionCache(
        loadPlace: (id) async => {
              'id': id,
              'formattedAddress': '서울 새 주소',
              'location': {'latitude': 37.5, 'longitude': 127}
            }).get('a', 'https://www.instagram.com/p/AbC/?foo=2', extract);
    expect(persisted.single.title, '카페');
    expect(persisted.single.address, '서울 새 주소');
    expect(persisted.single.latitude, 37.5);
    expect(calls, 1);
    await cache.get('b', 'https://instagram.com/p/AbC/', extract);
    expect(calls, 2);
  });
  test('실패와 빈 결과는 다음 요청을 차단하지 않는다', () async {
    final cache = InstagramExtractionCache();
    const url = 'https://instagram.com/p/AbC/';
    await expectLater(
        cache.get('a', url, () async => throw StateError('offline')),
        throwsStateError);
    expect(await cache.get('a', url, () async => []), isEmpty);
    expect(await cache.get('a', url, () async => places), places);
  });
  test('만료된 장소 ID면 다시 분석하고, 일시 오류면 기록을 지키고 알린다', () async {
    const url = 'https://instagram.com/p/AbC/';
    await InstagramExtractionCache().get('a', url, () async => places);
    var calls = 0;
    Future<List<LinkPlacePreview>> extract() async {
      calls++;
      return places;
    }

    InstagramExtractionCache failing(int status) => InstagramExtractionCache(
        loadPlace: (_) async => throw PlacesLookupException(status));
    await expectLater(failing(503).get('a', url, extract),
        throwsA(isA<PlacesLookupException>()));
    expect(calls, 0);
    expect(await failing(404).get('a', url, extract), places);
    expect(calls, 1);
  });
}
