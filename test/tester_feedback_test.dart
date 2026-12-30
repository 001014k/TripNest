import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:fluttertrip/services/ai/trip_draft_store.dart';
import 'package:fluttertrip/viewmodels/planner/chat_recommendation_viewmodel.dart';
import 'package:fluttertrip/viewmodels/markers/marker_list_screen_viewmodel.dart';
import 'package:fluttertrip/widgets/planner/travel_region_field.dart';
import 'page_reliability_test.dart' show signedClient, fakeAi, jsonResponse;

class UnavailableDraftStore extends TripDraftStore {
  @override
  Future<void> put(String owner, Map<String, dynamic> payload) async {
    throw StateError('기기 저장소 사용 불가');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('tester-feedback-');
    Hive.init(directory.path);
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('기기 저장 실패가 클라우드 저장을 막지 않는다', () async {
    var calls = 0;
    final client = await signedClient((request) async {
      if (request.url.path.endsWith('/save_trip_session_v2')) {
        calls++;
        return jsonResponse({'revision': 1});
      }
      return jsonResponse([]);
    });
    final vm = ChatRecommendationViewModel(
        client: client,
        geminiService: fakeAi(),
        draftStore: UnavailableDraftStore());
    addTearDown(vm.dispose);
    vm.startNewSession('place');
    await vm.sendMessage('강릉 추천');
    expect(calls, 1);
    expect(vm.saveError, isNull);
    expect(await vm.prepareNextMessage(), isTrue);
  });

  test('재진입 후 연속 대화는 읽은 버전에서 이어 저장한다', () async {
    final versions = <int>[];
    final client = await signedClient((request) async {
      if (request.url.path.endsWith('/save_trip_session_v2')) {
        final data = jsonDecode(request.body) as Map;
        versions.add(data['p_expected_revision'] as int);
        return jsonResponse({'revision': versions.last + 1});
      }
      return jsonResponse([]);
    });
    final vm =
        ChatRecommendationViewModel(client: client, geminiService: fakeAi());
    addTearDown(vm.dispose);
    vm.loadRecentRecommendation({
      'id': 'session',
      'revision': 7,
      'title': '강릉',
      'recommendation_data': [],
      'conversation': [
        {'role': 'user', 'text': '강릉 추천'},
        {'role': 'bot', 'text': '추천 답변'}
      ]
    });
    await vm.sendMessage('카페도 알려줘');
    await vm.sendMessage('하나 더');
    expect(versions, [7, 8]);
    expect(vm.saveError, isNull);
  });

  testWidgets('종 입력 후 종각 선택 및 목록 밖 지역 직접 입력', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var selected = '';
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TravelRegionField(
                controller: controller,
                onChanged: (value) => selected = value))));
    await tester.enterText(find.byType(TextField), '종');
    await tester.pump();
    expect(find.text('서울 종각'), findsOneWidget);
    await tester.tap(find.text('서울 종각'));
    await tester.pump();
    expect(controller.text, '서울 종각');
    expect(selected, '서울 종각');
    await tester.enterText(find.byType(TextField), '내가 아는 작은 동네');
    await tester.pump();
    expect(selected, '내가 아는 작은 동네');
    expect(tester.takeException(), isNull);
  });

  test('장소 목록은 삭제 표시를 제외하고 소유자 조건으로 이름을 수정한다', () async {
    final requests = <Uri>[];
    final client = await signedClient((request) async {
      requests.add(request.url);
      if (request.method == 'PATCH') {
        return jsonResponse([
          {'id': 'm1'}
        ]);
      }
      return jsonResponse([
        {'id': 'm1', 'title': '이전 이름', 'created_at': '2026-12-01'}
      ]);
    });
    final vm = MarkerListViewModel(client);
    addTearDown(vm.dispose);
    await vm.fetchMarkers();
    expect(requests.last.queryParameters['deleted_at'], 'is.null');
    expect(await vm.renameMarker('m1', '새 이름'), isTrue);
    // 리스트 복사본은 서버 트리거가 맞추므로 앱은 user_markers만 수정합니다.
    expect(requests.last.path, endsWith('/user_markers'));
    expect(requests.last.queryParameters['user_id'], startsWith('eq.'));
    expect(vm.markers.single['title'], '새 이름');
  });
}
