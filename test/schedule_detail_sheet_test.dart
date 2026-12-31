import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/widgets/schedule/schedule_detail_sheet.dart';

class _Schedules extends Fake implements ScheduleService {
  @override
  Future<List<String>> loadNicknames(List<String> ids) async => ['지은', '수현'];
}

class _Markers extends Fake implements MarkerService {
  @override
  Future<Map<String, dynamic>?> loadMarkerDetail(String markerId) async =>
      {
        'title': '대림창고',
        'address': '서울 성동구 성수이로 78',
        'keyword': '카페',
        'lat': 37.5,
        'lng': 127,
      };
}

void main() {
  Future<void> show(WidgetTester tester, {required bool editable}) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ScheduleDetailSheet(
                editable: editable,
                service: _Schedules(),
                markerService: _Markers(),
                item: ScheduleModel(
                    id: 's',
                    userId: 'me',
                    title: '성수동 카페 투어',
                    startTime: DateTime(2026, 12, 21, 14),
                    endTime: DateTime(2026, 12, 21, 16, 50),
                    placeId: 'p',
                    colorValue: 0,
                    collaboratorIds: const ['a', 'b'])))));
    await tester.pumpAndSettle();
  }

  testWidgets('Own schedule shows place, people and edit actions',
      (tester) async {
    await show(tester, editable: true);
    expect(find.text('12월 21일 (월)'), findsOneWidget);
    expect(find.text('대림창고'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.text('지은, 수현'), findsOneWidget);
    expect(find.text('삭제'), findsOneWidget);
    expect(find.text('일정 편집'), findsOneWidget);
  });

  testWidgets('Shared schedule is read only', (tester) async {
    await show(tester, editable: false);
    expect(find.text('공유받은 일정'), findsOneWidget);
    expect(find.text('삭제'), findsNothing);
    expect(find.text('일정 편집'), findsNothing);
  });
}
