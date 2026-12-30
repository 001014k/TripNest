import 'dart:convert';
import 'package:fluttertrip/navigation/app_tab_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/services/places/place_id_store.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/common/visible_load_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Inactive home tab does not start visible card work',
      (tester) async {
    var calls = 0;
    Widget page(bool active) => MaterialApp(
        home: AppTabVisibility(
            active: active,
            child: VisibleLoadGate(
                onVisible: () => calls++,
                builder: (_, visible) => SizedBox(
                    width: 200, height: 200, child: Text('$visible')))));
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });
  test('Photo and rating requests share one cold search', () async {
    var searches = 0, details = 0;
    final repo = PlaceLookupRepository(client: MockClient((request) async {
      if (request.method == 'POST') {
        searches++;
        return http.Response('{"places":[{"id":"p1","photos":[]}]}', 200);
      }
      details++;
      expect(request.url.queryParameters['fields'],
          anyOf('id,photos', 'id,rating'));
      return http.Response('{"id":"p1","rating":4.5}', 200);
    }));
    final results = await Future.wait([
      repo.lookup('Cafe, Seoul', 'id,rating'),
      repo.lookup('cafe seoul', PlaceLookupRepository.photoFields),
    ]);
    expect(searches, 1);
    expect(details, 2); // 별점(유료)과 사진 목록(무료)을 따로 요청합니다.
    expect(results.first?['rating'], 4.5);
  });
  test('Restart reuses only persisted ID and expired ID searches again',
      () async {
    SharedPreferences.setMockInitialValues({});
    var searches = 0, details = 0;
    var now = DateTime(2026);
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        searches++;
        return http.Response(
            jsonEncode({
              'places': [
                {
                  'id': 'p1',
                  'photos': [],
                  'displayName': {'text': 'Cafe'}
                }
              ]
            }),
            200);
      }
      details++;
      return http.Response('{"id":"p1","photos":[]}', 200);
    });
    PlaceLookupRepository repo() => PlaceLookupRepository(
        client: client, idStore: PlaceIdStore(clock: () => now));
    await repo().lookup('Cafe, Seoul', PlaceLookupRepository.photoFields);
    await repo().lookup(' cafe  seoul ', PlaceLookupRepository.photoFields);
    expect(searches, 1);
    expect(details, 2);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(PlaceIdStore.storageKey)!);
    expect((saved as Map).keys.single, isNot(contains('cafe')));
    expect(
        (saved.values.single as Map).keys, unorderedEquals(['id', 'savedAt']));
    now = now.add(const Duration(days: 366));
    await repo().lookup('Cafe Seoul', PlaceLookupRepository.photoFields);
    expect(searches, 2);
  });
  testWidgets(
      'Compact photo without a credit slot makes no request until tapped',
      (tester) async {
    var searches = 0;
    final service = AddressPhotoPreviewService(client: MockClient((_) async {
      searches++;
      return http.Response('{"places":[]}', 200);
    }));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox(
                    width: 58,
                    height: 62,
                    child: AddressPhotoPreview(
                        address: 'Seoul',
                        title: 'Cafe',
                        size: 62,
                        service: service))))));
    await tester.pumpAndSettle();
    expect(searches, 0);
    await tester.tap(find.byTooltip('장소 사진과 출처 보기'));
    await tester.pumpAndSettle();
    expect(searches, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Nested viewport defers vertical and horizontal offscreen cards',
      (tester) async {
    final vertical = ScrollController(), horizontal = ScrollController();
    addTearDown(vertical.dispose);
    addTearDown(horizontal.dispose);
    final loaded = <int>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                controller: vertical,
                child: Column(children: [
                  const SizedBox(height: 900),
                  SizedBox(
                      height: 150,
                      child: SingleChildScrollView(
                          controller: horizontal,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                              children: List.generate(
                                  5,
                                  (i) => VisibleLoadGate(
                                      onVisible: () => loaded.add(i),
                                      builder: (_, visible) => SizedBox(
                                          width: 400,
                                          height: 150,
                                          child: Text('$i:$visible')))))))
                ])))));
    await tester.pumpAndSettle();
    expect(loaded, isEmpty);
    vertical.jumpTo(vertical.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(loaded, [0, 1]);
    horizontal.jumpTo(800);
    await tester.pumpAndSettle();
    expect(loaded, [0, 1, 2, 3]);
  });
}
