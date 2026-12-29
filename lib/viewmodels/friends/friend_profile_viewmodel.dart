import 'package:flutter/foundation.dart';
import '../../services/friends/friend_shared_list_service.dart';

/// 친구 프로필 화면에서 함께한 리스트와 공유된 장소를 관리합니다.
class FriendProfileViewModel extends ChangeNotifier {
  FriendProfileViewModel(this.friendId, {FriendSharedListService? service})
      : _service = service ?? FriendSharedListService();
  final String friendId;
  final FriendSharedListService _service;

  List<Map<String, dynamic>> lists = [];
  bool loading = true, hasError = false;
  int _revision = 0;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    super.dispose();
  }

  /// 함께한 리스트에 담긴 장소를 하나의 목록으로 펼칩니다.
  List<Map<String, dynamic>> get places => [
        for (final l in lists)
          for (final p in (l['list_bookmarks'] as List? ?? []))
            {'title': p['title'], 'list': l}
      ];

  Future<void> load() async {
    final revision = ++_revision;
    loading = true;
    hasError = false;
    notifyListeners();
    try {
      final result = await _service.fetchSharedLists(friendId);
      if (revision != _revision) return;
      lists = result;
    } catch (_) {
      if (revision == _revision) hasError = true;
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }
}
