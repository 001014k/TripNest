import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/models/places/cached_photo_url.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/services/places/place_photo_resolver.dart';
import 'package:fluttertrip/widgets/places/lazy_place_photo.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';

void main() {
  testWidgets(
      'Disabled preview starts only after enabled and reports failure once',
      (tester) async {
    var ready = 0;
    Widget preview(bool enabled) => MaterialApp(
        home: AddressPhotoPreview(
            address: '',
            title: '',
            size: 80,
            enabled: enabled,
            onReady: () => ready++));
    await tester.pumpWidget(preview(false));
    await tester.pumpAndSettle();
    expect(ready, 0);
    await tester.pumpWidget(preview(true));
    await tester.pumpAndSettle();
    expect(ready, 1);
    await tester.pumpWidget(preview(true));
    await tester.pumpAndSettle();
    expect(ready, 1);
  });

  test(
      'Concurrent thumbnails share one request but later requests fetch fresh photos',
      () async {
    final dir = await Directory.systemTemp.createTemp('photo-requests-');
    Hive.init(dir.path);
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(CachedPhotoUrlAdapter());
    }
    await Hive.openBox<CachedPhotoUrl>('photo_urls');
    var searches = 0, details = 0;
    final resolved = <String>[];
    final service = AddressPhotoPreviewService(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          searches++;
          return http.Response('{"places":[{"id":"test"}]}', 200);
        }
        details++;
        return http.Response(
            jsonEncode({
              'photos': [
                for (var i = 0; i < 5; i++) {'name': 'places/test/photos/$i'}
              ]
            }),
            200);
      }),
      resolver: PlacePhotoResolver(resolve: (url) async {
        resolved.add(url);
        return 'https://example.invalid/photo';
      }),
    );
    try {
      await Future.wait(
          List.generate(8, (_) => service.load('test address', 'test')));
      await service.load('test address', 'test');
      expect(searches, 2); // 메모리 저장소가 없는 서비스라 매번 ID를 찾습니다.
      expect(details, 2);
      expect(resolved, hasLength(2));
      expect(resolved.first, contains('/photos/0/media'));
    } finally {
      await Hive.close();
      await dir.delete(recursive: true);
    }
  });

  test('Concurrent photo requests share work and failures can be retried',
      () async {
    var calls = 0;
    var pending = Completer<String>();
    final resolver = PlacePhotoResolver(resolve: (_) {
      calls++;
      return pending.future;
    });
    const ref = 'https://places.googleapis.com/v1/places/test/photos/0/media';
    final first = resolver.resolve(ref);
    final second = resolver.resolve(ref);
    expect(calls, 1);
    final failures = [
      expectLater(first, throwsStateError),
      expectLater(second, throwsStateError)
    ];
    pending.completeError(StateError('mock failure'));
    await Future.wait(failures);
    pending = Completer<String>();
    final retry = resolver.resolve(ref);
    pending.complete('resolved');
    expect(await retry, 'resolved');
    expect(calls, 2);
  });

  testWidgets('Inactive gallery page does not resolve media', (tester) async {
    var calls = 0;
    final resolver = PlacePhotoResolver(resolve: (_) {
      calls++;
      return Completer<String>().future;
    });
    Widget page(bool active) => MaterialApp(
            home: LazyPlacePhoto(
          reference:
              'https://places.googleapis.com/v1/places/test/photos/0/media',
          active: active,
          resolver: resolver,
          placeholder: const SizedBox(),
        ));
    await tester.pumpWidget(page(false));
    expect(calls, 0);
    await tester.pumpWidget(page(true));
    expect(calls, 1);
    await tester.pumpWidget(page(false));
    await tester.pumpWidget(page(true));
    expect(calls, 1);
  });
  test('Synchronous resolver failure does not prevent retry', () async {
    var calls = 0;
    final resolver = PlacePhotoResolver(resolve: (_) {
      calls++;
      if (calls == 1) throw StateError('mock synchronous failure');
      return Future.value('resolved');
    });
    const ref = 'https://places.googleapis.com/v1/places/test/photos/0/media';
    await expectLater(resolver.resolve(ref), throwsStateError);
    expect(await resolver.resolve(ref), 'resolved');
    expect(calls, 2);
  });

  test(
      'Gallery metadata performs one search, one detail and zero media requests',
      () async {
    var searches = 0, details = 0;
    var media = 0;
    final service = AddressPhotoPreviewService(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          searches++;
          return http.Response('{"places":[{"id":"test"}]}', 200);
        }
        expect(request.url.path, '/v1/places/test');
        details++;
        return http.Response(
            jsonEncode({
              'photos': [
                for (var i = 0; i < 5; i++) {'name': 'places/test/photos/$i'}
              ]
            }),
            200);
      }),
      resolver: PlacePhotoResolver(resolve: (_) async {
        media++;
        return 'resolved';
      }),
    );
    expect(await service.loadPhotos('test', 'gallery'), hasLength(5));
    expect(searches, 1);
    expect(details, 1);
    expect(media, 0);
  });

  testWidgets('Five mounted pages request only selected photos across rebuilds',
      (tester) async {
    final requested = <String>[];
    final resolver = PlacePhotoResolver(resolve: (url) {
      requested.add(url);
      return Completer<String>().future;
    });
    Widget gallery(int selected) => MaterialApp(
            home: Column(children: [
          for (var i = 0; i < 5; i++)
            SizedBox(
                height: 50,
                child: LazyPlacePhoto(
                  key: ValueKey(i),
                  reference:
                      'https://places.googleapis.com/v1/places/test/photos/$i/media',
                  active: selected == i,
                  resolver: resolver,
                  placeholder: const SizedBox(),
                )),
        ]));
    await tester.pumpWidget(gallery(0));
    expect(requested, hasLength(1));
    for (var i = 0; i < 10; i++) {
      await tester.pumpWidget(gallery(0));
    }
    expect(requested, hasLength(1));
    await tester.pumpWidget(gallery(1));
    expect(requested, hasLength(2));
    expect(requested.last, contains('/photos/1/media'));
    await tester.pumpWidget(gallery(0));
    expect(requested, hasLength(2));
  });
}
