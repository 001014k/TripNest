import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/places/place_photo.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/places/address_photo_preview_service.dart';
import 'package:fluttertrip/services/places/place_photo_resolver.dart';
import 'package:fluttertrip/services/places/places_service.dart';
import 'package:fluttertrip/viewmodels/markers/markerdetail_viewmodel.dart';
import 'package:fluttertrip/views/markers/markerdetail_view.dart';
import 'package:fluttertrip/widgets/places/no_store_image.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/places/attributed_place_photo.dart';
import 'package:fluttertrip/widgets/places/displayed_place_photos.dart';
import 'package:fluttertrip/widgets/places/lazy_place_photo.dart';
import 'package:fluttertrip/widgets/places/place_preview_sheet.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
const _details = {
  'id': 'place',
  'rating': 4.5,
  'photos': [
    {'name': 'places/place/photos/1'}
  ]
};

class _Markers extends Fake implements MarkerService {
  @override
  Future<Map<String, dynamic>?> loadMarkerDetail(String id) async =>
      {'title': '카페', 'address': '서울'};
  @override
  Future<List<Map<String, String>>> fetchListsContaining(String id) async => [];
  @override
  String? get currentUserId => 'user';
}

class _Places extends Fake implements PlacesService {
  int calls = 0;
  @override
  Future<Map<String, dynamic>?> searchPlaceDetails(String query) async {
    calls++;
    return _details;
  }
}

class _Photos extends AddressPhotoPreviewService {
  int calls = 0;
  @override
  Future<PlacePhoto?> loadPhoto(String address, String? title) async {
    calls++;
    return const PlacePhoto(reference: 'https://example.invalid/p');
  }
}

MarkerDetailViewModel _viewModel(_Places places,
        {Map<String, dynamic>? details}) =>
    MarkerDetailViewModel(
        const Marker(markerId: MarkerId('m'), position: LatLng(0, 0)),
        markerService: _Markers(),
        placesService: places,
        details: details);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('넘겨받은 장소 정보는 한 번만 쓰고, 다시 불러올 때는 새로 조회한다', () async {
    final places = _Places();
    final vm = _viewModel(places, details: _details);
    addTearDown(vm.dispose);
    await vm.fetchUserMarkerDetail('m');
    expect(places.calls, 0);
    expect(vm.rating, 4.5);
    expect(await vm.fetchPhotos('', null), hasLength(1));
    await vm.retryPlaceDetails();
    expect(places.calls, 1);
  });

  test('넘겨받은 정보가 없으면 예전처럼 조회한다', () async {
    final places = _Places();
    final vm = _viewModel(places);
    addTearDown(vm.dispose);
    await vm.fetchUserMarkerDetail('m');
    expect(places.calls, 1);
  });

  testWidgets('떠 있는 사진을 출처와 함께 이어서 쓰고, 화면이 사라지면 남기지 않는다', (tester) async {
    const photo = PlacePhoto(
        reference: 'https://example.invalid/p',
        authors: [PhotoAuthor(name: '작성자')]);
    var downloads = 0, media = 0;
    http.Client client() => MockClient((_) async {
          downloads++;
          return http.Response.bytes(_png, 200);
        });
    Widget page(List<Widget> children) => MaterialApp(
            home: Column(children: [
          for (final child in children)
            SizedBox(width: 300, height: 200, child: child)
        ]));
    final source = AttributedPlacePhoto(
        photo: photo,
        shareKey: '카페 서울',
        clientFactory: client,
        placeholder: const SizedBox());
    await tester.pumpWidget(page([source]));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(downloads, 1);

    final shown = DisplayedPlacePhotos.shared
        .find(DisplayedPlacePhotos.placeKey('카페', '서울'));
    expect(shown?.photo.authors.single.name, '작성자');
    await tester.pumpWidget(page([
      source,
      LazyPlacePhoto(
          reference: 'https://places.googleapis.com/v1/places/p/photos/1/media',
          active: true,
          shown: shown,
          resolver: PlacePhotoResolver(resolve: (_) async {
            media++;
            return 'https://example.invalid/again';
          }),
          placeholder: const SizedBox())
    ]));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('Google Maps'), findsNWidgets(2));
    expect((downloads, media), (1, 0));

    await tester.pumpWidget(const SizedBox());
    expect(DisplayedPlacePhotos.shared.find('카페 서울'), isNull);
  });

  for (final fromMap in [true, false]) {
    testWidgets('상세 화면이 ${fromMap ? '지도 시트' : '아래 화면'}의 사진으로 시작한다',
        (tester) async {
      const photo = PlacePhoto(reference: 'https://example.invalid/p');
      final places = _Places();
      final owner = Object();
      if (!fromMap) {
        DisplayedPlacePhotos.shared.show(
            owner,
            DisplayedPlacePhotos.placeKey('카페', '서울'),
            photo,
            PhotoDisplaySession(photo.reference, bytes: _png));
        addTearDown(() => DisplayedPlacePhotos.shared.clear(owner));
      }
      await tester.pumpWidget(MaterialApp(
          home: MarkerDetailView(
              marker:
                  const Marker(markerId: MarkerId('m'), position: LatLng(0, 0)),
              keyword: '카페',
              handoff: fromMap
                  ? PlaceDetailHandoff(
                      details: _details, photo: (photo: photo, bytes: _png))
                  : null,
              viewModelFactory: (_) =>
                  _viewModel(places, details: fromMap ? _details : null))));
      await tester.pumpAndSettle();
      final first = tester.widget<LazyPlacePhoto>(find.byType(LazyPlacePhoto));
      expect(first.shown?.bytes, same(_png));
      expect(places.calls, fromMap ? 0 : 1);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('잠깐 눌렀다가 다른 장소로 넘어가면 앞 장소는 조회하지 않는다', (tester) async {
    final queries = <String>[];
    Widget page(String query) => MaterialApp(
        home: PlacePreviewLoader(
            query: query,
            fetch: (q) async {
              queries.add(q);
              return _details;
            },
            builder: (_, data) => Text('${data.rating}')));
    await tester.pumpWidget(page('a'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(page('b'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(queries, ['b']);
    expect(find.text('4.5'), findsOneWidget);
    await tester.pumpWidget(page('c'));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(queries, ['b']);
  });

  testWidgets('빠르게 넘기는 동안은 사진을 요청하지 않고 멈추면 불러온다', (tester) async {
    final service = _Photos();
    await tester.pumpWidget(MaterialApp(
        home: ListView.builder(
            itemCount: 200,
            itemExtent: 300,
            itemBuilder: (_, i) => AddressPhotoPreview(
                address: '서울', title: '$i', size: 300, service: service))));
    await tester.pumpAndSettle();
    final first = service.calls;
    expect(first, greaterThan(0));
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    await tester.fling(find.byType(ListView), const Offset(0, -500), 8000);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final moved = position.pixels;
    expect(moved, greaterThan(600));
    // 손가락이 천천히 움직이기 시작할 때 보인 한 칸까지는 불러올 수 있습니다.
    expect(service.calls - first, lessThanOrEqualTo(1));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(service.calls, greaterThan(first));
    final passed = position.pixels ~/ 300;
    debugPrint('지나간 칸 $passed, 요청 ${service.calls - first}');
    expect(service.calls - first, lessThan(passed ~/ 2));
  });
}
