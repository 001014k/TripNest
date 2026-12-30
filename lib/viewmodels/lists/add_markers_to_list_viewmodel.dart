import '../../services/places/place_reference.dart';
import '../../services/places/place_text_resolver.dart';
import '../../services/lists/list_bookmark_service.dart';
import '../../services/map/map_route_repository.dart';
import '../../services/lists/list_access_service.dart';
import '../../services/markers/marker_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, SupabaseClient;
import 'package:uuid/uuid.dart';
import '../../services/notifications/notification_service.dart';

class AddMarkersToListViewModel extends ChangeNotifier {
  AddMarkersToListViewModel(
      {SupabaseClient? client, Future<bool> Function(String)? canEdit})
      : _client = client,
        _canEdit = canEdit ?? ListAccessService(client: client).canEditPlaces;
  final SupabaseClient? _client;
  // 앱 시작 때 Provider로 만들어지므로, 서비스는 처음 쓸 때 준비합니다.
  late final ListBookmarkService _bookmarks =
      ListBookmarkService(client: _client);
  late final MarkerService _markerService = MarkerService(client: _client);
  late final NotificationService _notificationService =
      NotificationService(supabase: _client);
  String? get _currentUserId => _bookmarks.currentUserId;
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

  // 해당 리스트에 이미 추가된 마커인지 여부
  String keywordOf(Marker marker) => _markerKeywords[marker.markerId] ?? '';

  bool isMarkerInList(Marker marker, String listId) {
    if (!_markersInLists.containsKey(listId)) return false;
    return _markersInLists[listId]!.contains(marker.markerId.value);
  }

  Future<void> loadMarkers() async {
    final userId = _currentUserId;
    if (userId == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final data = await _markerService.fetchOwnMarkersForPicker(userId,
          isCancelled: () => _accountDisposed);
      if (_accountDisposed || _currentUserId != userId) return;
      _markerKeywords.clear();
      _stored
        ..clear()
        ..addAll({
          for (final row in data)
            row['id'].toString(): (
              title: PlaceTextResolver.stored(row, 'title') ?? '',
              address: PlaceTextResolver.stored(row, 'address') ?? ''
            )
        });

      final loadedMarkers = data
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
      // 원본 에러는 로그에만 남기고, 화면에는 안내 문구만 보여 줍니다.
      debugPrint('담을 장소 목록 조회 실패: $e');
      _error = '저장한 장소를 불러오지 못했어요. 다시 시도해 주세요.';
    }

    _isLoading = false;
    notifyListeners();
  }

  /// DB에 저장된 이름·주소입니다. 리스트에 담을 때 화면의 글자 대신 보냅니다.
  final _stored = <String, ({String title, String address})>{};
  String _storedTitle(Marker marker) =>
      _stored[marker.markerId.value]?.title ?? marker.infoWindow.title ?? '';
  String _storedAddress(Marker marker) =>
      _stored[marker.markerId.value]?.address ??
      marker.infoWindow.snippet ??
      '';

  /// 서버 함수(add_markers_to_list)가 한 번에 받는 최대 장소 수입니다.
  static const _batchLimit = 200;

  /// 고른 장소 여러 개를 한 번의 요청으로 리스트에 담습니다.
  /// 서버가 리스트 단위로 잠가서, 다른 사람이 동시에 담아도 순서(sort_order)가 겹치지 않아요.
  /// 편집 권한은 서버의 RLS가 확인하므로 따로 조회하지 않습니다.
  /// 서버에 아직 함수가 없으면(마이그레이션 적용 전) 한 곳씩 담는 방식으로 대신해요.
  Future<({int added, String? failure})> addMarkersToList(
      List<Marker> markers, String listId) async {
    final userId = _currentUserId;
    if (userId == null) return (added: 0, failure: '로그인이 필요해요.');
    final targets = markers.where((m) => !isMarkerInList(m, listId)).toList();
    var alreadyIn = markers.length - targets.length;
    if (targets.isEmpty) {
      return (added: 0, failure: '고른 장소는 이미 리스트에 있어요.');
    }
    final operations = [
      for (final m in targets) '$listId:${m.markerId.value}',
    ];
    if (operations.any(_adding.contains)) {
      return (added: 0, failure: '장소를 추가하고 있어요.');
    }
    _adding.addAll(operations);
    notifyListeners();

    var added = 0;
    String? failure;
    var useFallback = false;
    try {
      for (var start = 0; start < targets.length; start += _batchLimit) {
        if (_accountDisposed || _currentUserId != userId) {
          failure = '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
          break;
        }
        final chunk = targets.skip(start).take(_batchLimit).toList();
        final result = await _bookmarks.addMarkers(listId, [
          for (final m in chunk)
            {
              'marker_id': m.markerId.value,
              'lat': m.position.latitude,
              'lng': m.position.longitude,
              'title': _storedTitle(m),
              'snippet': _storedAddress(m),
              'keyword': _markerKeywords[m.markerId] ?? '',
            },
        ]);
        if (_accountDisposed || _currentUserId != userId) {
          failure = '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
          break;
        }
        final titles = {
          for (final m in chunk)
            m.markerId.value:
                PlaceReference.visible(_storedTitle(m), fallback: '장소'),
        };
        final inList = _markersInLists.putIfAbsent(listId, () => <String>{});
        for (final id in result.added) {
          inList.add(id);
          _added.putIfAbsent(listId, () => <String>{}).add(id);
          added++;
          // 알림은 기존처럼 장소마다 보냅니다. (서버 트리거가 변경을 기록해 둡니다)
          unawaited(_notificationService.notifyMarkerAddedToList(
            listId: listId,
            markerId: id,
            markerTitle: titles[id] ?? '장소',
          ));
        }
        // 다른 사람이 먼저 담은 장소도 이제 리스트에 있는 것으로 표시해요.
        inList.addAll(result.skipped);
        alreadyIn += result.skipped.length;
      }
      _error = null;
    } on PostgrestException catch (e) {
      debugPrint('리스트에 장소 여러 개 추가 실패: ${e.code} ${e.message}');
      if (e.code == 'PGRST202' && added == 0) {
        useFallback = true;
      } else {
        _error = '장소를 리스트에 담지 못했어요.';
        failure = e.code == '42501'
            ? '게스트는 보기만 할 수 있어요.'
            : '장소를 리스트에 담지 못했어요. 다시 시도해 주세요.';
      }
    } catch (e) {
      debugPrint('리스트에 장소 여러 개 추가 실패: $e');
      _error = '장소를 리스트에 담지 못했어요.';
      failure = '장소를 리스트에 담지 못했어요. 다시 시도해 주세요.';
    } finally {
      _adding.removeAll(operations);
      notifyListeners();
    }

    if (useFallback) return _addMarkersOneByOne(targets, listId);
    if (failure == null && alreadyIn > 0) {
      failure = '$alreadyIn개는 이미 리스트에 있어요.';
    }
    return (added: added, failure: failure);
  }

  /// 서버에 묶음 추가 함수가 아직 없을 때 쓰는 이전 방식입니다.
  /// 편집 권한은 처음 한 번만 확인하고, 고른 순서대로 하나씩 저장해요.
  Future<({int added, String? failure})> _addMarkersOneByOne(
      List<Marker> markers, String listId) async {
    try {
      if (!await _canEdit(listId)) {
        return (added: 0, failure: '게스트는 보기만 할 수 있어요.');
      }
    } catch (e) {
      debugPrint('리스트 편집 권한 확인 실패: $e');
      return (added: 0, failure: '장소를 리스트에 담지 못했어요. 다시 시도해 주세요.');
    }
    var added = 0;
    String? failure;
    for (final marker in markers) {
      if (_accountDisposed) break;
      final result =
          await addMarkerToList(marker, listId, permissionChecked: true);
      if (result.isEmpty) {
        added++;
      } else {
        failure ??= result;
      }
    }
    return (added: added, failure: failure);
  }

  Future<String> addMarkerToList(Marker marker, String listId,
      {bool permissionChecked = false}) async {
    final userId = _currentUserId;
    if (userId == null) return '로그인이 필요해요.';

    // UI 상태가 갱신되기 전의 연속 탭도 중복 추가로 이어지지 않게 막습니다.
    if (isMarkerInList(marker, listId)) {
      return '${marker.infoWindow.title ?? "이 장소"}는 이미 리스트에 있어요.';
    }

    final operation = '$listId:${marker.markerId.value}';
    if (!_adding.add(operation)) return '장소를 추가하고 있어요.';
    notifyListeners();
    try {
      if (!permissionChecked && !await _canEdit(listId)) {
        return '게스트는 보기만 할 수 있어요.';
      }
      if (_accountDisposed || _currentUserId != userId) {
        return '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
      }
      await _bookmarks.addMarker(
        listId: listId,
        markerId: marker.markerId.value,
        lat: marker.position.latitude,
        lng: marker.position.longitude,
        title: _storedTitle(marker),
        snippet: _storedAddress(marker),
        keyword: _markerKeywords[marker.markerId] ?? '',
      );

      unawaited(
        _notificationService.notifyMarkerAddedToList(
          listId: listId,
          markerId: marker.markerId.value,
          markerTitle:
              PlaceReference.visible(_storedTitle(marker), fallback: '장소'),
        ),
      );

      if (_accountDisposed || _currentUserId != userId) {
        return '로그인 상태가 바뀌었어요. 다시 시도해 주세요.';
      }
      _added.putIfAbsent(listId, () => <String>{}).add(marker.markerId.value);
      _markersInLists.putIfAbsent(listId, () => <String>{});
      _markersInLists[listId]!.add(marker.markerId.value);

      _error = null;
      notifyListeners();
      return '';
    } on PostgrestException catch (e) {
      debugPrint('리스트에 장소 추가 실패: ${e.message}');
      _error = '장소를 리스트에 담지 못했어요.';
      notifyListeners();
      return e.message.contains('Marker already exists')
          ? '${marker.infoWindow.title ?? "이 장소"}는 이미 리스트에 있어요.'
          : '장소를 리스트에 담지 못했어요. 다시 시도해 주세요.';
    } catch (e) {
      debugPrint('리스트에 장소 추가 실패: $e');
      _error = '장소를 리스트에 담지 못했어요.';
      notifyListeners();
      return '장소를 리스트에 담지 못했어요. 다시 시도해 주세요.';
    } finally {
      _adding.remove(operation);
      notifyListeners();
    }
  }

  Future<void> loadMarkersInList(String listId) async {
    final revision = (_listRevisions[listId] ?? 0) + 1;
    _listRevisions[listId] = revision;
    _added[listId] = {};
    final userId = _currentUserId;
    if (userId == null) return;

    try {
      final markerIds = await _bookmarks.fetchMarkerIdsInList(listId);

      if (_accountDisposed ||
          _listRevisions[listId] != revision ||
          _currentUserId != userId) {
        return;
      }
      _markersInLists[listId] = markerIds..addAll(_added[listId] ?? {});
      _error = null;
    } catch (e) {
      debugPrint('리스트에 담긴 장소 조회 실패: $e');
      _error = '리스트에 담긴 장소를 확인하지 못했어요.';
    }

    notifyListeners();
  }

  Future<void> updateMarkerOrders(
      String listId, List<Marker> orderedMarkers) async {
    await MapRouteRepository(_client, orderedMarkers, {})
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
