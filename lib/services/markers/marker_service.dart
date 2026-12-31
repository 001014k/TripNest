import '../notifications/notification_service.dart';
import '../places/place_reference.dart';
import '../places/place_text_resolver.dart';
import 'package:flutter/foundation.dart';
import '../infrastructure/database_helper.dart';
import '../infrastructure/paged_rows.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MarkerService {
  final DatabaseHelper _dbHelper;
  MarkerService(
      {SupabaseClient? client,
      DatabaseHelper? database,
      Future<void> Function(String listId, String markerId, String title)?
          notifyAdded})
      : _dbHelper = database ?? DatabaseHelper(),
        supabase = client ?? Supabase.instance.client,
        _notifyAdded = notifyAdded;
  final SupabaseClient supabase;
  final Future<void> Function(String, String, String)? _notifyAdded;

  String? get currentUserId => supabase.auth.currentUser?.id;

  /// 내 저장 장소를 모두 가져옵니다. 리스트에 담을 장소를 고를 때 씁니다.
  Future<List<Map<String, dynamic>>> fetchOwnMarkersForPicker(String userId,
          {bool Function()? isCancelled}) async =>
      PlaceTextResolver.shared.fill(await loadRowsById(
          () => supabase
              .from('user_markers')
              .select('id,title,address,keyword,lat,lng')
              .eq('user_id', userId),
          isCancelled: isCancelled));

  /// 같은 좌표(약 1m 이내)에 있는 내 저장 장소입니다. (id, title, address)
  Future<List<Map<String, dynamic>>> findOwnMarkersAt(
          String userId, double lat, double lng) async =>
      PlaceTextResolver.shared.fill(await supabase
          .from('user_markers')
          .select('id, title, address')
          .eq('user_id', userId)
          .isFilter('deleted_at', null)
          .gte('lat', lat - .00001)
          .lte('lat', lat + .00001)
          .gte('lng', lng - .00001)
          .lte('lng', lng + .00001));

  /// 지도 시트에 보여 줄 장소 정보와 주인 ID입니다.
  Future<Map<String, dynamic>?> loadMarkerWithOwner(String markerId) async =>
      PlaceTextResolver.shared.fillOne(await supabase
          .from('user_markers')
          .select('title, address, keyword, user_id')
          .eq('id', markerId)
          .maybeSingle());

  /// 저장한 장소 화면에 보여 줄 내 장소(삭제되지 않은 것)입니다.
  Future<List<Map<String, dynamic>>> fetchOwnMarkers(String userId,
          {bool Function()? isCancelled}) async =>
      PlaceTextResolver.shared.fill(await loadRowsById(
          () => supabase
              .from('user_markers')
              .select(
                  'id, title, address, keyword, created_at, lat, lng, marker_image_path')
              .eq('user_id', userId)
              .isFilter('deleted_at', null),
          isCancelled: isCancelled));

  /// 내 장소를 지우고, 실제로 지워진 행이 있으면 true를 돌려줍니다.
  Future<bool> deleteOwnMarker(String userId, String markerId) async {
    final deleted = await supabase
        .from('user_markers')
        .delete()
        .eq('id', markerId)
        .eq('user_id', userId)
        .select('id');
    return deleted.isNotEmpty;
  }

  /// 내 장소 이름을 바꾸고, 실제로 바뀐 행이 있으면 true를 돌려줍니다.
  Future<bool> renameOwnMarker(String userId, String id, String title) async {
    final rows = await supabase
        .from('user_markers')
        .update({'title': title})
        .eq('id', id)
        .eq('user_id', userId)
        .isFilter('deleted_at', null)
        .select('id');
    return rows.isNotEmpty;
  }

  /// 내 장소에 저장된 메모 원본입니다. 장소 ID 표기를 주소로 바꾸지 않습니다.
  Future<String> loadOwnMemo(String userId, String id) async {
    final row = await supabase
        .from('user_markers')
        .select('snippet')
        .eq('id', id)
        .eq('user_id', userId)
        .isFilter('deleted_at', null)
        .single();
    return row['snippet']?.toString() ?? '';
  }

  /// 내 장소의 메모를 바꾸고, 실제로 바뀐 행이 있으면 true를 돌려줍니다.
  /// 리스트의 메모 복사본은 DB 트리거 sync_list_bookmark_copies가 맞춥니다.
  Future<bool> updateOwnMemo(String userId, String id, String memo) async {
    final rows = await supabase
        .from('user_markers')
        .update({'snippet': memo})
        .eq('id', id)
        .eq('user_id', userId)
        .isFilter('deleted_at', null)
        .select('id');
    return rows.isNotEmpty;
  }

  /// 이 장소가 담긴 리스트 목록(id, name)입니다.
  Future<List<Map<String, String>>> fetchListsContaining(
      String markerId) async {
    final rows = await supabase
        .from('list_bookmarks')
        .select('list_id, lists(id, name)')
        .eq('marker_id', markerId);
    final unique = <String, Map<String, String>>{};
    for (final row in rows) {
      final list = row['lists'];
      if (list is Map && list['id'] != null && list['name'] != null) {
        final id = list['id'].toString();
        unique[id] = {'id': id, 'name': list['name'].toString()};
      }
    }
    return unique.values.toList();
  }

  Future<Map<String, dynamic>?> loadMarkerDetail(String markerId) async =>
      PlaceTextResolver.shared.fillOne(
          await supabase
              .from('user_markers')
              .select('title, address, keyword, snippet, user_id, lat, lng')
              .eq('id', markerId)
              .maybeSingle(),
          addresses: const ['address', 'snippet']);

  Future<void> deleteUserMarker(String markerId) async {
    final user = supabase.auth.currentUser;
    if (user == null) throw StateError('로그인이 필요해요.');
    // 삭제된 행을 돌려받아, 권한 등으로 아무것도 지워지지 않은 경우를 실패로 처리합니다.
    final deleted = await supabase
        .from('user_markers')
        .delete()
        .eq('user_id', user.id)
        .eq('id', markerId)
        .select('id');
    if (deleted.isEmpty) throw StateError('장소를 삭제하지 못했어요.');
  }

  Future<bool> createUserMarker({
    required String id,
    required String? title,
    required String? snippet,
    required double latitude,
    required double longitude,
    required String keyword,
    required String imagePath,
    required String address,
    String? listId,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) return false;
    await supabase.rpc('create_user_marker_atomic', params: {
      'p_id': id,
      'p_title': title,
      'p_snippet': snippet,
      'p_lat': latitude,
      'p_lng': longitude,
      'p_keyword': keyword,
      'p_image_path': imagePath,
      'p_address': address,
      'p_list_id': listId,
    });
    // 데이터베이스 저장이 완료된 뒤 알림 전송을 시도합니다.
    if (listId != null) {
      final notifiedTitle = PlaceReference.visible(title, fallback: '장소');
      try {
        if (_notifyAdded != null) {
          await _notifyAdded(listId, id, notifiedTitle);
        } else {
          await NotificationService(supabase: supabase).notifyMarkerAddedToList(
              listId: listId, markerId: id, markerTitle: notifiedTitle);
        }
      } catch (_) {
        debugPrint('장소 저장 완료, 알림 전송 실패');
      }
    }
    return true;
  }

  /// 예전 버전 앱이 기기(SQLite)에 남긴 오프라인 장소를 서버로 옮기는 이관 전용 경로입니다.
  /// 현재 앱은 오프라인 저장을 하지 않으므로 새 행은 생기지 않습니다.
  static final Map<String, Future<void>> _syncing = {};
  Future<void> syncOfflineMarkers() {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return Future.value();
    final existing = _syncing[userId];
    if (existing != null) return existing;
    final request = _syncOfflineMarkers(userId);
    _syncing[userId] = request;
    return request.whenComplete(() {
      if (identical(_syncing[userId], request)) _syncing.remove(userId);
    });
  }

  Future<void> _syncOfflineMarkers(String userId) async {
    final rows = await _dbHelper.getUnsyncedMarkers(userId);
    for (final row in rows) {
      if (supabase.auth.currentUser?.id != userId) return;
      try {
        await supabase.rpc('create_user_marker_atomic', params: {
          'p_id': row['id'],
          'p_title': row['title'],
          'p_snippet': row['description'] ?? '',
          'p_lat': row['latitude'],
          'p_lng': row['longitude'],
          'p_keyword': '기타',
          'p_image_path': '',
          'p_address': '',
          'p_list_id': null,
        }).timeout(const Duration(seconds: 15));
        await _dbHelper.updateMarkerSyncStatus(row['id'] as String, userId);
      } catch (_) {
        // 재시도해도 중복 처리되지 않도록 원본 행을 유지하며, 저장 실패를 동기화 완료로 표시하지 않습니다.
        debugPrint('오프라인 장소 동기화 보류');
      }
    }
  }

  Future<List<Map<String, dynamic>>> getRecentMarkers({int limit = 3}) async {
    final user = supabase.auth.currentUser;
    if (user == null) return [];

    final userId = user.id;

    try {
      final response = await supabase
          .from('user_markers')
          .select()
          .eq('user_id', userId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(limit);

      // response는 List<Map<String, dynamic>> 타입임
      return await PlaceTextResolver.shared.fill(
          (response as List).cast<Map<String, dynamic>>(),
          addresses: const ['address', 'snippet']);
    } catch (_) {
      rethrow;
    }
  }
}
