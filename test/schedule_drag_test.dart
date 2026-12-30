import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/widgets/schedule/schedule_browser.dart';

void main() {
  final day = DateTime(2026, 12, 11);
  ScheduleModel item() => ScheduleModel(
      id: 'a',
      userId: 'owner',
      title: '여행',
      startTime: day.add(const Duration(hours: 1)),
      endTime: day.add(const Duration(hours: 2)),
      revision: 7,
      colorValue: 0xFF222222,
      placeId: 'place',
      collaboratorIds: ['friend']);
  Future<void> mount(WidgetTester tester, ScheduleTimeChange save,
      {bool editable = true}) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: ScheduleDayTimeline(
                    date: day,
                    items: [item()],
                    onOpen: (_) {},
                    onCreate: (_) {},
                    canEdit: (_) => editable,
                    onTimeChange: save)))));
  }

  testWidgets('Long press moves once, keeps duration and metadata',
      (tester) async {
    var calls = 0;
    DateTime? start, end;
    await mount(tester, (original, s, e) async {
      calls++;
      start = s;
      end = e;
      expect(original.revision, 7);
      final updated = scheduleWithTimes(original, s, e);
      expect(updated.placeId, 'place');
      expect(updated.collaboratorIds, ['friend']);
      return true;
    });
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('schedule-block-a'))));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 72));
    await tester.pump();
    expect(calls, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(start, day.add(const Duration(hours: 2)));
    expect(end, day.add(const Duration(hours: 3)));
    expect(tester.takeException(), isNull);
  });
  testWidgets('Resize changes only end; failed save restores geometry',
      (tester) async {
    DateTime? start, end;
    await mount(tester, (_, s, e) async {
      start = s;
      end = e;
      return false;
    });
    final block = find.byKey(const ValueKey('schedule-block-a'));
    final before = tester.getRect(block);
    await tester.drag(
        find.byKey(const ValueKey('schedule-resize-a')), const Offset(0, 72));
    await tester.pumpAndSettle();
    expect(start, day.add(const Duration(hours: 1)));
    expect(end, day.add(const Duration(hours: 3)));
    expect(tester.getRect(block), before);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Read only events have no handle and never save', (tester) async {
    var calls = 0;
    await mount(tester, (_, s, e) async {
      calls++;
      return true;
    }, editable: false);
    expect(find.byKey(const ValueKey('schedule-resize-a')), findsNothing);
    await tester.longPress(find.byKey(const ValueKey('schedule-block-a')));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });
  testWidgets('Cancelled movement does not save', (tester) async {
    var calls = 0;
    await mount(tester, (_, s, e) async {
      calls++;
      return true;
    });
    final block = find.byKey(const ValueKey('schedule-block-a'));
    final before = tester.getRect(block);
    final gesture = await tester.startGesture(tester.getCenter(block));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 36));
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(tester.getRect(block), before);
  });
  testWidgets('Resize stops at minimum duration and move stays in day',
      (tester) async {
    DateTime? start, end;
    await mount(tester, (_, s, e) async {
      start = s;
      end = e;
      return false;
    });
    await tester.drag(
        find.byKey(const ValueKey('schedule-resize-a')), const Offset(0, -72));
    await tester.pumpAndSettle();
    expect(end, day.add(const Duration(hours: 1, minutes: 15)));
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('schedule-block-a'))));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, -200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(start, day);
    expect(end, day.add(const Duration(hours: 1)));
  });
}
