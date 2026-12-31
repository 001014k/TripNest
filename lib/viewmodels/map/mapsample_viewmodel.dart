import '../../services/places/place_reference.dart';
import '../../services/places/place_text_resolver.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import '../../services/map/map_marker_repository.dart';
import '../../services/map/map_route_repository.dart';
import '../../services/map/map_search_service.dart';
import '../../services/map/route_order.dart';
import '../../design/map_style.dart';
import 'dart:async';
import 'dart:io';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import '../../models/markers/place_keywords.dart';
import '../../services/lists/list_bookmark_service.dart';
import 'package:uuid/uuid.dart';
import 'package:location/location.dart' as location;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_cluster_manager/google_maps_cluster_manager.dart'
    as cluster_manager;
import '../../models/markers/marker_model.dart';
import '../../models/places/place_model.dart';
import '../../services/map/marker_icon_service.dart';
import '../../services/markers/marker_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MapSampleViewModel extends ChangeNotifier {
  final MarkerIconService _markerIconService = MarkerIconService();
  MapSampleViewModel(
      {MarkerService? markerService,
      MapSearchService? searchService,
      MapMarkerRepository? markerRepository,
      ListBookmarkService? bookmarkService})
      : _markerService = markerService ?? MarkerService(),
        _searchService = searchService ?? MapSearchService(),
        _markerRepository = markerRepository ?? MapMarkerRepository(null),
        _injectedBookmarks = bookmarkService;
  final ListBookmarkService? _injectedBookmarks;
  late final ListBookmarkService _bookmarks =
      _injectedBookmarks ?? ListBookmarkService();
  String? get _currentUserId => _markerService.currentUserId;
  final MarkerService _markerService;
  final MapSearchService _searchService;
  final MapMarkerRepository _markerRepository;
  int _searchRevision = 0;
  // 확대해도 가까운 장소는 계속 묶고, 확대 단계마다 군집 범위를 줄인다.
  static const List<double> clusterLevels = [
    1,
    4,
    7,
    9,
    11,
    13,
    14,
    15,
    16,
    17,
    18,
    20
  ];
  void Function(Marker)? onSearchMarkerTapped;
  void Function(List<Marker> searchMarkers)? onSearchCompleted;

  Marker? temporaryMarker; // 임시 마커 저장용

  // 리스트에 저장된 마커 목록을 저장할 필드 추가
  List<MarkerModel> currentMarkers = [];

  // (또는 getter만 구현)
  // List<MarkerModel> get currentMarkers => _markersFromSelectedList;

  Set<Marker> _clusteredMarkers = {};

  Set<Marker> get clusteredMarkers => _clusteredMarkers;

  Set<Marker> _filteredMarkers = {};

  Set<Marker> get filteredMarkers => _filteredMarkers;

  /// 클러스터 개수가 아닌 현재 필터에 포함된 실제 장소 수입니다.
  int get visibleOwnPlaceCount {
    final ownIds = _markers.map((marker) => marker.markerId).toSet();
    return (_routeMarkers ?? _filteredMarkers)
        .where((marker) => ownIds.contains(marker.markerId))
        .length;
  }

  int get visibleSharedPlaceCount =>
      (_routeMarkers ?? _filteredMarkers).length - visibleOwnPlaceCount;

  /// 지금 필터·레이어·리스트로 지도에 보이는 장소들입니다(묶음 표시와 무관).
  Iterable<Marker> get visiblePlaces => _routeMarkers ?? _filteredMarkers;

  bool isOwnPlace(String id) => _ownPlaceIds.contains(id);

  // 저장된 이름·주소입니다. 장소 ID 표기면 보여 줄 때 Google에서 받아 옵니다.
  final Map<String, ({String? title, String? address})> _placeRows = {};

  /// 이름이 바뀌면 목록 줄을 새로 그리도록 구분하는 값입니다.
  String placeTextKey(String id) => '$id|${_placeRows[id]}';

  /// 장소 이름과 주소입니다. 필요한 줄에서만 불러 요금이 늘지 않게 합니다.
  Future<PlaceText> placeText(Marker marker) {
    final row = _placeRows[marker.markerId.value];
    final title = row?.title ?? marker.infoWindow.title ?? '';
    final address = row?.address ?? '';
    if (!PlaceReference.isReference(title) &&
        !PlaceReference.isReference(address)) {
      return SynchronousFuture((name: title, address: address));
    }
    return PlaceTextResolver.shared.fill([
      {'title': title, 'address': address}
    ]).then((rows) => (
          name: rows.first['title']?.toString() ?? '',
          address: rows.first['address']?.toString() ?? '',
        ));
  }

  /// 장소마다 하나씩 만든 번호 핀입니다.
  Set<Marker>? _routeMarkers;

  /// 겹치는 번호를 합쳐 지도에 실제로 그리는 핀입니다.
  Set<Marker>? _routePins;
  String? _routeGroupKey;

  /// 번호가 여러 개 적힌 핀을 눌렀을 때 그 장소들을 순서대로 넘깁니다.
  void Function(List<Marker> places)? onRouteGroupTapped;
  int _routeRevision = 0;

  Set<Marker> get displayMarkers {
    final route = _routePins ?? _routeMarkers;
    if (route != null) return route;
    // 클러스터 계산이 끝나기 전에는 저장된 마커를 임시로 표시한다.
    return _clusteredMarkers.isEmpty
        ? _filteredMarkers
        : _clusteredMarkers.toSet();
  }

  // 리스트별로 순서가 있는 마커 저장
  List<Marker> _orderedMarkers = [];

  List<Marker> get orderedMarkers => _orderedMarkers;

  List<LatLng> _polygonPoints = [];

  List<LatLng> get polygonPoints => _polygonPoints;

  cluster_manager.ClusterManager<Place>? clusterManager;
  Timer? _clusterRefreshTimer;

  // list_bookmarks 테이블의 row id를 marker_id로 역참조하기 위한 매핑
  final Map<String, String> _listBookmarkRowIdByMarkerId = {};

  List<Place> _filteredPlaces = [];

  /// 장소 패널로 보고 있는 장소입니다. 큰 핀으로 따로 그리므로 묶음에서 뺍니다.
  String? _focusedPlaceId;
  List<Place> get _clusterPlaces => _focusedPlaceId == null
      ? _filteredPlaces
      : _filteredPlaces.where((place) => place.id != _focusedPlaceId).toList();

  void focusPlace(String? id) {
    if (_focusedPlaceId == id || _isDisposed) return;
    _focusedPlaceId = id;
    clusterManager?.setItems(_clusterPlaces);
    notifyListeners();
  }
  Set<Marker> _allMarkers = {}; // 모든 마커 저장

  final Map<String, Map<String, dynamic>> searchPlaceMetadata = {};
  List<Marker> _searchResults = [];

  List<Marker> get searchResults => _searchResults;

  /// 검색어를 보내고 결과를 기다리는 중입니다.
  bool get searching => _searching;
  bool _searching = false;

  /// 검색을 마쳤습니다. 결과가 없거나 실패했을 때 안내를 보여 줍니다.
  bool get searchDone => _searchDone;
  bool _searchDone = false;
  bool get searchFailed => _searchFailed;
  bool _searchFailed = false;

  /// 검색할 때의 지도 중심입니다.
  LatLng? get searchOrigin => _searchOrigin;
  LatLng? _searchOrigin;

  void _setSearchState(
      {bool searching = false, bool done = false, bool failed = false}) {
    _searching = searching;
    _searchDone = done;
    _searchFailed = failed;
  }

  final Set<String> _ownPlaceIds = {};
  final Map<String, Set<String>> _placeListIds = {};
  bool _sharedList(String id) => _userLists.any((list) =>
      list['id'] == id &&
      ((list['list_members'] as List? ?? [])
              .any((member) => member['user_id'] != _currentUserId) ||
          list['user_id'] != _currentUserId));
  bool isSharedPlace(String id) =>
      (_placeListIds[id] ?? {}).any(_sharedList) ||
      (_selectedListId != null && _sharedList(_selectedListId!));
  String? get selectedListName {
    for (final list in _userLists) {
      if (list['id'] == _selectedListId) return list['name']?.toString();
    }
    return null;
  }

  String? _selectedListId;

  String? get selectedListId => _selectedListId;

  void setSelectedListId(String? listId) {
    _selectedListId = listId;
    notifyListeners();
  }

  void Function(Marker)? onMarkerTappedCallback; // 마커 클릭 콜백
  File? _image;

  File? get image => _image;
  Marker? _selectedMarker; // 선택된 마커를 저장
  Marker? get selectedMarker => _selectedMarker; // 외부에서 접근용 getter
  final Map<MarkerId, String> _markerKeywords = {}; //마커의 키워드 저장
  String getKeywordByMarkerId(String markerId) {
    return _markerKeywords[MarkerId(markerId)] ?? '';
  }

  LatLng? _currentLocation;

  LatLng? get currentLocation => _currentLocation;

  LatLng get seoulCityHall => _seoulCityHall;

  String get mapStyle => tripNestMapStyle;
  double currentZoom = 15.0; // GoogleMap의 initialCameraPosition과 일치
  Set<String> activeKeywords = {}; //활성화 된 키워드 저장

  // ── 지도 레이어: 리스트별로 지도에 보일지 고릅니다 ──────────────
  /// 리스트에 담기지 않은 장소를 가리키는 레이어 id 입니다.
  static const unlistedLayerId = '__unlisted__';
  static const _hiddenLayersKey = 'map_hidden_layers';

  /// 같은 기기를 쓰는 다른 계정에 설정이 넘어가지 않도록 계정별로 저장합니다.
  static String _hiddenLayersKeyFor(String userId) =>
      '${_hiddenLayersKey}_$userId';
  final Set<String> _hiddenLayers = {};
  Set<String> get hiddenLayers => Set.unmodifiable(_hiddenLayers);
  bool get hasHiddenLayers => _hiddenLayers.isNotEmpty;

  bool _layerVisible(Marker marker) {
    if (_hiddenLayers.isEmpty) return true;
    final lists = _placeListIds[marker.markerId.value] ?? const <String>{};
    if (lists.isEmpty) return !_hiddenLayers.contains(unlistedLayerId);
    return lists.any((id) => !_hiddenLayers.contains(id));
  }

  /// 레이어와 키워드 필터를 함께 적용한 기본 표시 마커입니다.
  Set<Marker> _visibleBase() => _allMarkers.where((marker) {
        if (!_layerVisible(marker)) return false;
        if (activeKeywords.isEmpty) return true;
        final keyword = _markerKeywords[marker.markerId]?.toLowerCase() ?? '';
        return activeKeywords.contains(keyword);
      }).toSet();

  /// 레이어(리스트 id 또는 [unlistedLayerId])에 속한 장소 수입니다.
  int layerPlaceCount(String layerId) => _allMarkers.where((marker) {
        final lists = _placeListIds[marker.markerId.value] ?? const <String>{};
        return layerId == unlistedLayerId
            ? lists.isEmpty
            : lists.contains(layerId);
      }).length;

  Future<void> loadHiddenLayers() async {
    final userId = _currentUserId;
    _hiddenLayers.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      // 계정 구분 없이 저장하던 예전 값은 누구의 설정인지 알 수 없어 지웁니다.
      await prefs.remove(_hiddenLayersKey);
      if (userId == null || userId != _currentUserId) return;
      _hiddenLayers
          .addAll(prefs.getStringList(_hiddenLayersKeyFor(userId)) ?? const []);
    } catch (error) {
      debugPrint('지도 레이어 설정을 불러오지 못했어요: $error');
    }
  }

  Future<void> setHiddenLayers(Set<String> hidden) async {
    _hiddenLayers
      ..clear()
      ..addAll(hidden);
    await applyKeywords(activeKeywords);
    await _saveHiddenLayers();
  }

  Future<void> _saveHiddenLayers() async {
    final userId = _currentUserId;
    if (userId == null) return;
    final hidden = _hiddenLayers.toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_hiddenLayersKeyFor(userId), hidden);
    } catch (error) {
      debugPrint('지도 레이어 설정을 저장하지 못했어요: $error');
    }
  }

  /// 삭제됐거나 더는 볼 수 없는 리스트를 숨김 설정에서 뺍니다.
  void _pruneHiddenLayers() {
    final valid = {
      unlistedLayerId,
      for (final list in _userLists) list['id'].toString(),
    };
    if (_hiddenLayers.every(valid.contains)) return;
    _hiddenLayers.retainAll(valid);
    unawaited(_saveHiddenLayers());
    notifyListeners();
  }

  /// 방금 저장한 장소가 숨긴 레이어나 키워드 필터에 가려지지 않게 합니다.
  void _revealSavedPlace(Marker marker, String keyword, String? listId) {
    if (!_layerVisible(marker)) {
      _hiddenLayers.remove(listId ?? unlistedLayerId);
      unawaited(_saveHiddenLayers());
    }
    if (activeKeywords.isNotEmpty &&
        !activeKeywords.contains(keyword.toLowerCase())) {
      // 필터에서 고를 수 없는 키워드라면 필터를 풀어야 핀이 보여요.
      activeKeywords =
          keywords.contains(keyword) ? {...activeKeywords, keyword} : {};
    }
  }

  final location.Location _location = location.Location();
  late Set<Marker> _markers = {};
  GoogleMapController? controller;

  List<Marker> bookmarkedMarkers = [];
  final List<Map<String, dynamic>> _userLists = [];

  List<Map<String, dynamic>> get userLists => _userLists;
  static const LatLng _seoulCityHall = LatLng(37.5665, 126.9780);

  /// 지도에서 거를 수 있는 키워드입니다. 아이콘은 화면에서 `mapKeywordIcons`로 정합니다.
  List<String> get keywords => placeKeywords;

  bool _isDisposed = false;

  void clearSearchResults() {
    _searchRevision++;
    _setSearchState();
    searchPlaceMetadata.clear();
    _searchResults = [];
    temporaryMarker = null;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _listLoadRevision++;
    _routeRevision++;
    _searchRevision++;
    _isDisposed = true;
    _clusterRefreshTimer?.cancel();
    clusterManager = null;
    controller = null;
    super.dispose();
  }

  Future<void> fetchAllAccessibleMarkers() async {
    final markerModels = await _markerRepository.loadAccessible();
    if (_isDisposed) return;

    // ✅ 커스텀 아이콘 + 키워드 매핑까지 같이 처리
    final Map<MarkerId, Marker> uniqueMarkersMap = {};
    final Map<MarkerId, String> newKeywords = {};

    for (final model in markerModels) {
      // 좌표를 다시 받을 수 없게 된 장소는 지도에 놓지 않습니다.
      if (model.lat == 0 && model.lng == 0) continue;
      if (model.ownerId == _currentUserId) {
        _ownPlaceIds.add(model.id);
      } else {
        _ownPlaceIds.remove(model.id);
      }
      _placeListIds[model.id] = model.listIds;
      _placeRows[model.id] = (title: model.rawTitle, address: model.rawAddress);
      final String keyword = model.keyword;
      // 별칭(맛집·숙소 등)도 같은 핀 그림으로 맞춥니다.
      final markerImagePath = placeMarkerAsset(keyword);

      final markerIcon = await _markerIconService.createCustomMarkerImage(
          markerImagePath, 128, 128,
          saved: _ownPlaceIds.contains(model.id),
          shared: model.ownerId != null && model.ownerId != _currentUserId ||
              isSharedPlace(model.id));

      final markerId = MarkerId(model.id);
      final marker = Marker(
        markerId: markerId,
        position: LatLng(model.lat, model.lng),
        infoWindow: InfoWindow(title: model.title),
        icon: markerIcon, // ← 핵심
        onTap: () => onMarkerTapped(markerId),
      );

      uniqueMarkersMap[markerId] = marker;
      newKeywords[markerId] = keyword;
    }

    _allMarkers = uniqueMarkersMap.values.toSet();
    _markerKeywords.addAll(newKeywords); // 기존 키워드도 유지하면서 추가
    _filteredMarkers = _visibleBase();

    // 클러스터용 Place 업데이트
    _filteredPlaces = _filteredMarkers.map((marker) {
      return Place(
        id: marker.markerId.value,
        title: marker.infoWindow.title ?? '',
        snippet: marker.infoWindow.snippet ?? '',
        latLng: marker.position,
      );
    }).toList();

    clusterManager?.setItems(_clusterPlaces);
    notifyListeners();
  }

  Future<void> _forceClusterUpdate() async {
    if (_isDisposed || controller == null || clusterManager == null) return;

    debugPrint('Forcing cluster update...');

    int retry = 0;
    const maxRetry = 5;
    while (retry < maxRetry) {
      try {
        await controller!.getVisibleRegion(); // 채널이 준비되었는지 확인합니다.
        clusterManager!.updateMap();
        notifyListeners(); // 새 마커로 화면을 다시 구성하도록 UI에 알립니다.
        debugPrint('Force cluster update successful.');
        break;
      } catch (e) {
        retry++;
        debugPrint('Force cluster update failed, retry $retry/$maxRetry: $e');
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  // Map detach용 안전 메서드
  void detachMap() {
    _clusterRefreshTimer?.cancel();
    _clusterRefreshTimer = null;
    if (controller != null && clusterManager != null) {
      try {
        clusterManager!.setMapId(controller!.mapId); // null 대신 안전하게 mapId 사용
      } catch (e) {
        debugPrint('detachMap: setMapId failed: $e');
      }
    }

    _focusedPlaceId = null;
    clusterManager = null;
    controller = null;
  }

  void setMapController(GoogleMapController controller) {
    this.controller = controller;
  }

  void clearMarkers() {
    // 클러스터링 마커 초기화
    _clusteredMarkers.clear();

    // 필터링된 마커 초기화
    _filteredMarkers.clear();

    // 모든 마커 초기화
    _allMarkers.clear();

    // 검색 결과 초기화
    _searchResults.clear();

    // 클러스터용 Place 리스트 초기화
    _filteredPlaces.clear();

    // 순서가 있는 마커 초기화
    _orderedMarkers.clear();

    // 선택된 마커 초기화
    _selectedMarker = null;

    // 키워드 맵 초기화
    _markerKeywords.clear();

    // 북마크된 마커 초기화
    bookmarkedMarkers.clear();

    // 현재 위치는 유지할 수도 있고, 필요하면 초기화
    // _currentLocation = null;

    // 🔐 클러스터 매니저 dispose + null 처리
    clusterManager = null;

    // 필요하면 구글맵 컨트롤러도 null 처리 (대개는 안 함)
    // controller = null;

    notifyListeners();
  }

  void initializeMap(MarkerId? markerId) {
    if (markerId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        onMarkerTapped(markerId); // 해당 마커로 카메라 이동
      });
    }
  }

  Future<void> toggleKeyword(String keyword) async {
    final next = Set<String>.of(activeKeywords);
    if (!next.add(keyword)) next.remove(keyword);
    await applyKeywords(next);
  }

  Future<void> applyKeywords(Set<String> keywords) async {
    activeKeywords = Set<String>.of(keywords);
    // 레이어(리스트별 표시)와 키워드를 함께 적용하고 중복 마커를 없앱니다.
    final uniqueMarkerMap = <MarkerId, Marker>{
      for (final marker in _visibleBase()) marker.markerId: marker,
    };
    _filteredMarkers = uniqueMarkerMap.values.toSet();

    // 키워드에 맞게 클러스터링에 있는 마커 갯수 표현
    _filteredPlaces = _filteredMarkers.map((marker) {
      return Place(
        id: marker.markerId.value,
        title: marker.infoWindow.title ?? '',
        snippet: marker.infoWindow.snippet ?? '',
        latLng: marker.position,
      );
    }).toList();

    debugPrint("Active Keywords: $activeKeywords");
    debugPrint('Filtered Markers count: ${_filteredMarkers.length}');
    debugPrint(
        'Filtered Marker IDs: ${_filteredMarkers.map((m) => m.markerId.value).toSet().length}');

    debugPrint('Clustered Markers count: ${_clusteredMarkers.length}');
    debugPrint(
        'Clustered Marker IDs: ${_clusteredMarkers.map((m) => m.markerId.value).toSet().length}');

    clusterManager?.setItems(_clusterPlaces); // 키워드에 맞게 클러스터링에 있는 마커 갯수 표현
    notifyListeners(); // 상태 변경알림
  }

  void onItemTapped(int index) {
    // 구글 맵 화면으로 이동하는 경우 맵 초기화
    if (index == 0 && controller != null) {
      controller!.animateCamera(
        CameraUpdate.newLatLngZoom(_seoulCityHall, 15.0),
      );
    }
  }

  /// 이 위치에 저장해 둔 내 장소의 ID입니다. 없으면 null입니다.
  Future<String?> findSavedPlace(Marker place) async {
    final userId = _currentUserId;
    if (userId == null) throw StateError('로그인이 필요해요.');
    final rows = await _markerService.findOwnMarkersAt(
        userId, place.position.latitude, place.position.longitude);
    final title = (place.infoWindow.title ?? '').trim().toLowerCase();
    final placeId =
        searchPlaceMetadata[place.markerId.value]?['id']?.toString();
    for (final row in rows) {
      // 이름을 바꿔 저장했어도 Google 장소 ID가 같으면 같은 장소입니다.
      if (placeId != null &&
          [row['title_ref'], row['address_ref'], row['address']]
              .any((value) => PlaceReference.idOf(value) == placeId)) {
        return row['id'].toString();
      }
      // 저장된 값이 장소 ID 표기면 이름과 표기 가운데 하나만 같아도 같은 장소입니다.
      if ([row['title'], row['title_ref']].any((value) =>
          value != null && value.toString().trim().toLowerCase() == title)) {
        return row['id'].toString();
      }
    }
    return null;
  }

  Future<bool> addMarker({
    required String? title,
    required String? snippet,
    required LatLng position,
    required String keyword,
    required void Function(MarkerId) onTapCallback,
    String? listId,
    required String address,
  }) async {
    final uuid = const Uuid().v4(); // ✅ UUID 생성
    final markerId = MarkerId(uuid);

    final markerImagePath = placeMarkerAsset(keyword);
    final markerIcon = await _markerIconService
        .createCustomMarkerImage(markerImagePath, 128, 128, saved: true);

    final marker = Marker(
      markerId: markerId,
      position: position,
      infoWindow: const InfoWindow(title: '', snippet: ''),
      // ✅ 말풍선 숨기기
      icon: markerIcon,
      onTap: () => onTapCallback(markerId),
    );

    var saved = false;
    try {
      saved = await _markerService.createUserMarker(
        id: uuid,
        title: title,
        snippet: snippet,
        latitude: position.latitude,
        longitude: position.longitude,
        keyword: keyword,
        imagePath: markerImagePath,
        address: address,
        listId: listId,
      );
    } catch (error) {
      debugPrint('Supabase insert 실패: $error');
    }

    if (!saved) return false;
    _ownPlaceIds.add(markerId.value);
    if (_isDisposed) return true;
    _markers.add(marker);
    _allMarkers.add(marker);
    _markerKeywords[marker.markerId] = keyword;
    _placeListIds[markerId.value] = {if (listId != null) listId};
    _revealSavedPlace(marker, keyword, listId);
    _filteredMarkers = _visibleBase();

    _filteredPlaces = _filteredMarkers.map((marker) {
      return Place(
        id: marker.markerId.value, // ✅ UUID가 들어감
        title: marker.infoWindow.title ?? '',
        snippet: marker.infoWindow.snippet ?? '',
        latLng: marker.position,
      );
    }).toList();

    clusterManager?.setItems(_clusterPlaces);
    notifyListeners();
    return true;
  }

  Future<void> loadMarkers() async {
    final response = await _markerRepository.loadOwn();
    if (_isDisposed) return;

    _ownPlaceIds
      ..clear()
      ..addAll(response.map((row) => row['id'].toString()));
    _markers.clear();
    _allMarkers.clear();
    _clusteredMarkers.clear();
    final Map<MarkerId, Marker> uniqueMarkersMap = {};

    for (var data in response) {
      if (data['lat'] == null || data['lng'] == null) continue;
      _placeRows[data['id'].toString()] = (
        title: data['title']?.toString(),
        address: data['address']?.toString()
      );
      final String keyword = data['keyword'] ?? 'default';
      // 별칭(맛집·숙소 등)도 같은 핀 그림으로 맞춥니다.
      final markerImagePath = placeMarkerAsset(keyword);

      final markerIcon = await _markerIconService.createCustomMarkerImage(
          markerImagePath, 128, 128,
          saved: true, shared: isSharedPlace(data['id'].toString()));

      final lat = (data['lat'] as num).toDouble();
      final lng = (data['lng'] as num).toDouble();

      final markerId = MarkerId(data['id']);
      final marker = Marker(
        markerId: markerId,
        position: LatLng(lat, lng),
        infoWindow: InfoWindow(),
        icon: markerIcon,
        onTap: () {
          onMarkerTapped(markerId);
        },
      );

      uniqueMarkersMap[markerId] = marker;
      _markerKeywords[markerId] = keyword;
    }

    _markers = uniqueMarkersMap.values.toSet();
    _allMarkers = uniqueMarkersMap.values.toSet();
    _filteredMarkers = _visibleBase();

    _filteredPlaces = _filteredMarkers.map((marker) {
      return Place(
        id: marker.markerId.value,
        title: marker.infoWindow.title ?? '',
        snippet: marker.infoWindow.snippet ?? '',
        latLng: marker.position,
      );
    }).toList();

    clusterManager?.setItems(_clusterPlaces);
    clusterManager?.updateMap();
    notifyListeners();
  }

  Future<void> initializeMapMarkers(GoogleMapController controller) async {
    await loadHiddenLayers();
    await loadMarkers();
    try {
      await fetchAllAccessibleMarkers();
    } catch (error) {
      debugPrint('공유 마커 조회 실패: $error');
    }
    // 숨긴 리스트가 그사이 삭제됐는지 확인합니다. 지도 표시는 기다리지 않아요.
    if (_hiddenLayers.any((id) => id != unlistedLayerId)) {
      unawaited(getUserLists());
    }
    await applyMarkersToCluster(controller);
  }

  void _updateMarkers(Set<Marker> markers) {
    debugPrint('Updating clustered markers count: ${markers.length}');
    _clusteredMarkers = markers.toSet();
    notifyListeners();
  }

  void _clearRoutePins() {
    _routeRevision++;
    _routeMarkers = null;
    _routePins = null;
    _routeGroupKey = null;
  }

  void clearPolylines() {
    _clearRoutePins();
    _polygonPoints.clear();
    notifyListeners();
  }

  /// 여행 리스트로 좁혀진 지도 표시를 사용자의 전체 마커로 되돌립니다.
  /// 경로 데이터와 마커 데이터는 서로 독립적으로 유지합니다.
  void showAllMarkers() {
    setFilteredMarkers(_visibleBase().toList());
    clusterManager?.updateMap();
  }

  /// 장소 하나를 [from]번째에서 [to]번째로 옮깁니다.
  Future<void> reorderMarkers(int from, int to, String listId) {
    final next = List<Marker>.of(_orderedMarkers);
    next.insert(to, next.removeAt(from));
    return saveMarkerOrder(next, listId);
  }

  // 서버에 저장된 마지막 순서입니다. 저장에 실패하면 이 순서로 되돌립니다.
  List<Marker> _savedOrder = [];
  int _orderRevision = 0;
  Future<void> _orderQueue = Future<void>.value();

  /// 순서를 지도에 먼저 반영한 뒤 저장합니다. 연달아 바꾸면 마지막 순서만 저장해요.
  Future<void> saveMarkerOrder(List<Marker> next, String listId) async {
    final revision = ++_orderRevision;
    _orderedMarkers = next;
    _updatePolygonPoints();
    notifyListeners();
    final save = _orderQueue.then((_) async {
      if (revision != _orderRevision || _isDisposed) return;
      await MapRouteRepository(null, next, _listBookmarkRowIdByMarkerId)
          .updateMarkerOrdersForList(listId);
      if (_selectedListId == listId) _savedOrder = next;
    });
    _orderQueue = save.catchError((Object _) {});
    await startOrderedRoute();
    try {
      await save;
    } catch (_) {
      // 그사이 순서를 또 바꿨거나 다른 리스트로 옮겼으면 되돌리지 않습니다.
      if (revision != _orderRevision || _selectedListId != listId) return;
      _orderedMarkers = List<Marker>.of(_savedOrder);
      await startOrderedRoute();
      rethrow;
    }
  }

  void _updatePolygonPoints() {
    _polygonPoints = _orderedMarkers.map((m) => m.position).toList();
  }

  int _listLoadRevision = 0;
  Future<void> loadMarkersForList(String listId) async {
    final revision = ++_listLoadRevision;
    if (_currentUserId == null) return;

    final response = await _bookmarks.fetchListPlaces(listId);

    debugPrint('DB에서 불러온 마커 ID 및 순서:');
    for (final item in response) {
      debugPrint('ID: ${item['id']}, sort_order: ${item['sort_order']}');
    }

    if (revision != _listLoadRevision) return;
    final rowIds = <String, String>{};

    final markers = await Future.wait(response
        .where((doc) => doc['lat'] != null && doc['lng'] != null)
        .map((doc) async {
      final String rowId = doc['id']?.toString() ?? '';
      final String markerIdStr = doc['marker_id']?.toString() ?? '';
      if (rowId.isNotEmpty && markerIdStr.isNotEmpty) {
        rowIds[markerIdStr] = rowId;
      }
      final String keyword = doc['keyword']?.toString() ?? 'default';
      _markerKeywords[MarkerId(markerIdStr)] = keyword;
      // 별칭(맛집·숙소 등)도 같은 핀 그림으로 맞춥니다.
      final markerImagePath = placeMarkerAsset(keyword);

      final markerIcon = await _markerIconService.createCustomMarkerImage(
          markerImagePath, 128, 128,
          saved: _ownPlaceIds.contains(markerIdStr),
          shared: _sharedList(listId));

      return Marker(
        markerId: MarkerId(doc['marker_id']),
        position: LatLng(
            (doc['lat'] as num).toDouble(), (doc['lng'] as num).toDouble()),
        infoWindow: InfoWindow(
          title: doc['title'] ?? '제목 없음',
          snippet: doc['snippet'] ?? '설명 없음',
        ),
        icon: markerIcon,
        onTap: () => onMarkerTapped(MarkerId(doc['marker_id'])),
      );
    }).toList());

    debugPrint(
        'ViewModel _orderedMarkers ID 순서: ${markers.map((m) => m.markerId.value).toList()}');
    if (revision != _listLoadRevision) return;
    _listBookmarkRowIdByMarkerId
      ..clear()
      ..addAll(rowIds);
    _orderedMarkers = markers;
    _savedOrder = markers;
    setFilteredMarkers(markers);
    // 리스트를 보는 동안에는 늘 방문 순서대로 번호 핀과 선을 보여 줍니다.
    if (_selectedListId == listId) await startOrderedRoute();
  }

  Future<void> startOrderedRoute() async {
    final revision = ++_routeRevision;
    final markers = List<Marker>.of(_orderedMarkers);
    final numbered =
        await Future.wait(markers.asMap().entries.map((entry) async {
      final icon =
          await _markerIconService.createRouteMarker('${entry.key + 1}');
      return entry.value.copyWith(
        iconParam: icon,
        anchorParam: const Offset(.5, .5),
      );
    }));
    if (revision != _routeRevision || _isDisposed) return;
    _routeMarkers = numbered.toSet();
    _polygonPoints = markers.map((marker) => marker.position).toList();
    _routeGroupKey = null;
    await _groupRoutePins();
  }

  /// 지금 확대 정도에서 겹치는 번호 핀을 하나로 합칩니다.
  /// 확대하거나 축소해도 묶음이 그대로면 다시 그리지 않아요.
  Future<void> _groupRoutePins() async {
    final places = _routeMarkers?.toList();
    if (places == null) return;
    final groups = groupOverlappingPins(
        [for (final place in places) place.position], currentZoom);
    final key = groups.join('|');
    if (key == _routeGroupKey) return;
    _routeGroupKey = key;
    final revision = _routeRevision;
    final pins = await Future.wait(groups.map((group) async {
      final first = places[group.first];
      if (group.length == 1) return first;
      final members = [for (final index in group) places[index]];
      return Marker(
        markerId: MarkerId('route_group_${group.join('_')}'),
        position: first.position,
        anchor: const Offset(.5, .5),
        // 옆 핀과 살짝 닿아도 함께 적은 번호가 가려지지 않게 합니다.
        zIndexInt: 1,
        icon: await _markerIconService.createRouteMarker(
            routeNumbersLabel([for (final index in group) index + 1])),
        onTap: () => onRouteGroupTapped?.call(members),
      );
    }));
    if (revision != _routeRevision || key != _routeGroupKey || _isDisposed) {
      return;
    }
    _routePins = pins.toSet();
    notifyListeners();
  }

  Future<Marker> Function(cluster_manager.Cluster<Place>) get _markerBuilder =>
      (cluster) async {
        // ===== 2개 이상 → 클러스터 마커 =====
        if (cluster.isMultiple) {
          return Marker(
            markerId: MarkerId(cluster.getId()),
            position: cluster.location,
            icon: await _markerIconService.createClusterMarker(
              cluster.count >= 10 ? 46 : 40,
              cluster.count.toString(),
            ),
            onTap: () async {
              if (controller != null) {
                final currentZoom = await controller!.getZoomLevel();
                double nextZoom = currentZoom + 2;
                if (nextZoom > 21) nextZoom = 21;

                await controller!.animateCamera(
                  CameraUpdate.newLatLngZoom(cluster.location, nextZoom),
                );

                await Future.delayed(const Duration(milliseconds: 300));
                await _forceClusterUpdate();
              }
            },
          );
        }

        // ===== 단일 마커 → 원래 커스텀 마커 사용 =====
        final place = cluster.items.first;
        final markerId = MarkerId(place.id);

        // 이미 만들어둔 커스텀 마커를 재사용
        Marker? original = _filteredMarkers
            .cast<Marker?>()
            .firstWhere((m) => m?.markerId == markerId, orElse: () => null);

        original ??= _allMarkers
            .cast<Marker?>()
            .firstWhere((m) => m?.markerId == markerId, orElse: () => null);

        if (original != null) {
          // 기존 커스텀 아이콘 + onTap 유지
          return original.copyWith(
            onTapParam: () => onMarkerTapped(markerId),
          );
        }

        // 혹시 없을 경우 대비 (fallback)
        final keyword = _markerKeywords[markerId] ?? 'default';
        final markerImagePath = placeMarkerAsset(keyword);
        final icon = await createCustomMarkerImage(markerImagePath, 128, 128);

        return Marker(
          markerId: markerId,
          position: place.latLng,
          icon: icon,
          infoWindow: InfoWindow(title: place.title, snippet: place.snippet),
          onTap: () => onMarkerTapped(markerId),
        );
      };

  void onSinglePlaceTap(Place place) {
    // 여기서 place에 대한 상세 처리 구현
    debugPrint('단일 마커 클릭됨: ${place.title}');
    // 예: _selectedPlace = place; notifyListeners(); 등
  }

  Future<void> applyMarkersToCluster(GoogleMapController? controller) async {
    if (_isDisposed || controller == null) return;

    debugPrint(
        'applyMarkersToCluster called with ${_filteredPlaces.length} places');

    // iOS에서 네이티브 채널 안정화를 위한 딜레이
    if (Platform.isIOS) await Future.delayed(const Duration(milliseconds: 400));

    // ClusterManager 초기화
    if (clusterManager == null) {
      clusterManager = cluster_manager.ClusterManager<Place>(
        _clusterPlaces,
        _updateMarkers,
        markerBuilder: _markerBuilder,
        levels: clusterLevels,
        clusterAlgorithm: cluster_manager.ClusterAlgorithm.MAX_DIST,
        extraPercent: 0.2,
      );

      try {
        clusterManager!.setMapId(controller.mapId);
      } catch (e) {
        debugPrint('setMapId failed: $e');
        return; // 채널 연결 실패 시 종료
      }
    } else {
      clusterManager!.setItems(_clusterPlaces);
    }

    // updateMap 안전 실행 (채널 준비 확인 + 재시도)
    int retry = 0;
    const maxRetry = 5;
    while (retry < maxRetry) {
      try {
        await controller.getVisibleRegion(); // 채널 연결 확인
        clusterManager!.updateMap(); // updateMap은 void
        break; // 성공하면 루프 종료
      } catch (e) {
        retry++;
        debugPrint('getVisibleRegion not ready, retry $retry/$maxRetry: $e');
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  void setTemporaryMarker(Marker marker) {
    temporaryMarker = marker;
    notifyListeners();
  }

  void clearTemporaryMarker() {
    temporaryMarker = null;
    notifyListeners();
  }

  void onCameraMove(CameraPosition position) {
    currentZoom = position.zoom;
    _currentCameraPosition = position;
    clusterManager?.onCameraMove(position);
    // 카메라 이동 중에도 갱신하되 매 프레임마다 지도 채널을 호출하지 않는다.
    _clusterRefreshTimer ??= Timer(const Duration(milliseconds: 150), () {
      _clusterRefreshTimer = null;
      if (_isDisposed) return;
      clusterManager?.updateMap();
      unawaited(_groupRoutePins());
    });
  }

  void onCameraIdle() {
    _clusterRefreshTimer?.cancel();
    _clusterRefreshTimer = null;
    clusterManager?.updateMap();
    unawaited(_groupRoutePins());
  }

  Future<BitmapDescriptor> createCustomMarkerImage(
      String imagePath, int width, int height) async {
    return _markerIconService.createCustomMarkerImage(
      imagePath,
      width,
      height,
    );
  }

  void getLocation() async {
    final hasPermission = await _location.hasPermission();
    if (hasPermission == location.PermissionStatus.denied) {
      final requested = await _location.requestPermission();
      if (requested != location.PermissionStatus.granted) {
        // 권한이 없을 때 처리
        return;
      }
    }
    final locationData = await _location.getLocation();
    _currentLocation = LatLng(locationData.latitude, locationData.longitude);
    notifyListeners();

    // 위치 변경 스트림 구독
    _location.onLocationChanged.listen((location.LocationData newLocationData) {
      _currentLocation = LatLng(
        newLocationData.latitude,
        newLocationData.longitude,
      );
      notifyListeners();
    });
  }

  // 리스트에 있는 마커를 필터링하여 지도에 표시
  void setFilteredMarkers(List<Marker> markers) {
    _clearRoutePins();
    _filteredMarkers = markers.toSet();

    _filteredPlaces = markers.map((marker) {
      return Place(
        latLng: marker.position,
        title: marker.infoWindow.title ?? '',
        snippet: marker.infoWindow.snippet ?? '',
        id: marker.markerId.value,
      );
    }).toList();

    // 클러스터 매니저에 새 데이터 세팅
    if (clusterManager != null) {
      clusterManager!.setItems(_clusterPlaces);
      clusterManager!.updateMap();
    }

    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> getUserLists() async {
    final userId = _currentUserId;
    final List<Map<String, dynamic>> lists;
    try {
      lists = await _markerRepository.getUserLists();
    } catch (error) {
      // 조회 실패를 '리스트 없음'으로 보면 숨김 설정까지 지워지므로 그대로 둡니다.
      debugPrint('리스트 조회 실패: $error');
      return [];
    }
    if (_isDisposed || userId != _currentUserId) return lists;
    _userLists
      ..clear()
      ..addAll(lists);
    if (userId != null) _pruneHiddenLayers();
    return lists;
  }

  Future<void> checkLocationPermissionAndFetch() async {
    debugPrint('📍 checkLocationPermissionAndFetch 호출됨');
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('❌ 위치 권한이 거부되었습니다.');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('❌ 위치 권한이 영구적으로 거부되었습니다.');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (_isDisposed) return;

      _currentLocation = LatLng(position.latitude, position.longitude);
      debugPrint('✅ 현재 위치: $_currentLocation');

      if (controller != null) {
        moveToCurrentLocation();
      } else {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (!_isDisposed && controller != null && _currentLocation != null) {
            moveToCurrentLocation();
          }
        });
      }

      notifyListeners();
    } on TimeoutException {
      debugPrint('⚠️ 현재 위치 조회 시간이 초과되었습니다. 지도 화면에서 다시 시도합니다.');
    } catch (error) {
      debugPrint('⚠️ 현재 위치를 불러오지 못했습니다: $error');
    }
  }

  void moveToCurrentLocation() async {
    if (controller != null && _currentLocation != null) {
      LatLng currentLatLng = LatLng(
        _currentLocation!.latitude,
        _currentLocation!.longitude,
      );

      await controller!.animateCamera(
        CameraUpdate.newLatLngZoom(currentLatLng, 18.0),
      );
    }
  }

  Marker? getMarkerById(MarkerId markerId) {
    try {
      return _markers.firstWhere((m) => m.markerId == markerId);
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, String>> fetchMarkerDetail(String markerId) async {
    final userId = _currentUserId;
    if (userId == null) {
      return {
        'title': '제목 없음',
        'address': '주소 없음',
        'keyword': '키워드 없음',
      };
    }

    try {
      final data = await _markerService.loadMarkerWithOwner(markerId);

      return {
        'is_owner': data?['user_id'] == userId ? 'true' : 'false',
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

  void deleteMarker(Marker marker) {
    _markers.removeWhere((m) => m.markerId == marker.markerId);
    notifyListeners();
  }

  void updateSearchResults(String query) {
    _searchRevision++;
    _setSearchState();
    searchPlaceMetadata.clear();
    query = query.trim();

    if (query.isEmpty) {
      _searchResults.clear();
      temporaryMarker = null; // 🔹 임시 마커 제거
      debugPrint("ℹ️ 검색어 비움 → 임시 마커 제거 및 검색 결과 초기화");
    } else {
      final filteredMarkers = _markers.where((marker) {
        final title = marker.infoWindow.title?.toLowerCase() ?? '';
        return title.contains(query.toLowerCase());
      }).toList();

      final uniqueResults = {
        for (var marker in filteredMarkers) marker.markerId: marker
      }.values.toList();

      _searchResults = uniqueResults;
    }

    notifyListeners();
  }

  // 실시간 지도 중심 위치 저장용 변수 추가
  CameraPosition _currentCameraPosition = const CameraPosition(
    target: LatLng(37.5665, 126.9780), // 초기값: 서울 (fallback)
    zoom: 15,
  );

  CameraPosition get currentCameraPosition => _currentCameraPosition;

  Future<void> onSearchSubmitted(String query) async {
    final revision = ++_searchRevision;
    searchPlaceMetadata.clear();
    query = query.trim();
    if (query.isEmpty) {
      _setSearchState();
      _searchResults = [];
      temporaryMarker = null;
      notifyListeners();
      return;
    }

    final originalQuery = query;

    // 기존 사용자 마커 필터링
    final filteredMarkers = _markers.where((m) {
      final title = m.infoWindow.title?.toLowerCase() ?? '';
      return title.contains(originalQuery.toLowerCase());
    }).toList();

    _searchResults =
        {for (var m in filteredMarkers) m.markerId: m}.values.toList();
    _setSearchState(searching: true);
    notifyListeners();

    try {
      // Places API 호출
      double centerLat = _currentCameraPosition.target.latitude;
      double centerLng = _currentCameraPosition.target.longitude;

      if (centerLat == 37.5665 &&
          centerLng == 126.9780 &&
          _currentLocation != null) {
        centerLat = _currentLocation!.latitude;
        centerLng = _currentLocation!.longitude;
      }

      _searchOrigin = LatLng(centerLat, centerLng);
      final places =
          await _searchService.search(originalQuery, centerLat, centerLng);
      if (_isDisposed || revision != _searchRevision) return;
      if (places.isNotEmpty) {
        final searchPin = await _markerIconService.createSearchMarker();
        if (_isDisposed || revision != _searchRevision) return;
        final newSearchMarkers = <Marker>[];
        int addedCount = 0;

        for (var place in places) {
          if (addedCount >= 10) break;

          final lat = (place['location']?['latitude'] as num?)?.toDouble();
          final lng = (place['location']?['longitude'] as num?)?.toDouble();
          if (lat == null || lng == null) continue;

          final latLng = LatLng(lat, lng);
          final placeId = place['id'] ?? 'result_$addedCount';
          searchPlaceMetadata['search_$placeId'] =
              Map<String, dynamic>.from(place);

          final marker = Marker(
            markerId: MarkerId('search_$placeId'),
            position: latLng,
            infoWindow: InfoWindow(
              title: place['displayName']?['text'] ?? originalQuery,
              snippet: place['formattedAddress'] ?? '',
            ),
            icon: searchPin,
            anchor: const Offset(.5, 44 / 48),
            onTap: () => onMarkerTapped(MarkerId('search_$placeId')),
          );

          newSearchMarkers.add(marker);
          addedCount++;
        }

        _searchResults = [..._searchResults, ...newSearchMarkers];

        _setSearchState(done: true);
        // 검색 완료 신호 보내기 (카메라 이동용)
        onSearchCompleted?.call(_searchResults);

        notifyListeners();
        return;
      }
    } catch (e) {
      if (_isDisposed || revision != _searchRevision) return;
      debugPrint("Places 검색 오류: $e");
      _setSearchState(done: true, failed: true);
      notifyListeners();
      return;
    }
    _setSearchState(done: true);

    notifyListeners();
  }

  Future<void> onMarkerTapped(MarkerId markerId) async {
    // 1. 검색 결과에 없으면 기존 사용자 마커에서 확인
    Marker? marker = _searchResults.firstWhereOrNull(
      (m) => m.markerId == markerId,
    );

    // 1. 검색 결과 마커인지 확인
    marker ??= _allMarkers.cast<Marker>().firstWhereOrNull(
          (m) => m.markerId == markerId,
        );
    // 리스트에만 담긴 장소일 수도 있습니다.
    marker ??=
        _orderedMarkers.firstWhereOrNull((m) => m.markerId == markerId);

    if (marker == null) {
      debugPrint("클릭된 마커를 찾을 수 없음: ${markerId.value}");
      return;
    }

    // 카메라는 장소 패널 높이를 아는 지도 화면에서 옮깁니다.
    _selectedMarker = marker;
    notifyListeners();

    if (marker.markerId.value.startsWith('search_')) {
      debugPrint("검색 마커 클릭됨: ${markerId.value} -> 생성 화면 이동");

      onSearchMarkerTapped?.call(marker);
    } else {
      onMarkerTappedCallback?.call(marker);
    }
  }
}
