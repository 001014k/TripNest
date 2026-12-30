import 'package:flutter/foundation.dart';
import '../../models/markers/place_keywords.dart';
import '../../services/lists/list_service.dart';
import '../../services/places/geocoding_service.dart';
import '../../services/places/place_lookup_repository.dart';

class MarkerCreationScreenViewModel extends ChangeNotifier {
  MarkerCreationScreenViewModel({ListService? listService})
      : _injectedLists = listService;
  final ListService? _injectedLists;
  // 앱 시작 때 Provider로 만들어지므로, Supabase는 처음 쓸 때 준비합니다.
  late final ListService _lists = _injectedLists ?? ListService();

  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final GeocodingService _geocodingService = const GeocodingService();

  /// 장소를 저장할 때 고를 수 있는 키워드입니다. 아이콘은 화면에서 정합니다.
  List<String> get keywords => placeKeywords;

  List<Map<String, dynamic>> _userLists = [];
  List<Map<String, dynamic>> get lists => _userLists;

  Future<void> fetchUserLists() async {
    final userId = _lists.currentUserId;
    if (userId == null) return;

    try {
      _userLists = await _lists.fetchOwnListsWithTitles(userId);
      notifyListeners();
    } catch (e) {
      debugPrint('리스트 불러오기 실패: $e');
      rethrow;
    }
  }

  Future<String> createList(String name) async {
    final userId = _lists.currentUserId;
    if (userId == null) throw StateError('로그인이 필요해요.');
    return _lists.createList(userId, name);
  }

  // 장소 저장은 MapSampleViewModel.addMarker → create_user_marker_atomic RPC로만 합니다.

  /// 지도에서 찍은 위치의 주소입니다. 찾지 못하면 null입니다.
  Future<GeocodedAddress?> getAddressFromCoordinates(
      double latitude, double longitude) async {
    try {
      return await _geocodingService.findAddress(latitude, longitude);
    } catch (e) {
      debugPrint('Exception during reverse geocoding: $e');
      return null;
    }
  }

  /// 이름·주소에 맞는 Google 장소 ID입니다. ID만 요청하므로 무료입니다.
  Future<String?> findPlaceId(String title, String address) =>
      PlaceLookupRepository.shared.findId('$title $address'.trim());

  @override
  void dispose() {
    _accountDisposed = true;
    super.dispose();
  }
}
