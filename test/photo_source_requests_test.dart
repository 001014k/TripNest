import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';

void main() {
  final bytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aF9sAAAAASUVORK5CYII=');
  testWidgets(
      'Three source sheet visits reuse one download and release on exit',
      (tester) async {
    var calls = 0;
    Widget page() => MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 240,
                height: 180,
                child: AttributedPlacePhoto(
                  photo: const PlacePhoto(
                      reference: 'https://example.invalid/photo'),
                  placeholder: const SizedBox(),
                  clientFactory: () => MockClient((r) async {
                    calls++;
                    expect(r.headers['Cache-Control'], 'no-store');
                    return http.Response.bytes(bytes, 200);
                  }),
                ))));
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(calls, 1);
    final provider = tester.widget<Image>(find.byType(Image)).image;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Google Maps'));
      await tester.pumpAndSettle();
      expect(find.text('사진과 출처'), findsOneWidget);
      expect(calls, 1);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
      expect(calls, 1);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isFalse);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });
  test('Concurrent viewers share download and failed request can retry',
      () async {
    var calls = 0;
    final response = Completer<http.Response>();
    final session = PhotoDisplaySession('https://example.invalid/p',
        clientFactory: () => MockClient((_) {
              calls++;
              return calls == 1
                  ? response.future
                  : Future.value(http.Response.bytes(bytes, 200));
            }));
    final first = session.load(), second = session.load();
    final errors = [
      expectLater(first, throwsStateError),
      expectLater(second, throwsStateError)
    ];
    response.complete(http.Response('', 503));
    await Future.wait(errors);
    expect(calls, 1);
    expect(await session.load(), bytes);
    expect(calls, 2);
    session.dispose();
    await expectLater(session.load(), throwsStateError);
  });
}
