import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/testing.dart';
import 'package:fluttertrip/services/ai/gemini_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:fluttertrip/services/ai/trip_draft_store.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:fluttertrip/viewmodels/lists/list_viewmodel.dart';
import 'page_reliability_test.dart' show signedClient, fakeAi, jsonResponse;

Map<String, dynamic> payload(String write) => {
      'p_id': 'session',
      'p_write_id': write,
      'p_title': '미저장 여행',
      'p_expected_revision': 0
    };
Map<String, dynamic> listRow(String id) => {
      'id': id,
      'name': id,
      'created_at': '2026-01-01T00:00:00Z',
      'user_id': '00000000-0000-0000-0000-000000000001',
      'marker_count': 0,
      'collaborator_count': 0,
      'keywords': []
    };

class FailingCleanupStore extends TripDraftStore {
  bool fail = true;
  @override
  Future<void> removeIfSaved(String owner, Map<String, dynamic> payload) async {
    if (fail) throw StateError('disk failure');
    await super.removeIfSaved(owner, payload);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('priority-drafts-');
    Hive.init(directory.path);
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });
  test('AI 실패는 저장하지 않고 다음 성공 대화에도 포함하지 않는다', () async {
    var fail = true;
    final writes = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        writes.add(Map<String, dynamic>.from(jsonDecode(r.body)));
        return jsonResponse({'revision': 1});
      }
      return jsonResponse([]);
    });
    final ai = GeminiService.withClient(MockClient((r) async {
      if (fail) throw StateError('offline');
      return http.Response(
          'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"완료"}]}}]}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    }));
    final vm = ChatRecommendationViewModel(client: client, geminiService: ai);
    addTearDown(vm.dispose);
    await vm.sendMessage('실패 질문');
    expect(writes, isEmpty);
    fail = false;
    await vm.sendMessage('성공 질문');
    expect(writes, hasLength(1));
    expect(
        jsonEncode(writes.single['p_conversation']), isNot(contains('실패 질문')));
    expect(
        jsonEncode(writes.single['p_conversation']), isNot(contains('완료하지 못')));
  });
  test('현재 위치는 AI에 줄여서 보내고 대화 기록에는 남기지 않는다', () async {
    final writes = <Map<String, dynamic>>[], sent = <String>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        writes.add(Map<String, dynamic>.from(jsonDecode(r.body)));
      }
      return jsonResponse({'revision': 1});
    });
    final ai = GeminiService.withClient(MockClient((r) async {
      sent.add(r.body);
      return http.Response(
          'data: {"candidates":[{"content":{"role":"model","parts":[{"text":"완료"}]}}]}\n\n',
          200,
          headers: {'content-type': 'text/event-stream; charset=utf-8'});
    }));
    final vm = ChatRecommendationViewModel(client: client, geminiService: ai);
    addTearDown(vm.dispose);
    await vm.sendMessage('메뉴: 함께하는 여행\n지역: 현재 위치: 위도 37.571853, 경도 126.985648');
    expect(sent.single, contains('위도 37.57, 경도 126.99'));
    expect(sent.single, isNot(contains('37.571853')));
    final saved = jsonEncode(writes.single);
    expect(saved, contains('현재 위치 주변'));
    expect(saved, isNot(contains('위도')));
  });
  test('응답 유실 후 같은 쓰기를 확인한 다음 새 질문을 저장한다', () async {
    final writes = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        final p = Map<String, dynamic>.from(jsonDecode(r.body));
        writes.add(p);
        if (writes.length == 1) {
          return jsonResponse({'message': 'lost', 'code': 'XX000'},
              status: 500);
        }
        return jsonResponse({'revision': writes.length == 2 ? 1 : 2});
      }
      return jsonResponse([]);
    });
    final vm =
        ChatRecommendationViewModel(client: client, geminiService: fakeAi());
    addTearDown(vm.dispose);
    await vm.sendMessage('첫 질문');
    await vm.sendMessage('다음 질문');
    expect(writes, hasLength(3));
    expect(writes[0]['p_write_id'], writes[1]['p_write_id']);
    expect(writes[2]['p_expected_revision'], 1);
    expect(writes[2]['p_write_id'], isNot(writes[1]['p_write_id']));
  });
  test('서버 성공 후 로컬 정리 실패는 저장 실패로 처리하지 않는다', () async {
    final store = FailingCleanupStore();
    final writes = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        final p = Map<String, dynamic>.from(jsonDecode(r.body));
        writes.add(p);
        return jsonResponse({'revision': writes.length});
      }
      return jsonResponse([]);
    });
    final vm = ChatRecommendationViewModel(
        client: client, geminiService: fakeAi(), draftStore: store);
    addTearDown(vm.dispose);
    await vm.sendMessage('저장');
    expect(vm.saveError, isNull);
    expect(vm.recoveryError, contains('서버 저장은 완료'));
    await vm.retrySave();
    expect(writes, hasLength(1));
    await vm.sendMessage('후속');
    expect(writes.last['p_expected_revision'], 1);
    store.fail = false;
    await vm.loadPendingDrafts();
    expect(vm.recoveryError, isNull);
    expect(vm.recoveredDrafts, isEmpty);
  });
  test('서버 확인 표시는 재실행 후 복구 대상으로 표시하지 않는다', () async {
    final store = TripDraftStore();
    await store.put('owner', payload('saved'));
    await store.markSaved('owner', payload('saved'));
    await Hive.close();
    expect(await TripDraftStore().list('owner'), isEmpty);
    await store.put('owner', payload('newer'));
    await store.markSaved('owner', payload('saved'));
    expect(
        (await store.list('owner')).single['payload']['p_write_id'], 'newer');
  });
  test('이전 저장 재시도가 실패하면 후속 AI 요청을 시작하지 않는다', () async {
    final client = await signedClient((r) async =>
        r.url.path.endsWith('/save_trip_session_v2')
            ? jsonResponse({'message': 'offline', 'code': 'XX000'}, status: 500)
            : jsonResponse([]));
    final vm =
        ChatRecommendationViewModel(client: client, geminiService: fakeAi());
    addTearDown(vm.dispose);
    await vm.sendMessage('첫 질문');
    final count = vm.messages.length;
    await vm.sendMessage('보류 질문');
    expect(vm.messages, hasLength(count));
    expect(vm.usageHistory, hasLength(1));
    expect(vm.saveError, isNotNull);
  });
  test('디스크 재개방 후 계정별 복구와 이전 응답의 최신 초안 삭제 방지', () async {
    final store = TripDraftStore();
    await store.put('a', payload('first'));
    await store.put('b', payload('other'));
    await Hive.close();
    final reopened = TripDraftStore();
    expect((await reopened.list('a')).single['owner'], 'a');
    expect((await reopened.list('b')).single['payload']['p_write_id'], 'other');
    await reopened.put('a', payload('second'));
    await reopened.removeIfSaved('a', payload('first'));
    expect(
        (await reopened.list('a')).single['payload']['p_write_id'], 'second');
    await reopened.removeIfSaved('a', payload('second'));
    expect(await reopened.list('a'), isEmpty);
    expect(await reopened.list('b'), hasLength(1));
  });
  test('저장 실패 후 화면 종료와 앱 재시작을 거쳐 같은 쓰기 ID로 복구한다', () async {
    var fail = true;
    final writes = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        final p = Map<String, dynamic>.from(jsonDecode(r.body));
        writes.add(p);
        return fail
            ? jsonResponse({'message': 'offline', 'code': 'XX000'}, status: 500)
            : jsonResponse({'id': p['p_id'], 'revision': 1});
      }
      return jsonResponse([]);
    });
    final first = ChatRecommendationViewModel(
        client: client, geminiService: fakeAi(), draftStore: TripDraftStore());
    first.startNewSession('place');
    await first.sendMessage('복구할 질문');
    expect(first.saveError, isNotNull);
    final write = writes.single['p_write_id'];
    first.resetChat();
    first.dispose();
    await Hive.close();
    final second = ChatRecommendationViewModel(
        client: client, geminiService: fakeAi(), draftStore: TripDraftStore());
    addTearDown(second.dispose);
    await second.loadPendingDrafts();
    expect(second.recoveredDrafts, hasLength(1));
    fail = false;
    await second.restoreDraft(second.recoveredDrafts.single);
    expect(second.messages.first['text'], '복구할 질문');
    expect(second.saveError, isNull);
    expect(writes.last['p_write_id'], write);
    expect(second.recoveredDrafts, isEmpty);
  });
  test('충돌 시 로컬 답변을 유지하고 명시적인 별도 저장으로만 새 ID를 만든다', () async {
    var conflict = true;
    final writes = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) {
        final p = Map<String, dynamic>.from(jsonDecode(r.body));
        writes.add(p);
        return conflict
            ? jsonResponse(
                {'message': 'TRIP_SESSION_CONFLICT', 'code': 'P0001'},
                status: 400)
            : jsonResponse({'id': p['p_id'], 'revision': 1});
      }
      return jsonResponse([]);
    });
    final vm = ChatRecommendationViewModel(
        client: client, geminiService: fakeAi(), draftStore: TripDraftStore());
    addTearDown(vm.dispose);
    vm.loadRecentRecommendation({
      'id': '00000000-0000-0000-0000-000000000002',
      'revision': 3,
      'title': '원본',
      'recommendation_data': []
    });
    await vm.sendMessage('내 기기의 질문');
    expect(vm.saveConflict, isTrue);
    expect(vm.recoveredDrafts, hasLength(1));
    expect(writes.single['p_expected_revision'], 3);
    conflict = false;
    await vm.saveConflictAsCopy();
    expect(writes.last['p_id'], isNot(writes.first['p_id']));
    expect(writes.last['p_expected_revision'], 0);
    expect(vm.recoveredDrafts, isEmpty);
  });
  test('계정 전환 후 이전 계정 초안은 저장하거나 표시하지 않는다', () async {
    var writes = 0;
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/save_trip_session_v2')) writes++;
      return jsonResponse([]);
    });
    final vm = ChatRecommendationViewModel(
        client: client, geminiService: fakeAi(), draftStore: TripDraftStore());
    addTearDown(vm.dispose);
    await vm
        .restoreDraft({'owner': 'different-user', 'payload': payload('other')});
    expect(writes, 0);
    expect(vm.messages, isEmpty);
  });
  test('새 조회 뒤 도착한 이전 응답이 리스트를 덮어쓰지 않는다', () async {
    final reads = <Completer<http.Response>>[];
    final client = await signedClient((r) {
      final c = Completer<http.Response>();
      reads.add(c);
      return c.future;
    });
    final vm = ListViewModel(client: client);
    addTearDown(vm.dispose);
    final old = vm.loadLists();
    await Future<void>.delayed(Duration.zero);
    final fresh = vm.loadLists();
    await Future<void>.delayed(Duration.zero);
    reads[1].complete(jsonResponse([listRow('new')]));
    await fresh;
    reads[0].complete(jsonResponse([listRow('old')]));
    await old;
    expect(vm.lists.single.id, 'new');
    expect(vm.isLoading, isFalse);
  });
  test('삭제 완료 전 시작된 조회가 삭제된 리스트를 되살리지 않는다', () async {
    final read = Completer<http.Response>();
    var deletes = 0;
    final client = await signedClient((r) async {
      if (r.method == 'DELETE') {
        deletes++;
        return jsonResponse([
          {'id': 'gone'}
        ]);
      }
      return read.future;
    });
    final vm = ListViewModel(client: client);
    addTearDown(vm.dispose);
    final loading = vm.loadLists();
    await Future<void>.delayed(Duration.zero);
    await vm.deleteList('gone');
    read.complete(jsonResponse([listRow('gone')]));
    await loading;
    expect(deletes, 1);
    expect(vm.lists, isEmpty);
    expect(vm.isLoading, isFalse);
  });
  test('삭제 실패 시 목록을 복원하고 오류를 알린다', () async {
    final client = await signedClient((r) async => r.method == 'DELETE'
        ? jsonResponse({'message': 'denied', 'code': '42501'}, status: 403)
        : jsonResponse([listRow('kept')]));
    final vm = ListViewModel(client: client);
    addTearDown(vm.dispose);
    await vm.loadLists();
    await vm.deleteList('kept');
    expect(vm.lists.single.id, 'kept');
    expect(vm.errorMessage, isNotNull);
  });
}
