import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:fluttertrip/viewmodels/home/home_viewmodel.dart';
import 'package:fluttertrip/viewmodels/lists/add_markers_to_list_viewmodel.dart';
import 'package:fluttertrip/viewmodels/community/community_post_detail_viewmodel.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/services/auth/provider_disconnect_service.dart';
import 'page_reliability_test.dart' show signedClient, jsonResponse;

Map<String, dynamic> place(String id) =>
    {'id': id, 'title': id, 'address': '서울'};
ScheduleModel schedule(String id) => ScheduleModel(
    id: id,
    userId: 'owner',
    title: '여행',
    startTime: DateTime.utc(2026),
    endTime: DateTime.utc(2026, 1, 1, 1),
    colorValue: 0xff222222);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('홈 역순 응답을 무시하고 실패해도 이전 장소를 유지한다', () async {
    final old = Completer<List<Map<String, dynamic>>>();
    var calls = 0;
    final vm = HomeDashboardViewModel(
        owner: () => 'owner',
        markerLoader: () {
          calls++;
          if (calls == 1) return old.future;
          if (calls == 3) throw StateError('offline');
          return Future.value([place('new')]);
        });
    addTearDown(vm.dispose);
    final first = vm.loadRecentMarkers();
    await vm.loadRecentMarkers();
    old.complete([place('old')]);
    await first;
    expect(vm.recentMarkers.single.id, 'new');
    await vm.loadRecentMarkers();
    expect(vm.recentMarkers.single.id, 'new');
    expect(vm.recentMarkersError, isNotNull);
  });
  test('오래된 일정 수정과 권한 없는 삭제는 성공 알림을 보내지 않는다', () async {
    final requests = <http.Request>[];
    final client = await signedClient((r) async {
      requests.add(r);
      return jsonResponse([]);
    });
    final service = ScheduleService(client: client);
    await expectLater(service.addOrUpdate(schedule('a'), expectedRevision: 3),
        throwsA(isA<ScheduleConflict>()));
    expect(requests.single.method, 'PATCH');
    expect(requests.single.url.queryParameters['revision'], 'eq.3');
    await expectLater(service.delete('a'), throwsA(isA<ScheduleConflict>()));
  });
  test('일정 200개를 넘으면 커서로 다음 페이지를 조회한다', () async {
    final requests = <http.Request>[];
    final client = await signedClient((r) async {
      requests.add(r);
      return jsonResponse(List.generate(
          requests.length == 1 ? 200 : 1,
          (i) => schedule(
                  (requests.length == 1 ? i : 200).toString().padLeft(4, '0'))
              .toJson()));
    });
    final rows = await ScheduleService(client: client)
        .fetchByDateRange(DateTime(2026), DateTime(2026, 2));
    expect(rows.length, 201);
    expect(requests.last.url.queryParameters['id'], 'gt.0199');
  });
  test('댓글 응답 유실 재시도는 동일 ID로 중복을 무시한다', () async {
    final ids = <String>[];
    final client = await signedClient((r) async {
      if (r.method == 'POST' && r.url.path.endsWith('/travel_post_comments')) {
        ids.add(jsonDecode(r.body)['id']);
        expect(r.headers['Prefer'], contains('resolution=ignore-duplicates'));
        if (ids.length == 1) throw StateError('response lost');
      }
      return jsonResponse([]);
    });
    final vm = CommunityPostDetailViewModel(postId: 'post', client: client);
    addTearDown(vm.dispose);
    expect(await vm.addComment('댓글'), false);
    expect(await vm.addComment('댓글'), true);
    expect(ids[0], ids[1]);
  });
  test('장소 추가 연속 탭은 하나만 저장하고 늦은 목록 조회도 추가 상태를 보존한다', () async {
    final load = Completer<http.Response>();
    final save = Completer<http.Response>();
    var writes = 0;
    final client = await signedClient((r) async {
      if (r.url.path.endsWith('/list_bookmarks')) return load.future;
      if (r.url.path.endsWith('/add_marker_to_list')) {
        writes++;
        return save.future;
      }
      return jsonResponse([]);
    });
    final vm =
        AddMarkersToListViewModel(client: client, canEdit: (_) async => true);
    addTearDown(vm.dispose);
    const marker = Marker(markerId: MarkerId('m'), position: LatLng(37, 127));
    final loading = vm.loadMarkersInList('list');
    final saving = vm.addMarkerToList(marker, 'list');
    await Future<void>.delayed(Duration.zero);
    expect(vm.isAdding(marker, 'list'), true);
    expect(await vm.addMarkerToList(marker, 'list'), isNotEmpty);
    save.complete(jsonResponse({}));
    await saving;
    load.complete(jsonResponse([]));
    await loading;
    expect(writes, 1);
    expect(vm.isMarkerInList(marker, 'list'), true);
  });
  test('외부 연결 해제는 공급자 토큰만 사용하고 실패를 구분한다', () async {
    final requests = <http.Request>[];
    final service = ProviderDisconnectService(client: MockClient((r) async {
      requests.add(r);
      return http.Response('', 401);
    }));
    addTearDown(service.dispose);
    expect(await service.disconnect(providers: ['google']), false);
    expect(requests, isEmpty);
    expect(
        await service
            .disconnect(providers: ['google'], providerToken: 'provider-only'),
        false);
    expect(requests.single.url.query, isEmpty);
    expect(requests.single.bodyFields['token'], 'provider-only');
    expect(
        await service.disconnect(
            providers: ['google', 'kakao'], providerToken: 'unknown-issuer'),
        false);
    expect(requests.length, 1);
  });
}
