import 'package:flutter/material.dart';
import '../../services/auth/auth_error_message.dart';
import '../../services/auth/auth_service.dart';

class ForgotPasswordViewModel extends ChangeNotifier {
  ForgotPasswordViewModel({AuthService? authService})
      : _authService = authService;
  final AuthService? _authService;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<String?> sendPasswordResetEmail(String email) async {
    if (_isLoading) return '요청을 처리하고 있어요.';
    if (email.trim().isEmpty) return "이메일을 입력해주세요.";

    _isLoading = true;
    if (!_disposed) notifyListeners();

    try {
      await (_authService ?? AuthService()).requestPasswordReset(email.trim());
      return null; // 성공 시 null 반환
    } catch (e) {
      return authErrorMessage(e);
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }
}
