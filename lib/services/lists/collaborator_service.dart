import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/lists/collaborator_model.dart';
import '../notifications/notification_service.dart';

/// 리스트 공동 편집자(list_members)와 초대 가능한 친구를 다루는 데이터 계층입니다.
class CollaboratorService {
  CollaboratorService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  String? get currentUserId => _db.auth.currentUser?.id;

  /// 리스트 주인 ID와 닉네임을 가져옵니다.
  Future<({String? ownerId, String? nickname})> fetchListOwner(
      String listId) async {
    final res = await _db
        .from('lists')
        .select('user_id, profiles!lists_user_id_fkey(nickname)')
        .eq('id', listId)
        .single();
    final profile = res['profiles'] as Map?;
    return (
      ownerId: res['user_id'] as String?,
      nickname: profile?['nickname'] as String?,
    );
  }

  Future<String?> findUserIdByNickname(String nickname) async {
    final profile = await _db
        .from('profiles')
        .select('id')
        .eq('nickname', nickname)
        .maybeSingle();
    return profile?['id'] as String?;
  }

  Future<bool> isMember(String listId, String userId) async {
    final exists = await _db
        .from('list_members')
        .select('id')
        .eq('list_id', listId)
        .eq('user_id', userId)
        .limit(1);
    return exists.isNotEmpty;
  }

  /// 멤버를 추가하고 리스트 멤버 변경 알림을 보냅니다.
  Future<void> addMember({
    required String listId,
    required String userId,
    required String invitedBy,
    required String role,
  }) async {
    await _db.from('list_members').insert({
      'list_id': listId,
      'user_id': userId,
      'invited_by': invitedBy,
      'role': role,
    });
    await NotificationService(supabase: _db)
        .notifyListUpdated(listId, 'members');
  }

  /// 초대 순서대로 협업자 목록을 가져옵니다.
  Future<List<Collaborator>> fetchCollaborators(String listId) async {
    final List data = await _db.from('list_members').select('''
          user_id,
          role,
          profiles!list_members_user_id_fkey (nickname)
        ''').eq('list_id', listId).order('created_at', ascending: true);
    return data.map((row) {
      final profile = row['profiles'] as Map?;
      return Collaborator(
        userId: row['user_id'] as String,
        nickname: profile?['nickname'] as String? ?? '알 수 없음',
        role: row['role'] as String? ?? 'guest',
      );
    }).toList();
  }

  /// 아직 이 리스트에 속하지 않은 내 친구만 돌려줍니다.
  Future<List<Map<String, String>>> fetchInvitableFriends(
      String listId, String userId) async {
    // 서로 의존하지 않는 네 조회를 동시에 보내 시트가 뜨는 시간을 줄입니다.
    final results = await Future.wait<Object>([
      // 1. 내가 user1인 친구 관계
      _db
          .from('friends')
          .select('user2_id, profiles!friends_user2_id_fkey(id, nickname)')
          .eq('user1_id', userId),
      // 2. 내가 user2인 친구 관계
      _db
          .from('friends')
          .select('user1_id, profiles!friends_user1_id_fkey(id, nickname)')
          .eq('user2_id', userId),
      // 3. 이미 이 리스트에 속한 멤버
      _db.from('list_members').select('user_id').eq('list_id', listId),
      // 4. 리스트 주인
      _db.from('lists').select('user_id').eq('id', listId).single(),
    ]);
    final friends1 = results[0] as List<Map<String, dynamic>>;
    final friends2 = results[1] as List<Map<String, dynamic>>;
    final membersRes = results[2] as List<Map<String, dynamic>>;
    final listRes = results[3] as Map<String, dynamic>;

    final allFriendMap = <String, String>{};
    for (var f in friends1) {
      final id = f['user2_id'] as String;
      final nickname = (f['profiles'] as Map)['nickname'] as String?;
      if (nickname != null) allFriendMap[id] = nickname;
    }
    for (var f in friends2) {
      final id = f['user1_id'] as String;
      final nickname = (f['profiles'] as Map)['nickname'] as String?;
      if (nickname != null) allFriendMap[id] = nickname;
    }

    final memberIds = membersRes.map((e) => e['user_id'] as String).toSet();
    final ownerId = listRes['user_id'] as String;

    // 제외 대상을 빼고 초대 가능한 친구만 남깁니다.
    final excludeIds = <String>{...memberIds, ownerId, userId};
    final available = <Map<String, String>>[];
    allFriendMap.forEach((id, nickname) {
      if (!excludeIds.contains(id)) {
        available.add({'id': id, 'nickname': nickname});
      }
    });
    return available;
  }

  /// 역할을 바꾸고, 실제로 바뀐 행이 있으면 true를 돌려줍니다.
  Future<bool> changeRole(String listId, String userId, String role) async {
    final changed = await _db
        .from('list_members')
        .update({'role': role})
        .eq('list_id', listId)
        .eq('user_id', userId)
        .select('user_id');
    return changed.isNotEmpty;
  }

  /// 멤버를 내보내고 리스트 멤버 변경 알림을 보냅니다.
  Future<void> removeMember(String listId, String userId) async {
    await _db
        .from('list_members')
        .delete()
        .eq('list_id', listId)
        .eq('user_id', userId);
    await NotificationService(supabase: _db)
        .notifyListUpdated(listId, 'members');
  }
}
