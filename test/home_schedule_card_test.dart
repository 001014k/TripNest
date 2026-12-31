import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/home/home_schedule_card.dart';

void main() {
  Future<void> show(WidgetTester tester, HomeScheduleCard card,
          {double textScale = 1}) =>
      tester.pumpWidget(MaterialApp(
          home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
              child: Scaffold(
                  body: SingleChildScrollView(
                      child: Center(
                          child: SizedBox(width: 320, child: card)))))));

  testWidgets('일정이 있으면 남은 수와 일정, 더 있는 수를 보여준다', (tester) async {
    var added = false, opened = false;
    await show(
        tester,
        HomeScheduleCard(
            dateLabel: '오늘',
            today: true,
            count: 5,
            onAdd: () => added = true,
            onViewAll: () => opened = true,
            children: const [Text('성수동 카페 투어')]));
    expect(find.text('오늘 · 남은 일정 5개', findRichText: true), findsOneWidget);
    expect(find.text('성수동 카페 투어'), findsOneWidget);
    await tester.tap(find.text('일정 추가'));
    await tester.tap(find.text('외 2개 더 · 일정 전체 보기'));
    expect((added, opened), (true, true));
  });

  testWidgets('빈 날은 오늘, 다른 날, 모두 끝난 오늘을 다르게 안내한다', (tester) async {
    HomeScheduleCard card(String label,
            {bool today = false, bool finished = false}) =>
        HomeScheduleCard(
            dateLabel: label,
            today: today,
            finished: finished,
            count: 0,
            onAdd: () {},
            onViewAll: () {});
    await show(tester, card('1월 1일 (금)'));
    expect(find.text('1월 1일 (금) · 일정 없음', findRichText: true), findsOneWidget);
    expect(find.text('아직 비어 있는 날이에요'), findsOneWidget);
    await show(tester, card('오늘', today: true));
    expect(find.text('오늘은 일정이 없어요'), findsOneWidget);
    await show(tester, card('오늘', today: true, finished: true));
    expect(find.text('오늘 일정을 모두 마쳤어요'), findsOneWidget);
    expect(find.text('일정 전체 보기'), findsOneWidget);
  });

  testWidgets('글자를 크게 키워도 넘치지 않는다', (tester) async {
    await show(
        tester,
        HomeScheduleCard(
            dateLabel: '12월 31일 (목)',
            today: false,
            count: 0,
            onAdd: () {},
            onViewAll: () {}),
        textScale: 1.6);
    expect(tester.takeException(), isNull);
  });
}
