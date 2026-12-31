import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/community/community_post_model.dart';
import 'package:fluttertrip/widgets/common/reference_design.dart';
import 'package:fluttertrip/widgets/home/home_weather_card.dart';
import 'package:fluttertrip/widgets/planner/recent_trip_section.dart';

void main() {
  testWidgets('주간 달력은 월 경계를 넘어 같은 요일로 이동한다', (tester) async {
    final semantics = tester.ensureSemantics();
    DateTime? selection;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReferenceCalendar(
      month: DateTime(2026, 11),
      selected: DateTime(2026, 11, 30),
      weekOnly: true,
      eventDays: const {},
      eventDates: {DateTime(2026, 12, 1)},
      onSelected: (date) => selection = date,
      onMonthChanged: (_) => fail('주간 이동은 날짜 선택으로 처리해야 합니다.'),
    ))));
    expect(
        tester
            .widget<GridView>(find.byType(GridView))
            .childrenDelegate
            .estimatedChildCount,
        7);
    expect(find.bySemanticsLabel(RegExp('12월 1일, 일정 있음')), findsOneWidget);
    await tester.tap(find.byTooltip('다음 주'));
    expect(selection, DateTime(2026, 12, 7));
    await tester.tap(find.byTooltip('이전 주'));
    expect(selection, DateTime(2026, 11, 23));
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('날씨 오류에서도 재시도와 지역 및 예보 기능을 유지한다', (tester) async {
    var retries = 0, regions = 0, forecasts = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 320,
                child: WeatherCardContent(
                    region: '서울',
                    weather: null,
                    loading: false,
                    error: '연결을 확인해 주세요.',
                    onRegion: () => regions++,
                    onRetry: () => retries++,
                    onForecast: () => forecasts++)))));
    await tester.tap(find.text('다시 시도'));
    await tester.tap(find.text('서울 ▾'));
    await tester.tap(find.text('주간 예보'));
    expect([retries, regions, forecasts], [1, 1, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('최근 추천의 내부 요청 문구는 표시 제목으로 변환한다', (tester) async {
    final history = TripHistoryController(
        loadPage: (_) async => [], deleteRecord: (_) async {});
    addTearDown(history.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RecentTripSection(
      history: history,
      latest: {
        'id': '1',
        'title': '메뉴: 테마 여행\n지역: Seoul\n테마: 맛집\n기간: 반나절\n추천 기준: 메뉴 중복 최소화'
      },
      onSelect: (_) {},
      loadRecord: (_) async => {},
    ))));
    expect(find.text('서울 · 맛집 · 반나절 · 여행'), findsOneWidget);
    expect(find.textContaining('추천 기준:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('출처 문구와 실제 장소 이름을 구분하고 원본은 유지한다', () {
    CommunityPost post(String place, String title) => CommunityPost(
        id: '1',
        title: title,
        content: '',
        destination: null,
        authorId: '1',
        authorNickname: '여행자',
        createdAt: DateTime(2026),
        placeTitle: place);
    final source = post('Threads의 여행자()님', '서울숲 산책');
    expect(source.displayTitle, '서울숲 산책');
    expect(source.sourceCaption, 'Threads의 여행자()님');
    expect(source.placeTitle, 'Threads의 여행자()님');
    expect(post('서울숲', 'Threads의 여행자()님').displayTitle, '서울숲');
    expect(post('서울숲', '산책').sourceCaption, isNull);
  });
}
