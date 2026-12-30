import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/onboarding/route_guide_card.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets('Route coach actions fit $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? result;
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async {
                        result = await showDialog<String>(
                            context: context,
                            builder: (_) => const Material(
                                type: MaterialType.transparency,
                                child: RouteGuideCard(
                                    target: Rect.fromLTWH(270, 430, 48, 48),
                                    last: true,
                                    canTry: true)));
                      },
                      child: const Text('open'))))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('가고 싶은 순서대로\n여행을 준비해요'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('직접 해보기 →'));
      await tester.tap(find.text('직접 해보기 →'));
      await tester.pumpAndSettle();
      expect(result, 'try');
    });
  }
}
