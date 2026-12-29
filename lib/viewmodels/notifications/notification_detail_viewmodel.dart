import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/notifications/notification_inbox_service.dart';

/// 알림 상세 화면에 필요한 보낸 사람·장소·리스트·친구 요청을 불러옵니다.
class NotificationDetailViewModel extends ChangeNotifier {
  NotificationDetailViewModel(this.item,
      {SupabaseClient? client, NotificationInboxService? service})
      : _service = service ?? NotificationInboxService(client: client);
  final Map<String, dynamic> item;
  final NotificationInboxService _service;

  Map<String, dynamic>? actor, place, list, request, cover;
  bool loading = true;
  String? error;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Map<String, dynamic> get data =>
      item['data'] is Map ? Map<String, dynamic>.from(item['data']) : {};
  String? id(String key) => (item[key] ?? data[key])?.toString();
  String get type => item['type']?.toString() ?? '';
  bool get isFriend => type.startsWith('friend');

  /// 일부만 실패해도 나머지 정보는 보여 주고, 다시 시도 안내만 남깁니다.
  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    Future<void> attempt(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {
        error = '일부 정보를 불러오지 못했어요. 다시 시도해 주세요.';
      }
    }

    final actorId = id('actor_id'), markerId = id('marker_id');
    final listId = id('list_id');
    await Future.wait([
      attempt(() async {
        if (actorId != null) actor = await _service.fetchProfile(actorId);
      }),
      attempt(() async {
        if (markerId != null) place = await _service.fetchPlace(markerId);
      }),
      attempt(() async {
        if (listId == null) return;
        list = await _service.fetchList(listId);
        cover = await _service.fetchListCover(listId);
      }),
      attempt(() async {
        final requestId = data['request_id'];
        if (!isFriend || requestId == null) return;
        request = await _service.fetchReceivedFriendRequest(requestId);
      }),
    ]);
    loading = false;
    notifyListeners();
  }

  /// 수락·거절 직전에 요청이 아직 이 사람의 대기 중 요청인지 다시 확인합니다.
  /// 처리할 수 없는 상태면 null을 돌려줍니다.
  Future<Map<String, dynamic>?> pendingRequest() async {
    final requestId = data['request_id'];
    if (requestId == null) return null;
    final current = await _service.fetchReceivedFriendRequest(requestId);
    if (current == null ||
        current['status'] != 'pending' ||
        current['requester_id'] != id('actor_id')) {
      return null;
    }
    return current;
  }
}
