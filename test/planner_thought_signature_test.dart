import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> call(String place, [String? signature]) => {
      'functionCall': {
        'name': 'searchGoogleMaps',
        'args': {'placeName': place}
      },
      if (signature != null) 'thoughtSignature': signature,
    };

/// 실제 Gemini 3처럼 메시지의 첫 함수 호출에 서명이 없으면 400으로 거절합니다.
void main() {
  test('장소를 찾은 뒤 함수 호출 서명을 돌려보내 답변을 끝까지 받는다', () async {
    final rounds = [
      [call('서울숲', 'sig-1'), call('남산', null)],
      [call('경복궁', 'sig-2')],
      [
        {'text': '추천을 마쳤어요.'}
      ],
      [
        {'text': '이어지는 답변이에요.'}
      ],
    ];
    final sent = <List>[];
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        return http.Response('{"places":[]}', 200);
      }
      final contents = jsonDecode(request.body)['contents'] as List;
      final signatures = [
        for (final content in contents)
          for (final part in content['parts'])
            if (part['functionCall'] != null) part['thoughtSignature']
      ];
      final rejected = contents.any((content) {
        final calls = (content['parts'] as List)
            .where((part) => part['functionCall'] != null);
        return calls.isNotEmpty && calls.first['thoughtSignature'] == null;
      });
      if (rejected) {
        return http.Response('{"error":{"message":"bad","code":400}}', 400);
      }
      sent.add(signatures);
      return http.Response(
          'data: ${jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'role': 'model',
                      'parts': rounds[sent.length - 1]
                    }
                  }
                ]
              })}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    });
    addTearDown(client.close);
    final service = GeminiService.withClient(client);

    expect(await service.sendMessageStream('서울 추천', menu: 'theme').join(),
        '추천을 마쳤어요.');
    expect(await service.sendMessageStream('더 알려줘').join(), '이어지는 답변이에요.');
    expect(sent, [
      [],
      ['sig-1', null],
      ['sig-1', null, 'sig-2'],
      ['sig-1', null, 'sig-2'],
    ]);
  });
}
