import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/onboarding/unsaved_place_guide_card.dart';

void main() {
  for (final y in [40.0, 260.0, 480.0]) {
    testWidgets('Place control at $y stays clear of card with enlarged text',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final target = Rect.fromLTWH(240, y, 48, 48);
      String? result;
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async {
                        result = await showGeneralDialog<String>(
                            context: context,
                            pageBuilder: (_, animation, secondaryAnimation) =>
                                Material(
                                    type: MaterialType.transparency,
                                    child: UnsavedPlaceGuideCard(
                                        target: target,
                                        last: true,
                                        canTry: true)));
                      },
                      child: const Text('열기'))))));
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      final card =
          tester.getRect(find.byKey(const ValueKey('unsaved-guide-card')));
      expect(card.overlaps(target), isFalse);
      final pointer =
          tester.getRect(find.byKey(const ValueKey('unsaved-guide-pointer')));
      expect(pointer.overlaps(target), isFalse);
      expect(pointer.overlaps(card), isFalse);
      expect(pointer.center.dx, target.center.dx);
      expect(card.top, greaterThanOrEqualTo(0));
      expect(card.bottom, lessThanOrEqualTo(568));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('직접 해보기 →'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('직접 해보기 →'));
      await tester.pumpAndSettle();
      expect(result, 'try');
      expect(tester.takeException(), isNull);
    });
  }
}
