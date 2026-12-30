import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/planner/ai_answer_text.dart';

void main() {
  testWidgets('answer renders heading and prose without duplicate card address',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: AiAnswerText(
      text: '• 산책 공원 (검증됨)\n → 주소: 강릉시\n → 설명: 바다를 보며 산책해요.',
      hasPlaceCard: true,
    ))));
    expect(find.text('산책 공원'), findsOneWidget);
    expect(find.text('바다를 보며 산책해요.'), findsOneWidget);
    expect(find.textContaining('주소:'), findsNothing);
    expect(tester.widget<Text>(find.text('산책 공원')).style!.fontWeight,
        FontWeight.w600);
  });
  testWidgets(
      'unmatched place keeps its address and long text wraps at large scale',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
        home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: SingleChildScrollView(
              child: AiAnswerText(
        text:
            '[여유로운 강릉 여행]\n• 긴 이름의 산책 공원 (검증됨)\n → 주소: 강릉시\n → 설명: 바다를 보며 천천히 산책하고 휴식을 즐겨보세요.',
      ))),
    )));
    expect(find.textContaining('주소: 강릉시'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
