import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 지도에서 바꾼 장소 순서를 리스트에 저장합니다. [client]를 비우면 앱 기본 클라이언트를 씁니다.
class MapRouteRepository {
  MapRouteRepository(
      SupabaseClient? client, List<Marker> markers, Map<String, String> rowIds)
      : _client = client ?? Supabase.instance.client,
        _markerIds = markers.map((m) => m.markerId.value).toList();
  final SupabaseClient _client;
  final List<String> _markerIds;

  Future<void> updateMarkerOrdersForList(String listId) async {
    if (_client.auth.currentUser == null) throw StateError('로그인이 필요해요.');
    await _client.rpc('reorder_list_markers_atomic', params: {
      'p_list_id': listId,
      'p_marker_ids': _markerIds,
    });
  }
}
