import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/design/app_springs.dart';
import 'package:fluttertrip/widgets/common/press_scale.dart';

double _scale(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

Widget _app({bool reduceMotion = false, VoidCallback? onTap}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Material(
          child: Center(
            child: PressScale(
              child: InkWell(
                onTap: onTap,
                child: const SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  test('Standard spring settles at the target without overshoot', () {
    final curve = AppSpring.standardCurve;
    expect(curve.settleDuration, greaterThan(Duration.zero));
    expect(curve.settleDuration, lessThan(const Duration(seconds: 1)));
    var previous = 0.0;
    for (var i = 1; i <= 100; i++) {
      final value = curve.transform(i / 100);
      expect(value, lessThanOrEqualTo(1.0001));
      expect(value, greaterThanOrEqualTo(previous));
      previous = value;
    }
    expect(curve.transform(1), 1);
  });

  testWidgets('Card shrinks on touch-down and still receives the tap',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onTap: () => taps++));
    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(InkWell)));
    await tester.pump();
    expect(_scale(tester), .97);
    await gesture.up();
    await tester.pump();
    expect(_scale(tester), 1);
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('Moving past the slop releases the press for scrolling',
      (tester) async {
    await tester.pumpWidget(_app());
    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(InkWell)));
    await tester.pump();
    expect(_scale(tester), .97);
    await gesture.moveBy(const Offset(0, 24));
    await tester.pump();
    expect(_scale(tester), 1);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Reduced motion keeps the card still', (tester) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    expect(find.byType(AnimatedScale), findsNothing);
  });
}
