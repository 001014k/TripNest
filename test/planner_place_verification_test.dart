import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/planner/place_answer_section.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:fluttertrip/services/places/places_service.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> place(String name, String address,
        {bool located = true}) =>
    {
      'id': 'id-$name',
      'displayName': {'text': name},
      'formattedAddress': address,
      if (located) 'location': {'latitude': 37.5, 'longitude': 127.0},
      'rating': 4.5,
      'types': ['cafe'],
    };
String recommendation(String name, String address) =>
    '• $name (검증됨)\n → 주소: $address\n → 설명: 추천 장소';
http.Response jsonResponse(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

Future<void> verify({
  required List<Map<String, dynamic>> proposed,
  List<Map<String, dynamic>>? toolResults,
  int toolRounds = 1,
  required Map<String, List<Map<String, dynamic>>> fallback,
  required List<String> expectedCards,
  int fallbackStatus = 200,
}) async {
  var round = 0;
  var toolSearches = 0;
  final fallbackQueries = <String>[];
  final modelRequests = <Map<String, dynamic>>[];
  final answer =
      proposed.map((p) => recommendation(p['name'], p['address'])).join('\n');
  final modelClient = MockClient((request) async {
    if (request.url.host == 'places.googleapis.com') {
      toolSearches++;
      return jsonResponse({'places': toolResults});
    }
    modelRequests.add(jsonDecode(request.body) as Map<String, dynamic>);
    final useTool = toolResults != null && round++ < toolRounds;
    final parts = useTool
        ? [
            {
              'functionCall': {
                'name': 'searchGoogleMaps',
                'args': {'placeName': '서울 카페'}
              }
            }
          ]
        : [
            {'text': answer}
          ];
    return http.Response(
        'data: ${jsonEncode({
              'candidates': [
                {
                  'content': {'role': 'model', 'parts': parts},
                  'finishReason': 'STOP',
                }
              ]
            })}\n\n',
        200,
        headers: {'content-type': 'text/event-stream; charset=utf-8'});
  });
  final placesClient = MockClient((request) async {
    final query = jsonDecode(request.body)['textQuery'] as String;
    fallbackQueries.add(query);
    expect(fallback.containsKey(query), isTrue,
        reason: '예상하지 않은 추가 검색: $query');
    return jsonResponse({'places': fallback[query]}, fallbackStatus);
  });
  final db = SupabaseClient('https://example.supabase.co', 'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false));
  final service = GeminiService.withClient(modelClient);
  final vm = ChatRecommendationViewModel(
      geminiService: service,
      client: db,
      placesService: PlacesService(client: placesClient));
  addTearDown(modelClient.close);
  addTearDown(placesClient.close);
  addTearDown(db.dispose);
  addTearDown(vm.dispose);
  await vm.sendMessage('서울 카페를 추천해줘');
  expect(vm.messages.last['text'], answer); // 오류 때문에 카드가 안 생긴 것과 구분
  expect(vm.pendingPlaces.map((p) => p['title']), expectedCards);
  final cards = vm.placesForMessage(vm.messages.length - 1);
  expect(cards.map((p) => p['title']), expectedCards);
  // 실제 화면이 PlannerPlaceCard를 생성할 때 사용하는 분리 로직까지 검증합니다.
  final sections = splitPlaceAnswer(answer, cards);
  expect(sections.where((s) => s.place != null).map((s) => s.place!['title']),
      expectedCards);
  expect(fallbackQueries, fallback.keys.toList());
  expect(toolSearches, toolResults == null ? 0 : 1);
  for (final card in cards) {
    expect(card['lat'], 37.5);
    expect(card['lng'], 127.0);
    expect(card['rating'], 4.5);
  }
  if (toolResults != null && toolResults.isNotEmpty) {
    final original = toolResults.first;
    final verified = service.verifiedPlace(
        original['displayName']['text'], original['formattedAddress']);
    expect(verified?['placeId'], original['id']);
    expect(jsonEncode(modelRequests), isNot(contains('"placeId"')));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const proposed = [
    {'name': '서울 카페', 'address': '서울 테스트로 1'}
  ];

  test('AI가 검증됨이라고 써도 지도 검색 결과가 없으면 카드가 생기지 않는다', () async {
    await verify(
        proposed: proposed,
        fallback: {'서울 카페 서울 테스트로 1': []},
        expectedCards: []);
  });
  test('검색에 성공한 장소만 카드가 되고 실패한 장소는 제외된다', () async {
    await verify(proposed: [
      ...proposed,
      {'name': '없는 카페', 'address': '서울 테스트로 2'}
    ], fallback: {
      '서울 카페 서울 테스트로 1': [place('서울 카페', '서울 테스트로 1')],
      '없는 카페 서울 테스트로 2': []
    }, expectedCards: [
      '서울 카페'
    ]);
  });
  test('최적화한 도구 응답 뒤에도 원본 검증 결과로 정상 카드가 생성된다', () async {
    await verify(
        proposed: proposed,
        toolResults: [place('서울 카페', '서울 테스트로 1')],
        fallback: {},
        expectedCards: ['서울 카페']);
  });
  for (final changed in [
    {'name': '다른 카페', 'address': '서울 테스트로 1'},
    {'name': '서울 카페', 'address': '부산 테스트로 1'},
  ]) {
    test(
        'AI가 ${changed['name']} / ${changed['address']}로 바꾸면 추가 검색하고 빈 결과는 제외한다',
        () async {
      await verify(
          proposed: [changed],
          toolResults: [place('서울 카페', '서울 테스트로 1')],
          fallback: {'${changed['name']} ${changed['address']}': []},
          expectedCards: []);
    });
  }
  test('검증 결과에 좌표가 없으면 추가 검색하고 성공한 좌표로 카드를 만든다', () async {
    await verify(proposed: proposed, toolResults: [
      place('서울 카페', '서울 테스트로 1', located: false)
    ], fallback: {
      '서울 카페 서울 테스트로 1': [place('서울 카페', '서울 테스트로 1')]
    }, expectedCards: [
      '서울 카페'
    ]);
  });
  test('도구에서 빈 결과를 재사용했어도 답변 뒤의 추가 검증은 생략하지 않는다', () async {
    await verify(
        proposed: proposed,
        toolResults: [],
        toolRounds: 2,
        fallback: {'서울 카페 서울 테스트로 1': []},
        expectedCards: []);
  });
  test('추가 지도 검색 결과에도 좌표가 없으면 카드에서 제외한다', () async {
    await verify(proposed: proposed, fallback: {
      '서울 카페 서울 테스트로 1': [place('서울 카페', '서울 테스트로 1', located: false)]
    }, expectedCards: []);
  });
  test('추가 지도 검색 서버 오류는 카드를 생성하지 않는다', () async {
    await verify(
        proposed: proposed,
        fallbackStatus: 503,
        fallback: {'서울 카페 서울 테스트로 1': []},
        expectedCards: []);
  });
}
