import 'package:supabase_flutter/supabase_flutter.dart';

/// 내 데이터(user_id가 나인 행)가 바뀌면 알려 주는 실시간 구독입니다.
class UserChangesService {
  UserChangesService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  /// [tables]의 각 테이블에서 내 행이 바뀌면 그 테이블의 콜백을 부릅니다.
  RealtimeChannel watch(
      String channelName, String userId, Map<String, void Function()> tables) {
    var channel = _client.channel(channelName);
    for (final entry in tables.entries) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: entry.key,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: userId,
        ),
        callback: (_) => entry.value(),
      );
    }
    return channel.subscribe();
  }
}
