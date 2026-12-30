import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/navigation/app_tab_shell.dart';
import 'package:fluttertrip/widgets/onboarding/screen_guide_target.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<void> finishWaiting(WidgetTester tester) async {
    for (var i = 0; i < 35; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Leaving during target wait cancels fallback on the next page',
      (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () =>
                        ScreenGuide.start(context, only: FeatureGuide.nearby),
                    child: const Text('시작')))),
        routes: {
          '/community': (_) => const Scaffold(body: Text('이야기')),
          '/elsewhere': (_) => const Scaffold(body: Text('다른 페이지'))
        }));
    await tester.tap(find.text('시작'));
    await tester.pump(const Duration(milliseconds: 160));
    navigator.currentState!.pushNamed('/elsewhere');
    await finishWaiting(tester);
    expect(find.text('다른 페이지'), findsOneWidget);
    expect(find.byTooltip('안내 닫기'), findsNothing);
    expect(find.text(FeatureGuide.nearby.title), findsNothing);
    expect(find.text('체험용 예시 · 실제로 저장되지 않아요'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Changing retained tabs cancels pending nearby guide',
      (tester) async {
    final tabs = AppTabController();
    addTearDown(tabs.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: tabs,
        child: MaterialApp(home: Builder(builder: (context) {
          tabs.shellRoute = ModalRoute.of(context);
          return Scaffold(
              body: ListenableBuilder(
                  listenable: tabs,
                  builder: (_, child) => Column(children: [
                        TextButton(
                            onPressed: () => ScreenGuide.start(context,
                                only: FeatureGuide.nearby),
                            child: const Text('시작')),
                        AppTabVisibility(
                            active: tabs.current == '/community',
                            child: const ScreenGuideTarget(
                                guide: FeatureGuide.nearby,
                                child: Text('내 주변'))),
                      ])));
        }))));
    await tester.tap(find.text('시작'));
    await tester.pump(const Duration(milliseconds: 160));
    tabs.select('/home');
    await tester.pump();
    await finishWaiting(tester);
    expect(find.byTooltip('안내 닫기'), findsNothing);
    expect(find.text('체험용 예시 · 실제로 저장되지 않아요'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Going back during guide wait cancels pending example',
      (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () =>
                        ScreenGuide.start(context, only: FeatureGuide.nearby),
                    child: const Text('시작')))),
        routes: {'/community': (_) => const Scaffold(body: Text('이야기'))}));
    await tester.tap(find.text('시작'));
    await tester.pump(const Duration(milliseconds: 160));
    navigator.currentState!.pop();
    await finishWaiting(tester);
    expect(find.text('시작'), findsOneWidget);
    expect(find.byTooltip('안내 닫기'), findsNothing);
    expect(find.text(FeatureGuide.nearby.title), findsNothing);
  });
  testWidgets('Retained inactive tab does not show delayed arrival guide',
      (tester) async {
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ValueListenableBuilder<bool>(
                valueListenable: active,
                builder: (_, visible, child) =>
                    AppTabVisibility(active: visible, child: child!),
                child: const ScreenGuideTarget(
                    guide: FeatureGuide.nearby,
                    showOnArrival: true,
                    child: Text('내 주변'))))));
    active.value = false;
    await tester.pump();
    await finishWaiting(tester);
    expect(find.byTooltip('안내 닫기'), findsNothing);
    expect(find.text(FeatureGuide.nearby.title), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
