import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_error_message.dart';

class AuthService {
  AuthService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  Future<bool> hasNickname(String userId) async {
    final profile = await _supabase
        .from('profiles')
        .select('nickname')
        .eq('id', userId)
        .maybeSingle();
    final nickname = profile?['nickname'] as String?;
    return nickname != null && nickname.isNotEmpty;
  }

  /// 자동 로그인 정보 저장
  Future<void> saveUserCredentials(
      String email, String password, bool rememberMe) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('password');
    if (rememberMe) {
      await prefs.setBool('remember_me', true);
      await prefs.setString('email', email);
    } else {
      await prefs.remove('remember_me');
      await prefs.remove('email');
    }
  }

  /// 자동 로그인 정보 로드
  Future<Map<String, dynamic>> loadUserCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('password');
    return {
      'rememberMe': prefs.getBool('remember_me') ?? false,
      'email': prefs.getString('email') ?? '',
      'password': '',
    };
  }

  /// Supabase 로그인
  Future<User?> login(String email, String password) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return response.user;
    } catch (e) {
      throw authErrorMessage(e);
    }
  }

  /// 비밀번호 재설정 이메일 보내기
  Future<void> sendPasswordResetEmail(String email) async {
    if (email.isEmpty) {
      throw "이메일을 입력해주세요.";
    }

    try {
      await _supabase.auth.resetPasswordForEmail(email.trim());
    } catch (e) {
      throw authErrorMessage(e);
    }
  }

  /// 회원가입
  Future<String?> signUp(
      String email, String password, String confirmPassword) async {
    if (email.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      return "모든 필드를 입력해주세요.";
    }
    if (password.length < 10) {
      return '비밀번호는 10자 이상 입력해 주세요.';
    }
    if (password != confirmPassword) {
      return "비밀번호가 일치하지 않습니다.";
    }

    try {
      final response = await _supabase.auth.signUp(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user != null) {
        // Supabase의 profiles 테이블에 추가
        await _supabase.from('profiles').insert({
          'id': user.id,
          'email': email,
          'created_at': DateTime.now().toIso8601String(),
        });

        // 마커 초기화용 필드 추가 (선택)
        await _supabase.from('user_markers').insert({
          'user_id': user.id,
          'initialized': true,
          'title': 'init',
          'lat': 0.0,
          'lng': 0.0,
        });

        return null;
      }

      return "회원가입 실패: 사용자 생성 실패";
    } catch (e) {
      return authErrorMessage(e);
    }
  }
}
