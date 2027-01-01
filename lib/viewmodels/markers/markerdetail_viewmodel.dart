import '../../models/places/place_photo.dart';
import 'dart:async';
import '../../services/places/place_reference.dart';
import '../../services/places/place_tags.dart';
import '../../services/places/place_lookup_repository.dart';
import '../../services/places/place_hours.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/infrastructure/external_link_service.dart';
import '../../services/markers/marker_service.dart';
import '../../services/places/places_service.dart';

class MarkerDetailViewModel extends ChangeNotifier {
  final MarkerService _markerService;
  final PlacesService _placesService;
  // 앞 화면에서 방금 받은 정보입니다. 한 번 쓰고 비웁니다.
  Map<String, dynamic>? _handedDetails;
  final ExternalLinkService _links = const ExternalLinkService();

  final Marker _marker;
  String? _title;
  String? _keyword;
  String? _address;
  String? _memo;
  String? _ownerId;
  String? _businessHours;
  bool? _isOpen;
  double? _rating;
  int? _reviewCount;
  String? _distance;
  String? _walkTime;
  String? _phone;
  List<String> _weeklyHours = [];
  String? placeDetailsError;
  bool isLoadingPlaceDetails = false;
  String? _googleMapsUri;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> retryPlaceDetails() =>
      _fetchGooglePlaceDetails(_address ?? '', title);

  // 생성자 추가
  MarkerDetailViewModel(this._marker,
      {MarkerService? markerService,
      PlacesService? placesService,
      Map<String, dynamic>? details})
      : _markerService = markerService ?? MarkerService(),
        _placesService = placesService ?? PlacesService(),
        _handedDetails = details;

  Marker get marker => _marker;

  String get title => _title ?? _marker.infoWindow.title ?? '제목 없음';

  List<Map<String, String>> savedLists = [];
  List<String> get tags => PlaceTags.of(_memo);
  String get region {
    final parts = (_address ?? '').split(RegExp(r'\s+'));
    return parts.take(2).join(' ');
  }

  String? get keyword => _keyword;

  String? get address => _address;

  String? get memo {
    // 태그 줄은 태그 칸에 따로 보여 주므로 설명에서는 뺍니다.
    final text = PlaceTags.withoutTagLine(_memo ?? '');
    // 검색 결과의 주소가 마커 설명에 저장되어 있을 수 있습니다.
    // 실제 메모는 유지하되 주소를 설명으로 반복 표시하지 않습니다.
    return text.isEmpty || _isAddress(text) ? null : text;
  }

  bool _isAddress(String text) {
    String normalized(String value) =>
        value.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    return _address != null && normalized(text) == normalized(_address!);
  }

  /// 내가 저장한 장소만 설명과 태그를 고칠 수 있습니다.
  bool get canEditMemo =>
      _ownerId != null && _ownerId == _markerService.currentUserId;

  /// 고칠 설명과 태그를 저장된 원본에서 다시 읽습니다.
  /// Google 장소 ID나 주소가 들어 있으면 사용자가 쓴 글이 아니므로 빈칸으로 시작합니다.
  Future<({String memo, List<String> tags})> loadEditableMemo() async {
    final raw = await _markerService.loadOwnMemo(
        _requireUser(), _marker.markerId.value);
    final memo = PlaceTags.withoutTagLine(raw);
    return (
      memo: PlaceReference.isReference(memo) || _isAddress(memo) ? '' : memo,
      tags: PlaceTags.ofTagLine(raw),
    );
  }

  Future<void> saveMemo(String memo, List<String> tags) async {
    final text = PlaceTags.join(memo, tags);
    final saved = await _markerService.updateOwnMemo(
        _requireUser(), _marker.markerId.value, text);
    if (!saved) throw StateError('장소를 수정하지 못했어요.');
    _memo = text;
    notifyListeners();
  }

  String _requireUser() =>
      _markerService.currentUserId ?? (throw StateError('로그인이 필요해요.'));

  String? get businessHours => _businessHours;

  bool? get isOpen => _isOpen;

  double? get rating => _rating;

  int? get reviewCount => _reviewCount;

  String? get distance => _distance;

  String? get walkTime => _walkTime;

  String? get phone => _phone;

  List<String> get weeklyHours => _weeklyHours;

  bool isLoadingImages = false;
  bool isBookmarked = false;
  List<Marker> bookmarkedMarkers = [];
  List<String> imageUrls = [];
  Completer<List<PlacePhoto>> _photoResult = Completer<List<PlacePhoto>>();
  int photoRevision = 0;

  // 리뷰 플랫폼 리스트 반환 (길찾기와 분리)
  List<Map<String, String>> get reviewLinks {
    // 지도 핀에는 이름을 싣지 않으므로 불러온 값을 먼저 씁니다.
    final title = _title ?? _marker.infoWindow.title ?? '';
    final address = _address ?? _marker.infoWindow.snippet ?? '';

    // 검색어 조합 (이름 + 주소)
    final searchQuery = title.isNotEmpty && address.isNotEmpty
        ? '$title $address'
        : title; // 주소가 없으면 title만 사용

    final encoded = Uri.encodeComponent(searchQuery);

    return [
      {
        'platform': '네이버',
        'url':
            'https://search.naver.com/search.naver?query=$encoded&where=pcmap&sm=tab_hty'
      },
      {
        'platform': '구글',
        // "장소이름 리뷰"로 검색합니다.
        'url': 'https://www.google.com/search?q=$encoded+리뷰',
      },
      {
        'platform': '인스타그램',
        'url':
            'https://www.instagram.com/explore/tags/${Uri.encodeComponent(title.replaceAll(" ", ""))}/',
      },
    ];
  }

  Future<List<PlacePhoto>> fetchPhotos(String address, String? title) =>
      _photoResult.future;

  // 서파베이스에 저장된 데이터 불러옴 + Google Places API로 실시간 정보 보강
  Future<void> fetchUserMarkerDetail(String markerId) async {
    _title = _marker.infoWindow.title;
    try {
      final data = await _markerService.loadMarkerDetail(markerId);
      if (data != null) {
        _title = data['title'] as String? ?? _title;
        _address = data['address'] as String?;
        _keyword = data['keyword'] as String?;
        _memo = data['snippet'] as String?;
        _ownerId = data['user_id']?.toString();
      }
    } catch (error) {
      debugPrint('저장된 장소 정보 조회 실패');
    }
    notifyListeners();
    // 장소 정보, 소속 리스트, 현재 위치(거리)는 서로 관계가 없어 동시에 불러옵니다.
    // 각자 끝나는 대로 화면에 반영돼요.
    await Future.wait([
      _fetchGooglePlaceDetails(_address ?? '', title),
      _loadSavedLists(markerId),
      _calculateDistanceAndWalkTime().then((_) => notifyListeners()),
    ]);
  }

  Future<void> _loadSavedLists(String markerId) async {
    try {
      savedLists = await _markerService.fetchListsContaining(markerId);
      notifyListeners();
    } catch (error) {
      debugPrint('소속 리스트를 불러오지 못했어요: $error');
    }
  }

// Google Places API 호출 (Text Search → Place Details)
  Future<void> _fetchGooglePlaceDetails(String address, String? title) async {
    final query = [title, address]
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty && s != '제목 없음')
        .join(' ');
    if (query.isEmpty) {
      if (!_photoResult.isCompleted) _photoResult.complete([]);
      placeDetailsError = '장소 이름이 없어 정보를 찾을 수 없어요.';
      notifyListeners();
      return;
    }
    if (isLoadingPlaceDetails) return;
    if (_photoResult.isCompleted) {
      _photoResult = Completer<List<PlacePhoto>>();
      photoRevision++;
    }
    isLoadingPlaceDetails = true;
    placeDetailsError = null;
    notifyListeners();
    try {
      final handed = _handedDetails;
      _handedDetails = null;
      final details =
          handed ?? await _placesService.searchPlaceDetails(query);
      if (!_photoResult.isCompleted) {
        _photoResult.complete(PlaceLookupRepository.photos(details));
      }
      if (details == null) {
        placeDetailsError = '일치하는 장소를 찾지 못했어요.';
        return;
      }
      final current = details['currentOpeningHours'] as Map<String, dynamic>?;
      final regular = details['regularOpeningHours'] as Map<String, dynamic>?;
      final today = DateTime.now().weekday % 7;
      _businessHours = PlaceHours.forDay(current ?? regular, today);
      if (_businessHours == '영업시간 정보 없음' && regular != null) {
        _businessHours = PlaceHours.forDay(regular, today);
      }
      _weeklyHours = PlaceHours.weekly(regular ?? current);
      _isOpen = (current ?? regular)?['openNow'] as bool?;
      _rating = (details['rating'] as num?)?.toDouble();
      _reviewCount = (details['userRatingCount'] as num?)?.toInt();
      _googleMapsUri = details['googleMapsUri'] as String?;
      _address ??= details['formattedAddress'] as String?;
      _phone = details['internationalPhoneNumber'] as String? ??
          details['nationalPhoneNumber'] as String?;
    } on PlacesLookupException catch (error) {
      placeDetailsError = error.statusCode == 403
          ? '장소 API 접근이 거부됐어요. API 설정을 확인해 주세요.'
          : '장소 정보를 불러오지 못했어요. 다시 시도해 주세요.';
    } catch (_) {
      placeDetailsError = '장소 정보를 불러오지 못했어요. 다시 시도해 주세요.';
    } finally {
      if (!_photoResult.isCompleted) _photoResult.complete([]);
      isLoadingPlaceDetails = false;
      notifyListeners();
    }
  }

  Future<void> deleteMarker() async {
    await _markerService.deleteUserMarker(_marker.markerId.value);
  }

  // 현재 위치 기반 거리 + 도보 시간 계산
  Future<void> _calculateDistanceAndWalkTime() async {
    if (_marker.position.latitude == 0 && _marker.position.longitude == 0) {
      _distance = '–';
      _walkTime = null;
      return;
    }

    try {
      // 위치 권한 및 서비스 확인
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _distance = '위치 서비스 OFF';
        _walkTime = null;
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _distance = '위치 권한 필요';
          _walkTime = null;
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        _distance = '위치 권한 영구 거부';
        _walkTime = null;
        return;
      }

      // 현재 위치 가져오기
      Position currentPosition = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );

      // 거리 계산 (미터 → km)
      double distanceInMeters = Geolocator.distanceBetween(
        currentPosition.latitude,
        currentPosition.longitude,
        _marker.position.latitude,
        _marker.position.longitude,
      );

      double distanceInKm = distanceInMeters / 1000;

      _distance = distanceInKm < 1
          ? '${distanceInMeters.toStringAsFixed(0)} m'
          : '${distanceInKm.toStringAsFixed(1)} km';

      // 도보 시간 계산 (평균 도보 속도 4.5 km/h ≈ 1.25 m/s)
      double walkSpeedMps = 1.25; // 초당 1.25m
      int walkMinutes = (distanceInMeters / walkSpeedMps / 60).round();

      _walkTime = walkMinutes < 60
          ? '도보 $walkMinutes분'
          : '도보 ${(walkMinutes / 60).toStringAsFixed(1)}시간';
    } catch (e) {
      debugPrint('거리 계산 오류: $e');
      _distance = '–';
      _walkTime = null;
    }
  }

  // 클래스 하단에 추가 (openReviewPage 메서드)
  Future<String?> openGoogleReview() async {
    final title = _title ?? _marker.infoWindow.title ?? '';
    final address = _address ?? _marker.infoWindow.snippet ?? '';

    final searchQuery =
        title.isNotEmpty && address.isNotEmpty ? '$title $address' : title;

    final encoded = Uri.encodeComponent(searchQuery);
    final googleReviewUrl = 'https://www.google.com/search?q=$encoded+리뷰';

    final uri = Uri.parse(_googleMapsUri ?? googleReviewUrl);

    if (await _links.canOpen(uri)) {
      await _links.open(uri);
    } else {
      return '링크를 열 수 없어요';
    }
    return null;
  }

// ==================== 길찾기 메서드 개선 버전 ====================

// Google Maps (웹 URL이므로 기존 코드 유지 + 에러 처리 강화)
  /// 길찾기 출발지로 쓸 현재 위치입니다.
  /// 위치 서비스가 꺼져 있거나 권한이 없으면, 앱을 열지 못한 이유를 [error]로 알려 줘요.
  Future<({Position? position, String? error})> _routeStart() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return (position: null, error: '길찾기를 하려면 위치 서비스를 켜 주세요.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return (position: null, error: '길찾기를 하려면 위치 권한이 필요해요. 설정에서 허용해 주세요.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
    return (position: position, error: null);
  }

  Future<String?> openGoogleMaps() async {
    try {
      final start = await _routeStart();
      if (start.error != null) return start.error;
      final currentPosition = start.position!;

      final Uri googleMapsUrl = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&origin=${currentPosition.latitude},${currentPosition.longitude}&destination=${_marker.position.latitude},${_marker.position.longitude}',
      );

      if (await _links.canOpen(googleMapsUrl)) {
        await _links.open(googleMapsUrl);
      } else {
        return 'Google 지도를 열 수 없어요';
      }
      return null;
    } catch (e) {
      debugPrint('openGoogleMaps error: $e');
      return '지도를 열지 못했어요. 다시 시도해 주세요.';
    }
  }

// 카카오맵
  Future<String?> openKakaoMap() async {
    try {
      final start = await _routeStart();
      if (start.error != null) return start.error;
      final position = start.position!;

      final String kakaoMapUrl =
          'kakaomap://route?sp=${position.latitude},${position.longitude}&ep=${_marker.position.latitude},${_marker.position.longitude}&by=CAR';

      final Uri uri = Uri.parse(kakaoMapUrl);

      // 설치 여부를 미리 묻지 않고 바로 열어 보고, 실패하면 설치 페이지를 엽니다.
      await _links.openOrInstall(
          uri,
          Platform.isIOS
              ? Uri.parse('https://apps.apple.com/kr/app/id304608425')
              : Uri.parse(
                  'https://play.google.com/store/apps/details?id=net.daum.android.map'));
      return null;
    } catch (e) {
      debugPrint('openKakaoMap error: $e');
      return '카카오맵을 열 수 없어요';
    }
  }

// 네이버맵
  Future<String?> openNaverMap() async {
    try {
      final start = await _routeStart();
      if (start.error != null) return start.error;
      final position = start.position!;

      final String naverMapUrl =
          'nmap://route/car?slat=${position.latitude}&slng=${position.longitude}&sname=현재위치&dlat=${_marker.position.latitude}&dlng=${_marker.position.longitude}&dname=목적지';

      final Uri uri = Uri.parse(naverMapUrl);

      await _links.openOrInstall(
          uri,
          Platform.isIOS
              ? Uri.parse('https://apps.apple.com/kr/app/id311867728')
              : Uri.parse(
                  'https://play.google.com/store/apps/details?id=com.nhn.android.nmap'));
      return null;
    } catch (e) {
      debugPrint('openNaverMap error: $e');
      return '네이버 지도를 열 수 없어요';
    }
  }

// 티맵
  Future<String?> openTmap() async {
    try {
      final start = await _routeStart();
      if (start.error != null) return start.error;
      final position = start.position!;

      final String tmapUrl =
          'tmap://route?goalLat=${_marker.position.latitude}&goalLon=${_marker.position.longitude}&startLat=${position.latitude}&startLon=${position.longitude}&goalName=목적지&startName=출발지';

      final Uri uri = Uri.parse(tmapUrl);

      await _links.openOrInstall(
          uri,
          Platform.isIOS
              ? Uri.parse(
                  'https://apps.apple.com/kr/app/t-map-t맵-대중교통-길찾기-지도-내비게이션/id431589174')
              : Uri.parse(
                  'https://play.google.com/store/apps/details?id=com.skt.tmap.ku'));
      return null;
    } catch (e) {
      debugPrint('openTmap error: $e');
      return '티맵을 열 수 없어요';
    }
  }
}
