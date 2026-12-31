import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/navigation/app_tab_shell.dart';
import 'package:fluttertrip/widgets/map/map_place_panel.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

double _pixelY(double latitude, double zoom) {
  final sine = math.sin(latitude * math.pi / 180);
  return 256 *
      math.pow(2, zoom) *
      (.5 - math.log((1 + sine) / (1 - sine)) / (4 * math.pi));
}

void main() {
  test('Camera target puts the marker the given pixels above the center', () {
    const marker = LatLng(37.5665, 126.978);
    final target = cameraTargetBelow(marker, 16, 120);
    expect(target.longitude, marker.longitude);
    expect(_pixelY(target.latitude, 16) - _pixelY(marker.latitude, 16),
        closeTo(120, .01));
  });

  testWidgets('Panel leaves the map usable and closes when dragged down',
      (tester) async {
    var mapTaps = 0;
    var closed = 0;
    double? height;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
                behavior: HitTestBehavior.opaque, onTap: () => mapTaps++),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: MapPlacePanel(
              session: 'a',
              animation: const AlwaysStoppedAnimation(1),
              maxHeight: 360,
              bottomInset: 0,
              onClose: () => closed++,
              onHeight: (value) => height = value,
              child: const SizedBox(height: 200, child: Text('장소')),
            ),
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(height, 228);
    await tester.tapAt(const Offset(200, 100));
    expect(mapTaps, 1);
    await tester.tapAt(tester.getCenter(find.byType(MapPlacePanel)));
    expect(mapTaps, 1);
    await tester.drag(find.byType(MapPlacePanel), const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(closed, 0);
    await tester.drag(find.byType(MapPlacePanel), const Offset(0, 160));
    await tester.pumpAndSettle();
    expect(closed, 1);
  });

  test('Changing tabs brings the tab bar back', () {
    final tabs = AppTabController()..current = '/map';
    void close() {}
    tabs.setOverlay(close);
    expect(tabs.closeOverlay, close);
    tabs.select('/home');
    expect(tabs.closeOverlay, isNull);
    tabs.dispose();
  });
}
