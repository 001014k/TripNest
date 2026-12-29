import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/notifications/notification_inbox_service.dart';

/// 알림 목록 화면의 상태(목록·필터·페이지·읽음 처리)를 관리합니다.
class NotificationsViewModel extends ChangeNotifier {
  NotificationsViewModel(
      {SupabaseClient? client, NotificationInboxService? service})
      : _service = service ?? NotificationInboxService(client: client);
  final NotificationInboxService _service;

  final List<Map<String, dynamic>> items = [];

  /// 알림에 연결된 장소입니다. 썸네일을 그릴 때 씁니다. (장소 ID → 장소 정보)
  final Map<String, Map<String, dynamic>> places = {};
  bool loading = true, loadingMore = false, marking = false, hasMore = true;
  String? error;
  NotificationFilter filter = NotificationFilter.all;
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

  static String? markerIdOf(Map<String, dynamic> item) {
    final data = item['data'];
    final id = item['marker_id'] ?? (data is Map ? data['marker_id'] : null);
    return id?.toString();
  }

  /// 칩을 바꾸면 처음부터 다시 불러옵니다.
  Future<void> setFilter(NotificationFilter value) {
    filter = value;
    items.clear();
    hasMore = true;
    return load();
  }

  Future<void> load({bool more = false}) async {
    if (more && (loading || loadingMore || !hasMore)) return;
    final revision = ++_revision;
    if (more) {
      loadingMore = true;
    } else {
      loading = true;
    }
    notifyListeners();
    try {
      final userId = _service.currentUserId;
      if (userId == null) throw StateError('로그인 후 알림을 확인해 주세요.');
      final rows = await _service.fetchPage(
          userId: userId,
          filter: filter,
          after: more && items.isNotEmpty ? items.last : null);
      // 더 최근 요청이 있거나 계정이 바뀌었으면 이 결과는 버립니다.
      if (revision != _revision || _service.currentUserId != userId) return;
      if (!more) items.clear();
      final ids = items.map((n) => n['id']).toSet();
      items.addAll(rows.where((n) => ids.add(n['id'])));
      hasMore = rows.length == NotificationInboxService.pageSize;
      error = null;
      await _loadPlaces(rows, revision);
    } catch (_) {
      if (revision == _revision) {
        error = _service.currentUserId == null
            ? '로그인 후 알림을 확인해 주세요.'
            : '알림을 불러오지 못했어요. 다시 시도해 주세요.';
      }
    } finally {
      if (revision == _revision) {
        loading = false;
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// 새로 받은 알림의 장소를 한 번에 불러옵니다. 실패해도 목록은 그대로 보여 줍니다.
  Future<void> _loadPlaces(
      List<Map<String, dynamic>> rows, int revision) async {
    final ids = rows
        .map(markerIdOf)
        .whereType<String>()
        .where((id) => !places.containsKey(id));
    if (ids.isEmpty) return;
    try {
      final found = await _service.fetchPlaces(ids);
      if (revision == _revision) places.addAll(found);
    } catch (_) {}
  }

  /// 읽음으로 표시합니다. 저장하지 못하면 false를 돌려줍니다.
  Future<bool> markRead(List<Map<String, dynamic>> targets,
      {bool all = false}) async {
    final userId = _service.currentUserId;
    if (userId == null || (!all && targets.isEmpty) || marking) return true;
    marking = true;
    notifyListeners();
    final ids = targets.map((n) => n['id'].toString()).toList();
    try {
      await _service.markRead(userId: userId, ids: all ? null : ids);
      for (final n in items) {
        if (all || ids.contains(n['id'].toString())) n['is_read'] = true;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      marking = false;
      notifyListeners();
    }
  }
}
