import '../../services/lists/collaborator_service.dart';
import '../../services/lists/list_access_service.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../models/lists/collaborator_model.dart';

class CollaboratorViewModel extends ChangeNotifier {
  CollaboratorViewModel(
      {CollaboratorService? service, ListAccessService? access})
      : _injected = service,
        _access = access ?? ListAccessService();
  final ListAccessService _access;

  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  final CollaboratorService? _injected;
  // 앱 시작 때 Provider로 만들어지므로, 서비스는 처음 쓸 때 준비합니다.
  late final CollaboratorService _service = _injected ?? CollaboratorService();

  List<Collaborator> _collaborators = [];
  List<Collaborator> get collaborators => _collaborators;

  List<Map<String, String>> _friends = [];
  List<Map<String, String>> get friends => _friends;

  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool get hasError => _errorMessage != null && _errorMessage!.isNotEmpty;
  String? get error => _errorMessage;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String? message) {
    if (_errorMessage == message) return;
    _errorMessage = message;
    notifyListeners();
  }

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? get currentUserId => _service.currentUserId;

  String? _listOwnerId;
  String? _listOwnerNickname;
  bool _isCurrentUserOwner = false;

  String? get listOwnerId => _listOwnerId;
  String? get listOwnerNickname => _listOwnerNickname;
  bool get isCurrentUserOwner => _isCurrentUserOwner;

  Future<void> loadListOwner(String listId) async {
    try {
      final owner = await _service.fetchListOwner(listId);
      _listOwnerId = owner.ownerId;
      _listOwnerNickname = owner.nickname;

      final currentUid = currentUserId;
      _isCurrentUserOwner = currentUid != null && currentUid == _listOwnerId;

      notifyListeners();
    } catch (e) {
      // 에러 처리 (필요 시)
    }
  }

  /// 협업자 닉네임으로 추가 (친구 목록에서 초대 시 사용)
  Future<bool> addCollaborator(String listId, String nickname,
      {String role = 'guest'}) async {
    _setLoading(true);
    _setError(null);

    final currentUid = currentUserId;
    if (currentUid == null) {
      _setError('로그인이 필요해요.');
      _setLoading(false);
      return false;
    }

    try {
      if (!['guest', 'editor'].contains(role) ||
          !await _access.isOwner(listId)) {
        throw StateError('리스트 주인만 초대할 수 있어요.');
      }
      final collaboratorId = await _service.findUserIdByNickname(nickname);
      if (collaboratorId == null) {
        _setError('없는 닉네임이에요.');
        _setLoading(false);
        return false;
      }

      if (await _service.isMember(listId, collaboratorId)) {
        _setError('이미 함께 편집하고 있는 친구예요.');
        _setLoading(false);
        return false;
      }

      await _service.addMember(
        listId: listId,
        userId: collaboratorId,
        invitedBy: currentUid,
        role: role,
      );
      await getCollaborators(listId);
      await getFriends(listId);

      _setLoading(false);
      return true;
    } on PostgrestException catch (e) {
      // 동시에 두 번 초대하면 DB 유니크 제약(23505)에 걸릴 수 있습니다.
      // 친구가 아니면 DB 검사(23514)에 걸립니다.
      _setError(switch (e.code) {
        '23505' => '이미 함께 편집하고 있는 친구예요.',
        '23514' => '친구만 초대할 수 있어요.',
        _ => '친구를 초대하지 못했어요. 다시 시도해 주세요.',
      });
      _setLoading(false);
      return false;
    } catch (e) {
      _setError(e is StateError ? e.message : '친구를 초대하지 못했어요. 다시 시도해 주세요.');
      _setLoading(false);
      return false;
    }
  }

  /// 협업자 목록 조회 - nickname, role, user_id 포함
  Future<void> getCollaborators(String listId) async {
    _setLoading(true);
    _setError(null);

    try {
      _collaborators = await _service.fetchCollaborators(listId);
      _setLoading(false);
    } catch (e) {
      debugPrint('협업자 목록 조회 실패: $e');
      _setError('함께하는 친구 목록을 불러오지 못했어요. 다시 시도해 주세요.');
      _collaborators = [];
      _setLoading(false);
    }
  }

  /// 친구 목록 조회 (초대 가능한 친구만)
  Future<void> getFriends(String listId) async {
    _setLoading(true);
    _setError(null);

    final currentUserId = this.currentUserId;
    if (currentUserId == null) {
      _setError('로그인이 필요해요.');
      _setLoading(false);
      return;
    }

    try {
      _friends = await _service.fetchInvitableFriends(listId, currentUserId);
      _setLoading(false);
    } catch (e) {
      // 원본 에러(테이블·정책 이름 등)는 로그에만 남기고, 화면에는 안내 문구만 보여 줍니다.
      debugPrint('초대 가능한 친구 조회 실패: $e');
      _setError('친구 목록을 불러오지 못했어요. 다시 시도해 주세요.');
      _friends = [];
      _setLoading(false);
    }
  }

  Future<bool> changeRole(String listId, String userId, String role) async {
    if (!['guest', 'editor'].contains(role)) return false;
    try {
      if (!await _access.isOwner(listId)) return false;
      if (!await _service.changeRole(listId, userId, role)) return false;
      await getCollaborators(listId);
      return true;
    } catch (_) {
      _setError('역할을 바꾸지 못했어요. 다시 시도해 주세요.');
      return false;
    }
  }

  Future<bool> removeCollaborator(String listId, String userId) async {
    try {
      if (!await _access.isOwner(listId)) return false;
      await _service.removeMember(listId, userId);
      await getCollaborators(listId);
      await getFriends(listId);

      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  @override
  void dispose() {
    _accountDisposed = true;
    super.dispose();
  }
}
