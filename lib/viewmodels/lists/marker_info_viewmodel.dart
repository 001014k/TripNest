import 'dart:async';
import '../../services/lists/list_access_service.dart';
import '../../services/lists/list_bookmark_service.dart';
import '../../services/notifications/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgresChangeEvent, RealtimeChannel, SupabaseClient;
import '../../models/markers/marker_model.dart';

class MarkerInfoViewModel extends ChangeNotifier {
  bool _disposed = false;
  int _revision = 0;
  final Set<String> _deleted = {}, _deleting = {};
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _reloadTimer?.cancel();
    final channel = _channel;
    if (channel != null) _service.stopWatching(channel);
    super.dispose();
  }

  RealtimeChannel? _channel;
  Timer? _reloadTimer;

  /// 현재 화면에 표시 중인 list_bookmarks 행 ID. 삭제 이벤트는 필터를 쓸 수 없어
  /// 기본키만 오므로, 이 목록과 비교해 이 리스트의 변경인지 판단합니다.
  final Set<String> _bookmarkIds = {};

  /// 다른 사람이 장소를 지우거나(장소 삭제 시 북마크 연쇄 삭제 포함) 추가·수정하면
  /// 열려 있는 리스트도 곧바로 갱신해 삭제된 장소가 보이지 않게 합니다.
  void _listenForChanges() {
    _channel = _service.watchBookmarks(
        'list-bookmarks-$listId-${identityHashCode(this)}', (payload) {
      final related = payload.eventType == PostgresChangeEvent.delete
          ? _bookmarkIds.contains(payload.oldRecord['id']?.toString())
          : payload.newRecord['list_id']?.toString() == listId;
      if (!related || _disposed) return;
      _reloadTimer?.cancel();
      _reloadTimer = Timer(const Duration(milliseconds: 300), loadMarkers);
    });
  }

  final String listId;
  List<MarkerModel> markers = [];
  bool isLoading = true;
  String? role;
  bool get isOwner => role == 'owner';
  bool get canEditPlaces => isOwner || role == 'editor';
  String? error;

  final ListBookmarkService _service;
  final Future<String?> Function(String) _loadRole;
  final Future<void> Function(String, String) _notifyUpdate;
  MarkerInfoViewModel(
      {required this.listId,
      SupabaseClient? client,
      Future<String?> Function(String)? loadRole,
      Future<void> Function(String, String)? notifyUpdate,
      bool autoLoad = true,
      bool? realtime,
      ListBookmarkService? service})
      : _service = service ?? ListBookmarkService(client: client),
        _loadRole = loadRole ?? ListAccessService(client: client).role,
        _notifyUpdate = notifyUpdate ??
            ((id, change) =>
                NotificationService().notifyListUpdated(id, change)) {
    if (autoLoad) loadMarkers();
    // 테스트처럼 클라이언트를 주입한 경우에는 기본적으로 실시간 연결을 열지 않습니다.
    if (realtime ?? client == null) _listenForChanges();
  }

  Future<void> loadMarkers() async {
    if (_disposed) return;
    final revision = ++_revision;
    _deleted.clear();
    isLoading = true;
    notifyListeners();

    try {
      final nextRole = await _loadRole(listId);
      if (_disposed || revision != _revision) return;
      role = nextRole;
      // 1️⃣ 리스트 내 마커 목록 조회
      final listBookmarksData = await _service.fetchBookmarks(listId,
          isCancelled: () => _disposed || revision != _revision);
      if (_disposed || revision != _revision) return;
      listBookmarksData.sort((a, b) => ((a['sort_order'] as num?) ?? 0)
          .compareTo((b['sort_order'] as num?) ?? 0));
      _bookmarkIds
        ..clear()
        ..addAll(listBookmarksData.map((row) => row['id'].toString()));

      final markerIds = listBookmarksData
          .map<String>((e) => e['marker_id'] as String)
          .toList();

      if (markerIds.isEmpty) {
        markers = [];
        isLoading = false;
        notifyListeners();
        return;
      }

      // 2️⃣ marker_id 기준으로 모든 마커 정보 조회 (user_id 조건 제거)
      final userMarkersData = await _service.fetchMarkers(markerIds,
          isCancelled: () => _disposed || revision != _revision);
      if (_disposed || revision != _revision) return;
      // 3️⃣ 마커 id 기준으로 맵 생성
      final Map<String, Map<String, dynamic>> userMarkersMap = {
        for (final item in userMarkersData) item['id'] as String: item
      };

      // 4️⃣ MarkerModel 리스트 생성
      markers = listBookmarksData
          .where((b) =>
              userMarkersMap.containsKey(b['marker_id']) &&
              !_deleted.contains(b['marker_id']) &&
              !_deleting.contains(b['marker_id']))
          .map<MarkerModel>((bookmark) {
        final markerId = bookmark['marker_id'] as String;
        final userMarker = userMarkersMap[markerId];

        return MarkerModel(
          id: markerId,
          title: userMarker?['title']?.toString() ?? '제목 없음',
          keyword: userMarker?['keyword']?.toString() ?? '키워드 없음',
          address: userMarker?['address']?.toString() ?? '주소 없음',
          lat: userMarker != null && userMarker['lat'] != null
              ? (userMarker['lat'] as num).toDouble()
              : 0.0,
          lng: userMarker != null && userMarker['lng'] != null
              ? (userMarker['lng'] as num).toDouble()
              : 0.0,
          markerImagePath: userMarker?['marker_image_path']?.toString() ?? '',
        );
      }).toList();

      error = null;
    } catch (e) {
      if (_disposed || revision != _revision) return;
      error = '장소를 불러오지 못했어요. 다시 시도해 주세요.';
    }

    if (_disposed || revision != _revision) return;
    isLoading = false;
    notifyListeners();
  }

  /// 저장을 마친 순서를 화면에 바로 반영합니다.
  void moveMarker(int from, int to) {
    if (_disposed || from >= markers.length || to >= markers.length) return;
    final next = List<MarkerModel>.of(markers);
    next.insert(to, next.removeAt(from));
    markers = next;
    notifyListeners();
  }

  /// 리스트에서 장소를 뺍니다. 성공하면 되돌리기에 쓸 삭제된 행을 돌려줘요.
  Future<List<Map<String, dynamic>>?> deleteMarker(String markerId) async {
    if (_service.currentUserId == null) return null;
    if (!const ['owner', 'editor'].contains(await _loadRole(listId))) {
      error = '게스트는 장소를 추가하거나 삭제할 수 없어요.';
      notifyListeners();
      return null;
    }

    if (_disposed || !_deleting.add(markerId)) return null;
    ++_revision;
    isLoading = false;
    try {
      // 삭제된 행을 돌려받아 되돌리기에 씁니다.
      final response = await _service.removeMarker(listId, markerId);

      // 삭제가 제대로 됐는지 체크
      if (response.isEmpty) throw StateError('장소를 삭제하지 못했어요.');

      ++_revision;
      _deleted.add(markerId);
      await _notifyUpdate(listId, 'removed');

      // markers 리스트에서 제거
      markers.removeWhere((marker) => marker.id == markerId);

      // 서버에서 다시 마커 리스트 갱신 (필요하다면)
      await loadMarkers();

      notifyListeners();
      return response;
    } catch (e) {
      debugPrint('삭제 중 예외 발생: $e');
      _deleting.remove(markerId);
      if (!_disposed) await loadMarkers();
      error = '장소를 삭제하지 못했어요. 다시 시도해 주세요.';
      notifyListeners();
      return null;
    } finally {
      _deleting.remove(markerId);
    }
  }

  /// 스낵바의 "되돌리기"로 방금 뺀 장소를 같은 순서로 다시 넣습니다.
  Future<bool> restoreMarker(List<Map<String, dynamic>> rows) async {
    if (_disposed || rows.isEmpty) return false;
    try {
      await _service.restore(rows);
      for (final r in rows) {
        _deleted.remove(r['marker_id']?.toString());
      }
      ++_revision;
      await _notifyUpdate(listId, 'added');
      await loadMarkers();
      return true;
    } catch (e) {
      debugPrint('되돌리기 실패: $e');
      if (!_disposed) await loadMarkers();
      return false;
    }
  }

  Future<Map<String, String>> fetchMarkerDetail(String markerId) async {
    if (_service.currentUserId == null) {
      return {
        'title': '제목 없음',
        'address': '주소 없음',
        'keyword': '키워드 없음',
      };
    }

    try {
      final data = await _service.fetchMarkerSummary(markerId);

      return {
        'title': data?['title'] ?? '제목 없음',
        'address': data?['address'] ?? '주소 없음',
        'keyword': data?['keyword'] ?? '키워드 없음',
      };
    } catch (e) {
      debugPrint('마커 정보 로딩 오류: $e');
      return {
        'title': '오류 발생',
        'address': '',
        'keyword': '',
      };
    }
  }
}
