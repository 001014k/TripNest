import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/places/legacy_photo_cache_cleanup.dart';
import 'package:fluttertrip/services/places/place_id_store.dart';
import 'package:fluttertrip/services/places/places_service.dart';
import 'package:fluttertrip/widgets/places/place_star_rating.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('장소 ID 저장소는 이름·주소를 글자로 남기지 않고 예전 기록도 바꾼다', () async {
    SharedPreferences.setMockInitialValues({
      PlaceIdStore.storageKey: jsonEncode({
        'old cafe seoul': {
          'id': 'old',
          'savedAt': DateTime.now().millisecondsSinceEpoch
        }
      })
    });
    final store = PlaceIdStore();
    expect(await store.read('old cafe seoul'), 'old');
    await store.put('new cafe busan', 'new');
    final raw = (await SharedPreferences.getInstance())
        .getString(PlaceIdStore.storageKey)!;
    expect(raw, isNot(contains('cafe')));
    final reopened = PlaceIdStore();
    expect(await reopened.read('old cafe seoul'), 'old');
    expect(await reopened.read('new cafe busan'), 'new');
  });

  test('앱을 시작하면 주소가 든 예전 인스타그램 기록만 지운다', () async {
    SharedPreferences.setMockInitialValues({
      LegacyPhotoCacheCleanup.migrationKey: true,
      'instagram_places_v1:a:url': '[]',
      'instagram_places_v2:a:url': '[]',
      'other': 'keep',
    });
    await LegacyPhotoCacheCleanup.run();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {
      LegacyPhotoCacheCleanup.migrationKey,
      'instagram_places_v2:a:url',
      'other'
    });
  });

  test('저장된 추천 장소의 좌표는 장소 ID로, ID가 만료되면 검색으로 다시 받는다', () async {
    final paths = <String>[];
    final service = PlacesService(client: MockClient((request) async {
      paths.add(request.url.path);
      if (request.method == 'POST') {
        return http.Response('{"places":[{"id":"fresh"}]}', 200);
      }
      if (request.url.path.endsWith('/expired')) return http.Response('', 404);
      return http.Response(
          '{"location":{"latitude":37.5,"longitude":127}}', 200);
    }));
    expect(await service.findPosition(placeId: 'ok', query: 'cafe'),
        (lat: 37.5, lng: 127.0));
    expect(paths, ['/v1/places/ok']);
    expect(await service.findPosition(placeId: 'expired', query: 'cafe'),
        (lat: 37.5, lng: 127.0));
    expect(paths.last, '/v1/places/fresh');
  });

  testWidgets('별점이 있을 때만 Google Maps 출처를 적는다', (tester) async {
    Future<void> show(double? rating) => tester.pumpWidget(MaterialApp(
        home: Scaffold(body: PlaceStarRating(rating: rating, reviewCount: 3))));
    await show(4.5);
    expect(find.text('Google Maps'), findsOneWidget);
    await show(null);
    expect(find.text('Google Maps'), findsNothing);
  });
}
