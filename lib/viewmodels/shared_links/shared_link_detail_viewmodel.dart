import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../models/markers/place_keywords.dart';
import '../../services/places/place_hours.dart';
import '../../services/places/place_reference.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../services/shared_links/link_preview_service.dart';
import '../../services/places/place_lookup_repository.dart';
import '../../models/places/place_photo.dart';
import '../../services/shared_links/shared_link_service.dart';
import '../../services/shared_links/shared_place_lookup_service.dart';
import '../../services/places/geocoding_service.dart';

typedef PlaceRating = ({double score, int? count});

/// 장소 하나를 내 지도에 저장하는 함수입니다. 저장에 성공하면 true입니다.
typedef PlaceSaver = Future<bool> Function(
    {required String title,
    required String address,
    required LatLng position,
    required String keyword});

class SharedLinkDetailViewModel extends ChangeNotifier {
  SharedLinkDetailViewModel(this.link,
      {Future<Map<String, dynamic>?> Function(String)? ratingLoader,
      SharedPlaceLookupService placeLookup = const SharedPlaceLookupService()})
      : _placeLookup = placeLookup,
        _ratingLoader = ratingLoader ??
            ((query) => PlaceLookupRepository.shared
                .lookup(query,
                    'id,photos,rating,userRatingCount,types,primaryTypeDisplayName'));
  final Future<Map<String, dynamic>?> Function(String) _ratingLoader;

  final SharedLinkModel link;
  final SharedPlaceLookupService _placeLookup;
  final GeocodingService _geocoding = const GeocodingService();
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  LinkPreviewData? preview;
  List<SharedLinkModel> places = const [];
  bool isLoadingPlaces = true;
  bool placeLoadFailed = false;
  bool isCheckingSavedMarkers = true;
  bool savedMarkerLookupFailed = false;
  bool isAdding = false;
  final Set<String> _savedPlaceKeys = {};

  /// 이 화면에서 방금 저장한 장소입니다.
  final Set<String> _savedHere = {};
  final Map<String, PlaceRating> _ratings = {};

  PlaceRating? ratingFor(SharedLinkModel place) => _ratings[placeKey(place)];

  String placeKey(SharedLinkModel place) =>
      place.id ?? '${place.url}|${place.placeTitle}|${place.placeAddress}';

  bool isSaved(SharedLinkModel place) =>
      _savedPlaceKeys.contains(placeKey(place));

  Future<void> load() async {
    try {
      preview = await const LinkPreviewService().load(link.url);
      _notify();
    } catch (_) {
      // 원본 미리보기가 없어도 저장된 장소 목록은 사용할 수 있습니다.
    }
  }

  Future<void> loadPlaces() async {
    isLoadingPlaces = true;
    placeLoadFailed = false;
    _notify();
    try {
      places = await SharedLinkService().loadSharedLinkPlaces(link.url);
    } catch (_) {
      placeLoadFailed = true;
      places = [link];
    } finally {
      isLoadingPlaces = false;
      _notify();
      await refreshSavedMarkers();
    }
  }

  final _photos = <String, List<PlacePhoto>>{};
  PlacePhoto? photoFor(SharedLinkModel place) => photosFor(place).firstOrNull;
  List<PlacePhoto> photosFor(SharedLinkModel place) =>
      _photos[placeKey(place)] ?? const [];

  final _typeLabels = <String, String>{};
  final _keywords = <String, String>{};
  final _infoDone = <String>{};
  final _infoRequests = <String, Future<void>>{};

  /// 화면에 보여 줄 장소 종류입니다. (예: 카페, 한식당)
  String? typeLabelFor(SharedLinkModel place) => _typeLabels[placeKey(place)];

  /// 저장할 때 쓰는 키워드입니다. 조회 전이면 null입니다.
  String? keywordFor(SharedLinkModel place) => _keywords[placeKey(place)];

  /// 사진·종류·별점 조회가 끝났는지(실패 포함) 알려 줍니다.
  bool isInfoDone(SharedLinkModel place) => _infoDone.contains(placeKey(place));

  final _ratingQueued = <String>{};
  final _ratingQueue = <SharedLinkModel>[];
  int _ratingActive = 0;

  // 실제로 화면에 보이는 카드만 요청하고 동시에 실행하는 검색은 두 개로 제한합니다.
  void requestRating(SharedLinkModel place) {
    if (_disposed ||
        _ratings.containsKey(placeKey(place)) ||
        !_ratingQueued.add(placeKey(place))) {
      return;
    }
    _ratingQueue.add(place);
    _drainRatings();
  }

  void cancelQueuedPreview(SharedLinkModel place) {
    final key = placeKey(place);
    final before = _ratingQueue.length;
    _ratingQueue.removeWhere((item) => placeKey(item) == key);
    if (_ratingQueue.length != before) _ratingQueued.remove(key);
  }

  void _drainRatings() {
    while (!_disposed && _ratingActive < 2 && _ratingQueue.isNotEmpty) {
      final place = _ratingQueue.removeAt(0);
      _ratingActive++;
      unawaited(_loadRating(place).whenComplete(() {
        _ratingActive--;
        _drainRatings();
      }));
    }
  }

  /// 같은 장소의 조회가 진행 중이면 그 요청을 함께 기다립니다.
  Future<void> _loadRating(SharedLinkModel place) =>
      _infoRequests[placeKey(place)] ??= _fetchInfo(place);

  Future<void> _fetchInfo(SharedLinkModel place) async {
    final title = place.placeTitle?.trim() ?? '';
    // 장소 ID 표기를 넘기면 검색 없이 바로 그 장소를 조회합니다.
    final address = place.storedAddress?.trim() ?? '';
    if (title.isEmpty || address.isEmpty) {
      _infoDone.add(placeKey(place));
      _notify();
      return;
    }
    try {
      final result = await _ratingLoader('$title $address');
      final score = (result?['rating'] as num?)?.toDouble();
      if (_disposed) return;
      final photos = PlaceLookupRepository.photos(result);
      if (photos.isNotEmpty) _photos[placeKey(place)] = photos;
      final label =
          (result?['primaryTypeDisplayName'] as Map?)?['text']?.toString();
      if (label != null && label.isNotEmpty) {
        _typeLabels[placeKey(place)] = label;
      }
      _keywords[placeKey(place)] = placeKeywordFromGoogle(
          ((result?['types'] as List?) ?? const []).whereType<String>(), label);
      if (score != null) {
        _ratings[placeKey(place)] = (
          score: score,
          count: (result?['userRatingCount'] as num?)?.toInt()
        );
      }
    } catch (_) {
      // 실패를 성공 캐시로 남기지 않고 저장할 때나 다음 진입에서 재시도합니다.
      _infoRequests.remove(placeKey(place));
    } finally {
      _infoDone.add(placeKey(place));
      _notify();
    }
  }

  final _hours = <String, String?>{};

  /// 미리보기를 열 때만 조회하는 오늘 영업 시간입니다. 정보가 없으면 null입니다.
  Future<String?> loadTodayHours(SharedLinkModel place) async {
    final key = placeKey(place);
    if (_hours.containsKey(key)) return _hours[key];
    final title = place.placeTitle?.trim() ?? '';
    final address = place.storedAddress?.trim() ?? '';
    if (title.isEmpty || address.isEmpty) return null;
    try {
      final result = await PlaceLookupRepository.shared.lookup(
          '$title $address', 'id,currentOpeningHours,regularOpeningHours');
      return _hours[key] = PlaceHours.todayLabel(result);
    } catch (_) {
      return null;
    }
  }

  /// 고른 장소를 차례로 한 번에 저장하고 저장한 개수를 돌려줍니다.
  /// 실패한 장소는 건너뛰고 나머지를 계속 저장해요.
  Future<int> savePlaces(
      List<SharedLinkModel> targets, PlaceSaver save) async {
    var count = 0;
    for (final place in targets) {
      try {
        if (await _savePlace(place, save)) {
          count++;
          markSaved(place);
        }
      } catch (error) {
        debugPrint('공유 장소 저장 실패: ${error.runtimeType}');
      }
    }
    return count;
  }

  Future<bool> _savePlace(SharedLinkModel place, PlaceSaver save) async {
    final title = place.placeTitle?.trim() ?? '';
    final address = place.placeAddress?.trim() ?? '';
    if (address.isEmpty) return false;
    final position = await resolvePosition(place);
    if (position == null) return false;
    // 키워드를 정하려면 장소 종류가 필요하므로, 아직이면 여기서 조회합니다.
    await _loadRating(place);
    // Google에서 받은 이름·주소 대신 장소 ID를 저장합니다.
    var placeId = PlaceReference.idOf(place.storedAddress);
    if (placeId == null && title.isNotEmpty) {
      placeId = await PlaceLookupRepository.shared.findId('$title $address');
    }
    final reference = placeId == null ? null : PlaceReference.place(placeId);
    return save(
        title: reference ?? (title.isEmpty ? address : title),
        address: reference ?? address,
        position: position,
        keyword: keywordFor(place) ?? '기타');
  }

  String _normalized(String? value) => (value ?? '').trim().toLowerCase();

  bool _matchesSavedMarker(Map<String, dynamic> marker, SharedLinkModel place) {
    // 비교용 저장 장소는 이름을 조회하지 않으므로 저장된 값끼리 비교합니다.
    final placeId = PlaceReference.idOf(place.storedAddress);
    if (placeId != null && placeId == PlaceReference.idOf(marker['address'])) {
      return true;
    }
    final title = _normalized(place.storedTitle);
    final titleMatches =
        title.isNotEmpty && title == _normalized(marker['title']?.toString());
    final lat = (marker['lat'] as num?)?.toDouble();
    final lng = (marker['lng'] as num?)?.toDouble();
    final coordinatesMatch = place.placeLatitude != null &&
        place.placeLongitude != null &&
        lat != null &&
        lng != null &&
        (place.placeLatitude! - lat).abs() < 0.00005 &&
        (place.placeLongitude! - lng).abs() < 0.00005;
    final address = _normalized(place.storedAddress);
    final addressMatches = address.isNotEmpty &&
        address == _normalized(marker['address']?.toString());
    return (titleMatches && (coordinatesMatch || addressMatches)) ||
        (coordinatesMatch && addressMatches);
  }

  bool _sameSpot(Map<String, dynamic> marker, SharedLinkModel place) {
    final lat = (marker['lat'] as num?)?.toDouble();
    final lng = (marker['lng'] as num?)?.toDouble();
    return lat != null &&
        lng != null &&
        place.placeLatitude != null &&
        place.placeLongitude != null &&
        (place.placeLatitude! - lat).abs() < 0.00005 &&
        (place.placeLongitude! - lng).abs() < 0.00005;
  }

  /// 이 장소로 저장해 둔 내 장소입니다. 찾지 못하면 null입니다.
  Future<Map<String, dynamic>?> findSavedMarker(SharedLinkModel place) async {
    final markers = await _placeLookup.loadSavedMarkers();
    return markers
            .where((marker) => _matchesSavedMarker(marker, place))
            .firstOrNull ??
        markers.where((marker) => _sameSpot(marker, place)).firstOrNull;
  }

  Future<void> refreshSavedMarkers() async {
    isCheckingSavedMarkers = true;
    _notify();
    try {
      final markers = await _placeLookup.loadSavedMarkers();
      _savedPlaceKeys
        ..clear()
        ..addAll(places
            .where(
              (place) =>
                  markers.any((marker) => _matchesSavedMarker(marker, place)) ||
                  // 방금 저장한 장소는 이름 표기가 달라 못 찾을 수 있어 위치로 확인해요.
                  (_savedHere.contains(placeKey(place)) &&
                      (place.placeLatitude == null ||
                          markers.any((marker) => _sameSpot(marker, place)))),
            )
            .map(placeKey));
      savedMarkerLookupFailed = false;
    } catch (error) {
      savedMarkerLookupFailed = true;
      debugPrint('저장된 장소 조회 실패: $error');
    } finally {
      isCheckingSavedMarkers = false;
      _notify();
    }
  }

  void setAdding(bool value) {
    isAdding = value;
    _notify();
  }

  void markSaved(SharedLinkModel place) {
    _savedPlaceKeys.add(placeKey(place));
    _savedHere.add(placeKey(place));
    _notify();
  }

  Future<LatLng?> resolvePosition(SharedLinkModel place) async {
    if (place.placeLatitude != null && place.placeLongitude != null) {
      return LatLng(place.placeLatitude!, place.placeLongitude!);
    }
    final address = place.placeAddress;
    if (address == null || address.isEmpty) return null;
    return _geocoding.findCoordinates(address);
  }
}
