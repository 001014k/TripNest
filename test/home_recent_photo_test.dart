import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/views/home/home_view.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Photos extends AddressPhotoPreviewService {
  final titles = <String?>[];
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    titles.add(title);
    // 실제 Google 사진처럼 출처를 꼭 적어야 하는 사진입니다.
    return PlacePhoto(
        reference: 'https://places.googleapis.com/v1/$title/media');
  }
}

void main() {
  for (final scale in [1.0, 1.6, 2.0]) {
    testWidgets('최근 저장한 장소는 아이콘 대신 사진과 출처를 보여 준다 (글자 $scale배)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = _Photos();
      final bytes =
          File('assets/images/trip_history_header.png').readAsBytesSync();
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
            home: MediaQuery(
                data: MediaQueryData(
                    size: const Size(390, 844),
                    textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                    body: SingleChildScrollView(
                        child: RecentMarkersSection(
                            photoService: service,
                            markers: [
                      for (var i = 0; i < 7; i++)
                        MarkerModel(
                            id: '$i',
                            title: '장소 $i',
                            keyword: '카페',
                            address: '서울 성동구 $i',
                            lat: 37,
                            lng: 127,
                            markerImagePath: '')
                    ]))))));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)));
          await tester.pump(const Duration(seconds: 1));
        }
        expect(tester.takeException(), isNull);
        // 온전히 보이는 칸만 한 번씩 요청하고, 그만큼 사진과 출처가 보입니다.
        final expected = scale == 1 ? 3 : 2;
        expect(service.titles, [for (var i = 0; i < expected; i++) '장소 $i']);
        expect(find.byType(NoStoreImage), findsNWidgets(expected));
        expect(find.byTooltip('장소 사진과 출처 보기'), findsNothing);
        expect(find.text('Google Maps').hitTestable(), findsWidgets);

        // 끝까지 넘겨도 최근 5곳까지만 나옵니다.
        await tester.drag(find.byType(ListView), const Offset(-2000, 0));
        await tester.pumpAndSettle();
        expect(find.text('장소 4'), findsOneWidget);
        expect(find.text('장소 5'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }, () => MockClient((_) async => http.Response.bytes(bytes, 200)));
    });
  }
}
