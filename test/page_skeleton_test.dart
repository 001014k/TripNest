import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/lists/list_model.dart';
import 'package:fluttertrip/services/lists/list_bookmark_service.dart';
import 'package:fluttertrip/services/lists/list_service.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/notifications/notification_inbox_service.dart';
import 'package:fluttertrip/services/places/places_service.dart';
import 'package:fluttertrip/viewmodels/friends/friend_management_viewmodel.dart';
import 'package:fluttertrip/viewmodels/lists/list_viewmodel.dart';
import 'package:fluttertrip/viewmodels/lists/marker_info_viewmodel.dart';
import 'package:fluttertrip/viewmodels/markers/markerdetail_viewmodel.dart';
import 'package:fluttertrip/views/friends/friend_management_view.dart';
import 'package:fluttertrip/views/lists/list_view.dart';
import 'package:fluttertrip/views/lists/marker_info_view.dart';
import 'package:fluttertrip/views/markers/markerdetail_view.dart';
import 'package:fluttertrip/views/notifications/notifications_view.dart';
import 'package:fluttertrip/widgets/common/tn_skeleton.dart';
import 'package:fluttertrip/widgets/home/home_skeleton.dart';
import 'package:fluttertrip/widgets/lists/list_skeletons.dart';
import 'package:fluttertrip/widgets/lists/travel_list_card.dart';
import 'package:fluttertrip/widgets/schedule/schedule_browser.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Rows = List<Map<String, dynamic>>;

/// 부를 때마다 응답을 직접 내보낼 수 있는 가짜 서버입니다.
class _Server {
  var _next = Completer<Rows>();
  int calls = 0;
  Future<Rows> call() {
    calls++;
    return (_next = Completer<Rows>()).future;
  }

  void reply(Rows rows) => _next.complete(rows);
  void fail() => _next.completeError(StateError('실패'));
}

class _Lists extends Fake implements ListService {
  final server = _Server();
  @override
  String? get currentUserId => 'me';
  @override
  Future<Rows> fetchSummaries() => server.call();
}

class _Bookmarks extends Fake implements ListBookmarkService {
  final server = _Server();
  @override
  String? get currentUserId => 'me';
  @override
  Future<Rows> fetchBookmarks(String listId, {bool Function()? isCancelled}) =>
      server.call();
  @override
  Future<Rows> fetchMarkers(List<String> ids,
          {bool Function()? isCancelled}) async =>
      [
        for (final id in ids)
          {'id': id, 'title': '장소 $id', 'keyword': '카페', 'address': '서울'}
      ];
}

class _Inbox extends Fake implements NotificationInboxService {
  final server = _Server();
  @override
  String? get currentUserId => 'me';
  @override
  Future<Rows> fetchPage(
          {required String userId,
          NotificationFilter filter = NotificationFilter.all,
          Map<String, dynamic>? after}) =>
      server.call();
}

class _Friends extends FriendManagementViewModel {
  final server = _Server();
  @override
  String get currentUserId => 'me';
  @override
  Future<Rows> getFriendsList() => server.call();
  @override
  Future<Rows> getReceivedFriendRequests() async => [];
}

class _Markers extends Fake implements MarkerService {
  @override
  Future<Map<String, dynamic>?> loadMarkerDetail(String id) async =>
      {'title': '카페', 'address': '서울'};
  @override
  Future<List<Map<String, String>>> fetchListsContaining(String id) async => [];
  @override
  String? get currentUserId => 'me';
}

class _Places extends Fake implements PlacesService {
  final answer = Completer<Map<String, dynamic>?>();
  @override
  Future<Map<String, dynamic>?> searchPlaceDetails(String query) =>
      answer.future;
}

Map<String, dynamic> _list(String id, String name) => {
      'id': id,
      'name': name,
      'created_at': '2027-01-01T00:00:00Z',
      'marker_count': 2,
      'collaborator_count': 0,
      'keywords': ['카페'],
      'user_id': 'me',
      'cover_title': '',
    };
Rows _bookmarks(List<String> ids) => [
      for (var i = 0; i < ids.length; i++)
        {'id': 'b${ids[i]}', 'marker_id': ids[i], 'sort_order': i}
    ];
final _spinner = find.byType(CircularProgressIndicator);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'http://localhost',
        publishableKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            localStorage: EmptyLocalStorage(), autoRefreshToken: false));
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// 좁은 화면과 큰 글씨에서도 넘치지 않는지 함께 확인합니다.
  Future<void> show(WidgetTester tester, Widget page,
      {double scale = 1}) async {
    tester.view.physicalSize = Size(scale == 1 ? 390 : 320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: page));
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  }

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('여행 리스트: 처음에만 스켈레톤, 다시 부를 때는 카드 유지 (글자 $scale배)',
        (tester) async {
      final lists = _Lists();
      final vm = ListViewModel(service: lists);
      addTearDown(vm.dispose);
      await show(
          tester,
          ChangeNotifierProvider<ListViewModel>.value(
              value: vm, child: const ListPage()),
          scale: scale);
      await tester.pump();
      expect(find.byType(TravelListsSkeleton), findsOneWidget);
      expect(_spinner, findsNothing);

      lists.server.reply([_list('1', '강릉 여행')]);
      await settle(tester);
      expect(find.byType(TravelListsSkeleton), findsNothing);
      final card = tester.element(find.byType(TravelListCard));

      unawaited(vm.loadLists());
      await settle(tester);
      expect(vm.isLoading, isTrue);
      // 같은 카드가 남아 있어야 대표 사진을 다시 부르지 않습니다.
      expect(tester.element(find.byType(TravelListCard)), same(card));
      lists.server.reply([_list('1', '강릉 여행'), _list('2', '부산 여행')]);
      await settle(tester);
      expect(tester.element(find.byType(TravelListCard).first), same(card));
      expect(vm.lists.map((ListModel l) => l.name), ['강릉 여행', '부산 여행']);
    });

    testWidgets('리스트 상세: 처음에만 스켈레톤, 다시 부를 때는 장소 유지 (글자 $scale배)',
        (tester) async {
      final service = _Bookmarks();
      late MarkerInfoViewModel vm;
      await show(
          tester,
          MarkerInfoPage(
              listId: 'l',
              listName: '친구들과 함께 가는 강릉 겨울 바다 여행',
              viewModelFactory: () => vm = MarkerInfoViewModel(
                  listId: 'l',
                  service: service,
                  realtime: false,
                  loadRole: (_) async => 'owner',
                  notifyUpdate: (_, __) async {})),
          scale: scale);
      expect(find.byType(ListPlacesSkeleton), findsOneWidget);
      expect(_spinner, findsNothing);
      expect(find.textContaining('0개'), findsNothing);

      service.server.reply(_bookmarks(['a', 'b']));
      await settle(tester);
      expect(find.byType(ListPlacesSkeleton), findsNothing);
      expect(vm.markers.map((m) => m.id), ['a', 'b']);

      // 순서를 바꾸면 다시 불러오는 동안에도 새 순서로 보입니다.
      vm.moveMarker(0, 1);
      unawaited(vm.loadMarkers());
      await settle(tester);
      expect(vm.isLoading, isTrue);
      expect(vm.markers.map((m) => m.id), ['b', 'a']);
      expect(find.byType(ListPlacesSkeleton), findsNothing);
      expect(find.byType(MarkerInfoCard, skipOffstage: false), findsWidgets);
      service.server.reply(_bookmarks(['b', 'a']));
      await settle(tester);
      expect(vm.markers.map((m) => m.id), ['b', 'a']);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('알림: 처음과 종류를 바꿀 때만 스켈레톤을 보여 준다 (글자 $scale배)', (tester) async {
      final inbox = _Inbox();
      await show(tester, NotificationsView(service: inbox), scale: scale);
      expect(find.byType(TNRowsSkeleton), findsOneWidget);
      expect(_spinner, findsNothing);
      final item = {
        'id': '1',
        'type': 'list_update',
        'title': '알림',
        'body': '리스트가 바뀌었어요',
        'is_read': true,
        'created_at': '2027-01-01T00:00:00Z'
      };
      inbox.server.reply([item]);
      await settle(tester);
      expect(find.byType(TNRowsSkeleton), findsNothing);
      expect(find.text('리스트가 바뀌었어요'), findsOneWidget);

      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await settle(tester);
      expect(inbox.server.calls, 2);
      expect(find.text('리스트가 바뀌었어요'), findsOneWidget);
      expect(find.byType(TNRowsSkeleton), findsNothing);
      inbox.server.reply([item]);
      await refresh;
      await settle(tester);

      await tester.tap(find.text('리스트'));
      await tester.pump();
      expect(find.byType(TNRowsSkeleton), findsOneWidget);
      inbox.server.fail();
      await settle(tester);
      expect(find.byType(TNRowsSkeleton), findsNothing);
      expect(find.text('다시 시도'), findsOneWidget);
    });

    testWidgets('장소 상세: 별점 자리를 비워 두어 아래 버튼이 밀리지 않는다 (글자 $scale배)',
        (tester) async {
      final places = _Places();
      await show(
          tester,
          MarkerDetailView(
              marker:
                  const Marker(markerId: MarkerId('m'), position: LatLng(0, 0)),
              keyword: '카페',
              viewModelFactory: (marker) => MarkerDetailViewModel(marker,
                  markerService: _Markers(), placesService: places)),
          scale: scale);
      await settle(tester);
      expect(find.byType(TNSkeleton), findsWidgets);
      expect(_spinner, findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('영업시간 정보 없음'), findsNothing);
      final before = tester.getTopLeft(find.text('길찾기')).dy;
      places.answer.complete(
          {'id': 'p', 'rating': 4.5, 'userRatingCount': 12, 'photos': []});
      await settle(tester);
      expect(find.byType(TNSkeleton), findsNothing);
      expect(find.text('4.5'), findsWidgets);
      // 큰 글씨에서는 별점 줄이 두 줄이 될 수 있어 보통 크기만 비교합니다.
      if (scale == 1) {
        expect(tester.getTopLeft(find.text('길찾기')).dy, closeTo(before, 4));
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('일정: 처음에는 스켈레톤, 다시 부를 때는 얇은 막대만 (글자 $scale배)', (tester) async {
      final day = DateTime(2027, 1, 2);
      await show(
          tester,
          Scaffold(
              body: ScheduleBrowser(
                  date: day,
                  month: day,
                  items: const [],
                  loading: true,
                  onDate: (_) {},
                  onCreate: (_) {},
                  onOpen: (_) {},
                  onRetry: () {})),
          scale: scale);
      expect(find.byType(HomeScheduleSkeleton), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(ScheduleDayTimeline), findsNothing);
    });
  }

  testWidgets('친구 목록: 불러온 뒤에도 친구 줄이 제자리에 나타난다', (tester) async {
    final vm = _Friends();
    addTearDown(vm.dispose);
    await show(
        tester,
        ChangeNotifierProvider<FriendManagementViewModel>.value(
            value: vm, child: const FriendManagementView()));
    final rows = find.byType(TNRowsSkeleton);
    expect(rows, findsOneWidget);
    expect(_spinner, findsNothing);
    final top = tester.getTopLeft(rows).dy;
    expect(top, lessThan(tester.getTopLeft(find.text('닉네임으로 추가')).dy));
    expect(find.text('전체 친구'), findsOneWidget);

    vm.server.reply([
      {'id': 'one', 'nickname': '지은'}
    ]);
    await settle(tester);
    expect(rows, findsNothing);
    expect(find.text('전체 친구  1'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(ListTile).first).dy, closeTo(top, 2));
  });
}
