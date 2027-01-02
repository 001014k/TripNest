import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/lists/sample_list.dart';
import 'package:fluttertrip/views/lists/sample_list_view.dart';
import 'package:fluttertrip/widgets/home/home_sample_list.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';

void main() {
  testWidgets('홈 예시 카드는 둘러보기와 만들기를 따로 부른다', (tester) async {
    var browsed = 0, created = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: HomeSampleList(
                onBrowse: () => browsed++, onCreate: () => created++))));
    expect(find.text('예시'), findsOneWidget);
    expect(find.text('장소 5개 · 자연, 맛집, 카페'), findsOneWidget);
    await tester.tap(find.text('예시 리스트 둘러보기'));
    await tester.tap(find.text('내 리스트 만들기'));
    expect((browsed, created), (1, 1));
  });

  testWidgets('예시 화면은 작은 화면과 큰 글자에서도 넘치지 않고 유료 사진을 부르지 않는다',
      (tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final scale in [1.0, 1.6]) {
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: const SampleListView()));
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final place in SampleList.places) {
        expect(find.text(place.name), findsOneWidget);
      }
      expect(find.text('둘러보기용이라 내 리스트에 저장되지 않아요.'), findsOneWidget);
      expect(find.text('지도에서 장소 고르기'), findsOneWidget);
      expect(find.byType(AddressPhotoPreview), findsNothing);
    }
  });
}
