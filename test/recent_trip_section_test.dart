import 'package:flutter/material.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/planner/recent_trip_section.dart';

void main() {
  testWidgets('기록은 첫 장소 미리보기를 사용하고 제목 배경 이미지는 제거한다', (tester) async {
    final history = TripHistoryController(
      deleteRecord: (_) async {},
      loadPage: (_) async => [
        {
          'id': '1',
          'title': '서울 여행',
          'preview_title': '첫 번째 장소',
          'preview_address': '서울 첫 번째 주소'
        },
        {'id': '2', 'title': '사진 정보 없는 기록'},
      ],
    );
    addTearDown(history.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RecentTripSection(
      latest: {'id': '1', 'title': '서울 여행'},
      history: history,
      loadRecord: (_) async => {},
      onSelect: (_) {},
    ))));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    final preview =
        tester.widget<AddressPhotoPreview>(find.byType(AddressPhotoPreview));
    expect(preview.title, '첫 번째 장소');
    expect(preview.address, '서울 첫 번째 주소');
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/login_seoul.png'),
        findsNothing);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).image != null),
        findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'history header and filters fit a narrow screen without action buttons',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var created = false;
    final history = TripHistoryController(
        deleteRecord: (_) async {},
        loadPage: (_) async => [
              {'id': '1', 'title': '테마 여행 · Seoul · 맛집'},
              {'id': '2', 'title': '스테이 & 무드 · Seoul'},
            ]);
    addTearDown(history.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RecentTripSection(
      latest: {'id': '1', 'title': '최근 계획'},
      history: history,
      loadRecord: (_) async => {},
      onSelect: (_) {},
      onNew: () => created = true,
    ))));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '스테이'));
    await tester.tap(find.widgetWithText(ChoiceChip, '스테이'));
    await tester.pumpAndSettle();
    expect(find.text('테마 여행 · Seoul · 맛집'), findsNothing);
    expect(find.text('스테이 & 무드 · Seoul'), findsOneWidget);
    expect(find.byTooltip('새 여행 계획'), findsNothing);
    expect(find.byTooltip('기록 검색'), findsNothing);
    expect(created, isFalse);
  });

  testWidgets(
      'latest plan opens directly and history supports retry and selection',
      (tester) async {
    TripRecord? selected;
    var attempts = 0;
    final latest = <String, dynamic>{'id': '1', 'title': '강릉 힐링 여행'};
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RecentTripSection(
          latest: latest,
          onSelect: (record) => selected = record,
          loadRecord: (id) async =>
              id == '1' ? latest : {'id': id, 'title': '부산 맛집 여행'},
          history: TripHistoryController(
              deleteRecord: (_) async {},
              loadPage: (query) async {
                if (attempts++ == 0) throw Exception('offline');
                return [
                  latest,
                  {'id': '2', 'title': '부산 맛집 여행'}
                ];
              }),
        ),
      ),
    ));
    await tester.tap(find.text('강릉 힐링 여행'));
    await tester.pumpAndSettle();
    expect(selected, same(latest));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    expect(find.text('여행 계획을 불러오지 못했어요.'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('부산 맛집 여행'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('부산 맛집 여행'));
    await tester.pumpAndSettle();
    expect(selected?['title'], '부산 맛집 여행');
    expect(find.text('최근 여행 계획'), findsOneWidget);
  });

  testWidgets('history preserves scroll and cached summaries when reopened',
      (tester) async {
    var calls = 0;
    final records = List.generate(
        20,
        (i) => <String, dynamic>{
              'id': '$i',
              'title': '여행 기록 $i',
              'created_at': '2026-11-18T00:00:00Z'
            });
    final history = TripHistoryController(
        deleteRecord: (_) async {},
        loadPage: (_) async {
          calls++;
          return records;
        });
    addTearDown(history.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RecentTripSection(
      latest: records.first,
      history: history,
      loadRecord: (id) async => records[int.parse('$id')],
      onSelect: (_) {},
    ))));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    final saved = history.scrollOffset;
    expect(saved, greaterThan(0));
    Navigator.of(tester.element(find.byType(ListView))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.widget<ListView>(find.byType(ListView)).controller!.offset,
        saved);
  });

  testWidgets('confirmed deletion updates history without search action',
      (tester) async {
    final deleted = <Object>[];
    final searches = <String>[];
    final history = TripHistoryController(deleteRecord: (id) async {
      deleted.add(id);
    }, loadPage: (q) async {
      searches.add(q.search);
      return [
        {'id': '1', 'title': '서울 여행'}
      ];
    });
    addTearDown(history.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RecentTripSection(
      latest: {'id': '1', 'title': '서울 여행'},
      history: history,
      loadRecord: (_) async => {},
      onSelect: (_) {},
    ))));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('기록 검색'), findsNothing);
    expect(searches.last, isEmpty);
    await tester.tap(find.byTooltip('기록 관리'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기록 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(deleted, isEmpty);
    await tester.tap(find.byTooltip('기록 관리'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기록 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(deleted, ['1']);
    expect(history.records, isEmpty);
    expect(find.text('저장된 여행 계획이 없어요.'), findsOneWidget);
  });

  testWidgets('latest card fits narrow screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: RecentTripSection(
              latest: {'title': '강릉에서 즐기는 아주 긴 제목의 힐링 카페 여행 계획'},
              loadRecord: (_) async => {},
              history: TripHistoryController(
                  deleteRecord: (_) async {}, loadPage: (_) async => []),
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
  });
}
