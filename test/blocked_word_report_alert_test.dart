import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/community/community_service.dart';
import 'package:fluttertrip/viewmodels/community/community_board_viewmodel.dart';
import 'package:fluttertrip/viewmodels/community/community_post_detail_viewmodel.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<SupabaseClient> _client(
    Future<http.Response> Function(http.Request) handler) async {
  final client = SupabaseClient('https://example.supabase.co', 'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
    final response = request.url.path.contains('/token')
        ? _json({
            'access_token': 'test',
            'refresh_token': 'test',
            'token_type': 'bearer',
            'expires_in': 3600,
            'user': {
              'id': 'me',
              'app_metadata': {},
              'user_metadata': {},
              'aud': 'authenticated',
              'created_at': '2027-01-01T00:00:00Z'
            }
          })
        : await handler(request);
    return http.Response.bytes(response.bodyBytes, response.statusCode,
        headers: response.headers, request: request);
  }));
  await client.auth
      .signInWithPassword(email: 'test@example.invalid', password: 'test');
  addTearDown(client.dispose);
  return client;
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('금지어로 막힌 글과 댓글은 이유를 알려 주고, 다른 오류와 구분한다', () async {
    var message = 'BLOCKED_WORD';
    final client = await _client(
        (_) async => _json({'message': message, 'code': 'P0001'}, 400));
    final board = CommunityBoardViewModel(client: client);
    final detail = CommunityPostDetailViewModel(postId: 'post', client: client);
    addTearDown(board.dispose);
    addTearDown(detail.dispose);
    expect(await board.createPost(title: '제목', content: '내용'), isFalse);
    expect(board.actionError, contains('표현을 바꿔 주세요'));
    expect(await detail.addComment('댓글'), isFalse);
    expect(detail.errorMessage, contains('표현을 바꿔 주세요'));
    message = 'temporary';
    expect(await detail.addComment('댓글'), isFalse);
    expect(detail.errorMessage, '댓글을 등록하지 못했어요.');
  });

  test('신고하면 운영자 알림을 보내고, 알림이 실패해도 신고는 성공이다', () async {
    var ids = ['alert'];
    final pushed = <Object?>[];
    final client = await _client((request) async {
      if (request.url.path.endsWith('/report_content')) {
        return _json({'notification_ids': ids});
      }
      pushed.add(jsonDecode(request.body)['notification_ids']);
      return _json({'error': 'down'}, 500);
    });
    final service = CommunityService(client: client);
    Future<void> report() async {
      await service.report(
          type: 'post', id: 'post', reason: 'spam', detail: '');
      await pumpEventQueue();
    }

    await report();
    expect(pushed, [
      ['alert']
    ]);
    // 이미 신고한 글이거나 운영자가 없으면 보낼 알림이 없습니다.
    ids = [];
    await report();
    expect(pushed, hasLength(1));
  });
}
