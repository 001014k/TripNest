import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import '../../models/lists/list_model.dart';
import '../../services/lists/list_access_service.dart';
import '../../services/lists/list_service.dart';

class ListViewModel extends ChangeNotifier {
  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final ListService _service;
  int _loadRevision = 0;
  final _deletedIds = <String>{};
  final _deletingIds = <String>{};

  List<ListModel> lists = [];
  bool isLoading = false; // 초기 false로 변경
  String? errorMessage;

  // 생성할 때는 불러오지 않고, 화면이나 앱 시작 때 loadLists를 부릅니다.
  ListViewModel(
      {SupabaseClient? client, ListService? service, ListAccessService? access})
      : _service = service ?? ListService(client: client),
        _access = access ?? ListAccessService(client: client);
  final ListAccessService _access;

  /// 리스트 관리 시트를 열 때마다 최신 역할을 확인합니다.
  /// 목록을 불러온 뒤 주인이 바뀌었을 수도 있기 때문입니다.
  Future<bool> isOwner(String listId) => _access.isOwner(listId);

  /// 요청을 보낸 뒤 계정이 바뀌었는지 확인할 때 씁니다.
  bool _sameUser(String userId) => _service.currentUserId == userId;

  Future<void> loadLists() async {
    final userId = _service.currentUserId;
    if (userId == null || _accountDisposed) return;
    final revision = ++_loadRevision;

    try {
      isLoading = true;
      notifyListeners();

      errorMessage = null;
      final response = await _service.fetchSummaries();
      if (_accountDisposed || revision != _loadRevision || !_sameUser(userId)) {
        return;
      }
      lists = [
        for (final row in response)
          if (!_deletedIds.contains(row['id']) &&
              !_deletingIds.contains(row['id']))
            ListModel(
              id: row['id'],
              name: row['name'],
              createdAt: DateTime.parse(row['created_at']),
              markerCount: (row['marker_count'] as num).toInt(),
              collaboratorCount: (row['collaborator_count'] as num).toInt(),
              keywords: List<String>.from(row['keywords'] ?? []),
              isOwner: row['user_id'] == userId,
              coverTitle: row['cover_title'],
            )
      ];
    } catch (e) {
      if (!_accountDisposed && revision == _loadRevision && _sameUser(userId)) {
        errorMessage = '리스트를 불러오지 못했어요. 다시 시도해 주세요.';
      }
    } finally {
      if (!_accountDisposed && revision == _loadRevision && _sameUser(userId)) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> createList(String name) async {
    final userId = _service.currentUserId;
    if (userId == null) {
      errorMessage = '로그인이 필요해요.';
      notifyListeners();
      return;
    }

    try {
      await _service.addList(userId, name);
      await loadLists();
    } catch (e) {
      // 원본 에러는 로그에만 남기고, 화면에는 안내 문구만 보여 줍니다.
      debugPrint('리스트 생성 실패: $e');
      errorMessage = '리스트를 만들지 못했어요. 다시 시도해 주세요.';
      notifyListeners();
    }
  }

  Future<void> deleteList(String listId) async {
    final userId = _service.currentUserId;
    if (userId == null) {
      errorMessage = '로그인이 필요해요.';
      notifyListeners();
      return;
    }

    if (_accountDisposed || !_deletingIds.add(listId)) return;
    _loadRevision++;
    isLoading = false;
    errorMessage = null;
    notifyListeners();
    try {
      final deleted = await _service.deleteOwnList(listId, userId);
      if (!deleted) throw StateError('리스트를 삭제하지 못했어요.');
      if (_accountDisposed || !_sameUser(userId)) return;
      _loadRevision++;
      _deletedIds.add(listId);
      lists.removeWhere((list) => list.id == listId);
      isLoading = false;
    } catch (_) {
      if (_accountDisposed || !_sameUser(userId)) return;
      _deletingIds.remove(listId);
      await loadLists();
      if (!_accountDisposed && _sameUser(userId)) {
        errorMessage = '리스트를 삭제하지 못했어요. 다시 시도해 주세요.';
      }
    } finally {
      _deletingIds.remove(listId);
      if (!_accountDisposed && _sameUser(userId)) {
        notifyListeners();
      }
    }
  }

  Future<void> decrementCollaboratorCount(String listId) async {
    // lists에서 해당 리스트 찾아 collaboratorCount 감소
    final index = lists.indexWhere((list) => list.id == listId);
    if (index != -1) {
      final currentList = lists[index];

      lists[index] = currentList.copyWith(
        collaboratorCount: currentList.collaboratorCount > 0
            ? currentList.collaboratorCount - 1
            : 0,
      );

      notifyListeners();
    }
  }

  @override
  void dispose() {
    _accountDisposed = true;
    _loadRevision++;
    super.dispose();
  }
}
