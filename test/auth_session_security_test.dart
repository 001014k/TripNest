import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fluttertrip/viewmodels/auth/login_option_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertrip/services/auth/secure_session_storage.dart';
import 'package:fluttertrip/services/auth/auth_error_message.dart';

class DelayedStorage extends FlutterSecureStorage {
  final started = Completer<void>();
  final release = Completer<void>();
  String? value;
  @override
  Future<String?> read(
          {required String key,
          AppleOptions? iOptions,
          AndroidOptions? aOptions,
          LinuxOptions? lOptions,
          WebOptions? webOptions,
          AppleOptions? mOptions,
          WindowsOptions? wOptions}) async =>
      value;
  @override
  Future<void> write(
      {required String key,
      required String? value,
      AppleOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      AppleOptions? mOptions,
      WindowsOptions? wOptions}) async {
    started.complete();
    await release.future;
    this.value = value;
  }

  @override
  Future<void> delete(
      {required String key,
      AppleOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      AppleOptions? mOptions,
      WindowsOptions? wOptions}) async {
    value = null;
  }
}

class FailedStorage extends DelayedStorage {
  @override
  Future<void> write(
      {required String key,
      required String? value,
      AppleOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      AppleOptions? mOptions,
      WindowsOptions? wOptions}) async {
    throw StateError('secure storage unavailable');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  test('기존 세션을 보안 저장 후 평문을 제거하고 로그아웃 시 삭제한다', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session', 'legacy-session');
    final storage = SecureSessionStorage(sessionKey: 'session');
    await storage.initialize();
    expect(await storage.accessToken(), 'legacy-session');
    expect(prefs.containsKey('session'), false);
    await storage.removePersistedSession();
    expect(await storage.hasAccessToken(), false);
  });
  test('보안 저장소 세션이 있으면 오래된 평문으로 덮어쓰지 않는다', () async {
    SharedPreferences.setMockInitialValues({'session': 'old'});
    FlutterSecureStorage.setMockInitialValues({'session': 'new'});
    final storage = SecureSessionStorage(sessionKey: 'session');
    await storage.initialize();
    expect(await storage.accessToken(), 'new');
    expect(
        (await SharedPreferences.getInstance()).containsKey('session'), false);
  });
  test('진행 중인 세션 쓰기가 로그아웃 삭제를 뒤집지 않는다', () async {
    final backend = DelayedStorage();
    final storage =
        SecureSessionStorage(sessionKey: 'session', storage: backend);
    await storage.initialize();
    final write = storage.persistSession('pending-session');
    await backend.started.future;
    final logout = storage.removePersistedSession();
    backend.release.complete();
    await Future.wait([write, logout]);
    expect(await storage.hasAccessToken(), false);
  });
  test('보안 저장 실패 시 기존 세션을 삭제하지 않는다', () async {
    SharedPreferences.setMockInitialValues({'session': 'legacy'});
    final storage =
        SecureSessionStorage(sessionKey: 'session', storage: FailedStorage());
    await expectLater(storage.initialize(), throwsStateError);
    expect(
        (await SharedPreferences.getInstance()).getString('session'), 'legacy');
  });
  test('로그인 중복 요청은 서버에 한 번만 전달되고 실패 상세는 숨긴다', () async {
    final response = Completer<http.Response>();
    var calls = 0;
    final client = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) {
      calls++;
      return response.future;
    }));
    addTearDown(client.dispose);
    final model = LoginViewModel(client: client);
    addTearDown(model.dispose);
    model.setEmail('user@example.com');
    model.setPassword('password');
    final first = model.login();
    await Future<void>.delayed(Duration.zero);
    expect(await model.login(), contains('로그인하고 있어요'));
    expect(calls, 1);
    response.complete(http.Response(
        '{"msg":"private backend details","error_code":"invalid_credentials"}',
        400,
        headers: {'content-type': 'application/json'}));
    expect(await first, isNot(contains('private backend details')));
    expect(model.isLoading, false);
  });
  test('인증 오류의 서버 상세와 계정 존재 여부를 노출하지 않는다', () {
    const internal = 'sensitive database details';
    expect(authErrorMessage(const AuthException(internal)),
        isNot(contains(internal)));
    expect(authErrorMessage(const AuthException(internal, statusCode: '429')),
        contains('요청이 많아요'));
    expect(
        authErrorMessage(const AuthException(internal, code: 'user_not_found')),
        authErrorMessage(
            const AuthException(internal, code: 'invalid_credentials')));
  });
}
