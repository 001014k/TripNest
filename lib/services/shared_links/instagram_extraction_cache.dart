import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/shared_links/link_place_preview_model.dart';

/// 계정별 영속 결과와 진행 중 요청을 저장/홈 진입 경로에서 공유합니다.
class InstagramExtractionCache {
  static final shared = InstagramExtractionCache();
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
    final key = 'instagram_places_v1:$userId:${canonicalUrl(url)}';
    return _pending.putIfAbsent(key, () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(key);
        if (raw != null) {
          try {
            final rows = jsonDecode(raw) as List;
            final places = rows
                .map((r) => LinkPlacePreview(
                      url: url,
                      title: r['title'] as String,
                      address: r['address'] as String,
                      latitude: (r['latitude'] as num?)?.toDouble(),
                      longitude: (r['longitude'] as num?)?.toDouble(),
                    ))
                .toList();
            if (places.isNotEmpty) return places;
          } catch (_) {
            await prefs.remove(key);
          }
        }
        final places = await extract();
        // 실패/빈 결과는 재시도할 수 있게 캐시하지 않습니다.
        if (places.isNotEmpty) {
          await prefs.setString(
              key,
              jsonEncode(places
                  .map((p) => {
                        'title': p.title,
                        'address': p.address,
                        'latitude': p.latitude,
                        'longitude': p.longitude,
                      })
                  .toList()));
        }
        return places;
      } finally {
        _pending.remove(key);
      }
    });
  }
}
