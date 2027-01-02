import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/shared_links/link_place_preview_model.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/services/shared_links/link_share_key_service.dart';
import 'package:fluttertrip/services/shared_links/shared_link_service.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:fluttertrip/views/shared_links/shared_address_handler.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _url = 'https://www.instagram.com/p/a/';

Map<String, dynamic> _row(String status, {Duration age = Duration.zero}) => {
      'id': 'import-1',
      'url': _url,
      'status': status,
      'message': status == 'failed' ? '본문을 찾지 못했어요.' : null,
      'created_at': DateTime.now().toUtc().subtract(age).toIso8601String(),
    };

class _Service extends SharedLinkService {
  List<Map<String, dynamic>> rows = [];
  final deleted = <String>[];
  @override
  Future<List<SharedLinkModel>> loadSharedLinks() async => [];
  @override
  Future<List<Map<String, dynamic>>> loadServerImports() async => rows;
  @override
  Future<void> deleteServerImport(String id) async => deleted.add(id);
  @override
  Future<void> saveSharedLinkPlaces(
      String url, String platform, List<LinkPlacePreview> places) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        publishableKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false, detectSessionInUri: false));
  });
  tearDownAll(() => Supabase.instance.dispose());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('공유 전용 열쇠', () {
    const channel = MethodChannel('com.fluttertrip.appgroup');
    Map<String, String>? saved;
    late List<String> revoked;
    late int issued;
    String? owner;
    final client = MockClient((request) async {
      revoked.add(request.headers['Authorization']!);
      return http.Response('{}', 200);
    });
    LinkShareKeyService service({Future<String> Function()? issue}) =>
        LinkShareKeyService(
            owner: () => owner,
            issue: issue ?? () async => 'key-${++issued}',
            client: client,
            endpoint: 'https://example.supabase.co/functions/v1/share-link');

    setUp(() {
      saved = null;
      revoked = [];
      issued = 0;
      owner = 'me';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getShareKeyOwner':
            return saved?['owner'];
          case 'saveShareKey':
            saved = Map<String, String>.from(call.arguments as Map);
          case 'clearShareKey':
            final key = saved?['key'];
            saved = null;
            return key;
        }
        return null;
      });
    });
    tearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    test('겹쳐 불러도 한 번만 받고, 이미 있으면 다시 받지 않는다', () async {
      await Future.wait([service().sync(), service().sync()]);
      await service().sync();
      expect(issued, 1);
      expect(saved, {
        'key': 'key-1',
        'owner': 'me',
        'url': 'https://example.supabase.co/functions/v1/share-link'
      });
      expect(revoked, isEmpty);
    });

    test('로그아웃하면 기기에서 지우고 서버에서도 폐기한다', () async {
      await service().sync();
      owner = null;
      await service().sync();
      expect(saved, isNull);
      expect(revoked, ['Bearer key-1']);
      expect(issued, 1);
    });

    test('계정이 바뀌면 이전 열쇠를 버리고 새로 받는다', () async {
      await service().sync();
      owner = 'other';
      await service().sync();
      expect(saved!['owner'], 'other');
      expect(revoked, ['Bearer key-1']);
    });

    test('받는 사이 로그아웃하면 저장하지 않고 폐기한다', () async {
      await service(issue: () async {
        owner = null;
        return 'late';
      }).sync();
      expect(saved, isNull);
      expect(revoked, ['Bearer late']);
    });

    test('발급에 실패해도 다음 시도를 막지 않는다', () async {
      await expectLater(
          service(issue: () async => throw Exception('offline')).sync(),
          throwsException);
      await service().sync();
      expect(saved!['key'], 'key-1');
    });
  });

  group('서버가 맡은 링크', () {
    late _Service service;
    late List<String> extracted;
    SharedLinkViewModel build() {
      final vm = SharedLinkViewModel(
          service: service,
          owner: () => 'me',
          aiAgreed: () async => true,
          extractPlaces: (url, {sharedText}) {
            extracted.add(url);
            return Completer<List<LinkPlacePreview>>().future;
          });
      addTearDown(vm.dispose);
      return vm;
    }

    setUp(() {
      service = _Service();
      extracted = [];
    });

    test('처리 중·실패·너무 오래 걸린 상태를 구분한다', () {
      expect(LinkImport.remote(_row('working')).state, LinkImportState.working);
      final failed = LinkImport.remote(_row('failed'));
      expect(failed.state, LinkImportState.failed);
      expect(failed.message, '본문을 찾지 못했어요.');
      final stuck =
          LinkImport.remote(_row('working', age: const Duration(minutes: 6)));
      expect(stuck.state, LinkImportState.failed);
      expect(stuck.message, isNotEmpty);
    });

    test('실패한 링크를 다시 시도하면 서버 기록을 지우고 앱이 이어받는다', () async {
      service.rows = [_row('failed')];
      final vm = build();
      await vm.loadServerImports();
      expect(vm.imports.single.state, LinkImportState.failed);
      await vm.retryImport(_url);
      await Future<void>.delayed(Duration.zero);
      expect(service.deleted, ['import-1']);
      expect(extracted, [_url]);
      expect(vm.imports.single.remoteId, isNull);
    });

    test('처리 중인 링크는 앱에서 지우거나 다시 분석하지 않는다', () async {
      service.rows = [_row('working')];
      final vm = build();
      await vm.loadServerImports();
      await vm.removeImport(_url);
      await vm.retryImport(_url);
      await Future<void>.delayed(Duration.zero);
      expect(service.deleted, isEmpty);
      expect(extracted, isEmpty);
      expect(vm.imports.single.state, LinkImportState.working);
    });

    testWidgets('알림을 누르면 공유 링크 화면을 한 번만 열고, 첫 화면에서는 홈까지 기다린다', (tester) async {
      final vm = build();
      final key = GlobalKey<NavigatorState>();
      Widget page(String name) => Scaffold(body: Text('화면 $name'));
      await tester.pumpWidget(ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
              navigatorKey: key,
              initialRoute: '/splash',
              onGenerateInitialRoutes: (name) => [
                    MaterialPageRoute(
                        settings: RouteSettings(name: name),
                        builder: (_) => page(name))
                  ],
              onGenerateRoute: (settings) => MaterialPageRoute(
                  settings: settings, builder: (_) => page(settings.name!)))));
      openSharedLinksFromPush(key.currentContext!);
      await tester.pumpAndSettle();
      expect(find.text('화면 /splash'), findsOneWidget);
      expect(vm.hasPendingSharedUrl, isTrue);
      unawaited(key.currentState!.pushNamed('/home'));
      await tester.pumpAndSettle();
      openSharedLinksFromPush(key.currentContext!);
      await tester.pumpAndSettle();
      openSharedLinksFromPush(key.currentContext!);
      await tester.pumpAndSettle();
      expect(find.text('화면 /shared_link'), findsOneWidget);
      key.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('화면 /home'), findsOneWidget);
    });
  });
}
