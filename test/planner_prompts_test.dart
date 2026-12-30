import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/ai/planner_prompts.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';

void main() {
  test('companion request includes only selected care conditions', () {
    final friends = PlannerPrompts.companion('강릉', '친구', '당일', []);
    expect(friends, isNot(contains('아이')));
    expect(friends, isNot(contains('어르신')));
    expect(friends, isNot(contains('단체')));
    final family =
        PlannerPrompts.companion('강릉', '가족', '당일', ['아이와 함께', '걷기 적게']);
    expect(family, contains('짧은 이동과 중간 휴식'));
    expect(family, contains('걷는 양과 계단 최소화'));
    expect(family, isNot(contains('단체 이용')));
  });

  test('theme requests preserve selected priorities without other themes', () {
    final request = PlannerPrompts.theme('강릉', ['힐링', '카페']);
    expect(request, contains('산책·휴식'));
    expect(request, contains('디저트'));
    expect(request, isNot(contains('식사 시간')));
    expect(request, contains('기간: 반나절'));
  });

  test('place list and space comparison keep distinct purposes', () {
    final nearby = PlannerPrompts.nearby('성수동', ['카페'], '1km');
    final stay = PlannerPrompts.stay('성수동', '잠깐 들를 공간', ['조용한'], ['서점']);
    expect(nearby, contains('희망 반경: 1km'));
    expect(nearby, contains('주변 장소 목록'));
    expect(stay, contains('선호 유형: 서점'));
    expect(stay, contains('추천 이유 비교'));
  });

  test('response contract preserves names, addresses and course descriptions',
      () {
    final vm = ChatRecommendationViewModel();
    addTearDown(vm.dispose);
    final places = vm.parsePlaceDetailsFromResponse('''[강릉 반나절 코스]
• 테스트 공원 (검증됨)
 → 주소: 강원특별자치도 강릉시 테스트로 1
 → 설명: 여유로운 산책. 계획상 예상 체류시간 40분.
• 테스트 카페 (검증됨)
 → 주소: 강원특별자치도 강릉시 테스트로 2
 → 설명: 휴식과 디저트. 계획상 예상 체류시간 60분.
검증됨은 지도상 장소 존재 확인을 뜻합니다.''');
    expect(places.length, 2);
    expect(places[0]['title'], '테스트 공원');
    expect(places[0]['address'], '강원특별자치도 강릉시 테스트로 1');
    expect(places[0]['snippet'], contains('40분'));
    expect(places[1]['title'], '테스트 카페');
    expect(vm.parsePlaceDetailsFromResponse('조건에 맞는 장소를 확인하지 못했어요.'), isEmpty);
  });
}
