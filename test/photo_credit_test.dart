import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';
import 'package:fluttertrip/widgets/places/photo_credit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
http.Client _images() =>
    MockClient((_) async => http.Response.bytes(_png, 200));

class _Photos extends AddressPhotoPreviewService {
  _Photos({this.empty = false});
  final bool empty;
  int requests = 0;
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    requests++;
    return empty
        ? null
        : const PlacePhoto(
            reference: 'https://example.invalid/photo',
            authors: [PhotoAuthor(name: '작가')]);
  }
}

Widget _row(Widget photo, {double scale = 1}) => MaterialApp(
    home: MediaQuery(
        data: MediaQueryData(
            size: const Size(800, 600), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
            body: PhotoCreditScope(
                child: Row(children: [
          photo,
          const Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [Text('장소'), PhotoCredit()])),
        ])))));

Widget _photo(double width, {Key? key}) => SizedBox(
    key: key,
    width: width,
    height: width,
    child: AttributedPlacePhoto(
        clientFactory: _images,
        photo: const PlacePhoto(
            reference: 'https://example.invalid/photo',
            authors: [PhotoAuthor(name: '작가')]),
        placeholder: const SizedBox()));

void main() {
  testWidgets('Small photos show the image with a full credit beside it',
      (tester) async {
    for (final scale in [1.0, 2.0]) {
      for (final width in [30.0, 44.0, 72.0, 98.0]) {
        await tester.pumpWidget(_row(_photo(width), scale: scale));
        await tester.pumpAndSettle();
        expect(find.byType(NoStoreImage), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.byTooltip('장소 사진과 출처 보기'), findsNothing);
        expect(find.text('Google Maps').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.tap(find.text('Google Maps'));
    await tester.pumpAndSettle();
    expect(find.text('작가'), findsOneWidget);
  });

  testWidgets('Wide photos keep the single credit on the image',
      (tester) async {
    await tester.pumpWidget(_row(_photo(200)));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Google Maps').hitTestable()).right,
        lessThanOrEqualTo(200));
  });

  testWidgets('Credit disappears with its photo and keeps its space',
      (tester) async {
    await tester.pumpWidget(_row(_photo(44)));
    await tester.pumpAndSettle();
    final height = tester.getSize(find.byType(PhotoCredit)).height;
    await tester.pumpWidget(_row(const SizedBox(width: 44, height: 44)));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps').hitTestable(), findsNothing);
    expect(tester.getSize(find.byType(PhotoCredit)).height, height);
  });

  testWidgets('Only visible rows request photos and missing photos stay plain',
      (tester) async {
    final service = _Photos(empty: true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: Column(children: [
      for (var i = 0; i < 30; i++)
        PhotoCreditScope(
            child: SizedBox(
                height: 100,
                child: Row(children: [
                  SizedBox(
                      width: 72,
                      height: 72,
                      child: AddressPhotoPreview(
                          address: '서울 $i',
                          title: '장소 $i',
                          size: 72,
                          service: service)),
                  const PhotoCredit(),
                ]))),
    ])))));
    await tester.pumpAndSettle();
    expect(service.requests, 6);
    expect(find.text('Google Maps').hitTestable(), findsNothing);
    expect(find.byTooltip('사진 다시 불러오기'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
