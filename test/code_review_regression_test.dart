import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/schedule/schedule_model.dart';
import 'package:fluttertrip/services/community/community_service.dart';
import 'package:fluttertrip/services/map/map_marker_repository.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/services/schedule/schedule_service.dart';
import 'package:fluttertrip/services/shared_links/app_group_handler_service.dart';
import 'package:fluttertrip/services/shared_links/shared_link_service.dart';
import 'package:fluttertrip/viewmodels/community/community_board_viewmodel.dart';
import 'package:fluttertrip/viewmodels/map/mapsample_viewmodel.dart';
import 'package:fluttertrip/viewmodels/schedule/schedule_viewmodel.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

SupabaseClient _client([MockClientHandler? handler]) =>
    SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient(handler ??
            (request) async => http.Response('[]', 200,
                request: request,
                headers: {'content-type': 'application/json'})));

class _Schedules extends ScheduleService {
  _Schedules() : super(client: _client());
  DateTime? start, end;
  @override
  Future<List<ScheduleModel>> fetchByDateRange(DateTime s, DateTime e) async {
    start = s;
    end = e;
    return [];
  }
}

class _Community extends CommunityService {
  _Community() : super(client: _client());
  Completer<void> save = Completer();
  Completer<Set<String>> liked = Completer();
  int likes = 5;
  @override
  String? get currentUserId => 'me';
  @override
  Future<void> setLiked(String postId, String userId, {required bool liked}) =>
      save.future;
  @override
  Future<List<Map<String, dynamic>>> fetchRecentPosts(
          {Map<String, dynamic>? after}) async =>
      [
        {
          'id': 'p',
          'title': '',
          'content': '',
          'author_id': 'a',
          'created_at': '2026-12-01T00:00:00Z',
          'travel_post_likes': [
            {'count': likes}
          ],
        }
      ];
  @override
  Future<Set<String>> fetchLikedPostIds(String userId, List<Object?> ids) =>
      liked.future;
}

class _Markers extends MarkerService {
  _Markers() : super(client: _client());
  String? user = 'A';
  @override
  String? get currentUserId => user;
  @override
  Future<bool> createUserMarker({
    required String id,
    String? title,
    String? snippet,
    required double latitude,
    required double longitude,
    required String keyword,
    required String imagePath,
    required String address,
    String? listId,
  }) async =>
      true;
}

class _MapRepository extends MapMarkerRepository {
  _MapRepository() : super(_client());
  List<Map<String, dynamic>> lists = [];
  bool fail = false;
  @override
  Future<List<Map<String, dynamic>>> getUserLists() async =>
      fail ? throw Exception('offline') : lists;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Month query covers the Monday-first grid when the 1st is a Sunday',
      () async {
    final service = _Schedules();
    final vm = ScheduleViewModel(service: service)
      ..month = DateTime(2026, 11, 15);
    await vm.loadMonth();
    expect(service.start, DateTime(2026, 10, 26));
    expect(service.end!.isAfter(DateTime(2026, 12, 6)), isTrue);
    vm.dispose();
  });

  group('Like while the feed reloads', () {
    Future<(CommunityBoardViewModel, _Community, Future<String?>, Future<void>)>
        start() async {
      final service = _Community()..liked.complete({});
      final vm = CommunityBoardViewModel(service: service);
      await vm.loadPosts();
      service.liked = Completer();
      final toggle = vm.toggleLike('p');
      final reload = vm.loadPosts();
      await Future<void>.delayed(Duration.zero);
      return (vm, service, toggle, reload);
    }

    void expectLike(CommunityBoardViewModel vm, bool liked, int count) {
      expect(vm.likedPosts.contains('p'), liked);
      expect(vm.likeCounts['p'], count);
    }

    test('stale reload before the save finishes', () async {
      final (vm, service, toggle, reload) = await start();
      service.liked.complete({});
      await reload;
      expectLike(vm, true, 6);
      service.save.complete();
      await toggle;
      expectLike(vm, true, 6);
    });

    test('stale reload after the save finishes', () async {
      final (vm, service, toggle, reload) = await start();
      service.save.complete();
      await toggle;
      service.liked.complete({});
      await reload;
      expectLike(vm, true, 6);
    });

    test('failed save rolls back to the server value', () async {
      final (vm, service, toggle, reload) = await start();
      service.liked.complete({});
      await reload;
      service.save.completeError(Exception('offline'));
      expect(await toggle, isNotNull);
      expectLike(vm, false, 5);
    });

    test('a later reload trusts the server again', () async {
      final (vm, service, toggle, reload) = await start();
      service.save.complete();
      await toggle;
      service.liked.complete({});
      await reload;
      service
        ..likes = 9
        ..liked = (Completer()..complete({}));
      await vm.loadPosts();
      expectLike(vm, false, 9);
    });
  });

  test('Every saved place is fetched past the page size', () async {
    const total = CommunityService.myMarkerPageSize + 50;
    final service = CommunityService(client: _client((request) async {
      final query = request.url.queryParameters;
      final offset = int.parse(query['offset'] ?? '0');
      final end = (offset + int.parse(query['limit']!)).clamp(0, total);
      return http.Response(
          jsonEncode([
            for (var i = offset; i < end; i++) {'id': '$i'}
          ]),
          200,
          request: request,
          headers: {'content-type': 'application/json'});
    }));
    final rows = await service.fetchMyMarkers('me');
    expect(rows, hasLength(total));
    expect(rows.last['id'], '${total - 1}');
  });

  test('Links shared before opening the app are all queued in order', () async {
    const channel = MethodChannel('com.fluttertrip.appgroup');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? file = 'https://a.com/1\nhttps://b.com/2\nhttps://a.com/1';
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getSharedAddress') return file;
      file = null;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final addresses = await SharedAppGroupHandler.takeSharedAddresses();
    expect(file, isNull);
    final vm =
        SharedLinkViewModel(service: SharedLinkService(client: _client()));
    for (final address in addresses) {
      vm.queueIncomingLink(address.url, sharedText: address.text);
    }
    expect(vm.consumePendingSharedLink()?.url, 'https://a.com/1');
    expect(vm.hasPendingSharedUrl, isTrue);
    expect(vm.consumePendingSharedLink()?.url, 'https://b.com/2');
    expect(vm.consumePendingSharedLink(), isNull);
    vm.dispose();
  });

  group('Map layers', () {
    late _Markers markers;
    late _MapRepository repository;
    late MapSampleViewModel vm;
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'map_hidden_layers': ['old']
      });
      markers = _Markers();
      repository = _MapRepository();
      vm = MapSampleViewModel(
          markerService: markers, markerRepository: repository);
    });
    tearDown(() => vm.dispose());

    Future<bool> add({String keyword = '카페', String? listId}) => vm.addMarker(
        title: 't',
        snippet: '',
        position: const LatLng(37, 127),
        keyword: keyword,
        address: '',
        listId: listId,
        onTapCallback: (_) {});

    test('hidden layers belong to one account', () async {
      await vm.loadHiddenLayers();
      expect(vm.hasHiddenLayers, isFalse);
      await vm.setHiddenLayers({MapSampleViewModel.unlistedLayerId});
      markers.user = 'B';
      await vm.loadHiddenLayers();
      expect(vm.hasHiddenLayers, isFalse);
      markers.user = 'A';
      await vm.loadHiddenLayers();
      expect(vm.hiddenLayers, {MapSampleViewModel.unlistedLayerId});
    });

    test('deleted lists are pruned, but not after a failed request', () async {
      await vm.setHiddenLayers({'kept', 'deleted'});
      repository.fail = true;
      expect(await vm.getUserLists(), isEmpty);
      expect(vm.hiddenLayers, {'kept', 'deleted'});
      repository
        ..fail = false
        ..lists = [
          {'id': 'kept'}
        ];
      await vm.getUserLists();
      expect(vm.hiddenLayers, {'kept'});
      await Future<void>.delayed(Duration.zero);
      await vm.loadHiddenLayers();
      expect(vm.hiddenLayers, {'kept'});
    });

    test('a newly saved place is always visible', () async {
      await vm.setHiddenLayers({MapSampleViewModel.unlistedLayerId, 'list'});
      await vm.applyKeywords({'호텔'});
      expect(await add(), isTrue);
      expect(vm.filteredMarkers, hasLength(1));
      expect(vm.hiddenLayers, {'list'});
      expect(vm.activeKeywords, {'호텔', '카페'});
      expect(await add(listId: 'list', keyword: '기타'), isTrue);
      expect(vm.filteredMarkers, hasLength(2));
      expect(vm.hasHiddenLayers, isFalse);
      expect(vm.activeKeywords, isEmpty);
    });
  });
}
