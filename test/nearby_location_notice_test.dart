import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/community/nearby_location_notice.dart';

void main() {
  testWidgets(
      'Location recovery fits large text and opens settings instructions',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 740), textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
                body: NearbyLocationNotice(onRetry: () => retries++)))));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('다시 시도하기'), 150);
    await tester.tap(find.text('다시 시도하기'));
    expect(retries, 1);
    await tester.scrollUntilVisible(find.text('위치 설정 방법 보기'), 100);
    await tester.tap(find.text('위치 설정 방법 보기'));
    await tester.pumpAndSettle();
    expect(find.text('TripNest 설정 열기'), findsOneWidget);
    expect(find.text('기기의 위치 기능 켜기'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('설정했어요 · 다시 시도'), 150,
        scrollable: find.byType(Scrollable).last);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -250));
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정했어요 · 다시 시도'));
    await tester.pumpAndSettle();
    expect(retries, 2);
    expect(find.text('내 주변 이야기를 보려면'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
