import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/map/route_order.dart';
import 'package:fluttertrip/widgets/map/route_group_sheet.dart';
import 'package:fluttertrip/widgets/map/route_order_sheet.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

RouteOrderPlace _place(String id, double? meters) => RouteOrderPlace(
    id: id,
    keyword: '카페',
    metersToNext: meters,
    load: () async => (name: '장소 $id', address: '제주시 한림읍 협재로 19-1'));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Shows distances between places and moves a place by its handle',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final moves = <(int, int)>[];
    final opened = <String>[];
    var closed = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RouteOrderSheet(
                places: [_place('a', 400), _place('b', null)],
                controller: controller,
                loading: false,
                bottomInset: 0,
                onReorder: (from, to) => moves.add((from, to)),
                onPlace: opened.add,
                onSortNearest: () {},
                onClose: () => closed++))));
    await tester.pumpAndSettle();
    // 거리는 두 장소 사이에 하나만 있어요.
    expect(find.text('다음 장소까지 400m'), findsOneWidget);
    // 두 곳뿐이면 정리할 순서가 없어요.
    expect(find.text('가까운 순으로 정리'), findsNothing);
    await tester.tap(find.text('장소 b'));
    expect(opened, ['b']);
    await tester.tap(find.byTooltip('목록 닫기'));
    expect(closed, 1);

    final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.drag_indicator_rounded).first));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(moves, [(0, 1)]);
    expect(tester.takeException(), isNull);
  });

  test('Nearest order keeps the first place and visits the closest next', () {
    const points = [
      LatLng(37.50, 127),
      LatLng(37.60, 127),
      LatLng(37.51, 127),
      LatLng(37.55, 127),
    ];
    expect(nearestOrder(points), [0, 2, 3, 1]);
    expect(nearestOrder(const []), isEmpty);
    expect(straightMeters(points[0], points[2]), closeTo(1112, 2));
    expect(distanceLabel(950), '950m');
    expect(distanceLabel(1240), '1.2km');
  });

  test('Overlapping pins share one pin and split when zoomed in', () {
    const points = [
      LatLng(37.5700, 126.9800),
      LatLng(37.5800, 126.9800),
      LatLng(37.5701, 126.9801),
    ];
    expect(groupOverlappingPins(points, 14), [
      [0, 2],
      [1]
    ]);
    expect(groupOverlappingPins(points, 19), [
      [0],
      [1],
      [2]
    ]);
    // 같은 자리는 아무리 확대해도 묶여 있어요.
    expect(groupOverlappingPins([points[0], points[0]], 21), [
      [0, 1]
    ]);
    expect(groupOverlappingPins(const [], 14), isEmpty);
  });

  test('Shared pin label stays short', () {
    expect(routeNumbersLabel([5]), '5');
    expect(routeNumbersLabel([5, 6]), '5·6');
    expect(routeNumbersLabel([1, 2, 3, 4]), '1–4');
    expect(routeNumbersLabel([1, 4, 5, 6]), '1·4–6');
    expect(routeNumbersLabel([1, 3, 5, 7, 9]), '1·3 +3');
  });

  testWidgets('Choosing from a shared pin opens that place', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final chosen = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RouteGroupSheet(onSelect: chosen.add, places: [
      for (final number in [5, 6])
        RouteGroupPlace(
            id: 'p$number',
            number: number,
            keyword: '카페',
            isOwn: true,
            load: () async => (name: '장소 $number', address: '제주시 한림읍')),
    ]))));
    await tester.pumpAndSettle();
    expect(find.text('가까이 모인 장소 2곳'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    await tester.tap(find.text('장소 6'));
    expect(chosen, ['p6']);
    expect(tester.takeException(), isNull);
  });
}
