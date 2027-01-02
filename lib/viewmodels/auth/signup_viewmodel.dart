import 'package:flutter/material.dart';
import '../../services/auth/auth_service.dart';

class SignupViewModel extends ChangeNotifier {
  final AuthService _authService = AuthService();

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  /// 이메일 확인 없이 가입과 함께 로그인까지 됐으면 true입니다.
  bool get signedIn => _authService.currentSession != null;

  Future<String?> signUp(
      String email, String password, String confirmPassword) async {
    if (_isLoading) return '가입하고 있어요.';
    _isLoading = true;
    if (!_disposed) notifyListeners();

    String? errorMessage =
        await _authService.signUp(email, password, confirmPassword);

    _isLoading = false;
    if (!_disposed) notifyListeners();

    return errorMessage;
  }
}
