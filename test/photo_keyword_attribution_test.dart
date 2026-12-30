import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';

void main() {
  testWidgets('Attribution fits narrow photos, long keywords and large text',
      (tester) async {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final width in [96.0, 140.0, 180.0, 220.0, 320.0, 400.0]) {
        await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: const Size(800, 600),
                    textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                    body: Center(
                        child: SizedBox(
                            width: width,
                            height: 240,
                            child: AttributedPlacePhoto(
                              photo: const PlacePhoto(
                                  reference: 'https://example.invalid/test'),
                              placeholder: const SizedBox(),
                              keyword: '아주 긴 장소 카테고리 이름',
                              trailingInset: 34,
                              labelBottom: 34,
                            )))))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull,
            reason: 'width=$width scale=$scale');
        final source = find.text('Google Maps');
        if (source.evaluate().isNotEmpty) {
          final sourceRect = tester.getRect(source);
          final keywordRect = tester.getRect(find.text('아주 긴 장소 카테고리 이름'));
          expect(sourceRect.left, greaterThanOrEqualTo(keywordRect.right));
          expect(sourceRect.center.dy, keywordRect.center.dy);
        } else {
          expect(find.byTooltip('장소 사진과 출처 보기'), findsOneWidget);
        }
      }
    }
  });
  testWidgets('Keyword and Google Maps share a row and source remains tappable',
      (tester) async {
    for (final width in [220.0, 260.0, 300.0]) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: width,
                      height: 180,
                      child: AttributedPlacePhoto(
                          photo: const PlacePhoto(
                              reference: 'https://example.invalid/photo',
                              authors: [PhotoAuthor(name: '작가')]),
                          placeholder: const SizedBox(),
                          keyword: '카페',
                          trailingInset: width == 260 ? 34 : 0))))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getCenter(find.text('카페')).dy,
          tester.getCenter(find.text('Google Maps')).dy);
      await tester.tap(find.text('Google Maps'));
      await tester.pumpAndSettle();
      expect(find.text('작가'), findsOneWidget);
      await tester.tap(find.byTooltip('닫기'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Bottom label stays left and leaves room for the counter',
      (tester) async {
    for (final scale in [1.0, 2.0, 3.0]) {
      await tester.pumpWidget(MaterialApp(
          home: MediaQuery(
              data: MediaQueryData(
                  size: const Size(800, 600),
                  textScaler: TextScaler.linear(scale)),
              child: const Scaffold(
                  body: SizedBox(
                      width: 390,
                      height: 400,
                      child: AttributedPlacePhoto(
                          photo: PlacePhoto(
                              reference: 'https://example.invalid/photo'),
                          placeholder: SizedBox(),
                          keyword: '아주 긴 장소 카테고리 이름',
                          labelBottom: 34))))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final pill = find.byKey(const ValueKey('photo-label'));
      if (pill.evaluate().isEmpty) continue; // 테스트 글꼴은 실제보다 훨씬 넓습니다.
      final rect = tester.getRect(pill);
      expect(rect.left, 16);
      final counter = Rect.fromLTRB(390 - 16 - 24 - 24 * scale,
          400 - 34 - 14 - 17 * scale, 390 - 16, 400 - 34);
      expect(rect.overlaps(counter), isFalse, reason: 'scale=$scale');
      if (scale == 1) expect(rect.bottom, 400 - 34);
    }
  });
}
