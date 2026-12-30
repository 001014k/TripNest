import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/shared_links/link_place_preview_model.dart';
import '../places/place_lookup_repository.dart';

/// 계정별 영속 결과와 진행 중 요청을 저장/홈 진입 경로에서 공유합니다.
///
/// Google 정책상 주소·좌표는 기기에 계속 둘 수 없으므로, 게시물에서 읽은
/// 장소 이름과 Google 장소 ID만 저장하고 주소·좌표는 열 때 다시 받습니다.
class InstagramExtractionCache {
  InstagramExtractionCache(
      {Future<Map<String, dynamic>?> Function(String placeId)? loadPlace})
      : _loadPlace = loadPlace ?? PlaceLookupRepository.shared.basics;
  static final shared = InstagramExtractionCache();
  static const _prefix = 'instagram_places_v2:';

  /// 주소·좌표까지 저장하던 예전 기록입니다. 앱을 시작할 때 지웁니다.
  static const legacyPrefix = 'instagram_places_v1:';
  final Future<Map<String, dynamic>?> Function(String placeId) _loadPlace;
  final _pending = <String, Future<List<LinkPlacePreview>>>{};

  static String canonicalUrl(String url) {
    final uri = Uri.parse(url.trim());
    final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if ((uri.host == 'instagram.com' || uri.host.endsWith('.instagram.com')) &&
        parts.length >= 2 &&
        ['p', 'reel', 'reels', 'tv'].contains(parts[0])) {
      return 'https://www.instagram.com/p/${parts[1]}/';
    }
    return uri.replace(query: '', fragment: '').toString();
  }

  Future<List<LinkPlacePreview>> get(String userId, String url,
      Future<List<LinkPlacePreview>> Function() extract) {
    final key = '$_prefix$userId:${canonicalUrl(url)}';
    return _pending.putIfAbsent(key, () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(key);
        if (raw != null) {
          final saved = await _restore(url, raw);
          if (saved != null) return saved;
          await prefs.remove(key);
        }
        final places = await extract();
        // 실패/빈 결과는 재시도할 수 있게 캐시하지 않습니다.
        // 장소 ID가 없는 결과는 나중에 주소를 다시 받을 수 없어 저장하지 않습니다.
        if (places.isNotEmpty && places.every((p) => p.placeId != null)) {
          await prefs.setString(
              key,
              jsonEncode([
                for (final p in places) {'title': p.title, 'placeId': p.placeId}
              ]));
        }
        return places;
      } finally {
        _pending.remove(key);
      }
    });
  }

  /// 저장된 ID로 주소·좌표를 다시 받습니다. 쓸 수 없는 기록이면 null입니다.
  /// 네트워크 오류는 그대로 던져, 비싼 게시물 분석을 다시 하지 않게 합니다.
  Future<List<LinkPlacePreview>?> _restore(String url, String raw) async {
    final List<({String title, String id})> rows;
    try {
      rows = [
        for (final r in jsonDecode(raw) as List)
          (title: r['title'] as String, id: r['placeId'] as String)
      ];
    } catch (_) {
      return null;
    }
    if (rows.isEmpty) return null;
    try {
      final details = await Future.wait(rows.map((r) => _loadPlace(r.id)));
      final places = <LinkPlacePreview>[];
      for (var i = 0; i < rows.length; i++) {
        final address = details[i]?['formattedAddress'];
        if (address is! String || address.isEmpty) return null;
        final location = details[i]?['location'] as Map?;
        places.add(LinkPlacePreview(
            url: url,
            title: rows[i].title,
            address: address,
            latitude: (location?['latitude'] as num?)?.toDouble(),
            longitude: (location?['longitude'] as num?)?.toDouble(),
            placeId: rows[i].id));
      }
      return places;
    } on PlacesLookupException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }
}
