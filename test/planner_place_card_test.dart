import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/planner/planner_place_card.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Photos extends AddressPhotoPreviewService {
  _Photos({this.found = true});
  final bool found;
  int calls = 0;
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    calls++;
    return found
        ? const PlacePhoto(reference: 'https://example.invalid/p')
        : null;
  }
}

Future<void> _show(WidgetTester tester, _Photos service,
    {double scale = 1}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bytes = File('assets/images/login_seoul.png').readAsBytesSync();
  await http.runWithClient(() async {
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(
                size: const Size(390, 844),
                textScaler: TextScaler.linear(scale)),
            child: Scaffold(
                body: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(56, 60, 16, 16),
                    child: PlannerPlaceCard(place: const {
                      'title': '블루보틀 성수 카페',
                      'address': '서울 성동구 아차산로 7',
                      'category': '카페',
                      'rating': 4.5
                    }, photoService: service, onAdd: () {}))))));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();
    }
  }, () => MockClient((_) async => http.Response.bytes(bytes, 200)));
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
      'photo card keeps information and add action visible with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var added = 0;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: SingleChildScrollView(
              child: Padding(
        padding: const EdgeInsets.all(24),
        child: PlannerPlaceCard(place: const {
          'title': '바다가 보이는 긴 이름의 카페',
          'address': '강릉시 해안로 123',
          'rating': 4.5
        }, onAdd: () => added++),
      ))),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('4.5'), findsOneWidget);
    await tester.ensureVisible(find.text('지도에 추가'));
    await tester.tap(find.text('지도에 추가'));
    expect(added, 1);
    expect(find.byTooltip('사진 확대'), findsNothing);
    await tester.tap(find.text('바다가 보이는 긴 이름의 카페'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('사진이 뜨면 주소까지 채우고 글자를 겹쳐 보여 준다 (글자 $scale배)', (tester) async {
      final service = _Photos();
      await _show(tester, service, scale: scale);
      final photo = tester.getRect(find.byType(AddressPhotoPreview));
      final address = find.text('서울 성동구 아차산로 7');
      expect(
          photo.bottom, greaterThanOrEqualTo(tester.getRect(address).bottom));
      expect(photo.top, lessThan(tester.getRect(find.text('카페')).top));
      expect(tester.widget<Text>(address).style?.color, Colors.white);
      // 버튼은 사진 아래에 있고, 출처는 글자에 가리지 않고 눌립니다.
      expect(
          tester.getRect(find.text('지도에 추가')).top, greaterThan(photo.bottom));
      final credit = find.descendant(
          of: find.byType(AddressPhotoPreview),
          matching: find.text('Google Maps'));
      expect(tester.getRect(credit).bottom,
          lessThan(tester.getRect(find.text('카페')).top));
      expect(credit.hitTestable(), findsOneWidget);
      expect(service.calls, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('사진이 없으면 글자를 겹치지 않고 다시 불러올 수 있다', (tester) async {
    final service = _Photos(found: false);
    await _show(tester, service);
    final photo = tester.getRect(find.byType(AddressPhotoPreview));
    final address = find.text('서울 성동구 아차산로 7');
    expect(photo.bottom, lessThan(tester.getRect(find.text('카페')).top));
    expect(tester.widget<Text>(address).style?.color, isNot(Colors.white));
    await tester.tap(find.byTooltip('사진 다시 불러오기'));
    await tester.pumpAndSettle();
    expect(service.calls, 2);
  });
}
