import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../services/community/blocked_word.dart';
import '../../services/profile/user_service.dart';

class NicknameDialogViewModel extends ChangeNotifier {
  final UserService _userService;
  final String userId;

  NicknameDialogViewModel({required this.userId, UserService? userService})
      : _userService = userService ?? UserService();

  bool _disposed = false;
  int _revision = 0;
  String? _checkedNickname;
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

  String _nickname = '';
  String get nickname => _nickname;
  set nickname(String val) {
    _nickname = val;
    _revision++;
    _isChecking = false;
    _isNicknameAvailable = false;
    _checkedNickname = null;
    _error = null;
    _nicknameStatusMessage = null;
    notifyListeners();
  }

  bool _isChecking = false;
  bool get isChecking => _isChecking;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  String? _error;
  String? get error => _error;

  bool _isNicknameAvailable = false;
  bool get isNicknameAvailable => _isNicknameAvailable;

  String? _nicknameStatusMessage;
  String? get nicknameStatusMessage => _nicknameStatusMessage;

  Future<void> checkNicknameAvailability() async {
    if (_nickname.trim().isEmpty) {
      _error = '닉네임을 입력해 주세요.';
      _nicknameStatusMessage = null;
      notifyListeners();
      return;
    }

    final revision = ++_revision;
    final checked = _nickname.trim();
    _isChecking = true;
    _error = null;
    _nicknameStatusMessage = null;
    notifyListeners();

    try {
      final available = await _userService.isNicknameAvailable(checked);
      if (_disposed || revision != _revision) return;
      _checkedNickname = checked;
      _isNicknameAvailable = available;
      _nicknameStatusMessage =
          available ? '사용할 수 있는 닉네임이에요.' : '이미 사용 중인 닉네임이에요.';
    } catch (e) {
      if (_disposed || revision != _revision) return;
      _error = '닉네임을 확인하지 못했어요. 다시 시도해 주세요.';
      _nicknameStatusMessage = null;
      _isNicknameAvailable = false;
    }

    _isChecking = false;
    notifyListeners();
  }

  Future<bool> saveNickname() async {
    if (_nickname.trim().isEmpty) {
      _error = '닉네임을 입력해 주세요.';
      notifyListeners();
      return false;
    }

    if (_isSaving ||
        _isChecking ||
        !_isNicknameAvailable ||
        _checkedNickname != _nickname.trim()) {
      _error = '현재 닉네임의 중복 확인을 완료해 주세요.';
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _error = null;
    notifyListeners();

    try {
      await _userService.updateNickname(userId, _nickname.trim());
      _isSaving = false;
      notifyListeners();
      return true;
    } catch (e) {
      // 원본 에러는 로그에만 남기고, 화면에는 안내 문구만 보여 줍니다.
      debugPrint('닉네임 저장 실패: $e');
      // 중복 확인 뒤 다른 사람이 먼저 같은 닉네임을 저장하면 유니크 제약(23505)에 걸려요.
      _error = e is PostgrestException && e.code == '23505'
          ? '방금 다른 사용자가 쓰기 시작한 닉네임이에요. 다른 닉네임을 입력해 주세요.'
          : blockedWordMessage(e) ?? '닉네임을 저장하지 못했어요. 다시 시도해 주세요.';
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }
}
