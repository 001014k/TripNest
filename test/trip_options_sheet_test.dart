import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/planner/trip_options_sheet.dart';

void main() {
  for (final entry in [
    (TripOptionsMode.nearby, '카페', '주변 장소 추천받기'),
    (TripOptionsMode.stay, '조용한', '원하는 공간 추천받기'),
    (TripOptionsMode.companion, '가족', '함께할 여행 추천받기'),
  ]) {
    testWidgets(
        '${entry.$1} requires selection and region, then returns request',
        (tester) async {
      String? request;
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () async {
                          request = await showModalBottomSheet<String>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => TripOptionsSheet(
                                  mode: entry.$1, locate: () async => null));
                        },
                        child: const Text('open')),
                  ))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      await tester.tap(find.text(entry.$2));
      await tester.enterText(find.byType(TextField), '강릉');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(entry.$3));
      await tester.tap(find.text(entry.$3));
      await tester.pumpAndSettle();
      expect(request, contains('강릉'));
      expect(request, contains(entry.$2));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('location failure allows manual region without submitting',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TripOptionsSheet(
      mode: TripOptionsMode.nearby,
      locate: () async => null,
    ))));
    await tester.tap(find.text('현재 위치 사용'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('위치를 확인하지 못했어요'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
  });
}
