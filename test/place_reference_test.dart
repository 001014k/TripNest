import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/community/community_post_model.dart';
import 'package:fluttertrip/models/shared_links/link_place_preview_model.dart';
import 'package:fluttertrip/services/community/story_saved_places.dart';
import 'package:fluttertrip/services/places/geocoding_service.dart';
import 'package:fluttertrip/services/places/place_lookup_repository.dart';
import 'package:fluttertrip/services/places/place_reference.dart';
import 'package:fluttertrip/services/places/place_text_resolver.dart';
import 'package:fluttertrip/viewmodels/markers/markercreationscreen_viewmodel.dart';
import 'package:fluttertrip/views/markers/markercreationscreen_view.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

class _Creation extends MarkerCreationScreenViewModel {
  _Creation({this.found, this.pin, this.fails = false});
  final String? found;
  final GeocodedAddress? pin;
  final bool fails;
  @override
  Future<void> fetchUserLists() async {}
  @override
  Future<GeocodedAddress?> getAddressFromCoordinates(
          double a, double b) async =>
      pin;
  @override
  Future<String?> findPlaceId(String title, String address) async {
    if (fails) throw StateError('offline');
    return found;
  }
}

Future<Map<String, dynamic>?> _save(WidgetTester tester, _Creation vm,
    {String? title, String? address, String? id, String? typed}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  Map<String, dynamic>? result;
  await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => TextButton(
              onPressed: () async => result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => MarkerCreationScreen(
                          initialLatLng: const LatLng(37.5, 127),
                          initialTitle: title,
                          initialAddress: address,
                          initialPlaceId: id,
                          createViewModel: () => vm))),
              child: const Text('열기')))));
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  if (typed != null) {
    await tester.enterText(find.byType(TextField).first, typed);
  }
  await tester.tap(find.text('다음'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('카페'));
  await tester.tap(find.text('다음'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, '저장하기'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  test('장소 ID 표기는 값 전체일 때만 인정하고 검색어에서는 장소를 먼저 고른다', () {
    expect(PlaceReference.idOf('google-place:ChIJ_a-1'), 'ChIJ_a-1');
    expect(PlaceReference.idOf('카페 google-place:ChIJ1'), isNull);
    expect(PlaceReference.idIn('google-address:addr1 google-place:ChIJ1'),
        'ChIJ1');
    expect(PlaceReference.idIn('서울 카페'), isNull);
    expect(PlaceReference.visible('google-place:ChIJ1', fallback: '장소'), '장소');
  });

  test('같은 장소는 한 번만 조회하고 원래 표기를 남긴다', () async {
    final fields = <String, String>{};
    final resolver = PlaceTextResolver(
        repository: PlaceLookupRepository(client: MockClient((request) async {
      final id = request.url.pathSegments.last;
      expect(fields.containsKey(id), isFalse, reason: '같은 장소를 두 번 조회함: $id');
      fields[id] = request.url.queryParameters['fields']!;
      if (id == 'gone') return _json({}, 404);
      return _json({
        'id': id,
        'displayName': {'text': '이름 $id'},
        'formattedAddress': '주소 $id'
      });
    })));
    final rows = [
      {'title': 'google-place:cafe', 'address': 'google-place:cafe'},
      {'title': '우리집', 'address': 'google-address:home'},
      {'title': 'google-place:gone', 'address': 'google-place:gone'},
      {'title': '예전 장소', 'address': '예전 주소'},
    ];
    final filled = await resolver.fill(rows);
    expect(filled.map((r) => r['title']),
        ['이름 cafe', '우리집', PlaceTextResolver.unavailableName, '예전 장소']);
    expect(
        filled.map((r) => r['address']), ['주소 cafe', '주소 home', '', '예전 주소']);
    expect(PlaceTextResolver.stored(filled[0], 'title'), 'google-place:cafe');
    expect(PlaceTextResolver.stored(filled[3], 'title'), '예전 장소');
    // 주소만 필요한 장소는 더 비싼 이름 항목을 요청하지 않습니다.
    expect(fields['home'], 'id,formattedAddress');
    fields.remove('gone');
    await resolver.fill(rows.take(2));
  });

  test('장소 ID를 알면 사진 조회에 검색을 쓰지 않는다', () async {
    final methods = <String>[];
    final repository =
        PlaceLookupRepository(client: MockClient((request) async {
      methods.add('${request.method} ${request.url.path}');
      return _json({'id': 'ChIJ1', 'photos': []});
    }));
    await repository.lookup(
        'google-place:ChIJ1, ', PlaceLookupRepository.photoFields);
    expect(methods, ['GET /v1/places/ChIJ1']);
  });

  testWidgets('검색한 장소는 이름을 고치지 않으면 ID만 저장한다', (tester) async {
    final result = await _save(tester, _Creation(),
        title: '서울 카페', address: '서울 1', id: 'ChIJ1');
    expect(result?['title'], 'google-place:ChIJ1');
    expect(result?['address'], 'google-place:ChIJ1');
    expect(result?['displayTitle'], '서울 카페');
  });

  testWidgets('이름은 고칠 수 없고 이름과 주소 모두 찾은 ID로 저장한다', (tester) async {
    final result = await _save(tester, _Creation(found: 'ChIJ2'),
        title: '서울 카페', address: '서울 1');
    expect(result?['title'], 'google-place:ChIJ2');
    expect(result?['displayTitle'], '서울 카페');
    expect(result?['address'], 'google-place:ChIJ2');
  });

  testWidgets('지도에서 찍은 위치는 주소만 ID로 저장한다', (tester) async {
    final result = await _save(
        tester, _Creation(pin: (address: '서울 2', placeId: 'addr2')),
        typed: '우리집');
    expect(result?['title'], '우리집');
    expect(result?['address'], 'google-address:addr2');
  });

  testWidgets('장소를 확인하지 못하면 저장하지 않고 알린다', (tester) async {
    final result = await _save(tester, _Creation(fails: true),
        title: '서울 카페', address: '서울 1');
    expect(result, isNull);
    expect(find.text('장소를 확인하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
  });

  test('공유 링크는 게시물의 이름은 지키고 Google 이름·주소는 ID로 바꾼다', () {
    const google = LinkPlacePreview(
        url: '',
        title: 'Google 이름',
        address: '주소',
        placeId: 'ChIJ1',
        googleTitle: true);
    expect(google.storedTitle, 'google-place:ChIJ1');
    final fromPost = google.copyWith(url: 'u', title: '게시물 이름');
    expect(fromPost.storedTitle, '게시물 이름');
    expect(fromPost.storedAddress, 'google-place:ChIJ1');
  });

  test('이름이 달라도 같은 장소 ID면 이미 저장한 이야기로 본다', () {
    final post = CommunityPost.fromMap({
      'id': 'p',
      'author_id': 'a',
      'place_title': '서울 카페',
      'place_title_ref': 'google-place:ChIJ1',
      'place_address': '서울 1',
      'place_address_ref': 'google-place:ChIJ1',
    });
    expect(
        StorySavedPlaces.matches(
            post, {'title': '우리 아지트', 'address': 'google-place:ChIJ1'}),
        isTrue);
    expect(
        StorySavedPlaces.matches(
            post, {'title': '다른 곳', 'address': 'google-place:ChIJ9'}),
        isFalse);
  });
}
