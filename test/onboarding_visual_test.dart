import 'package:fluttertrip/widgets/onboarding/screen_guide_target.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertrip/views/onboarding/onboarding_view.dart';
import 'package:fluttertrip/views/onboarding/app_guide_view.dart';
import 'package:fluttertrip/widgets/onboarding/shared_link_guide_button.dart';

void main() {
  testWidgets('Onboarding and guide screens render at phone size',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final font = File('/System/Library/Fonts/Supplemental/AppleGothic.ttf');
    if (font.existsSync()) {
      await (FontLoader('GuidePreview')
            ..addFont(
                Future.value(ByteData.sublistView(font.readAsBytesSync()))))
          .load();
    }
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    final screens = <String, Widget>{
      'intro': OnboardingView(onFinished: () {}),
      'screen-guide': Scaffold(
          appBar: AppBar(title: const Text('여행 이야기')),
          body: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const Expanded(child: Text('최근')),
                const Expanded(child: Text('인기')),
                ScreenGuideTarget(
                    guide: FeatureGuide.nearby,
                    showOnArrival: true,
                    onTry: () {},
                    child: const Chip(label: Text('내 주변'))),
              ]))),
      'guide': const AppGuideView(),
      'coach': Scaffold(
          appBar: AppBar(title: const Text('공유 링크')),
          body: Align(
              alignment: Alignment.topRight,
              child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: SharedLinkGuideButton(onPressed: () {})))),
    };
    for (final entry in screens.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                  fontFamily: 'GuidePreview',
                  useMaterial3: true,
                  colorScheme:
                      ColorScheme.fromSeed(seedColor: const Color(0xFF222222))
                          .copyWith(primary: const Color(0xFF222222))),
              home: entry.value)));
      await tester.runAsync(() async {
        await precacheImage(
            const AssetImage('assets/images/onboarding_reference.png'),
            tester.element(find.byType(Scaffold).first));
      });
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('/tmp/tripnest-${entry.key}-implemented.png')
            .writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
  });
}
