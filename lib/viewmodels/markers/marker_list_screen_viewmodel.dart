import '../../services/markers/marker_service.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

class MarkerListViewModel extends ChangeNotifier {
  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final SupabaseClient _client;
  late final MarkerService _service = MarkerService(client: _client);
  bool isLoading = false;
  String? errorMessage;
  int _revision = 0;
  final Set<String> _deleted = {}, _deleting = {};
  List<Map<String, dynamic>> markers = [];

  MarkerListViewModel(SupabaseClient client) : _client = client;

  String? get _currentUserId => _service.currentUserId;

  Future<void> fetchMarkers() async {
    final revision = ++_revision;
    _deleted.clear();
    isLoading = true;
    notifyListeners();

    try {
      final userId = _currentUserId;
      if (userId == null) {
        markers = [];
        return;
      }

      final data = await _service.fetchOwnMarkers(userId,
          isCancelled: () => _accountDisposed || revision != _revision);
      if (_accountDisposed ||
          revision != _revision ||
          _currentUserId != userId) {
        return;
      }
      errorMessage = null;
      markers = data
          .where((m) =>
              !_deleted.contains(m['id']) && !_deleting.contains(m['id']))
          .toList()
        ..sort((a, b) =>
            b['created_at'].toString().compareTo(a['created_at'].toString()));
    } catch (e) {
      if (!_accountDisposed && revision == _revision) {
        errorMessage = '저장한 장소를 불러오지 못했어요.';
      }
    } finally {
      if (revision == _revision) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> deleteMarker(String markerId) async {
    if (!_deleting.add(markerId)) return false;
    ++_revision;
    isLoading = false;
    try {
      final userId = _currentUserId;
      if (userId == null) return false;

      if (!await _service.deleteOwnMarker(userId, markerId)) {
        throw StateError('삭제하지 못했어요.');
      }
      ++_revision;
      isLoading = false;
      _deleted.add(markerId);

      // 성공적으로 삭제되면 리스트에서 제거
      markers.removeWhere((m) => m['id'] == markerId);
      notifyListeners();

      return true;
    } catch (e) {
      debugPrint('deleteMarker error: $e');
      _deleting.remove(markerId);
      await fetchMarkers();
      return false;
    } finally {
      _deleting.remove(markerId);
    }
  }

  Future<bool> renameMarker(String id, String title) async {
    final owner = _currentUserId;
    if (owner == null || title.trim().isEmpty) return false;
    // 바꾸지 않은 이름을 저장하면 Google에서 받은 이름이 DB에 남습니다.
    if (markers.any((m) => m['id'] == id && m['title'] == title.trim())) {
      return true;
    }
    try {
      final renamed = await _service.renameOwnMarker(owner, id, title.trim());
      if (_accountDisposed || _currentUserId != owner) {
        return false;
      }
      if (!renamed) return false;
      // 리스트의 제목 복사본(list_bookmarks)은 DB 트리거
      // sync_list_bookmark_copies가 모든 리스트에 맞춰 줍니다.
      ++_revision;
      isLoading = false;
      for (final marker in markers) {
        if (marker['id'] == id) marker['title'] = title.trim();
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _accountDisposed = true;
    super.dispose();
  }
}
