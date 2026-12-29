import 'package:supabase_flutter/supabase_flutter.dart';

/// 지금 로그인한 사용자가 리스트에서 어떤 역할인지 확인합니다.
/// 'owner'(주인), 'editor'(편집자), 'guest'(보기만), 또는 참여하지 않았으면 null입니다.
class ListAccessService {
  ListAccessService({SupabaseClient? client}) : _client = client;
  final SupabaseClient? _client;
  // 앱 시작 때 만들어지는 ViewModel에서도 쓸 수 있도록 처음 조회할 때 연결합니다.
  SupabaseClient get _db => _client ?? Supabase.instance.client;

  Future<String?> role(String listId) async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    final list =
        await _db.from('lists').select('user_id').eq('id', listId).single();
    if (list['user_id'] == user.id) return 'owner';
    final member = await _db
        .from('list_members')
        .select('role')
        .eq('list_id', listId)
        .eq('user_id', user.id)
        .maybeSingle();
    return member?['role'] as String?;
  }

  Future<bool> isOwner(String listId) async => await role(listId) == 'owner';

  Future<bool> canEditPlaces(String listId) async =>
      const ['owner', 'editor'].contains(await role(listId));
}
