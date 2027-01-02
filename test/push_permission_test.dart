import 'dart:async';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/notifications/push_permission.dart';

class _Permission extends PushPermission {
  _Permission(this.current, {this.after = AuthorizationStatus.authorized});
  AuthorizationStatus? current;
  final AuthorizationStatus after;
  int requests = 0, settings = 0;
  @override
  Future<AuthorizationStatus?> status() async => current;
  @override
  Future<bool> request() async {
    requests++;
    current = after;
    return after == AuthorizationStatus.authorized;
  }

  @override
  Future<bool> openSettings() async {
    settings++;
    return true;
  }
}

void main() {
  Future<BuildContext> open(WidgetTester tester, [Widget? child]) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(
                children: [const Text('화면'), if (child != null) child]))));
    await tester.pumpAndSettle();
    return tester.element(find.text('화면'));
  }

  testWidgets('이유를 먼저 알리고 버튼 하나로 권한 창에 이어진다', (tester) async {
    final permission = _Permission(AuthorizationStatus.notDetermined,
        after: AuthorizationStatus.denied);
    final context = await open(tester);
    unawaited(
        askPushPermission(context, PushMoment.link, permission: permission));
    await tester.pumpAndSettle();
    expect(find.text(PushMoment.link.title), findsOneWidget);
    expect(permission.requests, 0);
    expect(find.text('취소'), findsNothing);
    // 바깥을 눌러도 권한 창을 건너뛰지 않습니다.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('계속'), findsOneWidget);
    await tester.tap(find.text('계속'));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);

    // 거절한 뒤에는 다른 순간에도 다시 묻지 않습니다.
    await askPushPermission(tester.element(find.text('화면')), PushMoment.friends,
        permission: permission);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(permission.requests, 1);
  });

  testWidgets('이미 골랐거나 알림을 쓸 수 없으면 묻지 않는다', (tester) async {
    for (final status in [
      null,
      AuthorizationStatus.authorized,
      AuthorizationStatus.provisional,
      AuthorizationStatus.denied,
      AuthorizationStatus.deniedPermanently
    ]) {
      final permission = _Permission(status);
      await askPushPermission(await open(tester), PushMoment.list,
          permission: permission);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing, reason: '$status');
      expect(permission.requests, 0);
    }
  });

  testWidgets('알림 설정은 권한이 꺼져 있으면 알리고, 켜면 사라진다', (tester) async {
    final permission = _Permission(AuthorizationStatus.notDetermined);
    await open(tester, PushPermissionBanner(permission: permission));
    await tester.tap(find.text('알림 켜기'));
    await tester.pumpAndSettle();
    expect(permission.requests, 1);
    expect(find.textContaining('꺼져 있어요'), findsNothing);
  });

  testWidgets('거절한 뒤에는 휴대폰 설정을 열고, 돌아오면 다시 확인한다', (tester) async {
    final permission = _Permission(AuthorizationStatus.deniedPermanently);
    await open(tester, PushPermissionBanner(permission: permission));
    await tester.tap(find.text('휴대폰 설정 열기'));
    await tester.pumpAndSettle();
    expect((permission.settings, permission.requests), (1, 0));
    permission.current = AuthorizationStatus.authorized;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('휴대폰 설정 열기'), findsNothing);
  });

  testWidgets('작은 화면과 큰 글자에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final permission = _Permission(AuthorizationStatus.notDetermined);
    for (final moment in PushMoment.values) {
      permission.current = AuthorizationStatus.notDetermined;
      final context =
          await open(tester, PushPermissionBanner(permission: permission));
      unawaited(askPushPermission(context, moment, permission: permission));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('계속'));
      await tester.tap(find.text('계속'));
      await tester.pumpAndSettle();
    }
  });

  test('앱을 켜거나 로그인할 때는 권한 창을 열지 않는다', () {
    final ios = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(ios, isNot(contains('requestAuthorization')));
    expect(ios, contains('registerForRemoteNotifications'));
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, isNot(contains('requestPermission')));
    final service = File('lib/services/notifications/notification_service.dart')
        .readAsStringSync();
    final connect = service.substring(
        service.indexOf('Future<bool> _initializePush('),
        service.indexOf('Future<void> _savePushToken('));
    expect(connect, isNot(contains('requestPermission')));
  });
}
