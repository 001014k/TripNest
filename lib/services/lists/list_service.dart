import 'package:supabase_flutter/supabase_flutter.dart';

/// 여행 리스트(`lists`)를 만들고, 조회하고, 지웁니다.
class ListService {
  ListService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  /// 내가 만들었거나 참여한 리스트 요약입니다. (장소 수, 참여자 수, 키워드, 대표 장소)
  Future<List<Map<String, dynamic>>> fetchSummaries() async =>
      List<Map<String, dynamic>>.from(
          await _client.rpc('list_summaries') as List);

  /// 새 리스트를 만들고 그 ID를 돌려줍니다.
  Future<String> createList(String userId, String name) async {
    final row = await _client
        .from('lists')
        .insert({
          'user_id': userId,
          'name': name,
          'created_at': DateTime.now().toIso8601String(),
        })
        .select('id')
        .single();
    return row['id'].toString();
  }

  /// 새 리스트를 만듭니다. 만든 뒤 목록을 다시 불러올 때처럼 ID가 필요 없을 때 씁니다.
  Future<void> addList(String userId, String name) =>
      _client.from('lists').insert({
        'user_id': userId,
        'name': name,
        'created_at': DateTime.now().toIso8601String(),
      });

  /// 내가 만든 리스트만 지웁니다. 지운 리스트가 없으면 false입니다.
  Future<bool> deleteOwnList(String listId, String userId) async {
    final deleted = await _client
        .from('lists')
        .delete()
        .eq('id', listId)
        .eq('user_id', userId)
        .select('id');
    return deleted.isNotEmpty;
  }

  /// 장소를 저장할 때 고를 수 있는 내 리스트입니다. 담긴 장소 이름도 함께 가져옵니다.
  Future<List<Map<String, dynamic>>> fetchOwnListsWithTitles(
          String userId) async =>
      List<Map<String, dynamic>>.from(await _client
          .from('lists')
          .select('id, name, list_bookmarks(title)')
          .eq('user_id', userId)
          .order('created_at', ascending: false));
}
