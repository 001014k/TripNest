import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/profile/user_model.dart';
import '../../models/profile/userprofile_model.dart';

// UserService: 사용자 통계·프로필·닉네임 조회
class UserService {
  UserService({SupabaseClient? client}) : _client = client;
  final SupabaseClient? _client;
  // 테스트용 가짜 서비스가 Supabase 초기화 없이 만들어질 수 있도록 처음 조회할 때 연결합니다.
  SupabaseClient get _db => _client ?? Supabase.instance.client;

  /// 사용자 통계 정보 반환 (user_markers, lists, bookmarks)
  Future<Map<String, int>> getUserStats(String userId) async {
    try {
      // 병렬 조회
      final results = await Future.wait([
        // 마커 수
        _db
            .from('user_markers')
            .count(CountOption.exact)
            .eq('user_id', userId)
            .isFilter('deleted_at', null),

        // 리스트 수
        _db
            .from('lists')
            .count(CountOption.exact)
            .eq('user_id', userId)
            .isFilter('deleted_at', null),

        // 친구 수 (양방향)
        _db
            .from('friends')
            .count(CountOption.exact)
            .or('user1_id.eq.$userId,user2_id.eq.$userId'),

        // 공유 링크 수
        _countSharedLinks(userId),
      ]);

      return {
        'markers': results[0],
        'lists': results[1],
        'friends': results[2],
        'shared_links': results[3],
      };
    } catch (e, stack) {
      debugPrint('getUserStats 오류: $e');
      debugPrint(stack.toString());
      rethrow;
    }
  }

  /// 링크 하나에 장소가 여러 개면 장소마다 한 행씩 저장됩니다.
  /// 공유 링크 목록과 같은 수가 나오도록 같은 조건으로 읽어 URL당 한 번만 셉니다.
  Future<int> _countSharedLinks(String userId) async {
    const pageSize = 1000;
    final urls = <Object?>{};
    for (var offset = 0;; offset += pageSize) {
      final rows = await _db
          .from('shared_links')
          .select('url')
          .eq('user_id', userId)
          .order('id')
          .range(offset, offset + pageSize - 1);
      urls.addAll(rows.map((row) => row['url']));
      if (rows.length < pageSize) return urls.length;
    }
  }

  /// 현재 사용자 리스트 가져오기
  Future<List<Map<String, dynamic>>> getUserLists() async {
    final user = _db.auth.currentUser;
    if (user == null) return [];

    final response = await _db.from('lists').select().eq('user_id', user.id);

    return List<Map<String, dynamic>>.from(response);
  }

  /// 닉네임 설정 여부 확인
  Future<bool> hasNickname(String userId) async {
    try {
      final response = await _db
          .from('profiles')
          .select('nickname')
          .eq('id', userId)
          .maybeSingle();

      if (response == null) return false; // 아예 프로필이 없으면 false

      final nickname = response['nickname'];
      if (nickname == null) return false;

      final trimmed = nickname.toString().trim();
      return trimmed.isNotEmpty;
    } catch (e) {
      // 오류 발생 시 false로 처리 (안전하게 닉네임 설정 화면으로 이동)
      debugPrint('닉네임 체크 오류: $e');
      return false;
    }
  }

  /// 닉네임으로 사용자 검색
  Future<List<UserModel>> searchUsersByNickname(String nickname) async {
    final response = await _db
        .from('profiles')
        .select('id,nickname,created_at')
        .ilike('nickname', '%$nickname%');

    return (response as List).map((item) => UserModel.fromMap(item)).toList();
  }

  Future<UserProfile?> getProfileById(String userId) async {
    if (userId.isEmpty) {
      debugPrint('getProfileById: 빈 userId로 호출됨');
      return null;
    }

    try {
      final response = await _db
          .from('profiles')
          .select('id,nickname,created_at')
          .eq('id', userId)
          .maybeSingle();

      if (response == null) {
        debugPrint('getProfileById: 프로필이 존재하지 않음');
        return null;
      }

      return UserProfile.fromMap({
        ...response,
        'email': userId == _db.auth.currentUser?.id
            ? _db.auth.currentUser?.email ?? ''
            : ''
      });
    } catch (e) {
      // 네트워크 오류를 '프로필 없음'(null)과 구분할 수 있도록 다시 던집니다.
      debugPrint('getProfileById 에러: $e');
      rethrow;
    }
  }

  /// 닉네임 중복 여부 체크
  Future<bool> isNicknameAvailable(String nickname) async {
    final response = await _db
        .from('profiles')
        .select('nickname')
        .eq('nickname', nickname.trim()) // trim() 추가 권장
        .limit(1);

    // debug print 추가
    debugPrint('닉네임 중복 검사 결과: $response');

    return (response as List).isEmpty; // 결과가 비어있으면 사용 가능(true)
  }

  /// 닉네임 업데이트
  Future<void> updateNickname(String userId, String nickname) async {
    final existing =
        await _db.from('profiles').select('id').eq('id', userId).maybeSingle();

    if (existing == null) {
      // 새 사용자 추가
      await _db.from('profiles').insert({
        'id': userId,
        'email': _db.auth.currentUser?.email,
        'created_at': DateTime.now().toIso8601String(),
        'nickname': nickname.trim(),
      });
    } else {
      // 기존 사용자 정보 갱신
      await _db
          .from('profiles')
          .update({'nickname': nickname.trim()}).eq('id', userId);
    }
  }
}
