import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response modelResponse(List<String>? names) => http.Response(
    'data: ${jsonEncode({
          'candidates': [
            {
              'content': {
                'role': 'model',
                'parts': names == null
                    ? [
                        {'text': '완료'}
                      ]
                    : [
                        for (final name in names)
                          {
                            'functionCall': {
                              'name': 'searchGoogleMaps',
                              'args': {'placeName': name}
                            }
                          }
                      ]
              },
              'finishReason': 'STOP',
            }
          ],
        })}\n\n',
    200,
    headers: {'content-type': 'text/event-stream; charset=utf-8'});

List<Map<String, dynamic>> responses(Map<String, dynamic> request) => [
      for (final content in request['contents'] as List)
        for (final part in content['parts'] as List)
          if (part['functionResponse'] != null)
            Map<String, dynamic>.from(
                part['functionResponse']['response'] as Map),
    ];

void main() {
  test('동시·반복 검색과 5곳 제한에 같은 정규화를 적용하고 새 질문은 다시 검색한다', () async {
    var round = 0;
    final searches = <String>[];
    final modelRequests = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        searches.add(jsonDecode(request.body)['textQuery'] as String);
        return http.Response('{"places":[]}', 200);
      }
      modelRequests.add(jsonDecode(request.body) as Map<String, dynamic>);
      final batches = <List<String>?>[
        [
          ' SEOUL  Cafe ',
          'seoul\tCAFE',
          '서울 장소2',
          '서울 장소3',
          '서울 장소4',
          '서울 장소5'
        ],
        ['seoul cafe', '서울  장소6'],
        null,
        ['SEOUL CAFE'],
        null,
      ];
      return modelResponse(batches[round++]);
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    await service.sendMessageStream('추천').toList();
    expect(searches, ['seoul cafe', '서울 장소2', '서울 장소3', '서울 장소4', '서울 장소5']);
    final firstResults = responses(modelRequests[1]);
    expect(firstResults, hasLength(6)); // 원래 도구 호출마다 응답을 유지합니다.
    expect(firstResults.every((r) => !(r['message'] as String).contains('한도')),
        isTrue);
    final finalResults = responses(modelRequests[2]);
    expect(finalResults.last['message'], contains('한도'));
    expect(finalResults[finalResults.length - 2]['message'],
        contains('찾을 수 없습니다'));
    await service.sendMessageStream('다시 검색').toList();
    expect(searches.where((q) => q == 'seoul cafe'), hasLength(2));
  });

  for (final failure in ['http', 'network', 'json', 'shape']) {
    test('$failure 오류는 빈 결과 캐시에 넣지 않아 같은 답변에서 재시도한다', () async {
      var searches = 0;
      var round = 0;
      final client = MockClient((request) async {
        if (request.url.host == 'places.googleapis.com') {
          searches++;
          if (searches == 1) {
            if (failure == 'network') throw http.ClientException('offline');
            if (failure == 'http') {
              return http.Response('{"error":{"message":"busy"}}', 503);
            }
            if (failure == 'json') return http.Response('broken', 200);
            return http.Response('{"places":"invalid"}', 200);
          }
          return http.Response('{}', 200); // Places의 정상적인 빈 응답
        }
        return modelResponse(round++ < 2 ? ['서울 카페'] : null);
      });
      addTearDown(client.close);
      await GeminiService.withClient(client).sendMessageStream('추천').toList();
      expect(searches, 2);
    });
  }

  test('모델 전송에서 내부 ID만 빼고 지도 카드·후속 질문용 좌표와 평점은 보존한다', () async {
    var round = 0;
    var searches = 0;
    final requests = <Map<String, dynamic>>[];
    const location = {'latitude': 37.5, 'longitude': 127.0};
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        searches++;
        return http.Response(
            jsonEncode({
              'places': [
                {
                  'id': 'internal-place-id',
                  'displayName': {'text': '서울 카페'},
                  'formattedAddress': '서울 테스트로 1',
                  'location': location,
                  'rating': 4.5,
                  'types': ['cafe'],
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return modelResponse(round++ == 0 ? ['서울 카페', ' 서울  카페 '] : null);
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);
    await service.sendMessageStream('추천').toList();
    expect(searches, 1);
    final original = service.verifiedPlace('서울 카페', '서울 테스트로 1')!;
    expect(original['placeId'], 'internal-place-id');
    expect(original['location'], location);
    expect(original['rating'], 4.5);
    for (final sent in responses(requests.last)) {
      expect(sent.containsKey('placeId'), isFalse);
      expect(sent['location'], location);
      expect(sent['rating'], 4.5);
      expect(sent['address'], original['address']);
      expect(sent['description'], original['description']);
      expect(sent['found'], isTrue);
      expect(jsonEncode(sent).length, lessThan(jsonEncode(original).length));
    }
    await service.sendMessageStream('평점과 위치를 비교해줘').toList();
    expect(responses(requests.last).first['rating'], 4.5);
    expect(responses(requests.last).first.containsKey('placeId'), isFalse);
  });
}
