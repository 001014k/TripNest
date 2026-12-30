import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/widgets/schedule/schedule_browser.dart';

ScheduleModel event(String id, DateTime start, DateTime end) => ScheduleModel(
    id: id,
    userId: 'owner',
    title: id,
    startTime: start,
    endTime: end,
    colorValue: 0xFF222222);

void main() {
  test('Day boundaries include overnight events but exclude midnight endings',
      () {
    final day = DateTime(2026, 12, 10);
    expect(
        scheduleOnDay(
            event('overnight', DateTime(2026, 12, 9, 23),
                DateTime(2026, 12, 10, 1)),
            day),
        isTrue);
    expect(scheduleOnDay(event('ends', DateTime(2026, 12, 9, 23), day), day),
        isFalse);
    expect(
        scheduleOnDay(
            event('next', DateTime(2026, 12, 11), DateTime(2026, 12, 11, 1)),
            day),
        isFalse);
  });

  testWidgets('Month, day, and month agenda show the appropriate events',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final day = DateTime(2026, 12, 10);
    final items = [
      event('오늘 여행', DateTime(2026, 12, 10, 11), DateTime(2026, 12, 10, 12)),
      event('내일 여행', DateTime(2026, 12, 11, 11), DateTime(2026, 12, 11, 12))
    ];
    DateTime? selected;
    ScheduleModel? opened;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ScheduleBrowser(
      date: day,
      month: day,
      items: items,
      onDate: (v) => selected = v,
      onCreate: (_) {},
      onOpen: (v) => opened = v,
      onRetry: () {},
    ))));
    await tester.pumpAndSettle();
    // 첫 화면은 일 보기(타임라인)입니다.
    expect(find.byType(ScheduleDayTimeline), findsOneWidget);
    expect(find.text('일정 1개'), findsOneWidget);
    await tester.tap(find.text('월').first);
    await tester.pumpAndSettle();
    // 월 보기: 달력 + 이번 달 일정 전체
    expect(find.text('이번 달 일정'), findsOneWidget);
    expect(find.text('2개'), findsOneWidget);
    await tester.tap(find.text('목록'));
    await tester.pumpAndSettle();
    // 목록 보기: 날짜별로 묶어 보여 줍니다.
    expect(find.text('일정 2개'), findsOneWidget);
    expect(find.text('12월 11일 (금)'), findsOneWidget);
    await tester.tap(find.text('내일 여행'));
    expect(opened?.id, '내일 여행');
    await tester.tap(find.text('일', skipOffstage: false).first);
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleDayTimeline), findsOneWidget);
    await tester.tap(find.byTooltip('다음 날'));
    expect(selected, DateTime(2026, 12, 11));
    await tester.tap(find.text('오늘'));
    expect(DateUtils.isSameDay(selected, DateTime.now()), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Overlapping events remain separate and empty hours create at selected time',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final day = DateTime(2026, 12, 10);
    DateTime? created;
    String? opened;
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
      child: Scaffold(
          body: SingleChildScrollView(
              child: ScheduleDayTimeline(
        date: day,
        items: [
          event('첫 일정', day, DateTime(2026, 12, 10, 1)),
          event('겹친 일정', day, DateTime(2026, 12, 10, 2))
        ],
        onOpen: (v) => opened = v.id,
        onCreate: (v) => created = v,
      ))),
    )));
    final first = find.textContaining('첫 일정').first;
    final second = find.textContaining('겹친 일정').first;
    expect(tester.getRect(first).overlaps(tester.getRect(second)), isFalse);
    await tester.tap(second);
    expect(opened, '겹친 일정');
    await tester.longPressAt(const Offset(250, 350));
    expect(created, DateTime(2026, 12, 10, 3));
    expect(tester.takeException(), isNull);
  });
}
