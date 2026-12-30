import 'package:supabase_flutter/supabase_flutter.dart';
import '../places/place_text_resolver.dart';

/// 알림 목록의 종류 필터입니다. 화면의 칩 순서(전체·장소·리스트·친구)와 같습니다.
enum NotificationFilter { all, place, list, friend }

/// 알림함(`notifications`)과 알림 상세에 필요한 데이터를 조회합니다.
/// 푸시 토큰과 발송은 [NotificationService]가 따로 맡습니다.
class NotificationInboxService {
  NotificationInboxService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  /// 한 번에 불러오는 알림 개수입니다.
  static const pageSize = 30;

  String? get currentUserId => _client.auth.currentUser?.id;

  /// 최신순으로 한 페이지를 불러옵니다. [after]를 넘기면 그 알림 다음부터 이어서 가져옵니다.
  Future<List<Map<String, dynamic>>> fetchPage({
    required String userId,
    NotificationFilter filter = NotificationFilter.all,
    Map<String, dynamic>? after,
  }) async {
    var query = _client.from('notifications').select().eq('user_id', userId);
    switch (filter) {
      case NotificationFilter.place:
        query = query.eq('type', 'list_marker_added');
      case NotificationFilter.list:
        query = query.eq('type', 'list_update');
      case NotificationFilter.friend:
        query = query.like('type', 'friend%');
      case NotificationFilter.all:
        break;
    }
    if (after != null) {
      // 같은 시각에 만들어진 알림도 빠짐없이 이어 받도록 id까지 비교합니다.
      query = query.or(
          'created_at.lt.${after['created_at']},and(created_at.eq.${after['created_at']},id.lt.${after['id']})');
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(pageSize);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// 알림을 읽음으로 바꿉니다. [ids]가 null이면 내 알림 전체를 읽음 처리합니다.
  Future<void> markRead({required String userId, List<String>? ids}) async {
    var query = _client
        .from('notifications')
        .update({'is_read': true}).eq('user_id', userId);
    if (ids != null) query = query.inFilter('id', ids);
    await query;
  }

  /// 알림 썸네일에 쓸 장소를 한 번에 조회합니다. (장소 ID → 장소 정보)
  Future<Map<String, Map<String, dynamic>>> fetchPlaces(
      Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return const {};
    final rows = await PlaceTextResolver.shared.fill(
        await _client
            .from('user_markers')
            .select('id, title, address, keyword, snippet')
            .inFilter('id', unique),
        addresses: const ['address', 'snippet']);
    return {for (final row in rows) row['id'].toString(): row};
  }

  Future<Map<String, dynamic>?> fetchProfile(String id) =>
      _client.from('profiles').select('id,nickname').eq('id', id).maybeSingle();

  Future<Map<String, dynamic>?> fetchPlace(String id) async =>
      PlaceTextResolver.shared.fillOne(
          await _client
              .from('user_markers')
              .select()
              .eq('id', id)
              .maybeSingle(),
          addresses: const ['address', 'snippet']);

  Future<Map<String, dynamic>?> fetchList(String id) =>
      _client.from('lists').select().eq('id', id).maybeSingle();

  /// 리스트에 가장 먼저 담긴 장소를 대표 사진으로 씁니다.
  Future<Map<String, dynamic>?> fetchListCover(String listId) async {
    final rows = await _client
        .from('list_bookmarks')
        .select()
        .eq('list_id', listId)
        .order('created_at')
        .limit(1);
    return rows.isEmpty
        ? null
        : PlaceTextResolver.shared
            .fillOne(rows.first, addresses: const ['snippet']);
  }

  /// 내가 받은 친구 요청만 조회합니다.
  Future<Map<String, dynamic>?> fetchReceivedFriendRequest(
      Object requestId) async {
    final me = currentUserId;
    if (me == null) return null;
    return _client
        .from('friend_requests')
        .select()
        .eq('id', requestId)
        .eq('requested_id', me)
        .maybeSingle();
  }
}
