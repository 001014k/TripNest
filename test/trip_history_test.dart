import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/models/planner/trip_history_controller.dart';
import 'package:fluttertrip/services/ai/trip_history_repository.dart';

TripRecord record(int id) =>
    {'id': id, 'title': '여행 $id', 'created_at': '2026-11-18T00:00:00Z'};
void main() {
  test('목록은 요약만 조회하고 날짜와 ID 커서를 함께 사용한다', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient('https://example.supabase.co', 'test-key',
        httpClient: MockClient((request) async {
      requests.add(request);
      return http.Response(jsonEncode([record(1)]), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    final repo = TripHistoryRepository(client, userId: () => 'owner');
    await repo.list(TripHistoryQuery(
        before: record(20),
        search: '서울_100%',
        since: DateTime.utc(2026, 11, 1)));
    final params = requests.single.url.queryParameters;
    expect(params['select'],
        'id,title,created_at,category,preview_title:recommendation_data->0->>title,preview_address:recommendation_data->0->>address');
    expect(params['user_id'], 'eq.owner');
    expect(params['order'], 'created_at.desc.nullslast,id.desc.nullslast');
    expect(params['limit'], '20');
    expect(params['or'], contains('created_at.lt.'));
    expect(params['or'], contains('id.lt."20"'));
    expect(params['title'], r'ilike.%서울\_100\%%');
    expect(params['created_at'], startsWith('gte.'));
    await client.dispose();
  });

  test('상세와 삭제는 소유자와 기록 ID로 제한하고 삭제 미반영은 오류로 처리한다', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient('https://example.supabase.co', 'test-key',
        httpClient: MockClient((request) async {
      requests.add(request);
      return http.Response(
          jsonEncode(request.method == 'DELETE' ? [] : record(1)), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    final repo = TripHistoryRepository(client, userId: () => 'owner');
    await repo.detail(1);
    await expectLater(repo.delete(1), throwsStateError);
    for (final request in requests) {
      expect(request.url.queryParameters['user_id'], 'eq.owner');
      expect(request.url.queryParameters['id'], 'eq.1');
    }
    expect(requests.first.url.queryParameters['select'],
        contains('recommendation_data'));
    await client.dispose();
  });

  test('필터 변경 전에 시작한 응답은 새 검색 결과에 섞이지 않는다', () async {
    final old = Completer<List<TripRecord>>();
    final state = TripHistoryController(
        deleteRecord: (_) async {},
        loadPage: (q) =>
            q.search.isEmpty ? old.future : Future.value([record(99)]));
    final pending = state.loadMore();
    await state.refresh(search: '부산');
    old.complete([record(1)]);
    await pending;
    expect(state.records.single['id'], 99);
    expect(state.loading, isFalse);
    state.dispose();
  });

  test('추가 조회 중복 방지, 삭제 후 커서 유지, 중복 행 제거', () async {
    final queries = <TripHistoryQuery>[];
    final state = TripHistoryController(
        deleteRecord: (_) async {},
        loadPage: (q) async {
          queries.add(q);
          return q.before == null
              ? List.generate(20, record)
              : [record(19), record(20)];
        });
    await Future.wait([state.loadMore(), state.loadMore()]);
    expect(queries.length, 1);
    await state.remove(19);
    await state.loadMore();
    expect(queries.last.before!['id'], 19);
    expect(state.records.where((r) => r['id'] == 19), isEmpty);
    expect(state.records.last['id'], 20);
    expect(state.hasMore, isFalse);
    state.dispose();
  });

  test('삭제 실패 시 목록 유지 및 조회 실패 재시도', () async {
    var calls = 0;
    final state = TripHistoryController(
        deleteRecord: (_) async => throw StateError('denied'),
        loadPage: (_) async {
          if (calls++ == 0) throw StateError('offline');
          return [record(1)];
        });
    await state.loadMore();
    expect(state.failed, isTrue);
    await state.loadMore();
    expect(state.failed, isFalse);
    await expectLater(state.remove(1), throwsStateError);
    expect(state.records.single['id'], 1);
    state.dispose();
  });
}
