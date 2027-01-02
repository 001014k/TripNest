import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;
import '../../services/auth/auth_service.dart';
import 'dart:async';

/// 첫 화면에서 미리 불러올 작업들입니다. 하나가 끝날 때마다 로딩 바가 찹니다.
typedef SplashTasks = List<Future<void>> Function(String userId);

class SplashViewModel extends ChangeNotifier {
  SplashViewModel({AuthService? authService}) : _injectedAuth = authService;
  final AuthService? _injectedAuth;
  // Supabase가 초기화된 뒤에 만들어지도록 처음 쓸 때 준비합니다.
  late final AuthService _auth = _injectedAuth ?? AuthService();
  bool _accountDisposed = false;
  @override
  void notifyListeners() {
    if (!_accountDisposed) super.notifyListeners();
  }

  bool _isLoading = true;
  String? _nextRoute;
  Object? _arguments;

  bool get isLoading => _isLoading;
  String? get nextRoute => _nextRoute;
  Object? get arguments => _arguments;

  /// 실제로 끝난 준비의 비율(0~1)입니다. 1이 되면 다음 화면으로 넘어갑니다.
  double get progress => _progress;
  double _progress = 0;

  static const _sessionChecked = .1, _nicknameChecked = .25;

  /// 응답이 없는 작업 하나가 첫 화면을 붙잡지 않도록 기다리는 최대 시간입니다.
  static const _taskLimit = Duration(seconds: 8);

  void _advance(double value) {
    if (value <= _progress) return;
    _progress = value;
    notifyListeners();
  }

  /// 모두 동시에 시작하고, 끝난 만큼만 진행률을 올립니다.
  /// 실패하거나 너무 오래 걸린 작업은 들어간 화면에서 다시 불러올 수 있어 끝난 것으로 셉니다.
  Future<void> _runTasks(String userId) async {
    final tasks = _tasks?.call(userId) ?? const <Future<void>>[];
    var done = 0;
    await Future.wait([
      for (final task in tasks)
        task.timeout(_taskLimit).catchError((Object error) {
          debugPrint('⚠️ [Splash] 준비 작업 실패: $error');
        }).whenComplete(() => _advance(
            _nicknameChecked + (1 - _nicknameChecked) * ++done / tasks.length)),
    ]);
  }

  StreamSubscription<AuthState>? _authSub;
  SplashTasks? _tasks;

  Future<void> startSplash({SplashTasks? tasks}) async {
    _tasks = tasks;

    _isLoading = true;
    _nextRoute = null;
    _arguments = null;
    _progress = 0;
    notifyListeners();

    // 1. 현재 로그인 상태를 가장 먼저 확인
    final session = _auth.currentSession;

    debugPrint('🔐 [Splash] currentSession: ${session != null}');

    // ============================================================
    // 로그인하지 않은 경우
    // ============================================================
    if (session == null) {
      debugPrint('🚪 [Splash] 로그인되지 않음 → /login_option');

      _nextRoute = '/login_option';
      _progress = 1;
      _isLoading = false;

      notifyListeners();

      _subscribeAuthState();

      return;
    }

    // ============================================================
    // 로그인된 경우
    // ============================================================

    final userId = session.user.id;

    debugPrint('✅ [Splash] 로그인 상태');

    _advance(_sessionChecked);

    try {
      // 2. 닉네임 확인
      final hasNickname = await _auth.hasNickname(userId).timeout(_taskLimit);
      if (_accountDisposed) return;

      debugPrint('👤 [Splash] hasNickname: $hasNickname');

      // ------------------------------------------------------------
      // 닉네임이 없는 경우
      // ------------------------------------------------------------
      if (!hasNickname) {
        debugPrint('📝 [Splash] 닉네임 없음 → /nickname_setup');

        _nextRoute = '/nickname_setup';
        _arguments = userId;
        _progress = 1;

        _isLoading = false;

        notifyListeners();

        return;
      }

      // ------------------------------------------------------------
      // 로그인 + 닉네임 존재
      // ------------------------------------------------------------

      debugPrint('🏠 [Splash] 정상 사용자 → 앱 초기화 시작');

      // 3. 홈에서 쓸 데이터 준비
      _advance(_nicknameChecked);
      await _runTasks(userId);
      if (_accountDisposed) return;

      _nextRoute = '/home';

      debugPrint('🏠 [Splash] → /home');
    } catch (e) {
      debugPrint('❌ [Splash] 초기화 실패: $e');

      // 로그인은 되어 있으므로
      // 초기화 작업 하나가 실패했다고 로그인 화면으로 보내지는 않음
      _nextRoute = '/home';
    }

    if (_accountDisposed) return;
    _progress = 1;
    _isLoading = false;

    notifyListeners();

    // Auth 이벤트 구독
    _subscribeAuthState();
  }

  void _subscribeAuthState() {
    _authSub?.cancel();

    _authSub = _auth.authStateChanges.listen(
      (data) async {
        final event = data.event;
        final session = data.session;

        debugPrint(
          '🔐 [Auth] event=$event, session=${session != null}',
        );

        if (event == AuthChangeEvent.signedIn && session != null) {
          final userId = session.user.id;

          try {
            if (!await _auth.hasNickname(userId)) {
              _nextRoute = '/nickname_setup';
              _arguments = userId;
            } else {
              if (_accountDisposed) return;
              await _runTasks(userId);

              _nextRoute = '/home';
            }

            notifyListeners();
          } catch (e) {
            debugPrint(
              '❌ [Auth] 닉네임 조회 실패: $e',
            );

            _nextRoute = '/home';
            notifyListeners();
          }
        }
      },
    );
  }

  void stopWatchingAuth() {
    _authSub?.cancel();
    _authSub = null;
    _tasks = null;
  }

  @override
  void dispose() {
    _accountDisposed = true;
    stopWatchingAuth();
    super.dispose();
  }
}
