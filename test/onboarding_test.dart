import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/services/onboarding/onboarding_service.dart';
import 'package:fluttertrip/views/onboarding/onboarding_gate.dart';
import 'package:fluttertrip/views/onboarding/app_guide_view.dart';
import 'package:fluttertrip/widgets/onboarding/shared_link_guide_button.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('First run can finish all pages and persists across gates',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: OnboardingGate(child: Text('앱 홈'))));
    await tester.pumpAndSettle();
    expect(find.text('발견한 장소를\n나만의 여행으로'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('여행 시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('앱 홈'), findsOneWidget);
    expect(
        await OnboardingService().hasSeen(OnboardingService.introKey), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        const MaterialApp(home: OnboardingGate(child: Text('앱 홈'))));
    await tester.pumpAndSettle();
    expect(find.text('건너뛰기'), findsNothing);
  });
  testWidgets('Skip persists and narrow large-text layout remains usable',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!),
        home: const OnboardingGate(child: Text('앱 홈'))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(find.text('앱 홈'), findsOneWidget);
    expect(
        await OnboardingService().hasSeen(OnboardingService.introKey), isTrue);
  });
  testWidgets('Incoming share defers introduction without marking it completed',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: OnboardingGate(
            shouldDefer: () => true, child: const Text('공유 처리'))));
    await tester.pumpAndSettle();
    expect(find.text('공유 처리'), findsOneWidget);
    expect(
        await OnboardingService().hasSeen(OnboardingService.introKey), isFalse);
  });
  testWidgets('Guide topics open instructions and retain only intro replay',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppGuideView()));
    await tester.tap(find.text('공유 링크 가져오기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('다른 앱의 공유 메뉴'), findsOneWidget);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('첫 실행 소개 다시 보기'), 200);
    await tester.pumpAndSettle();
    expect(find.text('첫 실행 소개 다시 보기'), findsOneWidget);
    expect(find.text('화면 안내 다시 보기'), findsNothing);
  });
  testWidgets('Shared link guide completes two steps and persists',
      (tester) async {
    var added = 0;
    Widget app() => MaterialApp(
        home: Scaffold(
            body: Align(
                alignment: Alignment.topRight,
                child: SharedLinkGuideButton(onPressed: () => added++))));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('링크로 장소를 가져오세요'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('다른 앱에서 바로 공유해도 돼요'), findsOneWidget);
    await tester.tap(find.text('링크 추가'));
    await tester.pumpAndSettle();
    expect(added, 1);
    expect(await OnboardingService().hasSeen(OnboardingService.sharedLinkKey),
        isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('링크로 장소를 가져오세요'), findsNothing);
    await tester.tap(find.text('링크 추가하기'));
    await tester.pumpAndSettle();
    expect(added, 2);
  });
}
