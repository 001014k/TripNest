import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/services/places/place_photo_resolver.dart';
import 'package:fluttertrip/widgets/places/lazy_place_photo.dart';

void main() {
  test(
      'Three separate photo visits use one identity search, three fresh details and three media calls',
      () async {
    var search = 0, details = 0, media = 0;
    final photoData = {
      'id': 'id',
      'photos': [
        {'name': 'places/id/photos/photo'}
      ]
    };
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      if (request.method == 'POST') {
        search++;
        return http.Response(
            jsonEncode({
              'places': [photoData]
            }),
            200);
      }
      details++;
      return http.Response(jsonEncode(photoData), 200);
    }));
    final resolver = PlacePhotoResolver(resolve: (_) async {
      media++;
      return 'https://example.invalid/photo';
    });
    for (var i = 0; i < 3; i++) {
      final result = await repository.lookup(
          'Cafe Seoul', PlaceLookupRepository.photoFields);
      await resolver
          .resolve(PlaceLookupRepository.photos(result).first.reference);
    }
    expect(search, 1);
    expect(details, 3);
    expect(media, 3);
  });

  test('Remembered place ID removes text search without caching photo content',
      () async {
    var search = 0, details = 0;
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      if (request.method == 'POST') {
        search++;
      } else {
        details++;
      }
      return http.Response('{"id":"id","photos":[]}', 200);
    }));
    repository.rememberId('Cafe Seoul', 'id');
    for (var i = 0; i < 3; i++) {
      await repository.lookup('Cafe Seoul', PlaceLookupRepository.photoFields);
    }
    expect(search, 0);
    expect(details, 3);
  });

  testWidgets(
      'Mounted photo keeps resolved media across inactive and active transitions',
      (tester) async {
    var calls = 0;
    final resolver = PlacePhotoResolver(resolve: (_) async {
      calls++;
      return 'https://example.invalid/photo';
    });
    Widget page(bool active) => MaterialApp(
        home: SizedBox(
            width: 160,
            height: 160,
            child: LazyPlacePhoto(
                reference:
                    'https://places.googleapis.com/v1/places/id/photos/p/media',
                active: active,
                resolver: resolver,
                placeholder: const SizedBox())));
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.pumpWidget(page(true));
    }
    expect(calls, 1);
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });
}
