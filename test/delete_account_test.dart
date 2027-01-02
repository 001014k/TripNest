import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/auth/auth_service.dart';
import 'package:fluttertrip/services/auth/device_session_service.dart';
import 'package:fluttertrip/services/profile/user_service.dart';
import 'package:fluttertrip/viewmodels/profile/profile_viewmodel.dart';
import 'package:fluttertrip/views/auth/terms_agreement_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'page_reliability_test.dart' show jsonResponse, signedClient;

class _Users extends UserService {
  @override
  Future<Map<String, int>> getUserStats(String userId) async => {};
}

class _Account extends ProfileViewModel {
  _Account(this.result) : super(userService: _Users());
  final Completer<bool> result;
  int calls = 0;
  @override
  String? get deleteError => '탈퇴하지 못했어요.';
  @override
  Future<bool> deleteAccount() {
    calls++;
    return result.future;
  }
}

void main() {
  Future<_Account> open(WidgetTester tester) async {
    final account = _Account(Completer<bool>());
    await tester.pumpWidget(ChangeNotifierProvider<ProfileViewModel>.value(
        value: account,
        child: MaterialApp(
            routes: {'/login_option': (_) => const Scaffold(body: Text('로그인'))},
            home: const TermsAgreementPage(userId: 'me'))));
    await tester.tap(find.text('계정 삭제'));
    await tester.pumpAndSettle();
    return account;
  }

  testWidgets('동의하지 않아도 한 번 더 확인한 뒤 계정을 삭제한다', (tester) async {
    final account = await open(tester);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(account.calls, 0);
    await tester.tap(find.text('계정 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('영구 삭제'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('계정을 삭제하고 있어요.'), findsOneWidget);
    account.result.complete(true);
    await tester.pumpAndSettle();
    expect(account.calls, 1);
    expect(find.text('로그인'), findsOneWidget);
  });

  testWidgets('삭제에 실패하면 이유를 알리고 화면에 머문다', (tester) async {
    final account = await open(tester);
    await tester.tap(find.text('영구 삭제'));
    await tester.pump(const Duration(milliseconds: 400));
    account.result.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('탈퇴하지 못했어요.'), findsOneWidget);
    expect(find.text('동의하고 계속하기'), findsOneWidget);
  });

  testWidgets('작은 화면과 큰 글자에서도 버튼이 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('계정을 영구 삭제할까요?'), findsOneWidget);
  });

  test('삭제가 확정되면 안내를 남기고 기억한 이메일과 로그인을 지운다', () async {
    SharedPreferences.setMockInitialValues(
        {'remember_me': true, 'email': 'me@example.invalid'});
    DeviceSessionService.notice.value = null;
    addTearDown(() => DeviceSessionService.notice.value = null);
    var ok = false;
    final client = await signedClient((request) async =>
        request.url.path.endsWith('/delete-account')
            ? jsonResponse({'success': ok}, status: ok ? 200 : 500)
            : jsonResponse({}));
    final vm = ProfileViewModel(
        userService: _Users(), authService: AuthService(client: client));
    final prefs = await SharedPreferences.getInstance();
    expect(await vm.deleteAccount(), isFalse);
    expect(DeviceSessionService.notice.value, isNull);
    expect(client.auth.currentUser, isNotNull);
    expect(prefs.getString('email'), isNotNull);
    ok = true;
    expect(await vm.deleteAccount(), isTrue);
    expect(DeviceSessionService.notice.value, contains('계정을 삭제했어요'));
    expect(client.auth.currentUser, isNull);
    expect(prefs.getString('email'), isNull);
  });
}
