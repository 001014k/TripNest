import 'package:supabase_flutter/supabase_flutter.dart';

/// RLS restricts both grouped and per-call records to the signed-in user.
class AiUsageRepository {
  AiUsageRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> requests(
      {String? category, int offset = 0}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');
    var query =
        _client.from('ai_usage_requests').select().eq('user_id', user.id);
    if (category != null) query = query.eq('category', category);
    return await query
        .order('started_at', ascending: false)
        .order('request_id')
        .range(offset, offset + 49);
  }

  Future<List<Map<String, dynamic>>> calls(String requestId) async {
    final user = _client.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');
    return await _client
        .from('ai_usage_calls')
        .select()
        .eq('user_id', user.id)
        .eq('request_id', requestId)
        .order('started_at')
        .order('id');
  }
}
