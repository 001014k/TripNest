import 'package:supabase_flutter/supabase_flutter.dart';

/// 공유 링크 상세에서 "이미 저장한 장소인지" 확인할 때 쓰는 내 저장 장소 조회입니다.
class SharedPlaceLookupService {
  const SharedPlaceLookupService({SupabaseClient? client}) : _client = client;
  final SupabaseClient? _client;
  // 테스트에서는 클라이언트를 주입하고, 앱에서는 처음 조회할 때 연결합니다.
  SupabaseClient get _db => _client ?? Supabase.instance.client;

  Future<List<Map<String, dynamic>>> loadSavedMarkers() async {
    final user = _db.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');

    final markers = <Map<String, dynamic>>[];
    const pageSize = 500;
    for (var offset = 0;; offset += pageSize) {
      final page = await _db
          .from('user_markers')
          .select('id, title, address, lat, lng')
          .eq('user_id', user.id)
          .isFilter('deleted_at', null)
          .range(offset, offset + pageSize - 1);
      markers.addAll(page);
      if (page.length < pageSize) break;
    }
    return markers;
  }
}
