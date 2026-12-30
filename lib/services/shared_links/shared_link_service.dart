import '../places/place_reference.dart';
import '../places/place_text_resolver.dart';
import 'instagram_extraction_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/shared_links/link_place_preview_model.dart';
import '../../models/shared_links/shared_link_model.dart';

class SharedLinkService {
  SharedLinkService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  static Future<List<Map<String, dynamic>>> _withPlaceText(
          Iterable<Map<String, dynamic>> rows) =>
      PlaceTextResolver.shared.fill(rows,
          titles: const ['place_title'], addresses: const ['place_address']);

  Future<void> saveSharedLinkPlace(
    String url,
    String platform,
    LinkPlacePreview placePreview,
  ) async {
    await saveSharedLinkPlaces(url, platform, [placePreview]);
  }

  Future<void> saveSharedLinkPlaces(
      String url, String platform, List<LinkPlacePreview> places) async {
    if (_client.auth.currentUser == null) throw StateError('로그인이 필요합니다');
    await _client.rpc('save_shared_link_places_atomic', params: {
      'p_url': url,
      'p_platform': platform,
      'p_places': [
        for (final place in places)
          {
            'title': place.storedTitle,
            'address': place.storedAddress,
            'latitude': place.latitude,
            'longitude': place.longitude,
          }
      ],
    });
  }

  Future<List<SharedLinkModel>> loadSharedLinks() => loadSharedLinksPage();

  Future<List<SharedLinkModel>> loadSharedLinksPage(
      {SharedLinkModel? before, String search = '', String? platform}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');
    var query = _client.from('shared_links').select().eq('user_id', user.id);
    final filters = <String>[];
    if (search.trim().isNotEmpty) {
      final escaped = search
          .trim()
          .replaceAll('\\', '\\\\')
          .replaceAll('"', '\\"')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_')
          .replaceAll('*', r'\*');
      filters.add(
          'or(place_title.ilike."%$escaped%",place_address.ilike."%$escaped%",url.ilike."%$escaped%")');
    }
    if (platform != null) query = query.eq('platform', platform);
    if (before != null) {
      final date = before.createdAt.toIso8601String();
      filters.add(
          'or(created_at.lt.$date,and(created_at.eq.$date,id.lt.${before.id}))');
    }
    if (filters.isNotEmpty) query = query.or('and(${filters.join(',')})');
    final response = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(40);
    return (await _withPlaceText(response))
        .map(SharedLinkModel.fromMap)
        .toList();
  }

  /// 하나의 공유 원본 URL에서 추출된 모든 장소를 반환합니다.
  /// 원본 게시물 하나에 여러 장소가 있을 수 있으며 장소별로 한 행씩 저장합니다.
  Future<List<SharedLinkModel>> loadSharedLinkPlaces(String url) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('로그인이 필요합니다');

    final response = await _client
        .from('shared_links')
        .select()
        .eq('user_id', user.id)
        .eq('url', url)
        .order('created_at', ascending: true);

    return (await _withPlaceText(response))
        .map(SharedLinkModel.fromMap)
        .toList();
  }

  Future<List<LinkPlacePreview>> loadInstagramPlaceResults(String url) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');
    final canonical = InstagramExtractionCache.canonicalUrl(url);
    final code =
        Uri.parse(canonical).pathSegments.where((s) => s.isNotEmpty).last;
    // 쿼리 문자열/호스트/reel 표기가 달랐던 기존 저장 데이터도 재사용합니다.
    final rows = await _client
        .from('shared_links')
        .select()
        .eq('user_id', user.id)
        .eq('platform', 'Instagram')
        .like('url', '%/$code%');
    final matched = rows.where((r) =>
        InstagramExtractionCache.canonicalUrl(r['url'] as String) ==
            canonical &&
        (r['place_title'] as String? ?? '').trim().isNotEmpty &&
        (r['place_address'] as String? ?? '').trim().isNotEmpty);
    return (await _withPlaceText(matched))
        // 주소를 받지 못한 장소가 있으면 빈 주소로 보여 주지 않습니다.
        .where((r) => (r['place_address'] as String).isNotEmpty)
        .map((r) => LinkPlacePreview(
            url: url,
            title: r['place_title'] as String,
            address: r['place_address'] as String,
            latitude: (r['place_latitude'] as num?)?.toDouble(),
            longitude: (r['place_longitude'] as num?)?.toDouble(),
            placeId: PlaceReference.idOf(r['place_address_ref']),
            googleTitle: r['place_title_ref'] != null))
        .toList();
  }

  Future<void> deleteSharedLink(String id) async {
    final res =
        await _client.from('shared_links').delete().eq('id', id).select();

    if (res.isEmpty) {
      throw Exception('링크를 삭제하지 못했어요.');
    }
  }

  Future<void> deleteSharedLinkGroup(String url) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('로그인이 필요합니다');

    final response = await _client
        .from('shared_links')
        .delete()
        .eq('user_id', user.id)
        .eq('url', url)
        .select('id');

    if (response.isEmpty) {
      throw Exception('링크를 삭제하지 못했어요.');
    }
  }

  Future<bool> doesPlaceExist(
    String url,
    LinkPlacePreview placePreview,
  ) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return false;
    }

    final address = placePreview.storedAddress.trim();

    if (address.isNotEmpty) {
      final response = await _client
          .from('shared_links')
          .select('id')
          .eq('user_id', user.id)
          .eq('url', url)
          .eq('place_address', address)
          .limit(1);

      return response.isNotEmpty;
    }

    final response = await _client
        .from('shared_links')
        .select('id')
        .eq('user_id', user.id)
        .eq('url', url)
        .eq('place_title', placePreview.storedTitle.trim())
        .limit(1);

    return response.isNotEmpty;
  }

  Future<bool> doesLinkExist(String url) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      return false;
    }

    final response = await _client
        .from('shared_links')
        .select('id')
        .eq('user_id', user.id)
        .eq('url', url)
        .limit(1);

    return response.isNotEmpty;
  }

  Future<void> saveSharedLink(
    String url,
    String platform, {
    LinkPlacePreview? placePreview,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('로그인이 필요합니다');
    }

    try {
      final existing = await _client
          .from('shared_links')
          .select()
          .eq('user_id', user.id)
          .eq('url', url)
          .limit(1)
          .maybeSingle();

      if (existing != null) {
        if (placePreview != null && existing['place_address'] == null) {
          await _client.from('shared_links').update({
            'place_title': placePreview.storedTitle,
            'place_address': placePreview.storedAddress,
            'place_latitude': placePreview.latitude,
            'place_longitude': placePreview.longitude,
          }).eq('id', existing['id']);
        }

        debugPrint('이미 저장된 링크입니다: $url');
        return;
      }

      final data = {
        'user_id': user.id,
        'url': url,
        'platform': platform,
        'created_at': DateTime.now().toIso8601String(),
        'place_title': placePreview?.storedTitle,
        'place_address': placePreview?.storedAddress,
        'place_latitude': placePreview?.latitude,
        'place_longitude': placePreview?.longitude,
      };

      final response = await _client.from('shared_links').insert(data).select();

      if (response.isEmpty) {
        throw Exception('링크를 저장하지 못했어요.');
      }

      debugPrint('링크 저장 성공 ($platform): $url');
    } catch (e) {
      debugPrint('링크 저장 중 예외 발생: $e');
      rethrow;
    }
  }
}
