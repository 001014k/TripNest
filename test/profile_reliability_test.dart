import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/profile/userprofile_model.dart';
import 'package:fluttertrip/services/profile/user_service.dart';
import 'package:fluttertrip/viewmodels/profile/profile_viewmodel.dart';

class _FakeUserService extends UserService {
  Object? statsError;
  Object? profileError;
  UserProfile? profile;
  Completer<void>? gate;
  int statsCalls = 0;

  @override
  Future<Map<String, int>> getUserStats(String userId) async {
    statsCalls++;
    await gate?.future;
    if (statsError != null) throw statsError!;
    return {'markers': 3, 'lists': 2, 'friends': 1, 'shared_links': 4};
  }

  @override
  Future<UserProfile?> getProfileById(String userId) async {
    if (profileError != null) throw profileError!;
    return profile;
  }
}

void main() {
  group('로그아웃', () {
    test('푸시 기기 해제가 실패해도 로그아웃을 진행한다', () async {
      var signedOut = false;
      final ok = await ProfileViewModel(userService: _FakeUserService())
          .signOut(
              detachDevice: () async => throw Exception('offline'),
              signOutUser: () async => signedOut = true,
              hasSession: () => !signedOut);
      expect(ok, isTrue);
      expect(signedOut, isTrue);
    });

    test('기기 세션이 지워졌다면 서버 통보 실패도 성공으로 본다', () async {
      final ok = await ProfileViewModel(userService: _FakeUserService())
          .signOut(
              detachDevice: () async {},
              signOutUser: () async => throw Exception('offline'),
              hasSession: () => false);
      expect(ok, isTrue);
    });

    test('세션이 남아 있으면 실패로 알린다', () async {
      final ok = await ProfileViewModel(userService: _FakeUserService())
          .signOut(
              detachDevice: () async {},
              signOutUser: () async => throw Exception('fail'),
              hasSession: () => true);
      expect(ok, isFalse);
    });
  });

  group('프로필 조회', () {
    test('프로필 행이 없어도 오류 화면 대신 기본 이름으로 표시한다', () async {
      final vm = ProfileViewModel(userService: _FakeUserService());
      await vm.fetchUserStats('user-1');
      expect(vm.errorMessage, isNull);
      expect(vm.nickname, isNull);
      expect(vm.stats?['markers'], 3);
    });

    test('다시 불러올 때는 로딩 화면으로 바꾸지 않는다', () async {
      final service = _FakeUserService();
      final vm = ProfileViewModel(userService: service);
      await vm.fetchUserStats('user-1');

      service.gate = Completer<void>();
      final refresh = vm.fetchUserStats('user-1');
      expect(vm.isLoading, isFalse);
      service.gate!.complete();
      await refresh;
      expect(service.statsCalls, 2);
    });

    test('갱신 실패 시 기존 숫자는 유지하고 오류만 알린다', () async {
      final service = _FakeUserService();
      final vm = ProfileViewModel(userService: service);
      await vm.fetchUserStats('user-1');

      service.profileError = Exception('offline');
      await vm.fetchUserStats('user-1');
      expect(vm.errorMessage, isNotNull);
      expect(vm.stats?['markers'], 3);
      expect(vm.isLoading, isFalse);
    });
  });
}
