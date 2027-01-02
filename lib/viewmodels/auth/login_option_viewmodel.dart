import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, OAuthProvider, SupabaseClient;
import '../../services/auth/auth_service.dart';
import '../../services/auth/auth_error_message.dart';
import '../../services/notifications/notification_service.dart';

class LoginViewModel extends ChangeNotifier {
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  LoginViewModel({SupabaseClient? client})
      : _authService = AuthService(client: client),
        _notificationService = NotificationService(supabase: client);

  final AuthService _authService;
  final NotificationService _notificationService;

  bool _isLoading = false;
  bool _rememberMe = false;
  String _email = '';
  String _password = '';

  /// 이메일·소셜 로그인이 끝나 세션이 생긴 사용자 ID를 알려 줍니다.
  /// 화면은 이 스트림만 보고 다음 화면으로 이동합니다.
  Stream<String> get signedInUserIds => _authService.authStateChanges
      .where((data) =>
          data.event == AuthChangeEvent.signedIn && data.session != null)
      .map((data) => data.session!.user.id);

  /// 약관 동의나 닉네임이 남았으면 그 화면을, 아니면 홈을 돌려줍니다.
  Future<String> entryRoute(String userId) => _authService.entryRoute(userId);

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
      final user = await _authService.signInWithPassword(email, password);

      if (user != null) {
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

  /// 저장된 로그인 정보 불러오기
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
  Future<void> signInWithGoogle() =>
      _signInWithOAuth(OAuthProvider.google, '구글');

  /// 카카오 로그인
  Future<void> signInWithKakao() =>
      _signInWithOAuth(OAuthProvider.kakao, '카카오');

  Future<void> _signInWithOAuth(OAuthProvider provider, String name) async {
    try {
      final success = await _authService.signInWithOAuth(provider);
      if (success) {
        await _notificationService.refreshPushTokenOnLogin();
      }
    } catch (e) {
      debugPrint('$name 로그인 실패: $e');
      rethrow;
    }
  }
}
