import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/map/route_order.dart';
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
}
