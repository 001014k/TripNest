import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:fluttertrip/models/lists/list_schedule_draft.dart';
import 'package:fluttertrip/models/markers/marker_model.dart';
import 'package:fluttertrip/services/profile/user_service.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/services/infrastructure/paged_rows.dart';
import 'package:fluttertrip/viewmodels/auth/nickname_dialog_viewmodel.dart';
import 'package:fluttertrip/viewmodels/markers/marker_list_screen_viewmodel.dart';
import 'package:fluttertrip/viewmodels/lists/marker_info_viewmodel.dart';
import 'package:fluttertrip/viewmodels/community/community_post_detail_viewmodel.dart';
import 'package:fluttertrip/viewmodels/community/community_board_viewmodel.dart';
import 'package:fluttertrip/viewmodels/notifications/notification_settings_viewmodel.dart';
import 'package:fluttertrip/views/notifications/notifications_view.dart';
import 'page_reliability_test.dart' show signedClient, jsonResponse;

class Nicknames extends UserService {
  final checks = <Completer<bool>>[];
  final saved = <String>[];
  @override
  Future<bool> isNicknameAvailable(String nickname) {
    final c = Completer<bool>();
    checks.add(c);
    return c.future;
  }

  @override
  Future<void> updateNickname(String userId, String nickname) async {
    saved.add(nickname);
  }
}

Map<String, dynamic> marker(String id) => {
      'id': id,
      'title': id,
      'address': '서울',
      'keyword': '카페',
      'lat': 37.5,
      'lng': 127.0,
      'marker_image_path': '',
      'created_at': '2026-01-01T00:00:00Z'
    };
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('일괄 일정 재시도에 동일 ID와 원자적 생성 RPC를 사용한다', () async {
    final requests = <http.Request>[];
    final client = await signedClient((r) async {
      requests.add(r);
      return jsonResponse([]);
    });
    final places = [
      MarkerModel(
          id: 'place',
          title: '장소',
          address: '서울',
          keyword: '카페',
          lat: 37.5,
          lng: 127,
          markerImagePath: '')
    ];
    final drafts = buildListSchedules(
        places: places,
        userId: 'owner',
        title: '여행',
        start: DateTime(2026),
        end: DateTime(2026, 1, 1, 1),
        scheduleIds: ['fixed']);
    final service = ScheduleService(client: client);
    await service.addAll(drafts);
    await service.addAll(drafts);
    expect(requests.map((r) => jsonDecode(r.body)['p_schedules'][0]['id']),
        ['fixed', 'fixed']);
    expect(requests.last.url.path, endsWith('/rpc/create_schedules_once'));
  });
  test('닉네임 변경과 역순 응답은 이전 검증을 무효화한다', () async {
    final service = Nicknames();
    final vm = NicknameDialogViewModel(userId: 'u', userService: service);
    addTearDown(vm.dispose);
    vm.nickname = '처음';
    final old = vm.checkNicknameAvailability();
    vm.nickname = '다음';
    final recent = vm.checkNicknameAvailability();
    service.checks[1].complete(false);
    await recent;
    service.checks[0].complete(true);
    await old;
    expect(vm.isNicknameAvailable, false);
    expect(await vm.saveNickname(), false);
    vm.nickname = '확인';
    final check = vm.checkNicknameAvailability();
    service.checks[2].complete(true);
    await check;
    vm.nickname = '수정';
    expect(await vm.saveNickname(), false);
    expect(service.saved, isEmpty);
  });
  test('장소 삭제 뒤 늦은 조회가 항목을 복원하지 않는다', () async {
    final delayed = Completer<http.Response>();
    final started = Completer<void>();
    final client = await signedClient((r) async {
      if (r.method == 'DELETE') {
        return jsonResponse([
          {'id': 'place'}
        ]);
      }
      started.complete();
      return delayed.future;
    });
    final vm = MarkerListViewModel(client);
    addTearDown(vm.dispose);
    final loading = vm.fetchMarkers();
    await started.future;
    expect(await vm.deleteMarker('place'), true);
    delayed.complete(jsonResponse([marker('place')]));
    await loading;
    expect(vm.markers, isEmpty);
    expect(vm.isLoading, false);
  });
  test('리스트 상세 조회는 화면 종료 후 결과를 적용하지 않는다', () async {
    final delayed = Completer<http.Response>();
    final started = Completer<void>();
    final client = await signedClient((r) async {
      started.complete();
      return delayed.future;
    });
    final vm = MarkerInfoViewModel(
        listId: 'list',
        client: client,
        loadRole: (_) async => 'owner',
        notifyUpdate: (_, __) async {},
        autoLoad: false);
    final loading = vm.loadMarkers();
    await started.future;
    vm.dispose();
    delayed.complete(jsonResponse([]));
    await loading;
    expect(vm.markers, isEmpty);
  });
  test('리스트 삭제 실패 후 장소를 다시 불러오고 오류를 유지한다', () async {
    final client = await signedClient((r) async {
      if (r.method == 'DELETE') {
        return jsonResponse({'message': 'offline', 'code': 'XX000'},
            status: 500);
      }
      if (r.url.path.endsWith('/list_bookmarks')) {
        return jsonResponse([
          {'id': 'bookmark', 'marker_id': 'place', 'sort_order': 0}
        ]);
      }
      return jsonResponse([marker('place')]);
    });
    final vm = MarkerInfoViewModel(
        listId: 'list',
        client: client,
        loadRole: (_) async => 'owner',
        notifyUpdate: (_, __) async {},
        autoLoad: false);
    addTearDown(vm.dispose);
    await vm.loadMarkers();
    await vm.deleteMarker('place');
    expect(vm.markers.single.id, 'place');
    expect(vm.error, isNotNull);
  });
  test('알림 설정 화면 종료 후 응답은 UI 알림을 호출하지 않는다', () async {
    final delayed = Completer<http.Response>();
    final client = await signedClient((r) async => delayed.future);
    final vm = NotificationSettingsViewModel(client: client);
    final loading = vm.loadSettings();
    vm.dispose();
    delayed.complete(jsonResponse({'push_new_marker': false}));
    await loading;
    expect(vm.pushNewMarker, true);
  });
  test('장소 분할 조회는 ID 커서로 다음 묶음을 요청한다', () async {
    final queries = <Map<String, String>>[];
    final client = await signedClient((r) async {
      queries.add(r.url.queryParameters);
      return jsonResponse(queries.length == 1
          ? List.generate(200, (i) => {'id': i.toString().padLeft(3, '0')})
          : [
              {'id': '200'}
            ]);
    });
    final rows =
        await loadRowsById(() => client.from('user_markers').select('id'));
    expect(rows, hasLength(201));
    expect(queries.last['id'], 'gt.199');
    expect(queries.last['limit'], '200');
  });
  test('알림 설정 중복 저장을 차단하고 실패를 알린다', () async {
    final delayed = Completer<http.Response>();
    var calls = 0;
    final client = await signedClient((r) async {
      calls++;
      return delayed.future;
    });
    final vm = NotificationSettingsViewModel(
        client: client, connectPush: () async => true);
    addTearDown(vm.dispose);
    final first = vm.updatePushSetting('new_marker', false);
    await vm.updatePushSetting('new_marker', true);
    delayed.complete(
        jsonResponse({'code': 'XX000', 'message': 'offline'}, status: 500));
    await first;
    expect(calls, 1);
    expect(vm.pushNewMarker, true);
    expect(vm.errorMessage, isNotNull);
    expect(vm.pending, isEmpty);
  });
  test('좋아요 연속 탭은 한 번만 전송한다', () async {
    final delayed = Completer<http.Response>();
    var writes = 0;
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/travel_post_likes')) {
        writes++;
        return delayed.future;
      }
      if (r.url.path.endsWith('/community_post_stats')) {
        return jsonResponse({'likes': 1, 'comments': 0, 'liked': true});
      }
      return jsonResponse([]);
    });
    final vm = CommunityPostDetailViewModel(postId: 'post', client: client);
    addTearDown(vm.dispose);
    final first = vm.toggleLike();
    await vm.toggleLike();
    delayed.complete(jsonResponse([]));
    await first;
    expect(writes, 1);
    expect(vm.isLiked, true);
    expect(vm.likeCount, 1);
  });
  test('댓글은 30개와 복합 커서로 조회하고 개수는 집계로 받는다', () async {
    final queries = <Map<String, String>>[];
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/community_post_stats')) {
        return jsonResponse({'likes': 5000, 'comments': 31, 'liked': false});
      }
      queries.add(r.url.queryParameters);
      return jsonResponse(queries.length == 1
          ? List.generate(
              30,
              (i) => {
                    'id': 'c$i',
                    'content': '댓글',
                    'author_id': 'u',
                    'created_at': '2026-01-01T00:00:00Z',
                    'profiles': {'nickname': '사용자'}
                  })
          : []);
    });
    final vm = CommunityPostDetailViewModel(postId: 'post', client: client);
    addTearDown(vm.dispose);
    await vm.load();
    await vm.loadMoreComments();
    expect(vm.commentCount, 31);
    expect(vm.likeCount, 5000);
    expect(queries.first['limit'], '30');
    expect(queries.last['or'], contains('id.lt.c29'));
    expect(vm.hasMoreComments, false);
  });
  test('피드 다음 페이지는 같은 조회 ID와 위치를 전달한다', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = await signedClient((r) async {
      bodies.add(Map<String, dynamic>.from(jsonDecode(r.body)));
      return jsonResponse({
        'snapshot': 'snapshot',
        'next': 40,
        'has_more': bodies.length == 1,
        'items': []
      });
    });
    final vm = CommunityBoardViewModel(client: client);
    addTearDown(vm.dispose);
    await vm.filterPosts(order: 'popular');
    await vm.loadMorePosts();
    expect(bodies.last['p_snapshot'], 'snapshot');
    expect(bodies.last['p_after'], 40);
  });
  testWidgets('알림 종류 선택은 서버 필터를 갱신한다', (tester) async {
    final queries = <Map<String, String>>[];
    final client = await tester.runAsync(() => signedClient((r) async {
          queries.add(r.url.queryParameters);
          return jsonResponse([]);
        }));
    await tester
        .pumpWidget(MaterialApp(home: NotificationsView(client: client)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('친구'));
    await tester.pumpAndSettle();
    expect(queries.last['type'], 'like.friend%');
    expect(queries.last['or'], isNull);
  });
}
