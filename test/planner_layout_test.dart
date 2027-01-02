import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/widgets/planner/theme_trip_sheet.dart';
import 'package:fluttertrip/widgets/planner/trip_options_sheet.dart';
import 'package:fluttertrip/views/planner/chat_recommendation_view.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false, detectSessionInUri: false),
    );
  });
  tearDownAll(() => Supabase.instance.dispose());

  for (final width in [375.0, 390.0]) {
    testWidgets('Planner cards and keyboard fit at $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester
          .pumpWidget(const MaterialApp(home: ChatRecommendationScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('AI 여행 플래너'), findsOneWidget);
      final left = tester.getTopLeft(find.ancestor(
          of: find.text('근처 명소'), matching: find.byType(InkWell)));
      final right = tester.getTopLeft(find.ancestor(
          of: find.text('테마 여행'), matching: find.byType(InkWell)));
      expect(left.dy, right.dy);
      expect(right.dx, greaterThan(left.dx));
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '서울 카페');
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getBottomRight(find.byTooltip('메시지 보내기')).dy,
          lessThanOrEqualTo(524));
    });
  }

  testWidgets('Planner cards fit a 360px phone with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(360, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!),
        home: const ChatRecommendationScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('동의하지 않으면 메뉴가 열리지 않고 쓰던 질문도 남는다', (tester) async {
    var agreed = false, asked = 0;
    await tester.pumpWidget(MaterialApp(
        home: ChatRecommendationScreen(ensureConsent: (_) async {
      asked++;
      return agreed;
    })));
    await tester.pumpAndSettle();
    await tester.tap(find.text('테마 여행'));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeTripSheet), findsNothing);
    await tester.tap(find.text('근처 명소'));
    await tester.pumpAndSettle();
    expect(find.byType(TripOptionsSheet), findsNothing);
    await tester.enterText(find.byType(TextField), '서울 카페');
    await tester.pump();
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pumpAndSettle();
    expect(asked, 3);
    expect(find.text('서울 카페'), findsOneWidget);
    expect(find.text('어떤 여행을 계획할까요?'), findsOneWidget);
    agreed = true;
    await tester.tap(find.text('테마 여행'));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeTripSheet), findsOneWidget);
  });
}
