import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:fluttertrip/viewmodels/community/community_board_viewmodel.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_detail_viewmodel.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';

void main() {
  test('AI 검증 검색의 중복을 합치고 다음 요청에서 실패를 재시도한다', () async {
    var modelCalls = 0, searches = 0;
    final client = MockClient((request) async {
      if (request.url.host == 'places.googleapis.com') {
        searches++;
        expect(jsonDecode(request.body)['maxResultCount'], 1);
        if (searches == 1) {
          return http.Response('{"error":{"message":"temporary"}}', 503);
        }
        return http.Response(
            jsonEncode({
              'places': [
                {
                  'id': 'place-1',
                  'displayName': {'text': '서울 카페'},
                  'formattedAddress': '서울',
                  'location': {'latitude': 37, 'longitude': 127},
                  'rating': 4.5
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      }
      modelCalls++;
      final parts = modelCalls.isOdd
          ? [
              {
                'functionCall': {
                  'name': 'searchGoogleMaps',
                  'args': {'placeName': '서울 카페'}
                }
              },
              {
                'functionCall': {
                  'name': 'searchGoogleMaps',
                  'args': {'placeName': '서울 카페'}
                }
              },
            ]
          : [
              {'text': '완료'}
            ];
      return http.Response(
          'data: ${jsonEncode({
                'candidates': [
                  {
                    'content': {'role': 'model', 'parts': parts},
                    'finishReason': 'STOP'
                  }
                ]
              })}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    });
    final service = GeminiService.withClient(client);
    await service.sendMessageStream('카페').drain();
    expect(searches, 1);
    await service.sendMessageStream('다시').drain();
    expect(searches, 2);
    expect(service.verifiedPlace('서울 카페', '서울')?['placeId'], 'place-1');
    expect(service.verifiedPlace('다른 카페', '서울'), isNull);
    client.close();
  });

  test('평점은 요청된 카드만 최대 두 개씩 조회하며 재빌드 중복을 막는다', () async {
    SharedLinkModel place(int n) => SharedLinkModel(
        id: '$n',
        userId: 'user',
        url: 'https://example.test',
        platform: 'Blog',
        createdAt: DateTime(2026),
        placeTitle: '장소$n',
        placeAddress: '서울');
    final pending = <Completer<Map<String, dynamic>?>>[];
    final vm = SharedLinkDetailViewModel(place(0), ratingLoader: (_) {
      final c = Completer<Map<String, dynamic>?>();
      pending.add(c);
      return c.future;
    });
    expect(pending, isEmpty);
    for (var i = 0; i < 5; i++) {
      vm.requestRating(place(i));
      vm.requestRating(place(i));
    }
    expect(pending.length, 2);
    pending[0].complete({'rating': 4.5, 'userRatingCount': 10});
    await Future<void>.delayed(Duration.zero);
    expect(pending.length, 3);
    expect(vm.ratingFor(place(0))?.score, 4.5);
    vm.dispose();
    pending[1].complete(null);
    pending[2].complete(null);
    await Future<void>.delayed(Duration.zero);
    expect(pending.length, 3);
  });

  test('게시글은 40개씩 커서로 조회하고 경계 중복을 제거한다', () async {
    var calls = 0;
    final requests = <Uri>[];
    Map<String, dynamic> row(int i) => {
          'id': '$i',
          'created_at': '2026-11-18T00:00:00Z',
          'title': '여행$i',
          'content': '본문',
          'author_id': 'author'
        };
    final client = SupabaseClient('https://example.supabase.co', 'test',
        httpClient: MockClient((request) async {
      requests.add(request.url);
      return http.Response(
          jsonEncode(
              calls++ == 0 ? List.generate(40, row) : [row(39), row(40)]),
          200,
          request: request,
          headers: {'content-type': 'application/json'});
    }));
    final vm = CommunityBoardViewModel(client: client);
    await vm.loadPosts();
    expect(vm.posts.length, 40);
    expect(vm.hasMorePosts, isTrue);
    await vm.loadMorePosts();
    expect(vm.posts.length, 41);
    expect(vm.hasMorePosts, isFalse);
    expect(requests.first.queryParameters['limit'], '40');
    expect(requests.last.queryParameters['or'], contains('id.lt.39'));
    vm.dispose();
    await client.dispose();
  });
}
