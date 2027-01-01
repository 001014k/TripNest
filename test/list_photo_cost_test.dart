import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:fluttertrip/views/lists/marker_info_view.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/places/place_keyword_icon.dart';

MarkerModel _place(int index, String keyword) => MarkerModel(
    id: '$index',
    title: '장소 $index',
    keyword: keyword,
    address: '서울 중구 세종대로 $index',
    lat: 37,
    lng: 127,
    markerImagePath: '');

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('리스트의 장소 줄은 유료 사진을 부르지 않는다 (글자 $scale배)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const keywords = ['카페', '음식점', '자연'];
      await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: Scaffold(
              body: SafeArea(
                  child: ReorderableListView(
                      padding: const EdgeInsets.all(16),
                      buildDefaultDragHandles: false,
                      onReorderItem: (_, __) {},
                      children: [
                for (final (index, keyword) in keywords.indexed)
                  MarkerInfoCard(
                      key: ValueKey(index),
                      marker: _place(index, keyword),
                      details: {
                        'title': '장소 $index',
                        'address': '서울 중구 세종대로 $index',
                        'keyword': keyword
                      },
                      index: index,
                      onDelete: () {},
                      canReorder: true),
              ])))));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(AddressPhotoPreview), findsNothing);
      expect(find.byType(PlaceKeywordThumbnail), findsNWidgets(3));
    });
  }
}
