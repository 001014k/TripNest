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
