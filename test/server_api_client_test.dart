import 'package:google_generative_ai/google_generative_ai.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/services/infrastructure/server_api_client.dart';

void main() {
  test('Server transport strips provider keys and attaches user authentication',
      () async {
    final client = ServerApiClient(
        endpoint: 'https://example.test/api',
        accessToken: () async => 'session',
        transport: MockClient((request) async {
          expect(request.url.host, 'example.test');
          expect(request.headers['Authorization'], 'Bearer session');
          final data = jsonDecode(request.body);
          expect(data['url'],
              'https://places.googleapis.com/v1/places:searchText');
          expect(data['fieldMask'], 'places.id');
          expect(request.body, isNot(contains('private-test-key')));
          expect(request.headers.containsKey('X-Goog-Api-Key'), false);
          return http.Response('{"places":[]}', 200);
        }));
    addTearDown(client.close);
    final response = await client.post(
        Uri.parse(
            'https://places.googleapis.com/v1/places:searchText?key=private-test-key'),
        headers: {
          'X-Goog-Api-Key': 'private-test-key',
          'X-Goog-FieldMask': 'places.id'
        },
        body: '{"textQuery":"서울"}');
    expect(jsonDecode(response.body)['places'], isEmpty);
  });
  test('usage context reaches gateway separately from provider content',
      () async {
    final context = {
      'requestId': 'request-id',
      'category': 'instagram_extraction'
    };
    final client = ServerApiClient(
        endpoint: 'https://example.test/api',
        accessToken: () async => 'session',
        transport: MockClient((request) async {
          final payload = jsonDecode(request.body);
          expect(payload['usage'], context);
          expect(jsonDecode(payload['body']), {'contents': []});
          expect(request.headers.containsKey('x-app-ai-context'), false);
          return http.Response('{}', 200);
        }));
    addTearDown(client.close);
    await client.post(
        Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.1-flash-lite:generateContent'),
        headers: {'x-app-ai-context': jsonEncode(context)},
        body: '{"contents":[]}');
  });
  test('Gemini SSE response remains a stream', () async {
    final client = ServerApiClient(
        endpoint: 'https://example.test/api',
        accessToken: () async => 'session',
        transport: MockClient((_) async => http.Response(
            'data: {"candidates":[]}\n\n', 200,
            headers: {'content-type': 'text/event-stream'})));
    addTearDown(client.close);
    final result = await client.send(http.Request(
        'POST',
        Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:streamGenerateContent?alt=sse')));
    expect(result.headers['content-type'], contains('text/event-stream'));
    expect(await result.stream.bytesToString(), 'data: {"candidates":[]}\n\n');
  });
  test('Gemini SDK serializes and decodes content through the server transport',
      () async {
    final client = ServerApiClient(
        endpoint: 'https://example.test/api',
        accessToken: () async => 'session',
        transport: MockClient((request) async {
          final payload = jsonDecode(request.body);
          expect(
              payload['url'],
              contains(
                  '/v1beta/models/gemini-2.5-flash:streamGenerateContent'));
          expect(payload['url'], contains('alt=sse'));
          expect(
              jsonDecode(payload['body'])['contents']
                  .first['parts']
                  .first['text'],
              '서울 여행');
          return http.Response(
              'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"서울숲"}]},"finishReason":"STOP"}]}\n\n',
              200,
              headers: {'content-type': 'text/event-stream; charset=utf-8'});
        }));
    addTearDown(client.close);
    final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: 'server-managed',
        httpClient: client);
    final chunks =
        await model.generateContentStream([Content.text('서울 여행')]).toList();
    expect(chunks.map((c) => c.text).join(), '서울숲');
  });
}
