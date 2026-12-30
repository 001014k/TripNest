import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/planner/place_answer_section.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';

void main() {
  final a = <String, dynamic>{'title': '공원', 'lat': 1, 'lng': 2};
  final b = <String, dynamic>{'title': '카페', 'lat': 3, 'lng': 4};
  test(
      'each description is followed by its matching card regardless of data order',
      () {
    final sections = splitPlaceAnswer(
        '[코스]\n• 공원 (검증됨)\n → 설명: 산책\n• 카페 (검증됨)\n → 설명: 휴식\n검증됨은 장소 존재 확인입니다.',
        [b, a]);
    expect(sections.length, 4);
    expect(sections[0].place, isNull);
    expect(sections[1].text, contains('산책'));
    expect(sections[1].place, same(a));
    expect(sections[2].text, contains('휴식'));
    expect(sections[2].place, same(b));
    expect(sections[3].place, isNull);
  });
  test(
      'unverified sections remain text and unexpected format never loses a card',
      () {
    final sections = splitPlaceAnswer('• 공원 (검증됨)\n설명\n• 카페 (검증됨)\n설명', [a]);
    expect(sections[0].place, same(a));
    expect(sections[1].place, isNull);
    final fallback = splitPlaceAnswer('공원에 들러보세요.', [a]);
    expect(fallback.first.text, '공원에 들러보세요.');
    expect(fallback.last.place, same(a));
  });
  test('restored record headings attach the correct cards', () {
    final sections = splitPlaceAnswer('이전 추천\n📍 공원\n산책\n📍 카페\n휴식', [a, b]);
    expect(sections[1].place, same(a));
    expect(sections[2].place, same(b));
  });
  test(
      'cards remain attached to their response after a followup and reset clears them',
      () {
    final db = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    addTearDown(db.dispose);
    final vm = ChatRecommendationViewModel(client: db);
    addTearDown(vm.dispose);
    vm.loadRecentRecommendation({
      'title': '여행',
      'recommendation_data': [a, b]
    });
    expect(vm.messages.first['text'], '여행');
    expect(vm.messages[1]['text'], startsWith('📍 공원'));
    expect(vm.messages[1]['text'], isNot(contains('여행')));
    vm.messages.add({'role': 'user', 'text': '추가 질문'});
    vm.pendingPlaces.clear();
    expect(vm.placesForMessage(1), [a, b]);
    expect(vm.placesForMessage(2), isEmpty);
    vm.markPlaceSaved(a);
    expect(vm.placesForMessage(1), [b]);
    vm.reset();
    expect(vm.placesForMessage(1), isEmpty);
  });
}
