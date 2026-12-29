import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_error_message.dart';

class AuthService {
  AuthService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;
  Session? get currentSession => _supabase.auth.currentSession;

  /// 이메일 로그인입니다. 오류는 그대로 던져 ViewModel이 안내 문구로 바꾸게 합니다.
  Future<User?> signInWithPassword(String email, String password) async =>
      (await _supabase.auth
              .signInWithPassword(email: email, password: password))
          .user;

  /// 외부 브라우저로 소셜 로그인을 엽니다. 로그인 창을 열었으면 true입니다.
  Future<bool> signInWithOAuth(OAuthProvider provider) =>
      _supabase.auth.signInWithOAuth(
        provider,
        redirectTo: 'io.supabase.flutter://login-callback',
        authScreenLaunchMode: LaunchMode.externalApplication,
      );

  /// 비밀번호 재설정 메일을 보냅니다. 오류는 그대로 던집니다.
  Future<void> requestPasswordReset(String email) =>
      _supabase.auth.resetPasswordForEmail(email);

  Future<void> signOut() => _supabase.auth.signOut();

  /// 이 기기의 세션만 지웁니다. 계정을 삭제한 뒤에 씁니다.
  Future<void> signOutLocally() =>
      _supabase.auth.signOut(scope: SignOutScope.local);

  User? get currentUser => _supabase.auth.currentUser;

  /// 계정 삭제 Edge Function을 부릅니다. 성공 여부 판단은 호출한 쪽이 합니다.
  Future<FunctionResponse> requestAccountDeletion() =>
      _supabase.functions.invoke(
        'delete-account',
        body: {},
        headers: {
          'Authorization':
              'Bearer ${_supabase.auth.currentSession?.accessToken ?? ''}',
        },
      );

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
        // 가입 직후 더미 장소(init, 0,0)를 넣지 않습니다. 내 장소 목록에 노출되거나
        // insert 실패 시 계정은 만들어지고 가입만 실패로 보이는 문제가 있었습니다.
        return null;
      }

      return "회원가입 실패: 사용자 생성 실패";
    } catch (e) {
      return authErrorMessage(e);
    }
  }
}
