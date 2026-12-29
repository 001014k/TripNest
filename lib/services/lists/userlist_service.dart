import 'package:supabase_flutter/supabase_flutter.dart';

// UserListService: 사용자 리스트 조회
class UserListService {
  UserListService({SupabaseClient? client}) : _client = client;
  final SupabaseClient? _client;
  SupabaseClient get _db => _client ?? Supabase.instance.client;

  Future<List<Map<String, dynamic>>> fetchUserLists(String userId) async {
    final response = await _db.from('lists').select().eq('user_id', userId);
    return List<Map<String, dynamic>>.from(response);
  }
}
