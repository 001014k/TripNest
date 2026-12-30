import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/onboarding/unsaved_place_guide_card.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets('Unsaved place coach actions fit $size', (tester) async {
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
                                child: UnsavedPlaceGuideCard(
                                    target: Rect.fromLTWH(270, 250, 48, 48),
                                    last: true,
                                    canTry: true)));
                      },
                      child: const Text('open'))))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('발견한 장소를\n내 지도에 담아보세요'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // 작은 화면에서는 카드가 버튼을 가리지 않도록 내부 내용을 스크롤합니다.
      await tester.ensureVisible(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(find.text('닫기').hitTestable(), findsOneWidget);
      expect(find.text('직접 해보기 →').hitTestable(), findsOneWidget);
      await tester.tap(find.text('직접 해보기 →'));
      await tester.pumpAndSettle();
      expect(result, 'try');
    });
  }
}
