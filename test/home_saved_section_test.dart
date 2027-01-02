import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/lists/list_model.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/viewmodels/home/home_viewmodel.dart';
import 'package:fluttertrip/views/home/home_view.dart';
import 'package:fluttertrip/widgets/common/tn_parts.dart';
import 'package:fluttertrip/widgets/home/home_list_cards.dart';
import 'package:fluttertrip/widgets/home/home_sample_list.dart';
import 'package:fluttertrip/widgets/home/home_saved_parts.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:provider/provider.dart';

void main() {
  test('장소 칸에는 종류와 시·군·구만 짧게 보여준다', () {
    expect(homePlaceSubtitle('카페', '대한민국 서울특별시 성동구 아차산로9길 8'), '카페 · 성동구');
    expect(homePlaceSubtitle('음식점', '강원 강릉시 초당순두부길'), '맛집 · 강릉시');
    expect(homePlaceSubtitle('자연', '경기도 성남시 분당구 정자동'), '자연 · 성남시');
    expect(homePlaceSubtitle('카페', '세종특별자치시 한누리대로 1'), '카페 · 세종시');
    expect(homePlaceSubtitle('기타', '서울 중구 세종대로'), '중구');
    expect(homePlaceSubtitle('카페', '1-1 Shibuya, Tokyo'), '카페');
    expect(homePlaceSubtitle('default', 'No Address'), '');
  });

  group('최근 저장', () {
    late HomeDashboardViewModel vm;
    setUp(() {
      vm = HomeDashboardViewModel(
          owner: () => 'a', markerLoader: () async => [])
        ..loadingRecentMarkers = false
        ..loadingSharedLinks = false;
    });
    tearDown(() => vm.dispose());

    MarkerModel place(int i) => MarkerModel(
        id: '$i',
        title: '장소 $i',
        keyword: '카페',
        address: '서울 성동구 $i',
        lat: 37,
        lng: 127,
        markerImagePath: '');
    final link = SharedLinkModel(
        userId: 'a',
        url: 'https://example.com/post',
        platform: 'Instagram',
        createdAt: DateTime(2027));

    Future<void> show(WidgetTester tester,
        {List<MarkerModel> markers = const [],
        List<SharedLinkModel> links = const [],
        VoidCallback? onLinks}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(
                      child: HomeSavedSection(
                          markers: markers,
                          sharedLinks: links,
                          onViewPlaces: () {},
                          onViewLinks: onLinks ?? () {}))))));
      await tester.pump();
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 60));
    }

    testWidgets('둘 다 없으면 시작하는 방법 두 가지만 보여준다', (tester) async {
      var opened = false;
      await show(tester, onLinks: () => opened = true);
      expect(find.text('지도에서 장소 고르기'), findsOneWidget);
      expect(find.text('링크로 장소 찾기'), findsOneWidget);
      expect(find.byType(TNChip), findsNothing);
      expect(find.text('전체 보기'), findsNothing);
      await tester.tap(find.text('링크로 장소 찾기'));
      expect(opened, isTrue);
    });

    testWidgets('장소가 있으면 장소를 열고, 링크를 눌러도 사진을 버리지 않는다', (tester) async {
      await show(tester, markers: [for (var i = 0; i < 5; i++) place(i)]);
      expect(find.text('카페 · 성동구'), findsWidgets);
      expect(find.text('전체 보기'), findsOneWidget);
      final photo = find.byKey(const ValueKey('recent-photo-0'),
          skipOffstage: false);
      final state = tester.state(photo);

      await tester.tap(find.text('링크'));
      await tester.pump();
      expect(find.text('링크로 장소 찾기'), findsOneWidget);
      expect(find.text('지도에서 장소 고르기'), findsNothing);
      expect(find.text('전체 보기'), findsNothing);
      expect(tester.state(photo), same(state));
      await finish(tester);
    });

    testWidgets('끝에 걸친 칸은 넘기기 전까지 유료 사진을 부르지 않는다', (tester) async {
      await show(tester, markers: [for (var i = 0; i < 5; i++) place(i)]);
      await tester.pump(const Duration(seconds: 3));
      final enabled = tester
          .widgetList<AddressPhotoPreview>(find.byType(AddressPhotoPreview))
          .where((photo) => photo.enabled)
          .length;
      expect(enabled, lessThanOrEqualTo(3));
      await finish(tester);
    });

    testWidgets('링크만 있으면 링크를 먼저 열고, 다시 불러와도 그대로 둔다', (tester) async {
      await show(tester, links: [link]);
      expect(find.text('Instagram · 장소 0개'), findsOneWidget);
      vm.loadingRecentMarkers = true;
      await show(tester, links: [link]);
      expect(find.text('Instagram · 장소 0개'), findsOneWidget);
      await finish(tester);
    });
  });

  testWidgets('리스트 카드와 빈 자리는 글자를 키워도 넘치지 않는다', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(MaterialApp(
          home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                  body: SingleChildScrollView(
                      child: Column(children: [
                HomeListCard(
                    list: ListModel(
                        id: '1',
                        name: '강릉 겨울 바다 여행',
                        keywords: const ['음식점', '카페', '자연'],
                        createdAt: DateTime(2027),
                        markerCount: 12,
                        collaboratorCount: 2),
                    onTap: () {}),
                HomeSampleList(onBrowse: () {}, onCreate: () {}),
              ]))))));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('장소 12개 · 맛집, 카페'), findsOneWidget);
      expect(find.byType(AddressPhotoPreview), findsNothing);
    }
  });
}
