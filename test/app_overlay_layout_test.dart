import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/common/app_overlays.dart';
import 'package:fluttertrip/widgets/map/map_keyword_sheet.dart';

void main() {
  testWidgets('Confirmation preserves result with large text on narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool? result;
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!),
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showDialog<bool>(
                          context: context,
                          builder: (_) => const AppConfirmDialog(
                              title: '리스트에서 삭제할까요?',
                              message: '선택한 항목을 삭제합니다.',
                              confirmLabel: '리스트에서 삭제',
                              destructive: true));
                    },
                    child: const Text('열기'))))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('리스트에서 삭제'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('Input dialog keeps submit reachable above keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    String? result;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showDialog<String>(
                          context: context,
                          builder: (_) => const AppTextInputDialog(
                              title: '새 링크 가져오기',
                              hint: 'https://…',
                              submitLabel: '가져오기'));
                    },
                    child: const Text('열기'))))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextFormField), 'https://example.com/travel');
    await tester.ensureVisible(find.text('가져오기'));
    await tester.tap(find.text('가져오기'));
    await tester.pumpAndSettle();
    expect(result, 'https://example.com/travel');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Keyword sheet only returns the selection on completion',
      (tester) async {
    Set<String>? result;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showModalBottomSheet<Set<String>>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => const MapKeywordSheet(
                              keywords: {'카페': Icons.coffee, '공원': Icons.park},
                              selected: {}));
                    },
                    child: const Text('열기'))))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, '카페'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    await tester.tap(find.text('1개 선택 · 완료'));
    await tester.pumpAndSettle();
    expect(result, {'카페'});
    expect(tester.takeException(), isNull);
  });
}
