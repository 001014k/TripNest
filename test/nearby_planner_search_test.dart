import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:fluttertrip/services/ai/planner_prompts.dart';
import 'package:fluttertrip/services/infrastructure/server_api_client.dart';
import 'package:fluttertrip/services/places/nearby_place_search.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String preset(
        {String radius = '1km', List<String> categories = const ['산책·공원']}) =>
    PlannerPrompts.nearby(
        '현재 위치: 위도 37.571853, 경도 126.985648', categories, radius);
Map<String, dynamic> place(String id, double lat,
        {List<String> types = const ['park']}) =>
    {
      'id': id,
      'displayName': {'text': '테스트 공원 $id'},
      'formattedAddress': '서울 테스트로 $id',
      'location': {'latitude': lat, 'longitude': 126.985648},
      'types': types,
      'rating': 4.3,
    };
http.Response placesResponse(List<Map<String, dynamic>> places) =>
    http.Response(jsonEncode({'places': places}), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test(
      'screenshot preset reaches authenticated proxy with exact center and radius; cards reuse verified coordinates',
      () async {
    final calls = <Map<String, dynamic>>[];
    final transport = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer test-token');
      final envelope = jsonDecode(request.body) as Map<String, dynamic>;
      calls.add(envelope);
      expect(envelope['url'],
          'https://places.googleapis.com/v1/places:searchNearby');
      final body = jsonDecode(envelope['body'] as String);
      expect(body['locationRestriction']['circle'], {
        'center': {'latitude': 37.571853, 'longitude': 126.985648},
        'radius': 1000.0,
      });
      expect(body['includedTypes'], ['park']);
      expect(body['rankPreference'], 'DISTANCE');
      return placesResponse([
        place('far', 37.578),
        place('near', 37.572),
        place('outside', 37.60),
        place('near', 37.572),
        place('wrong-type', 37.5719, types: ['restaurant']),
      ]);
    });
    final proxy = ServerApiClient(
        transport: transport,
        endpoint: 'https://test.invalid/app-api',
        accessToken: () async => 'test-token');
    addTearDown(proxy.close);
    final service = GeminiService.withClient(proxy);
    final db = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    addTearDown(db.dispose);
    final vm = ChatRecommendationViewModel(geminiService: service, client: db);
    addTearDown(vm.dispose);
    vm.startNewSession('place', menu: 'nearby');
    await vm.sendMessage(preset());
    expect(calls, hasLength(1)); // 모델 반복 호출이나 범위 없는 이름 검색은 하지 않아요.
    expect(
        vm.pendingPlaces.map((p) => p['title']), ['테스트 공원 near', '테스트 공원 far']);
    expect(vm.pendingPlaces.first['lat'], 37.572);
    expect(vm.messages.last['text'], contains('직선거리'));
    expect(vm.messages.last['text'], isNot(contains('완료하지 못했어요')));
    expect(vm.isLoading, isFalse);
    expect(vm.usageHistory.last['status'], 'completed');
  });

  test(
      'empty results are a valid answer, not fabricated places or an AI failure',
      () async {
    final client = MockClient((_) async => placesResponse([]));
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    final answer = await service.sendMessageStream(preset()).join();
    expect(answer, contains('반경 1km'));
    expect(answer, contains('찾지 못했어요'));
    expect(answer, isNot(contains('(검증됨)')));
  });

  test('multiple categories, radius, malformed results and five-place limit',
      () async {
    final client = MockClient((request) async {
      final body = jsonDecode(request.body);
      expect(body['includedTypes'], ['park', 'cafe']);
      expect(body['locationRestriction']['circle']['radius'], 3000.0);
      return placesResponse([
        {'id': 'missing-coordinates'},
        for (var i = 7; i >= 0; i--)
          place('$i', 37.572 + i * .001, types: ['cafe']),
      ]);
    });
    addTearDown(client.close);
    final result = await NearbyPlaceSearch(client).search(
        NearbySearchRequest.fromPrompt(
            preset(radius: '3km', categories: ['산책·공원', '카페']))!);
    expect(result.map((p) => p['placeId']), ['0', '1', '2', '3', '4']);
  });

  test('failed search is actionable and a later retry succeeds', () async {
    var count = 0;
    final client = MockClient((_) async => count++ == 0
        ? http.Response('{"error":"quota"}', 429)
        : placesResponse([]));
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    final db = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    addTearDown(db.dispose);
    final vm = ChatRecommendationViewModel(geminiService: service, client: db);
    addTearDown(vm.dispose);
    await vm.sendMessage(preset());
    expect(vm.messages.last['text'], contains('요청이 많아요'));
    expect(vm.messages.last['failed'], 'true');
    expect(vm.isLoading, isFalse);
    await vm.sendMessage(preset());
    expect(vm.messages.last['text'], contains('찾지 못했어요'));
    expect(vm.messages.last['failed'], isNull);
  });

  test('nearby answer remains in model context for follow-up questions',
      () async {
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        return placesResponse([place('a', 37.572)]);
      }
      final contents = jsonDecode(request.body)['contents'] as List;
      expect(contents, hasLength(3));
      expect(contents[1]['parts'][0]['text'], contains('테스트 공원 a'));
      // 이어지는 질문에도 AI에는 약 1km 단위로 줄인 위치만 갑니다.
      expect(contents[0]['parts'][0]['text'],
          contains('현재 위치: 위도 37.57, 경도 126.99'));
      expect(request.body, isNot(contains('37.571853')));
      return http.Response(
          'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"추가 답변"}]},"finishReason":"STOP"}]}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    await service.sendMessageStream(preset()).drain<void>();
    expect(await service.sendMessageStream('첫 장소 설명해줘').join(), '추가 답변');
  });

  test(
      'invalid coordinates cannot fall through to model guessing; named regions keep existing flow',
      () {
    expect(
        () => NearbySearchRequest.fromPrompt(
            preset().replaceFirst('37.571853', '137.571853')),
        throwsA(isA<NearbySearchException>()));
    expect(
        () =>
            NearbySearchRequest.fromPrompt(preset().replaceFirst('1km', '0km')),
        throwsA(isA<NearbySearchException>()));
    expect(
        NearbySearchRequest.fromPrompt(
            PlannerPrompts.nearby('성수동', ['카페'], '1km')),
        isNull);
  });
}
