import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/widgets/onboarding/screen_guide_target.dart';

Future<void> waitForGuide(WidgetTester tester) async {
  for (var i = 0; i < 7; i++) {
    await tester.pump(const Duration(milliseconds: 160));
  }
  await tester.pumpAndSettle();
}

String guideTitle(FeatureGuide guide) => switch (guide) {
      FeatureGuide.keywords => '원하는 장소만\n골라보세요',
      FeatureGuide.routeOrder => '가고 싶은 순서대로\n여행을 준비해요',
      FeatureGuide.nearby => '내 주변의 이야기를\n발견해 보세요',
      FeatureGuide.storySave => '이야기 속 장소를\n내 지도에 저장해요',
      FeatureGuide.temporaryMarker => '발견한 장소를\n내 지도에 담아보세요',
      _ => guide.title,
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('Replay navigates to real page and close never invokes action',
      (tester) async {
    var invoked = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () =>
                      ScreenGuide.start(context, only: FeatureGuide.nearby),
                  child: const Text('화면 안내')))),
      routes: {
        '/community': (_) => Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: ScreenGuideTarget(
                    guide: FeatureGuide.nearby,
                    onTry: () => invoked++,
                    child: TextButton(
                        onPressed: () => invoked++,
                        child: const Text('실제 내 주변 버튼')))))
      },
    ));
    await tester.tap(find.text('화면 안내'));
    await waitForGuide(tester);
    expect(find.text('실제 내 주변 버튼'), findsOneWidget);
    expect(find.text(guideTitle(FeatureGuide.nearby)), findsOneWidget);
    expect(invoked, 0);
    await tester.tap(find.byTooltip('안내 닫기'));
    await tester.pumpAndSettle();
    expect(invoked, 0);
    expect(find.text(guideTitle(FeatureGuide.nearby)), findsNothing);
  });

  testWidgets('Next walks all feature pages without executing their actions',
      (tester) async {
    Widget page(String name) => Scaffold(
        appBar: AppBar(title: Text(name)),
        body: Column(children: [
          for (final guide in FeatureGuide.values)
            ScreenGuideTarget(
                guide: guide,
                child: TextButton(
                    onPressed: () {}, child: Text('대상 ${guide.name}')))
        ]));
    await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => ScreenGuide.start(context),
                  child: const Text('전체 안내')))),
      routes: {
        '/map': (_) => page('지도'),
        '/community': (_) => page('이야기'),
        '/list': (_) => page('리스트')
      },
    ));
    await tester.tap(find.text('전체 안내'));
    for (var i = 0; i < ScreenGuide.order.length; i++) {
      await waitForGuide(tester);
      expect(find.text(guideTitle(ScreenGuide.order[i])), findsOneWidget);
      // 전용 안내 카드는 '다음 안내', 기본 카드는 '다음'을 사용합니다.
      final special = [
        FeatureGuide.keywords,
        FeatureGuide.routeOrder,
        FeatureGuide.nearby,
        FeatureGuide.storySave,
        FeatureGuide.temporaryMarker
      ].contains(ScreenGuide.order[i]);
      final label = i == ScreenGuide.order.length - 1
          ? '완료'
          : special
              ? '다음 안내'
              : '다음';
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
    }
    await tester.pumpAndSettle();
    expect(find.text('완료'), findsNothing);
  });

  testWidgets('Try invokes highlighted real control once', (tester) async {
    var invoked = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () =>
                      ScreenGuide.start(context, only: FeatureGuide.keywords),
                  child: const Text('시작')))),
      routes: {
        '/map': (_) => Scaffold(
            body: Center(
                child: ScreenGuideTarget(
                    guide: FeatureGuide.keywords,
                    onTry: () => invoked++,
                    child: const Icon(Icons.tune))))
      },
    ));
    await tester.tap(find.text('시작'));
    await waitForGuide(tester);
    await tester.ensureVisible(find.text('직접 해보기 →'));
    await tester.tap(find.text('직접 해보기 →'));
    await tester.pumpAndSettle();
    expect(invoked, 1);
  });

  testWidgets('Context guide fits small screen and persists dismissal',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget app() => MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!),
        home: const Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: ScreenGuideTarget(
                    guide: FeatureGuide.collaboration,
                    showOnArrival: true,
                    child: Text('멤버 · 친구 초대')))));
    await tester.pumpWidget(app());
    await waitForGuide(tester);
    expect(find.text(FeatureGuide.collaboration.title), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('완료'));
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await waitForGuide(tester);
    expect(find.text(FeatureGuide.collaboration.title), findsNothing);
  });
}
