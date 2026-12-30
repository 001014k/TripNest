import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/services/places/legacy_photo_cache_cleanup.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Deletes legacy URL box and files once; retries failures', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dir = await Directory.systemTemp.createTemp('photo-cleanup');
    Hive.init(dir.path);
    final box = await Hive.openBox('photo_urls');
    await box.put('old', 'https://example.invalid/photo');
    await box.close();
    var clears = 0;
    try {
      await expectLater(
          LegacyPhotoCacheCleanup.run(
              preferences: prefs,
              clearFiles: () async {
                clears++;
                throw StateError('retry');
              }),
          throwsStateError);
      expect(await Hive.boxExists('photo_urls'), isFalse);
      expect(prefs.getBool(LegacyPhotoCacheCleanup.migrationKey), isNot(true));
      await LegacyPhotoCacheCleanup.run(
          preferences: prefs,
          clearFiles: () async {
            clears++;
          });
      await LegacyPhotoCacheCleanup.run(
          preferences: prefs,
          clearFiles: () async {
            clears++;
          });
      expect(clears, 2);
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });

  testWidgets(
      'Image bytes are released on disposal and reloaded on next display',
      (tester) async {
    var requests = 0;
    final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aF9sAAAAASUVORK5CYII=');
    Widget photo() => MaterialApp(
        home: SizedBox(
            width: 100,
            height: 100,
            child: NoStoreImage(
              url: 'https://example.invalid/photo',
              placeholder: const SizedBox(),
              clientFactory: () => MockClient((request) async {
                requests++;
                expect(request.headers['Cache-Control'], 'no-store');
                return http.Response.bytes(bytes, 200);
              }),
            )));
    await tester.pumpWidget(photo());
    await tester.pumpAndSettle();
    final provider = tester.widget<Image>(find.byType(Image)).image;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isFalse);
    await tester.pumpWidget(photo());
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(tester.takeException(), isNull);
  });

  final data = {
    'photos': [
      {
        'name': 'places/p/photos/a',
        'googleMapsUri': 'https://maps.google.com/photo/a',
        'authorAttributions': [
          {
            'displayName': '사진 작가',
            'uri': 'https://maps.google.com/contributor/a',
            'photoUri': 'https://example.invalid/avatar'
          }
        ]
      },
    ]
  };
  test('Photo and author source links survive metadata parsing', () {
    final photo = PlaceLookupRepository.photos(data).single;
    expect(photo.authors.single.name, '사진 작가');
    expect(photo.authors.single.uri, 'https://maps.google.com/contributor/a');
    expect(photo.googleMapsUri, 'https://maps.google.com/photo/a');
    expect(photo.withReference('resolved').authors.single.avatar,
        'https://example.invalid/avatar');
  });

  testWidgets(
      'Photo source opens a larger photo with full authors and source link',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 160,
                height: 160,
                child: AttributedPlacePhoto(
                    photo: PlaceLookupRepository.photos(data)
                        .single
                        .withReference('https://example.invalid/photo'),
                    placeholder: const SizedBox())))));
    await tester.tap(find.text('Google Maps'));
    await tester.pumpAndSettle();
    expect(find.text('사진 작가'), findsOneWidget);
    expect(find.text('Google Maps에서 원본 보기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Small thumbnail offers readable photo source viewer',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 58,
                height: 62,
                child: AttributedPlacePhoto(
                    photo: PlaceLookupRepository.photos(data)
                        .single
                        .withReference('https://example.invalid/photo'),
                    placeholder: const SizedBox())))));
    await tester.tap(find.byTooltip('장소 사진과 출처 보기'));
    await tester.pumpAndSettle();
    expect(find.text('사진 작가'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
