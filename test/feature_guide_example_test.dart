import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/onboarding/feature_guide_example.dart';
import 'package:fluttertrip/widgets/onboarding/screen_guide_target.dart';

void main() {
  Future<void> show(WidgetTester tester, FeatureGuide guide) async {
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: FeatureGuideExample(guide: guide))));
    await tester.pumpAndSettle();
  }

  testWidgets('Saving a sample updates only local state and resets on remount',
      (tester) async {
    await show(tester, FeatureGuide.storySave);
    expect(find.text('체험용 예시 · 실제로 저장되지 않아요'), findsOneWidget);
    await tester.tap(find.byTooltip('예시 장소 저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('예시 장소 저장'));
    await tester.pumpAndSettle();
    expect(find.text('저장됨 · 체험 상태만 변경됐어요.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, FeatureGuide.storySave);
    expect(find.text('저장됨 · 체험 상태만 변경됐어요.'), findsNothing);
  });
  testWidgets('Temporary sample disappears when dismissed; saved one remains',
      (tester) async {
    await show(tester, FeatureGuide.temporaryMarker);
    await tester.tap(find.text('장소 카드 닫기'));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 않은 임시 핀이 사라졌어요.'), findsOneWidget);
    await tester.tap(find.text('다시 체험하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 지도에 저장 · 예시'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장소 카드 닫기'));
    await tester.pumpAndSettle();
    expect(find.text('저장한 장소는 장소 카드를 닫아도 남아요.'), findsOneWidget);
    expect(find.text('저장하지 않은 임시 핀이 사라졌어요.'), findsNothing);
  });
  testWidgets(
      'Example roles change permissions without any provider or backend',
      (tester) async {
    await show(tester, FeatureGuide.collaboration);
    await tester.tap(find.text('편집자'));
    await tester.pumpAndSettle();
    expect(find.text('장소 추가·삭제가 가능해요.'), findsOneWidget);
    await tester.tap(find.text('게스트'));
    await tester.pumpAndSettle();
    expect(find.text('리스트와 장소를 읽기만 할 수 있어요.'), findsOneWidget);
  });
  testWidgets('Reordering example changes number order', (tester) async {
    await show(tester, FeatureGuide.routeOrder);
    final list =
        tester.widget<ReorderableListView>(find.byType(ReorderableListView));
    list.onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    await tester.tap(find.text('번호 핀으로 보기'));
    await tester.pumpAndSettle();
    expect(find.text('1 → 바다가 보이는 산책길'), findsOneWidget);
    expect(find.text('3 → 골목 속 작은 카페'), findsOneWidget);
  });
  testWidgets('Missing real targets fall back to examples and can advance',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => ScreenGuide.start(context),
                    child: const Text('안내 시작')))),
        routes: {'/map': (_) => const Scaffold(body: Text('데이터 없음'))}));
    await tester.tap(find.text('안내 시작'));
    for (var step = 0; step < 2; step++) {
      for (var i = 0; i < 33; i++) {
        await tester.pump(const Duration(milliseconds: 160));
      }
      await tester.pumpAndSettle();
      expect(find.text(ScreenGuide.order[step].title), findsOneWidget);
      expect(find.text('체험용 예시 · 실제로 저장되지 않아요'), findsOneWidget);
      if (step == 0) {
        await tester.ensureVisible(find.text('다음 안내'));
        await tester.tap(find.text('다음 안내'));
      } else {
        await tester.tap(find.byTooltip('예시 안내 닫기'));
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('Missing-data try leads to preparation instead of a dead end',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () => ScreenGuide.start(context,
                        only: FeatureGuide.routeOrder),
                    child: const Text('시작')))),
        routes: {
          '/map': (_) => const Scaffold(),
          '/list': (_) => const Scaffold(body: Text('리스트 준비 화면'))
        }));
    await tester.tap(find.text('시작'));
    for (var i = 0; i < 33; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('직접 해보기'));
    await tester.tap(find.text('직접 해보기'));
    await tester.pumpAndSettle();
    expect(find.text('리스트 준비 화면'), findsOneWidget);
  });

  testWidgets('All examples fit narrow screens with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final guide in FeatureGuide.values) {
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!),
          home: Scaffold(
              body: FeatureGuideExample(key: ValueKey(guide), guide: guide))));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('안내 마치기'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: guide.name);
    }
  });
}
