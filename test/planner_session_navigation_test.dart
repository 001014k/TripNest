import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/planner/planner_session_navigator.dart';

class _Planner extends StatefulWidget {
  const _Planner();
  @override
  State<_Planner> createState() => _PlannerState();
}

class _PlannerState extends State<_Planner> {
  bool chatting = false;
  @override
  Widget build(BuildContext context) => Scaffold(
          body: PlannerSessionNavigator(
        home: Center(
            child: TextButton(
                onPressed: () => setState(() => chatting = true),
                child: const Text('플래너 시작'))),
        chat: chatting ? const Center(child: Text('AI 대화')) : null,
        onLeaveChat: () => setState(() => chatting = false),
      ));
}

void main() {
  Future<void> openChat(WidgetTester tester, TargetPlatform platform) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: platform),
      home: Builder(
          builder: (context) => Scaffold(
                  body: TextButton(
                onPressed: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(builder: (_) => const _Planner())),
                child: const Text('지도'),
              ))),
    ));
    await tester.tap(find.text('지도'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('플래너 시작'));
    await tester.pumpAndSettle();
    expect(find.text('AI 대화'), findsOneWidget);
  }

  testWidgets('Android back returns to planner, then to map', (tester) async {
    await openChat(tester, TargetPlatform.android);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('플래너 시작'), findsOneWidget);
    expect(find.text('지도'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('지도'), findsOneWidget);
  });
  testWidgets('iOS edge swipe returns to planner before map', (tester) async {
    await openChat(tester, TargetPlatform.iOS);
    await tester.dragFrom(const Offset(1, 250), const Offset(700, 0));
    await tester.pumpAndSettle();
    expect(find.text('플래너 시작'), findsOneWidget);
    expect(find.text('지도'), findsNothing);
    await tester.dragFrom(const Offset(1, 250), const Offset(700, 0));
    await tester.pumpAndSettle();
    expect(find.text('지도'), findsOneWidget);
  });
}
