import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthState, RealtimeChannel;
import 'dart:async';
import '../../services/friends/friend_service.dart';

/// 친구 요청·수락·거절·삭제의 결과입니다.
/// 화면은 성공 여부를 [ok]로 판단하고, [message]는 사용자에게 보여 주기만 합니다.
/// 안내 문구를 바꿔도 화면 동작이 깨지지 않도록 문구와 성공 여부를 분리했습니다.
class FriendActionResult {
  const FriendActionResult.success(this.message) : ok = true;
  const FriendActionResult.failure(this.message) : ok = false;
  final bool ok;
  final String message;
}

/// 친구 요청 배지·접속 상태·친구 관리를 앱 전체에서 함께 씁니다.
/// DB 조회와 실시간 구독은 [FriendService]가 맡고, 여기서는 상태와 안내 문구만 다룹니다.
class FriendManagementViewModel extends ChangeNotifier
    with WidgetsBindingObserver {
  FriendManagementViewModel({FriendService? service})
      : _service = service ?? FriendService() {
    WidgetsBinding.instance.addObserver(this);
    _watchRequests();
    _authSubscription = _service.authChanges.listen((_) => _watchRequests());
  }
  final FriendService _service;

  bool _realtimeReady = false;
  bool _requestInFlight = false;
  bool _foreground = true;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) unawaited(refreshPendingRequestCount());
  }

  int pendingRequestCount = 0;
  String? _requestUserId;
  RealtimeChannel? _requestChannel;
  StreamSubscription<AuthState>? _authSubscription;
  Timer? _requestPoll;
  bool _disposed = false;
  int _requestRevision = 0;

  void _watchRequests() {
    final userId = _service.currentUserId;
    if (_requestUserId == userId) return;
    _requestUserId = userId;
    _realtimeReady = false;
    _requestRevision++;
    _requestChannel?.unsubscribe();
    _requestChannel = null;
    _requestPoll?.cancel();
    pendingRequestCount = 0;
    if (!_disposed) notifyListeners();
    if (userId == null) return;
    _requestChannel = _service.watchReceivedRequests(userId,
        onChange: refreshPendingRequestCount, onStatus: (subscribed) {
      if (_disposed || userId != _requestUserId) return;
      _realtimeReady = subscribed;
    });
    unawaited(refreshPendingRequestCount());
    // 이 테이블에서 실시간 구독을 사용할 수 없는 경우에도 갱신합니다.
    _requestPoll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_realtimeReady && _foreground) {
        unawaited(refreshPendingRequestCount());
      }
    });
  }

  Future<void> refreshPendingRequestCount() async {
    final userId = _requestUserId;
    if (userId == null || _disposed || _requestInFlight || !_foreground) return;
    _requestInFlight = true;
    final revision = ++_requestRevision;
    try {
      final count = await _service.countPendingRequests(userId);
      if (_disposed ||
          revision != _requestRevision ||
          userId != _requestUserId) {
        return;
      }
      if (pendingRequestCount != count) {
        pendingRequestCount = count;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('친구 요청 배지 조회 실패: $e');
    } finally {
      _requestInFlight = false;
      if (!_disposed && userId != _requestUserId) {
        unawaited(refreshPendingRequestCount());
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _requestPoll?.cancel();
    _requestChannel?.unsubscribe();
    unsubscribePresence();
    super.dispose();
  }

  Set<String> onlineUserIds = {};
  RealtimeChannel? _presenceChannel;
  String get currentUserId => _service.currentUserId ?? '';

  void subscribeToPresence() {
    if (_presenceChannel != null) return;
    _presenceChannel = _service.joinPresence(
        me: () => currentUserId,
        onChange: (ids) {
          onlineUserIds = ids;
          notifyListeners();
        });
  }

  void unsubscribePresence() {
    _presenceChannel?.unsubscribe();
    _presenceChannel = null;
  }

  // 친구 요청 보내기
  Future<FriendActionResult> sendFriendRequest(String nickname) async {
    FriendActionResult fail(String message) =>
        FriendActionResult.failure(message);
    if (currentUserId.isEmpty) return fail('로그인이 필요해요.');
    try {
      final toUserId = await _service.findUserIdByNickname(nickname);
      if (toUserId == null) return fail('사용자를 찾을 수 없어요.');
      if (toUserId == currentUserId) {
        return fail('나에게는 친구 요청을 보낼 수 없어요.');
      }
      final requested =
          await _service.hasRequestBetween(currentUserId, toUserId);
      final friends = await _service.areFriends(currentUserId, toUserId);
      if (requested) return fail('이미 친구 요청을 보냈어요.');
      if (friends) return fail('이미 친구예요.');
      await _service.sendRequest(from: currentUserId, to: toUserId);
      return const FriendActionResult.success('친구 요청을 보냈어요.');
    } catch (e) {
      debugPrint('친구 요청 실패: $e');
      return fail('요청을 처리하지 못했어요. 다시 시도해 주세요.');
    }
  }

  // 받은 친구 요청 리스트 조회 (보낸 사람 정보 포함)
  Future<List<Map<String, dynamic>>> getReceivedFriendRequests() async {
    try {
      return await _service.fetchReceivedRequests(currentUserId);
    } catch (e) {
      debugPrint('오류 발생: $e');
      return [];
    }
  }

  // 친구 요청 수락
  Future<FriendActionResult> acceptFriendRequest(String requesterId) =>
      _respond(requesterId, accept: true);

  // 친구 요청 거절
  Future<FriendActionResult> declineFriendRequest(String requesterId) =>
      _respond(requesterId, accept: false);

  Future<FriendActionResult> _respond(String requesterId,
      {required bool accept}) async {
    try {
      await _service.respondToRequest(requesterId, accept: accept);
      await refreshPendingRequestCount();
      return FriendActionResult.success(
          accept ? '친구 요청을 수락했어요.' : '친구 요청을 거절했어요.');
    } catch (e) {
      debugPrint('친구 요청 응답 실패: $e');
      return const FriendActionResult.failure('요청을 처리하지 못했어요. 다시 시도해 주세요.');
    }
  }

  // 친구 목록 조회 (접속 상태 포함)
  Future<List<Map<String, dynamic>>> getFriendsList() async => [
        for (final friend in await _service.fetchFriends(currentUserId))
          {
            'id': friend.id,
            'nickname': friend.nickname,
            'is_online': onlineUserIds.contains(friend.id),
          }
      ];

  // 친구 삭제
  final _removingFriends = <String>{};
  Future<FriendActionResult> removeFriend(String friendId) async {
    if (!_removingFriends.add(friendId)) {
      return const FriendActionResult.failure('친구 관계를 정리하고 있어요.');
    }
    try {
      await _service.removeFriend(friendId);
      notifyListeners();
      return const FriendActionResult.success(
          '친구를 삭제했어요. 함께 편집하던 리스트 권한도 해제했어요.');
    } catch (e) {
      debugPrint('친구 삭제 오류: $e');
      return const FriendActionResult.failure('친구를 삭제하지 못했어요. 다시 시도해 주세요.');
    } finally {
      _removingFriends.remove(friendId);
    }
  }
}
