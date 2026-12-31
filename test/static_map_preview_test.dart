import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/places/static_map_preview.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  Widget host(LatLng position, Future<Uint8List?> Function(String) loader) =>
      MaterialApp(
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: 350,
                      child: StaticMapPreview(
                          position: position, loader: loader)))));

  testWidgets('이미지 전체를 보여줘 Google 로고가 잘리지 않는다', (tester) async {
    await tester.pumpWidget(host(const LatLng(37.1, 127.1), (_) async => _png));
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    final size = tester.getSize(find.byType(AspectRatio));
    expect(size.width / size.height, closeTo(640 / 328, .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('누를 수 있는 지도는 눌렀을 때 동작하고 버튼으로 읽힌다', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
                child: SizedBox(
                    width: 350,
                    child: StaticMapPreview(
                        position: const LatLng(37.3, 127.3),
                        loader: (_) async => _png,
                        onTap: () => taps++))))));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(StaticMapPreview));
    expect(taps, 1);
    expect(find.bySemanticsLabel('지도에서 위치 보기'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('실패하면 버튼을 눌러 다시 불러오고 성공한 결과만 재사용한다', (tester) async {
    var calls = 0;
    Future<Uint8List?> loader(String _) async {
      if (++calls == 1) throw StateError('offline');
      return _png;
    }

    const position = LatLng(37.2, 127.2);
    await tester.pumpWidget(host(position, loader));
    await tester.pumpAndSettle();
    expect(find.text('지도 다시 불러오기'), findsOneWidget);

    // 화면이 다시 그려져도 저절로 요청하지 않습니다.
    await tester.pumpWidget(host(position, loader));
    await tester.pumpAndSettle();
    expect(calls, 1);

    await tester.tap(find.text('지도 다시 불러오기'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(Image), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(position, loader));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(Image), findsOneWidget);
  });
}
