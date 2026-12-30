import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/services/shared_links/shared_link_service.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:fluttertrip/viewmodels/community/community_board_viewmodel.dart';

http.Response jsonResponse(Object value, {int status = 200}) =>
    http.Response(jsonEncode(value), status,
        headers: {'content-type': 'application/json; charset=utf-8'});
Future<SupabaseClient> signedClient(
    Future<http.Response> Function(http.Request) handler) async {
  final client = SupabaseClient('https://example.supabase.co', 'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((r) async {
    if (r.url.path.contains('/token')) {
      return jsonResponse({
        'access_token': 'test',
        'refresh_token': 'test',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': '00000000-0000-0000-0000-000000000001',
          'app_metadata': {},
          'user_metadata': {},
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z'
        }
      });
    }
    final response = await handler(r);
    return http.Response.bytes(response.bodyBytes, response.statusCode,
        headers: response.headers, request: r);
  }));
  await client.auth
      .signInWithPassword(email: 'test@example.invalid', password: 'test');
  addTearDown(client.dispose);
  return client;
}

GeminiService fakeAi() =>
    GeminiService.withClient(MockClient((_) async => http.Response(
        'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"답변"}]}}]}\n\n',
        200,
        headers: {'content-type': 'text/event-stream; charset=utf-8'})));
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory draftDirectory;
  setUpAll(() async {
    draftDirectory = await Directory.systemTemp.createTemp('trip-draft-tests-');
    Hive.init(draftDirectory.path);
  });
  tearDownAll(() async {
    await Hive.close();
    await draftDirectory.delete(recursive: true);
  });
  test('같은 대화는 동일 ID로 갱신하고 재시도와 긴 대화도 저장한다', () async {
    final saves = <Map<String, dynamic>>[];
    var fail = false;
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        final data = Map<String, dynamic>.from(jsonDecode(r.body));
        saves.add(data);
        if (fail) {
          return jsonResponse({'message': 'temporary', 'code': 'XX000'},
              status: 500);
        }
        return jsonResponse({
          'id': data['p_id'],
          'revision': (data['p_expected_revision'] as num) + 1
        });
      }
      return jsonResponse([]);
    });
    final vm =
        ChatRecommendationViewModel(client: client, geminiService: fakeAi());
    addTearDown(vm.dispose);
    vm.startNewSession('place', menu: 'stay');
    await vm.sendMessage('첫 질문');
    await vm.sendMessage('다음 질문');
    expect(saves[0]['p_id'], saves[1]['p_id']);
    expect(saves.last['p_category'], '스테이');
    expect((saves.first['p_conversation'] as List).first['role'], 'user');
    fail = true;
    await vm.sendMessage('저장 실패 질문');
    expect(vm.saveError, isNotNull);
    final id = saves.last['p_id'];
    fail = false;
    await vm.retrySave();
    expect(vm.saveError, isNull);
    expect(saves.last['p_id'], id);
    for (var i = 0; i < 13; i++) {
      await vm.sendMessage('추가 질문 $i');
    }
    expect(
        (saves.last['p_conversation'] as List).length, lessThanOrEqualTo(24));
    expect((saves.last['p_conversation'] as List).first['role'], 'user');
    vm.startNewSession('place', menu: 'theme', category: '맛집');
    await vm.sendMessage('새 여행');
    expect(saves.last['p_id'], isNot(id));
    expect(saves.last['p_category'], '맛집');
  });
  test('복원한 대화는 원래 ID와 장소를 유지한다', () async {
    Map<String, dynamic>? saved;
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        saved = Map<String, dynamic>.from(jsonDecode(r.body));
        return jsonResponse({
          'id': saved!['p_id'],
          'revision': (saved!['p_expected_revision'] as num) + 1
        });
      }
      return jsonResponse([]);
    });
    final vm =
        ChatRecommendationViewModel(client: client, geminiService: fakeAi());
    addTearDown(vm.dispose);
    final place = {
      'title': '서울숲',
      'address': '서울',
      'snippet': '산책',
      'placeId': 'p1',
      'rating': 4.5,
      'lat': 37.5,
      'lng': 127.0
    };
    vm.loadRecentRecommendation({
      'id': '00000000-0000-0000-0000-000000000002',
      'title': '이전 여행',
      'category': '여행',
      'recommendation_data': [place],
      'conversation': [
        {'role': 'user', 'text': '산책 추천'},
        {
          'role': 'bot',
          'text': '서울숲을 추천해요',
          'places': [place]
        }
      ]
    });
    expect(vm.placesForMessage(1).first['title'], '서울숲');
    await vm.sendMessage('고마워');
    expect(saved!['p_id'], '00000000-0000-0000-0000-000000000002');
    expect((saved!['p_places'] as List).first['title'], '서울숲');
    // Google 별점·좌표는 저장하지 않고 장소 ID만 남깁니다.
    expect((saved!['p_places'] as List).first['placeId'], 'p1');
    for (final key in ['"rating"', '"lat"', '"lng"']) {
      expect(jsonEncode(saved), isNot(contains(key)));
    }
  });
  test('일별 조회는 다음 자정 이전 시작하고 당일 이후 끝나는 일정을 포함한다', () async {
    final requests = <http.Request>[];
    final client = await signedClient((r) async {
      requests.add(r);
      return jsonResponse([]);
    });
    await ScheduleService(client: client).fetchByDate(DateTime(2026, 11, 19));
    final q = requests.single.url.queryParameters;
    expect(q['start_time'],
        'lte.${DateTime(2026, 11, 20).subtract(const Duration(microseconds: 1)).toUtc().toIso8601String()}');
    expect(q['end_time'],
        'gt.${DateTime(2026, 11, 19).toUtc().toIso8601String()}');
  });
  test('공유 링크 검색과 다음 페이지 커서를 함께 서버에 전달한다', () async {
    http.Request? request;
    final client = await signedClient((r) async {
      request = r;
      return jsonResponse([]);
    });
    await SharedLinkService(client: client).loadSharedLinksPage(
        search: '서울_100%',
        platform: 'Naver',
        before: SharedLinkModel(
            id: '00000000-0000-0000-0000-000000000002',
            userId: 'owner',
            url: 'https://example.com',
            platform: 'Naver',
            createdAt: DateTime.utc(2026, 11, 19)));
    final q = request!.url.queryParameters;
    expect(q['or'], contains('place_title.ilike'));
    expect(q['or'], contains('created_at.lt.'));
    expect(q['or'], contains(r'서울\_100\%'));
    expect(q['platform'], 'eq.Naver');
    expect(q['limit'], '40');
  });
  test('인기와 근처 조건을 서버 피드에 전달한다', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      bodies.add(Map<String, dynamic>.from(jsonDecode(r.body)));
      return jsonResponse(
          {'snapshot': 'test', 'next': 0, 'has_more': false, 'items': []});
    });
    final vm = CommunityBoardViewModel(client: client);
    addTearDown(vm.dispose);
    await vm.filterPosts(order: 'popular', category: '카페');
    expect(bodies.last['p_sort'], 'popular');
    expect(bodies.last['p_topic'], '카페');
    await vm.filterPosts(order: 'nearby', category: '전체', lat: 37.5, lng: 127);
    expect(bodies.last['p_lat'], 37.5);
    expect(bodies.last['p_lng'], 127);
    expect(vm.errorMessage, isNull);
  });
}
