import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, AuthClientOptions;
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/ai/planner_usage.dart';
import 'package:fluttertrip/services/ai/planner_history.dart';

void main() {
  test('지도 검색 전후 모델 호출을 합산하고 인스타 사용량을 분리한다', () async {
    var modelCalls = 0;
    final contexts = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        return http.Response('{"places":[]}', 200);
      }
      contexts.add(jsonDecode(request.headers['x-app-ai-context']!)
          as Map<String, dynamic>);
      expect(request.url.path, contains('gemini-3.1-flash-lite'));
      final streaming = request.url.path.endsWith(':streamGenerateContent');
      final parts = streaming
          ? (++modelCalls == 1
              ? [
                  {
                    'functionCall': {
                      'name': 'searchGoogleMaps',
                      'args': {'placeName': '서울 카페'}
                    }
                  }
                ]
              : [
                  {'text': '추천 완료'}
                ])
          : [
              {'text': '{"places":[]}'}
            ];
      final body = jsonEncode({
        'candidates': [
          {
            'content': {'role': 'model', 'parts': parts},
            'finishReason': 'STOP'
          }
        ],
        'usageMetadata': {
          'promptTokenCount': 10,
          'candidatesTokenCount': 5,
          'thoughtsTokenCount': 2,
          'totalTokenCount': 17
        },
      });
      return http.Response(streaming ? 'data: $body\n\n' : body, 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    await service.sendMessageStream('여행 추천', menu: 'theme').toList();
    await service.extractInstagramPlaces('카페 소개');
    final recommendation = service.recommendationUsageHistory.single;
    expect(recommendation['modelCalls'], 2);
    expect(recommendation['toolCalls'], 1);
    expect(recommendation['totalTokens'], 34);
    final extraction = service.extractionUsageHistory.single;
    expect(extraction['category'], 'instagram_extraction');
    expect(extraction['modelCalls'], 1);
    expect(extraction['totalTokens'], 17);
    expect(extraction['status'], 'completed');
    expect(contexts[0]['requestId'], contexts[1]['requestId']);
    expect(contexts[0]['requestId'], recommendation['requestId']);
    expect(contexts[2]['requestId'], isNot(contexts[0]['requestId']));
    expect(contexts[2]['category'], 'instagram_extraction');
    await service.sendMessageStream('후속 질문').toList();
    expect(contexts.last['requestId'], isNot(contexts.first['requestId']));
  });

  test(
      'new trip and both reset paths clear real SDK history and retain menu usage',
      () async {
    final requests = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
          'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"응답"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":10,"candidatesTokenCount":3,"thoughtsTokenCount":2,"totalTokenCount":15}}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    final database = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    addTearDown(database.dispose);
    final vm =
        ChatRecommendationViewModel(geminiService: service, client: database);
    addTearDown(vm.dispose);
    vm.startNewSession('place', menu: 'theme');
    await vm.sendMessage('첫 여행');
    await vm.sendMessage('후속 질문');
    expect((requests.last['contents'] as List).length, 3);
    vm.startNewSession('place', menu: 'stay');
    await vm.sendMessage('새 여행');
    expect((requests.last['contents'] as List).length, 1);
    expect(vm.usageHistory.last['menu'], 'stay');
    expect(vm.usageHistory.last['thinkingTokens'], 2);
    vm.reset();
    await vm.sendMessage('초기화 이후');
    expect((requests.last['contents'] as List).length, 1);
    vm.resetChat();
    await vm.sendMessage('뒤로 간 이후');
    expect((requests.last['contents'] as List).length, 1);
    expect(vm.usageHistory.length, 5);
  });

  test('round snapshots replace chunks and totals sum distinct calls', () {
    final usage = PlannerUsage('theme');
    final first = usage.startRound();
    first({
      'promptTokenCount': 100,
      'candidatesTokenCount': 5,
      'totalTokenCount': 105
    });
    first({
      'promptTokenCount': 100,
      'candidatesTokenCount': 20,
      'thoughtsTokenCount': 30,
      'totalTokenCount': 150
    });
    usage.startRound()({
      'promptTokenCount': 200,
      'candidatesTokenCount': 40,
      'thoughtsTokenCount': 10,
      'totalTokenCount': 250
    });
    final result = usage.toJson();
    expect(result['promptTokens'], 300);
    expect(result['outputTokens'], 60);
    expect(result['thinkingTokens'], 40);
    expect(result['totalTokens'], 400);
    expect(result['modelCalls'], 2);
  });

  test('missing usage is unknown, not zero or a fabricated complete total', () {
    final usage = PlannerUsage('nearby');
    usage.startRound()({'totalTokenCount': 30});
    usage.startRound();
    expect(usage.toJson()['totalTokens'], isNull);
    expect(usage.toJson()['thinkingTokens'], isNull);
    expect(usage.toJson()['reportedRounds'], 1);
  });

  test('raw fragmented SSE preserves bytes and captures thinking metadata',
      () async {
    final usage = PlannerUsage('stay');
    final bytes = utf8.encode(
        'data: {"candidates":[{"content":{"parts":[{"text":"여행"}]}}]}\r\n\r\n'
        'data: {"usageMetadata":{"promptTokenCount":10,"candidatesTokenCount":3,"thoughtsTokenCount":7,"totalTokenCount":20}}\r\n\r\n');
    final client = PlannerUsageClient(
        MockClient.streaming((request, body) async => http.StreamedResponse(
            Stream.fromIterable(bytes.map((b) => [b])), 200)),
        usage.startRound);
    addTearDown(client.close);
    final response = await client.send(http.Request(
        'POST', Uri.parse('https://example.com/model:streamGenerateContent')));
    expect(await response.stream.toBytes(), bytes);
    expect(usage.toJson()['thinkingTokens'], 7);
    expect(usage.toJson()['totalTokens'], 20);
  });

  List<Content> turn(String text) => [
        Content.text(text),
        Content.model([
          FunctionCall('searchGoogleMaps', {'placeName': text})
        ]),
        Content('function', [
          FunctionResponse('searchGoogleMaps', {'found': true})
        ]),
        Content.model([TextPart('추천 $text')])
      ];

  test('history retains complete tool pairs for most recent 12 turns', () {
    final history = [for (var i = 0; i < 15; i++) ...turn('$i')];
    final bounded = boundedPlannerHistory(history);
    expect(bounded.length, 48);
    expect((bounded.first.parts.first as TextPart).text, '3');
    expect(bounded.where((c) => c.role == 'function').length, 12);
    expect(
        bounded.where((c) => c.parts.any((p) => p is FunctionCall)).length, 12);
  });

  test('history budget drops whole turns and removes unfinished tool calls',
      () {
    final first = turn('첫 여행');
    final second = turn('두번째 여행');
    final size =
        second.fold<int>(0, (sum, c) => sum + c.toJson().toString().length);
    final bounded = boundedPlannerHistory([
      ...first,
      ...second,
      Content.text('미완료'),
      Content.model([FunctionCall('searchGoogleMaps', {})])
    ], maxCharacters: size);
    expect(bounded, second);
    expect(boundedPlannerHistory(second, maxCharacters: 1), isEmpty);
  });
}
