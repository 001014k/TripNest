import 'package:flutter/material.dart';
import '../../services/auth/auth_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ForgotPasswordViewModel extends ChangeNotifier {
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
      await Supabase.instance.client.auth.resetPasswordForEmail(email.trim());
      return null; // 성공 시 null 반환
    } catch (e) {
      return authErrorMessage(e);
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }
}
