import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/planner/planner_place_card.dart';

void main() {
  testWidgets(
      'photo card keeps information and add action visible with large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var added = 0;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: SingleChildScrollView(
              child: Padding(
        padding: const EdgeInsets.all(24),
        child: PlannerPlaceCard(place: const {
          'title': '바다가 보이는 긴 이름의 카페',
          'address': '강릉시 해안로 123',
          'rating': 4.5
        }, onAdd: () => added++),
      ))),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('4.5'), findsOneWidget);
    await tester.ensureVisible(find.text('지도에 추가'));
    await tester.tap(find.text('지도에 추가'));
    expect(added, 1);
    expect(find.byTooltip('사진 확대'), findsNothing);
    await tester.tap(find.text('바다가 보이는 긴 이름의 카페'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
