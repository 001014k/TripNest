import 'package:supabase_flutter/supabase_flutter.dart';
import '../notifications/notification_service.dart';

/// 친구 요청·친구 목록·접속 상태를 Supabase에서 다룹니다.
/// 안내 문구와 화면 상태는 [FriendManagementViewModel]이 맡습니다.
class FriendService {
  FriendService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  /// 내가 받은 친구 요청이 바뀌면 [onChange]를 부릅니다.
  /// [onStatus]로 실시간 구독이 연결됐는지 알려 줍니다.
  RealtimeChannel watchReceivedRequests(String userId,
          {required void Function() onChange,
          required void Function(bool subscribed) onStatus}) =>
      _client
          .channel('friend-request-badge-$userId')
          .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'friend_requests',
              filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'requested_id',
                  value: userId),
              callback: (_) => onChange())
          .subscribe((status, [error]) =>
              onStatus(status == RealtimeSubscribeStatus.subscribed));

  /// 대기 중인 받은 친구 요청 수입니다.
  Future<int> countPendingRequests(String userId) => _client
      .from('friend_requests')
      .count()
      .eq('requested_id', userId)
      .eq('status', 'pending');

  /// 접속 중인 사용자 ID 목록이 바뀔 때마다 [onChange]를 부르고, 내 접속 상태도 알립니다.
  RealtimeChannel joinPresence(
      {required String Function() me,
      required void Function(Set<String> onlineIds) onChange}) {
    final channel = _client.channel('online-users');
    channel.onPresenceSync((_) {
      final onlineIds = <String>{};
      for (final state in channel.presenceState()) {
        for (final presence in state.presences) {
          final userId = presence.payload['user_id']?.toString();
          if (userId != null) onlineIds.add(userId);
        }
      }
      onChange(onlineIds);
    }).subscribe((status, [error]) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        await channel.track({'user_id': me()});
      }
    });
    return channel;
  }

  Future<String?> findUserIdByNickname(String nickname) async {
    final row = await _client
        .from('profiles')
        .select('id')
        .eq('nickname', nickname)
        .maybeSingle();
    return row?['id'] as String?;
  }

  /// 두 사람 사이에 어느 방향이든 친구 요청이 있는지 확인합니다.
  Future<bool> hasRequestBetween(String a, String b) async =>
      await _client
          .from('friend_requests')
          .select()
          .or('and(requester_id.eq.$a,requested_id.eq.$b),and(requester_id.eq.$b,requested_id.eq.$a)')
          .maybeSingle() !=
      null;

  Future<bool> areFriends(String a, String b) async =>
      await _client
          .from('friends')
          .select()
          .or('and(user1_id.eq.$a,user2_id.eq.$b),and(user1_id.eq.$b,user2_id.eq.$a)')
          .maybeSingle() !=
      null;

  /// 친구 요청을 만들고 받는 사람에게 알림을 보냅니다.
  Future<void> sendRequest({required String from, required String to}) async {
    final request = await _client
        .from('friend_requests')
        .insert({
          'requester_id': from,
          'requested_id': to,
          'status': 'pending',
        })
        .select('id')
        .single();
    await NotificationService(supabase: _client)
        .notifyFriendRequest(request['id'].toString());
  }

  /// 보낸 사람 프로필을 포함한 대기 중인 받은 요청입니다.
  Future<List<Map<String, dynamic>>> fetchReceivedRequests(
      String userId) async {
    final rows = await _client
        .from('friend_requests')
        .select(
            'requester_id, status, requester:profiles!friend_requests_requester_id_fkey(id, nickname)')
        .eq('requested_id', userId)
        .eq('status', 'pending');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> respondToRequest(String requesterId, {required bool accept}) =>
      _client.rpc('respond_to_friend_request',
          params: {'p_requester_id': requesterId, 'p_accept': accept});

  /// 친구 ID와 닉네임 목록입니다. 친구 관계는 양방향이라 두 컬럼을 모두 조회합니다.
  Future<List<({String id, String nickname})>> fetchFriends(
      String userId) async {
    final friends1 = await _client
        .from('friends')
        .select('user2_id, profiles!friends_user2_id_fkey(id, nickname)')
        .eq('user1_id', userId);
    final friends2 = await _client
        .from('friends')
        .select('user1_id, profiles!friends_user1_id_fkey(id, nickname)')
        .eq('user2_id', userId);
    return [
      for (final f in friends1)
        (
          id: f['user2_id'] as String,
          nickname: f['profiles']['nickname'] as String
        ),
      for (final f in friends2)
        (
          id: f['user1_id'] as String,
          nickname: f['profiles']['nickname'] as String
        ),
    ];
  }

  /// 친구 관계와 함께 편집하던 리스트 권한을 한 번에 정리합니다.
  Future<void> removeFriend(String friendId) =>
      _client.rpc('remove_friend_atomic', params: {'p_friend': friendId});
}
