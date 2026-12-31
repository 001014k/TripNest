import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/navigation/app_tab_shell.dart';
import 'package:fluttertrip/widgets/navigation/tripnest_navigation.dart';

void main() {
  for (final scale in [1.0, 1.5]) {
    testWidgets('Tab footer and FAB remain reachable at text scale $scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = AppTabController();
      var footerTaps = 0;
      var fabTaps = 0;
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(bottom: 34),
            viewPadding: const EdgeInsets.only(bottom: 34),
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: AppTabShell(controller: controller, builders: {
          '/home': (_) => Scaffold(
                bottomNavigationBar:
                    const TripNestNavigation(currentRoute: '/home'),
                floatingActionButton: FloatingActionButton(
                  onPressed: () => fabTaps++,
                  child: const Icon(Icons.add),
                ),
                body: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [
                      const SizedBox(height: 1000),
                      TextButton(
                        key: const ValueKey('last-action'),
                        onPressed: () => footerTaps++,
                        child: const Text('마지막 항목'),
                      ),
                    ],
                  ),
                ),
              ),
        }),
      ));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1600));
      await tester.pumpAndSettle();
      final menuTop =
          tester.getTopLeft(find.byType(TripNestNavigation).first).dy;
      expect(tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
          lessThan(menuTop));
      expect(tester.getBottomLeft(find.byKey(const ValueKey('last-action'))).dy,
          lessThan(menuTop));
      await tester.tap(find.byKey(const ValueKey('last-action')));
      await tester.tap(find.byType(FloatingActionButton));
      expect(footerTaps, 1);
      expect(fabTaps, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });
  }
}
