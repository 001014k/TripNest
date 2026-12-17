import '../../services/infrastructure/paged_rows.dart';
import '../../services/map/map_route_repository.dart';
import '../../services/lists/list_access_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../services/notifications/notification_service.dart';

class AddMarkersToListViewModel extends ChangeNotifier {
  AddMarkersToListViewModel(
      {SupabaseClient? client, Future<bool> Function(String)? canEdit})
      : supabase = client ?? Supabase.instance.client,
        _canEdit = canEdit ?? ListAccessService.canEditPlaces,
        _notificationService =
            NotificationService(supabase: client ?? Supabase.instance.client);
  final Future<bool> Function(String) _canEdit;
  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final Set<String> _adding = {};
  final Map<String, Set<String>> _added = {};
  final Map<String, int> _listRevisions = {};
  bool isAdding(Marker marker, String listId) =>
      _adding.contains('$listId:${marker.markerId.value}');
  final Set<Marker> _markers = {};
  final Map<MarkerId, String> _markerKeywords = {};
  bool _isLoading = true;
  String? _error;

  Set<Marker> get markers => _markers;
  bool get isLoading => _isLoading;
  String? get error => _error;

  final Map<String, Set<String>> _markersInLists = {};

  final Map<String, String> keywordMarkerImages = {
    '카페': 'assets/cafe_marker.png',
    '호텔': 'assets/hotel_marker.png',
    '사진': 'assets/photo_marker.png',
    '음식점': 'assets/restaurant_marker.png',
    '전시회': 'assets/exhibition_marker.png',
    '자연': 'nature',
    '관광명소': 'landmark',
    '쇼핑': 'shopping',
    '체험': 'activity',
  };

  final SupabaseClient supabase;
  final NotificationService _notificationService;

  // 해당 리스트에 이미 추가된 마커인지 여부
  bool isMarkerInList(Marker marker, String listId) {
    if (!_markersInLists.containsKey(listId)) return false;
    return _markersInLists[listId]!.contains(marker.markerId.value);
  }

  Future<void> loadMarkers() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final data = await loadRowsById(
          () => supabase
              .from('user_markers')
              .select('id,title,address,keyword,lat,lng')
              .eq('user_id', user.id),
          isCancelled: () => _accountDisposed);
      if (_accountDisposed || supabase.auth.currentUser?.id != user.id) return;
      _markerKeywords.clear();

      final loadedMarkers = (data as List<dynamic>)
          .map((json) {
            final keyword =
                (json['keyword'] as String?)?.trim().isNotEmpty == true
                    ? json['keyword'] as String
                    : '키워드 없음';

            final lat = (json['lat'] as num?)?.toDouble();
            final lng = (json['lng'] as num?)?.toDouble();

            if (lat == null || lng == null) return null;

            final title = (json['title'] as String?)?.trim().isNotEmpty == true
                ? json['title'] as String
                : '제목 없음';

            final snippet =
                (json['address'] as String?)?.trim().isNotEmpty == true
                    ? json['address'] as String
                    : '주소 없음';

            final id = json['id']?.toString() ?? const Uuid().v4();

            final marker = Marker(
              markerId: MarkerId(id),
              position: LatLng(lat, lng),
              infoWindow: InfoWindow(
                title: title,
                snippet: snippet,
              ),
            );

            _markerKeywords[marker.markerId] = keyword;
            return marker;
          })
          .whereType<Marker>()
          .toSet();

      _markers
        ..clear()
        ..addAll(loadedMarkers);

      _error = null;
    } catch (e) {
      _error = 'Failed to load markers: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<String> addMarkerToList(Marker marker, String listId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return '로그인이 필요해요.';

    // UI 상태가 갱신되기 전의 연속 탭도 중복 추가로 이어지지 않게 막습니다.
    if (isMarkerInList(marker, listId)) {
      return '${marker.infoWindow.title ?? "이 장소"}는 이미 리스트에 있어요.';
    }

    final operation = '$listId:${marker.markerId.value}';
    if (!_adding.add(operation)) return '장소를 추가하고 있어요.';
    notifyListeners();
    try {
      if (!await _canEdit(listId)) {
        return '게스트는 보기만 할 수 있어요.';
      }
      if (_accountDisposed || supabase.auth.currentUser?.id != user.id) {
        return '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
      }
      await supabase.rpc('add_marker_to_list', params: {
        'p_list_id': listId,
        'p_marker_id':
            marker.markerId.value, // markerId.value 는 UUID 문자열이어야 합니다.
        'p_lat': marker.position.latitude,
        'p_lng': marker.position.longitude,
        'p_title': marker.infoWindow.title ?? '',
        'p_snippet': marker.infoWindow.snippet ?? '',
        'p_keyword': _markerKeywords[marker.markerId] ?? '',
      });

      unawaited(
        _notificationService.notifyMarkerAddedToList(
          listId: listId,
          markerId: marker.markerId.value,
          markerTitle: marker.infoWindow.title ?? '장소',
        ),
      );

      if (_accountDisposed || supabase.auth.currentUser?.id != user.id) {
        return '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
      }
      _added.putIfAbsent(listId, () => <String>{}).add(marker.markerId.value);
      _markersInLists.putIfAbsent(listId, () => <String>{});
      _markersInLists[listId]!.add(marker.markerId.value);

      _error = null;
      notifyListeners();
      return '';
    } on PostgrestException catch (e) {
      _error = 'Failed to add marker to list: ${e.message}';
      notifyListeners();
      return e.message.contains('Marker already exists')
          ? '${marker.infoWindow.title ?? "이 장소"}는 이미 리스트에 있어요.'
          : '마커 추가 실패: ${e.message}';
    } catch (e) {
      _error = 'Failed to add marker to list: $e';
      notifyListeners();
      return '마커 추가 실패: $e';
    } finally {
      _adding.remove(operation);
      notifyListeners();
    }
  }

  Future<void> loadMarkersInList(String listId) async {
    final revision = (_listRevisions[listId] ?? 0) + 1;
    _listRevisions[listId] = revision;
    _added[listId] = {};
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final data = await supabase
          .from('list_bookmarks')
          .select('marker_id')
          .eq('list_id', listId)
          .order('sort_order');

      final markerIds = (data as List<dynamic>)
          .map((e) => e['marker_id'] as String?)
          .whereType<String>()
          .toSet();

      if (_accountDisposed ||
          _listRevisions[listId] != revision ||
          supabase.auth.currentUser?.id != user.id) { return; }
      _markersInLists[listId] = markerIds..addAll(_added[listId] ?? {});
      _error = null;
    } catch (e) {
      _error = 'Failed to load markers in list: $e';
    }

    notifyListeners();
  }

  Future<void> updateMarkerOrders(
      String listId, List<Marker> orderedMarkers) async {
    await MapRouteRepository(supabase, orderedMarkers, {})
        .updateMarkerOrdersForList(listId);
    try {
      await _notificationService.notifyListUpdated(listId, 'reordered');
    } catch (_) {
      debugPrint('경로 저장 완료, 알림 전송 보류');
    }
  }

  @override
  void dispose() {
    _accountDisposed = true;
    super.dispose();
  }
}
