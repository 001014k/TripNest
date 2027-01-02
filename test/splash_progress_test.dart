import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/main.dart' show navigatorKey;
import 'package:fluttertrip/services/auth/auth_service.dart';
import 'package:fluttertrip/viewmodels/auth/splash_viewmodel.dart';
import 'package:fluttertrip/views/auth/splash_screen_view.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth implements AuthService {
  _Auth({this.signedIn = true, this.nickname});
  final bool signedIn;
  final Future<bool>? nickname;
  @override
  Session? get currentSession => signedIn
      ? Session(
          accessToken: 'token',
          tokenType: 'bearer',
          user: const User(
              id: 'me',
              appMetadata: {},
              userMetadata: {},
              aud: '',
              createdAt: ''))
      : null;
  @override
  Stream<AuthState> get authStateChanges => const Stream.empty();
  @override
  Future<String> entryRoute(String userId) async =>
      await (nickname ?? Future.value(true)) ? '/home' : '/nickname_setup';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 화면 대신 넣은 작업으로 진행률만 확인할 수 있게 합니다.
class _Splash extends SplashViewModel {
  _Splash(this.replaced, {super.authService});
  final List<Future<void>> replaced;
  @override
  Future<void> startSplash({SplashTasks? tasks}) =>
      super.startSplash(tasks: (_) => replaced);
}

Widget _app(SplashViewModel vm) => ChangeNotifierProvider.value(
    value: vm,
    child: MaterialApp(navigatorKey: navigatorKey, routes: {
      '/': (_) => const SplashScreenView(),
      '/home': (_) => const Text('홈'),
      '/login_option': (_) => const Text('로그인'),
      '/nickname_setup': (_) => const Text('닉네임'),
    }));

double _barValue(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .value!;

void main() {
  testWidgets('데이터가 도착한 만큼만 바가 차고 다 차면 홈으로 넘어간다', (tester) async {
    final first = Completer<void>(), second = Completer<void>();
    final vm = _Splash([first.future, second.future], authService: _Auth());
    addTearDown(vm.dispose);
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    expect(_barValue(tester), closeTo(.25, .001));

    // 데이터가 오지 않으면 시간이 지나도 바가 더 차지 않습니다.
    await tester.pump(const Duration(seconds: 2));
    expect(_barValue(tester), closeTo(.25, .001));

    first.complete();
    await tester.pumpAndSettle();
    expect(_barValue(tester), closeTo(.625, .001));
    expect(find.text('홈'), findsNothing);

    second.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_barValue(tester), lessThan(1));
    expect(find.text('홈'), findsNothing, reason: '바가 다 차기 전에는 넘어가지 않습니다.');
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('실패하거나 응답이 없는 작업이 있어도 8초 뒤에는 홈으로 넘어간다', (tester) async {
    final vm = _Splash([
      Future<void>.delayed(Duration.zero, () => throw Exception('오류')),
      Completer<void>().future,
    ], authService: _Auth());
    addTearDown(vm.dispose);
    await tester.pumpWidget(_app(vm));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('닉네임 확인이 응답하지 않아도 첫 화면에 갇히지 않는다', (tester) async {
    final vm =
        _Splash([], authService: _Auth(nickname: Completer<bool>().future));
    addTearDown(vm.dispose);
    await tester.pumpWidget(_app(vm));
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('홈'), findsOneWidget);
  });

  testWidgets('로그인하지 않았거나 닉네임이 없으면 3초를 기다리지 않고 알맞은 화면을 연다', (tester) async {
    for (final (auth, text) in [
      (_Auth(signedIn: false), '로그인'),
      (_Auth(nickname: Future.value(false)), '닉네임'),
    ]) {
      final vm = _Splash([], authService: auth);
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
