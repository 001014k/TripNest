import 'package:supabase_flutter/supabase_flutter.dart';
import '../places/place_text_resolver.dart';

/// 나와 친구가 함께 쓰는 여행 리스트를 조회합니다.
class FriendSharedListService {
  FriendSharedListService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  /// 내가 만들었거나 참여한 리스트 가운데, 친구가 참여했거나 친구가 만든 리스트를 돌려줍니다.
  /// 각 리스트에는 담긴 장소(`list_bookmarks`)와 참여자(`list_members`)가 함께 들어 있어요.
  Future<List<Map<String, dynamic>>> fetchSharedLists(String friendId) async {
    final me = _client.auth.currentUser?.id;
    if (me == null) return [];
    final memberships =
        await _client.from('list_members').select('list_id').eq('user_id', me);
    final owned = await _client.from('lists').select('id').eq('user_id', me);
    final ids = {
      ...memberships.map((x) => x['list_id'].toString()),
      ...owned.map((x) => x['id'].toString())
    };
    if (ids.isEmpty) return [];
    final friendMemberships = await _client
        .from('list_members')
        .select('list_id')
        .eq('user_id', friendId)
        .inFilter('list_id', ids.toList());
    final sharedIds =
        friendMemberships.map((x) => x['list_id'].toString()).toSet();
    final lists = await _client
        .from('lists')
        .select(
            'id, name, user_id, list_bookmarks(title), list_members(user_id)')
        .inFilter('id', ids.toList());
    return Future.wait(lists
        .where((x) => sharedIds.contains(x['id']) || x['user_id'] == friendId)
        .map((x) async => {
              ...x,
              'list_bookmarks': await PlaceTextResolver.shared.fill(
                  (x['list_bookmarks'] as List? ?? [])
                      .whereType<Map>()
                      .map(Map<String, dynamic>.from))
            }));
  }
}
