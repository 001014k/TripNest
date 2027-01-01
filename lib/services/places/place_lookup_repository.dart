import 'place_id_store.dart';
import 'place_reference.dart';
import '../../models/places/place_photo.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../infrastructure/server_api_client.dart';

/// 앱 전체에서 장소 식별자 캐시와 진행 중인 요청을 공유합니다.
/// 완료된 장소 정보는 보관하지 않고, 캐시 제한 예외인 Place ID만 유지합니다.
class PlaceLookupRepository {
  PlaceLookupRepository(
      {http.Client? client,
      this.apiKey = 'server-managed',
      PlaceIdStore? idStore})
      : _client = client ?? ServerApiClient(),
        _idStore = idStore;
  static final shared = PlaceLookupRepository(idStore: PlaceIdStore());
  final PlaceIdStore? _idStore;
  final http.Client _client;
  final String apiKey;
  final _ids = <String, String>{};
  final _pending = <String, Future<Map<String, dynamic>?>>{};
  final calls = <String, int>{'search': 0, 'details': 0};

  static String queryKey(String query) => query
      .trim()
      .toLowerCase()
      .replaceAll(',', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  Future<void> rememberId(String query, String id) async {
    final key = queryKey(query);
    if (key.isEmpty || id.isEmpty) return;
    if (_ids.length >= 256 && !_ids.containsKey(key)) {
      _ids.remove(_ids.keys.first);
    }
    _ids[key] = id;
    await _idStore?.put(key, id);
  }

  /// 검색 응답의 장소 식별자를 후속 사진·상세 조회에서 재사용합니다.
  Future<void> rememberSearchResult(Map place) async {
    final id = place['id'];
    final title =
        place['displayName'] is Map ? place['displayName']['text'] : null;
    final address = place['formattedAddress'];
    if (id is String &&
        title is String &&
        address is String &&
        title.trim().isNotEmpty &&
        address.trim().isNotEmpty) {
      await rememberId('$title $address', id);
    }
  }

  Future<Map<String, dynamic>?> _share(
      String key, Future<Map<String, dynamic>?> Function() load) {
    final existing = _pending[key];
    if (existing != null) return existing;
    late final Future<Map<String, dynamic>?> future;
    future = Future<Map<String, dynamic>?>.sync(load).whenComplete(() {
      if (identical(_pending[key], future)) _pending.remove(key);
    });
    _pending[key] = future;
    return future;
  }

  /// 검색어에 맞는 장소의 ID만 찾습니다.
  ///
  /// 이름·주소·사진까지 요청하면 유료(Text Search Pro)이지만 ID만 요청하면
  /// 무료입니다. 이 필드 목록에 다른 항목을 추가하지 마세요.
  Future<String?> findId(String query) async {
    final key = queryKey(query);
    if (key.isEmpty) return null;
    final place = await _share('search:$key', () async {
      calls['search'] = calls['search']! + 1;
      final response = await _client
          .post(
            Uri.https('places.googleapis.com', '/v1/places:searchText'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': apiKey,
              'X-Goog-FieldMask': 'places.id'
            },
            body: jsonEncode({
              'textQuery': query,
              'maxResultCount': 1,
              'languageCode': 'ko',
              'regionCode': 'KR'
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw PlacesLookupException(response.statusCode);
      }
      final places = (jsonDecode(response.body)['places'] as List?) ?? [];
      final id = places.whereType<Map>().firstOrNull?['id'];
      if (id is! String || id.isEmpty) return null;
      await rememberId(query, id);
      return {'id': id};
    });
    return place?['id'] as String?;
  }

  Future<Map<String, dynamic>?> lookup(String query, String fields) async {
    final key = queryKey(query);
    if (key.isEmpty) return null;
    // 저장된 장소 ID가 있으면 검색 없이 바로 조회합니다.
    final known = PlaceReference.idIn(query);
    if (known != null) {
      try {
        return await _details(known, fields);
      } on PlacesLookupException catch (error) {
        if (error.statusCode == 404) return null;
        rethrow;
      }
    }
    var id = _ids[key] ?? await _idStore?.read(key);
    id ??= _ids[key];
    if (id != null) _ids[key] = id;
    id ??= await findId(query);
    if (id == null) return null;
    // 전체 상세 응답에는 사진도 포함되므로 진행 중인 요청이 있으면 공유합니다.
    if (fields == photoFields) {
      final full = _pending['details:$id:$detailFields:ko'];
      if (full != null) return full;
    }
    try {
      return await _details(id, fields);
    } on PlacesLookupException catch (error) {
      if (error.statusCode != 404) rethrow;
      // 더 이상 유효하지 않은 ID는 한 번만 다시 검색하며 무한 재시도하지 않습니다.
      _ids.remove(key);
      await _idStore?.remove(key);
      final replacement = await findId(query);
      if (replacement == null || replacement == id) return null;
      return _details(replacement, fields);
    }
  }

  /// 이 두 항목만 요청하면 Place Details도 무료입니다.
  static const photoFields = 'id,photos';
  /// 같은 요금의 항목이라, 미리보기와 상세 화면이 함께 쓸 것을 한 번에 받습니다.
  static const detailFields =
      'id,photos,primaryTypeDisplayName,currentOpeningHours,regularOpeningHours,rating,userRatingCount,internationalPhoneNumber,nationalPhoneNumber,formattedAddress,googleMapsUri';

  Future<Map<String, dynamic>?> _details(String id, String fields) =>
      _share('details:$id:$fields:ko', () async {
        calls['details'] = calls['details']! + 1;
        final response = await _client
            .get(
              Uri.https('places.googleapis.com', '/v1/places/$id',
                  {'fields': fields, 'languageCode': 'ko', 'key': apiKey}),
            )
            .timeout(const Duration(seconds: 15));
        if (response.statusCode != 200) {
          throw PlacesLookupException(response.statusCode);
        }
        return Map<String, dynamic>.from(jsonDecode(response.body) as Map);
      });

  /// 저장해 둔 장소 ID로 주소와 좌표를 다시 받습니다.
  Future<Map<String, dynamic>?> basics(String id) =>
      _details(id, 'id,formattedAddress,location');

  /// 화면에 보여 줄 이름·주소입니다. 주소만 필요하면 더 싼 항목만 요청합니다.
  Future<Map<String, dynamic>?> texts(String id, {bool includeName = true}) =>
      _details(
          id,
          includeName
              ? 'id,displayName,formattedAddress'
              : 'id,formattedAddress');

  static List<PlacePhoto> photos(Map<String, dynamic>? place,
      {int width = 600}) {
    final result = <PlacePhoto>[];
    final seen = <String>{};
    for (final photo in ((place?['photos'] as List?) ?? []).whereType<Map>()) {
      final name = photo['name'];
      if (name is! String || name.isEmpty || !seen.add(name)) continue;
      result.add(PlacePhoto(
        reference:
            'https://places.googleapis.com/v1/$name/media?key=server-managed&maxWidthPx=$width',
        authors: ((photo['authorAttributions'] as List?) ?? [])
            .whereType<Map>()
            .map(PhotoAuthor.fromMap)
            .toList(),
        googleMapsUri: photo['googleMapsUri']?.toString(),
      ));
      if (result.length == 5) break;
    }
    return result;
  }

  static List<String> photoUrls(Map<String, dynamic>? place,
          {int width = 600}) =>
      photos(place, width: width).map((p) => p.reference).toList();
}

class PlacesLookupException implements Exception {
  const PlacesLookupException(this.statusCode);
  final int statusCode;
  @override
  String toString() => '장소 정보 조회 실패 (HTTP $statusCode)';
}
