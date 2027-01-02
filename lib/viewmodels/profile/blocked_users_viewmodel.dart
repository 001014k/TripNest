import 'package:flutter/foundation.dart';

import '../../services/community/community_service.dart';

/// 내가 차단한 사람 목록을 보여 주고 차단을 풉니다.
class BlockedUsersViewModel extends ChangeNotifier {
  BlockedUsersViewModel({CommunityService? service})
      : _service = service ?? CommunityService();
  final CommunityService _service;

  List<({String id, String nickname})> users = const [];
  bool isLoading = false, failed = false;
  final Set<String> pending = {};
  bool _disposed = false;

  Future<void> load() async {
    isLoading = true;
    failed = false;
    _notify();
    try {
      users = await _service.fetchBlockedUsers();
    } catch (error) {
      debugPrint('차단 목록 조회 실패: ${error.runtimeType}');
      failed = true;
    }
    isLoading = false;
    _notify();
  }

  Future<bool> unblock(String userId) async {
    if (!pending.add(userId)) return false;
    _notify();
    try {
      await _service.unblockUser(userId);
      users = users.where((user) => user.id != userId).toList();
      return true;
    } catch (error) {
      debugPrint('차단 해제 실패: ${error.runtimeType}');
      return false;
    } finally {
      pending.remove(userId);
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
