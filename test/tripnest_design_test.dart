import 'dart:io';
import 'package:flutter/cupertino.dart' show CupertinoDatePicker;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/design/app_design.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/views/schedule/schedule_view.dart';
import 'package:fluttertrip/widgets/navigation/tripnest_navigation.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test-key',
      httpClient: MockClient((request) async => http.Response(
          request.url.path.endsWith('/user_markers')
              ? '{"title":"테스트 브런치 카페","address":"서울","keyword":"카페","snippet":""}'
              : '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request)),
      authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false, detectSessionInUri: false),
    );
    // 테스트 기본 글꼴은 실제보다 넓어 시간 휠이 화면에 들어가지 않습니다.
    // Mac 글꼴이 없는 GitHub Actions에서는 Flutter에 들어 있는 글꼴을 씁니다.
    var fontFile = File('/System/Library/Fonts/Supplemental/AppleGothic.ttf');
    if (!fontFile.existsSync()) {
      fontFile = File('${Platform.environment['FLUTTER_ROOT']}'
          '/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    }
    if (fontFile.existsSync()) {
      final bytes = ByteData.sublistView(fontFile.readAsBytesSync());
      for (final family in const [
        'CupertinoSystemText',
        'CupertinoSystemDisplay'
      ]) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
    }
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets(
      'Compact navigation shows the five tab destinations and opens schedule',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!),
      routes: {
        '/schedule': (_) => const Scaffold(body: Text('schedule destination'))
      },
      home: const Scaffold(
          bottomNavigationBar: TripNestNavigation(currentRoute: '/home')),
    ));
    for (final label in ['홈', '지도', '일정', '이야기', 'MY']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('리스트'), findsNothing);
    expect(find.text('공유 링크'), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    // 선택 탭은 밝은 유리 물방울 위 진한 글자, 나머지는 AA 명암비를 만족하는 회색입니다.
    expect(tester.widget<Text>(find.text('홈')).style?.color,
        AppDesign.primaryText);
    expect(tester.widget<Text>(find.text('지도')).style?.color,
        AppDesign.homeNavigationText);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('일정'));
    await tester.pumpAndSettle();
    expect(find.text('schedule destination'), findsOneWidget);
  });

  testWidgets('Sub-screen back returns to home when there is nothing to pop',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      routes: {'/home': (_) => const Scaffold(body: Text('home destination'))},
      home: Scaffold(
          body: Builder(
              builder: (context) =>
                  TripNestHeader(onBack: () => tripNestBack(context)))),
    ));
    expect(find.byType(TripNestNavigation), findsNothing);
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    expect(find.text('home destination'), findsOneWidget);
  });

  testWidgets('Sub-screen back pops to the previous screen when possible',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      routes: {'/home': (_) => const Scaffold(body: Text('home destination'))},
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (context) => Scaffold(
                              body: TripNestHeader(
                                  onBack: () => tripNestBack(context))))),
                  child: const Text('previous screen')))),
    ));
    await tester.tap(find.text('previous screen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로 가기'));
    await tester.pumpAndSettle();
    expect(find.text('previous screen'), findsOneWidget);
    expect(find.text('home destination'), findsNothing);
  });

  testWidgets('Schedule editor rejects an empty title before saving',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: AppDesign.lightTheme,
        home: ScheduleEditView(date: DateTime(2026, 9, 28))));
    await tester.tap(find.text('저장하기'));
    await tester.pumpAndSettle();
    expect(find.text('일정 제목을 입력해 주세요.'), findsOneWidget);
    expect(find.text('처리 중…'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('List schedule previews all places on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppDesign.lightTheme,
        home: ScheduleEditView(
            date: DateTime(2026, 10, 13),
            initialTitle: '제주 여행',
            initialPlaces: List.generate(
                3,
                (i) => MarkerModel(
                    id: '$i',
                    title: '방문 장소 $i',
                    address: '제주특별자치도 제주시 주소 $i',
                    keyword: '카페',
                    lat: 33,
                    lng: 126,
                    markerImagePath: '')))));
    expect(find.text('제주 여행'), findsOneWidget);
    expect(find.text('3개 일정 추가'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('방문 장소 2'), 150,
        scrollable: find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    expect(find.text('13:00 – 14:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Inline date pickers preserve duration and reject invalid end time',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        theme: AppDesign.lightTheme,
        locale: const Locale('ko', 'KR'),
        supportedLocales: const [Locale('ko', 'KR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ScheduleEditView(
            date: DateTime(2026, 10, 13),
            initialTitle: '여행',
            initialStart: DateTime(2026, 10, 13, 23, 30))));
    await tester.ensureVisible(find.text('시작'));
    await tester.tap(find.text('시작'));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    final picker =
        tester.widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker));
    expect(picker.initialDateTime, DateTime(2026, 10, 13, 23, 30));
    picker.onDateTimeChanged(DateTime(2026, 10, 14, 10));
    await tester.pump();
    // 화면을 끌면 시간 휠이 돌아가므로 끌지 않고 이동합니다.
    await tester.ensureVisible(find.text('종료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('종료'));
    await tester.pumpAndSettle();
    final endPicker =
        tester.widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker));
    expect(endPicker.initialDateTime, DateTime(2026, 10, 14, 11));
    endPicker.onDateTimeChanged(DateTime(2026, 10, 14, 9));
    await tester.pump();
    await tester.tap(find.text('저장하기'));
    await tester.pump();
    expect(find.text('종료 시간은 시작 시간보다 늦어야 해요.'), findsWidgets);
    expect(find.text('처리 중…'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Existing schedule shows its title, times and participant count',
      (tester) async {
    final schedule = ScheduleModel(
        id: 'schedule',
        userId: 'user',
        title: '토요일 브런치',
        startTime: DateTime(2026, 9, 28, 11),
        endTime: DateTime(2026, 9, 28, 13),
        colorValue: 0xFF222222,
        placeId: 'place',
        collaboratorIds: ['a', 'b', 'c']);
    await tester.pumpWidget(MaterialApp(
        theme: AppDesign.lightTheme,
        home:
            ScheduleEditView(date: DateTime(2026, 9, 28), schedule: schedule)));
    expect(find.text('토요일 브런치'), findsOneWidget);
    expect(find.text('9월 28일 (월)'), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
    expect(find.text('13:00'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('3명 참여'), 150,
        scrollable: find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    expect(find.text('테스트 브런치 카페'), findsOneWidget);
    expect(find.text('3명 참여'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
