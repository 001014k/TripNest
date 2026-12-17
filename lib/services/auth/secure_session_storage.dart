import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 모바일 인증 세션은 일반 설정 저장소 대신 기기 보안 저장소에 보관합니다.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage(
      {required this.sessionKey, FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                  accessibility:
                      KeychainAccessibility.first_unlock_this_device),
              mOptions: MacOsOptions(usesDataProtectionKeychain: false),
            );

  final String sessionKey;
  final FlutterSecureStorage _storage;
  late SharedPreferences _preferences;
  Future<void> _pending = Future<void>.value();

  // 갱신과 로그아웃 삭제를 순서대로 실행해 오래된 세션이 되살아나지 않게 합니다.
  Future<void> _serialize(Future<void> Function() operation) {
    final next = _pending.then((_) => operation());
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  @override
  Future<void> initialize() async {
    _preferences = await SharedPreferences.getInstance();
    final legacy = _preferences.getString(sessionKey);
    final secure = await _storage.read(key: sessionKey);
    if (secure == null && legacy != null) {
      await _storage.write(key: sessionKey, value: legacy);
      // 저장 확인 후에만 이전 평문을 삭제합니다.
      if (await _storage.read(key: sessionKey) != legacy) {
        throw StateError('로그인 정보를 안전하게 저장하지 못했어요.');
      }
    }
    await _preferences.remove(sessionKey);
  }

  @override
  Future<String?> accessToken() async {
    await _pending;
    return _storage.read(key: sessionKey);
  }

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<void> persistSession(String persistSessionString) =>
      _serialize(() async {
        await _storage.write(key: sessionKey, value: persistSessionString);
        await _preferences.remove(sessionKey);
      });

  @override
  Future<void> removePersistedSession() => _serialize(() async {
        await _storage.delete(key: sessionKey);
        await _preferences.remove(sessionKey);
      });
}
