import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/common/tn_parts.dart';
import 'package:fluttertrip/widgets/map/map_place_sheets.dart';

void main() {
  for (final scale in [1.0, 1.6]) {
    testWidgets('List sheet shows places and closes at text scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = 0;
      var closed = 0;
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: Scaffold(
          body: Builder(builder: (context) {
            return DraggableScrollableSheet(
              initialChildSize: .5,
              minChildSize: 0,
              maxChildSize: .85,
              builder: (_, controller) => MapListSheet(
                onClose: () => closed++,
                controller: controller,
                title: '저장한 장소',
                count: 1,
                caption: '현재 화면 기준',
                bottomInset: 0,
                slivers: [
                  SliverToBoxAdapter(
                    child: MapSavedPlaceRow(
                      keyword: '호텔',
                      isOwn: true,
                      load: () async => (name: '바다 숙소', address: '강릉시'),
                      onTap: () => opened++,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('숙소 · 강릉시'), findsOneWidget);
      expect(tester.getBottomLeft(find.text('숙소 · 강릉시')).dy,
          lessThanOrEqualTo(640));
      await tester.tap(find.text('바다 숙소'));
      expect(opened, 1);
      await tester.tap(find.byTooltip('목록 닫기'));
      expect(closed, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [320.0, 390.0]) {
    testWidgets('List buttons respond at width $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            MapListButton(count: 12, onPressed: () => taps++),
            MapListButton.nearest(onPressed: () => taps++),
          ]),
        ),
      ));
      expect(tester.getSize(find.byType(MapListButton).first).height,
          greaterThanOrEqualTo(48));
      await tester.tap(find.byType(MapListButton).first);
      await tester.tap(find.text('가까운 곳 보기'));
      expect(taps, 2);
      expect(tester.takeException(), isNull);
    });
  }

  test('Keyword tone follows aliases', () {
    expect(mapKeywordTone('맛집'), TNTone.warm);
    expect(mapKeywordTone(null), TNTone.neutral);
  });
}
