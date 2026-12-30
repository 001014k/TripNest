import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/common/app_overlays.dart';
import 'package:fluttertrip/widgets/map/map_place_info_sheet.dart';

void main() {
  testWidgets('Map guide keeps height and navigation position across pages',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => showAppSheet<void>(
                          context: context,
                          builder: (_) => const MapPlaceInfoSheet()),
                      child: const Text('open')),
                ))));
    await tester.tap(find.text('open'));
    await tester.pump();
    // 시트는 스프링으로 열리므로 완전히 멈춘 뒤 기준 위치를 쟽니다.
    await tester.pump(const Duration(seconds: 1));
    final height = tester.getSize(find.byType(AppSheet)).height;
    final arrow = tester.getCenter(find.byTooltip('다음 페이지'));
    await tester.tap(find.byTooltip('다음 페이지'));
    await tester.pump();
    expect(find.text('지도 버튼은 이렇게 사용해요'), findsOneWidget);
    expect(tester.getSize(find.byType(AppSheet)).height, height);
    expect(tester.getCenter(find.byTooltip('다음 페이지')), arrow);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getSize(find.byType(AppSheet)).height, height);
    expect(tester.getCenter(find.byTooltip('다음 페이지')), arrow);
    await tester.tap(find.byTooltip('이전 페이지'));
    await tester.pump();
    expect(tester.getSize(find.byType(AppSheet)).height, height);
    expect(tester.getCenter(find.byTooltip('다음 페이지')), arrow);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSize(find.byType(AppSheet)).height, height);
    expect(tester.getCenter(find.byTooltip('다음 페이지')), arrow);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
