import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';

void main() {
  testWidgets(
      'Small screens and large text retain all authors and source action',
      (tester) async {
    final opened = <String>[];
    for (final size in [
      const Size(320, 480),
      const Size(390, 844),
      const Size(568, 320)
    ]) {
      for (final scale in [1.0, 2.0, 3.0]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: size, textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                    body: PhotoSourceSheet(
                        photo: const PlacePhoto(
                            reference: 'https://example.invalid/photo',
                            googleMapsUri: 'https://maps.google.com/photo',
                            authors: [
                              PhotoAuthor(
                                  name: '매우 긴 이름을 사용하는 사진 작성자입니다',
                                  uri: 'https://maps.google.com/author'),
                              PhotoAuthor(name: '두 번째 작성자'),
                            ]),
                        onOpen: opened.add)))));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size scale $scale');
        expect(find.text('사진과 출처'), findsOneWidget);
        expect(find.byTooltip('닫기'), findsOneWidget);
        await tester.ensureVisible(find.text('프로필 보기 ↗'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('프로필 보기 ↗'));
        await tester.pumpAndSettle();
        expect(opened.last, 'https://maps.google.com/author');
        await tester.ensureVisible(find.text('Google Maps에서 원본 보기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Google Maps에서 원본 보기'));
        await tester.pumpAndSettle();
        expect(opened.last, 'https://maps.google.com/photo');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    }
    await tester.binding.setSurfaceSize(null);
  });
  testWidgets('Absent author and invalid source do not create broken actions',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: PhotoSourceSheet(
                photo: const PlacePhoto(
                    reference: 'https://example.invalid/photo',
                    googleMapsUri: 'invalid'),
                onOpen: (_) => fail('No link expected')))));
    await tester.pumpAndSettle();
    expect(find.text('제공된 작성자 정보가 없어요.'), findsOneWidget);
    expect(find.text('Google Maps에서 원본 보기'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
