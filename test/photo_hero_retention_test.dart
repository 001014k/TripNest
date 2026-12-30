import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/common/app_photo_hero.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aF9sAAAAASUVORK5CYII=');

class _Photos extends AddressPhotoPreviewService {
  int calls = 0;
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    calls++;
    return const PlacePhoto(reference: 'https://example.invalid/photo');
  }
}

/// 홈 카드 → 상세 → 홈으로 [times]번 왕복합니다.
Future<void> _visit(WidgetTester tester, Widget photo, int times) async {
  final navigator = GlobalKey<NavigatorState>();
  Widget hero(double size) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
          width: size,
          height: size,
          child: AppPhotoHero(
              tag: 'photo',
              child:
                  size == 180 ? photo : const ColoredBox(color: Colors.blue))));
  await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: Scaffold(body: hero(180))));
  await tester.pumpAndSettle();
  for (var i = 0; i < times; i++) {
    navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => Scaffold(body: hero(400))));
    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  testWidgets('상세에 다녀와도 홈 사진을 다시 조회하지 않는다', (tester) async {
    final service = _Photos();
    await _visit(
        tester,
        AddressPhotoPreview(
            address: 'Seoul', title: 'Cafe', size: 180, service: service),
        3);
    expect(service.calls, 1);
  });

  testWidgets('상세에 다녀와도 홈 사진 파일을 다시 내려받지 않는다', (tester) async {
    var downloads = 0;
    await _visit(
        tester,
        AttributedPlacePhoto(
            photo: const PlacePhoto(reference: 'https://example.invalid/photo'),
            placeholder: const SizedBox(),
            clientFactory: () => MockClient((_) async {
                  downloads++;
                  return http.Response.bytes(_png, 200);
                })),
        3);
    expect(downloads, 1);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('움직이는 Google 사진에도 출처가 보인다', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    Widget page(Widget child) => Scaffold(
        body: SizedBox(
            width: 300,
            height: 300,
            child: AppPhotoHero(tag: 'photo', child: child)));
    await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        home: page(AttributedPlacePhoto(
            photo: const PlacePhoto(
                reference: 'https://places.googleapis.com/v1/photo/media'),
            placeholder: const SizedBox(),
            clientFactory: () =>
                MockClient((_) async => http.Response.bytes(_png, 200))))));
    await tester.pumpAndSettle();
    navigator.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => page(const ColoredBox(color: Colors.blue))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // 원래 사진은 숨겨져 있으므로, 보이는 출처는 움직이는 사진의 것입니다.
    expect(find.text('Google Maps'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });
}
