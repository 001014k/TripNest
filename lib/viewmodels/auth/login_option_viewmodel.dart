import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth/auth_service.dart';
import '../../services/auth/auth_error_message.dart';
import '../../services/notifications/notification_service.dart';

class LoginViewModel extends ChangeNotifier {
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  LoginViewModel({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client,
        _authService = AuthService(client: client),
        _notificationService = NotificationService(supabase: client);

  final SupabaseClient _client;
  final AuthService _authService;
  final NotificationService _notificationService;

  bool _isLoading = false;
  bool _rememberMe = false;
  String _email = '';
  String _password = '';

  bool get isLoading => _isLoading;
  bool get rememberMe => _rememberMe;
  String get email => _email;
  String get password => _password;

  void setEmail(String value) {
    if (_email == value) return;
    _email = value;
    _notify();
  }

  void setPassword(String value) {
    if (_password == value) return;
    _password = value;
    _notify();
  }

  void setRememberMe(bool value) {
    _rememberMe = value;
    _notify();
  }

  /// 이메일/비밀번호 로그인
  Future<String?> login() async {
    if (_isLoading) return '로그인하고 있어요.';
    if (_email.trim().isEmpty || _password.isEmpty) {
      return "이메일과 비밀번호를 입력하세요.";
    }

    final email = _email.trim();
    final password = _password;
    final remember = _rememberMe;
    _isLoading = true;
    _notify();

    try {
      final res = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (res.user != null) {
        await _authService.saveUserCredentials(email, password, remember);
        await _notificationService.refreshPushTokenOnLogin();
        _password = '';
        return null;
      } else {
        return "로그인 실패";
      }
    } catch (e) {
      return authErrorMessage(e);
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// 저장된 로그인 정보 불러오기 (이 메서드가 없어서 에러 발생)
  Future<void> loadUserPreferences() async {
    final data = await _authService.loadUserCredentials();
    _rememberMe = data['rememberMe'] ?? false;
    _email = data['email'] ?? '';
    _password = data['password'] ?? '';
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// 구글 로그인
  Future<void> signInWithGoogle() async {
    try {
      final success = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.supabase.flutter://login-callback',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );

      if (success) {
        await _notificationService.refreshPushTokenOnLogin();
      }
    } catch (e) {
      debugPrint('구글 로그인 실패: $e');
      rethrow;
    }
  }

  /// 카카오 로그인
  Future<void> signInWithKakao() async {
    try {
      final success = await _client.auth.signInWithOAuth(
        OAuthProvider.kakao,
        redirectTo: 'io.supabase.flutter://login-callback',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );

      if (success) {
        await _notificationService.refreshPushTokenOnLogin();
      }
    } catch (e) {
      debugPrint('카카오 로그인 실패: $e');
      rethrow;
    }
  }
}
