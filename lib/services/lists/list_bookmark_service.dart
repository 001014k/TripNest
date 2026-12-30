import 'package:supabase_flutter/supabase_flutter.dart';
import '../infrastructure/paged_rows.dart';
import '../places/place_text_resolver.dart';

/// 여행 리스트에 담긴 장소(`list_bookmarks`)와 그 장소 정보를 다룹니다.
class ListBookmarkService {
  ListBookmarkService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  /// 리스트의 담긴 장소 행이 바뀌면 [onChange]에 변경 내용을 넘깁니다.
  RealtimeChannel watchBookmarks(String channelName,
          void Function(PostgresChangePayload payload) onChange) =>
      _client
          .channel(channelName)
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'list_bookmarks',
            callback: onChange,
          )
          .subscribe();

  Future<void> stopWatching(RealtimeChannel channel) =>
      _client.removeChannel(channel);

  /// 삭제되지 않은 담긴 장소를 모두 가져옵니다. (id, marker_id, sort_order)
  Future<List<Map<String, dynamic>>> fetchBookmarks(String listId,
          {bool Function()? isCancelled}) =>
      loadRowsById(
          () => _client
              .from('list_bookmarks')
              .select('id, marker_id, sort_order')
              .eq('list_id', listId)
              .isFilter('deleted_at', null),
          isCancelled: isCancelled);

  /// 장소 정보를 100개씩 나눠 조회합니다. 삭제된 장소는 빠집니다.
  Future<List<Map<String, dynamic>>> fetchMarkers(List<String> markerIds,
      {bool Function()? isCancelled}) async {
    final rows = <Map<String, dynamic>>[];
    for (var offset = 0; offset < markerIds.length; offset += 100) {
      if (isCancelled?.call() == true) return rows;
      rows.addAll(await _client
          .from('user_markers')
          .select('id, title, address, keyword, lat, lng, marker_image_path')
          .inFilter('id', markerIds.skip(offset).take(100).toList())
          .isFilter('deleted_at', null));
    }
    return PlaceTextResolver.shared.fill(rows);
  }

  /// 리스트에서 장소를 빼고, 되돌리기에 쓸 수 있게 삭제된 행을 돌려줍니다.
  Future<List<Map<String, dynamic>>> removeMarker(
          String listId, String markerId) async =>
      List<Map<String, dynamic>>.from(await _client
          .from('list_bookmarks')
          .delete()
          .eq('marker_id', markerId)
          .eq('list_id', listId)
          .select());

  /// 방금 뺀 행을 그대로 다시 넣습니다.
  Future<void> restore(List<Map<String, dynamic>> rows) =>
      _client.from('list_bookmarks').insert(rows);

  /// 리스트에 이미 담긴 장소 ID입니다.
  Future<Set<String>> fetchMarkerIdsInList(String listId) async {
    final rows = await _client
        .from('list_bookmarks')
        .select('marker_id')
        .eq('list_id', listId)
        .order('sort_order');
    return rows
        .map((e) => e['marker_id'] as String?)
        .whereType<String>()
        .toSet();
  }

  /// 장소를 리스트에 담습니다. 서버가 중복과 편집 권한을 한 번 더 확인해요.
  Future<void> addMarker({
    required String listId,
    required String markerId,
    required double lat,
    required double lng,
    required String title,
    required String snippet,
    required String keyword,
  }) =>
      _client.rpc('add_marker_to_list', params: {
        'p_list_id': listId,
        'p_marker_id': markerId, // UUID 문자열이어야 해요.
        'p_lat': lat,
        'p_lng': lng,
        'p_title': title,
        'p_snippet': snippet,
        'p_keyword': keyword,
      });

  /// 여러 장소를 한 번에 담습니다. [markers]의 순서대로 리스트 끝에 이어 붙여요.
  /// 서버가 리스트 단위로 잠가서 동시에 담아도 순서가 겹치지 않고,
  /// 이미 담긴 장소는 에러 대신 `skipped`로 돌려줍니다.
  /// 각 항목: `marker_id`, `lat`, `lng`, `title`, `snippet`, `keyword`
  Future<({List<String> added, List<String> skipped})> addMarkers(
      String listId, List<Map<String, Object?>> markers) async {
    final result = await _client.rpc('add_markers_to_list',
        params: {'p_list_id': listId, 'p_markers': markers});
    List<String> ids(Object? value) =>
        (value as List? ?? const []).map((id) => id.toString()).toList();
    final map = result as Map<String, dynamic>? ?? const {};
    return (added: ids(map['added']), skipped: ids(map['skipped']));
  }

  /// 지도에 그릴 리스트 장소를 순서대로 가져옵니다.
  Future<List<Map<String, dynamic>>> fetchListPlaces(String listId) async =>
      PlaceTextResolver.shared.fill(
          await _client
              .from('list_bookmarks')
              .select(
                  'id, marker_id, title, snippet, lat, lng, keyword, sort_order')
              .eq('list_id', listId)
              .isFilter('deleted_at', null)
              .order('sort_order', ascending: true),
          addresses: const ['snippet']);

  Future<Map<String, dynamic>?> fetchMarkerSummary(String markerId) async =>
      PlaceTextResolver.shared.fillOne(await _client
          .from('user_markers')
          .select('title, address, keyword')
          .eq('id', markerId)
          .maybeSingle());
}
