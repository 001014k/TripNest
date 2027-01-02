import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/shared_links/link_place_preview_model.dart';
import 'package:fluttertrip/models/shared_links/link_preview_data.dart';
import 'package:fluttertrip/models/shared_links/shared_link_model.dart';
import 'package:fluttertrip/services/shared_links/shared_link_service.dart';
import 'package:fluttertrip/services/shared_links/social_extraction_service.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_queue.dart';
import 'package:fluttertrip/viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:fluttertrip/views/shared_links/shared_address_handler.dart';
import 'package:fluttertrip/views/shared_links/shared_link_view.dart';
import 'package:fluttertrip/widgets/notifications/push_permission.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Service extends SharedLinkService {
  final saved = <String>[];
  @override
  Future<List<SharedLinkModel>> loadSharedLinks() async => [
        for (final url in saved)
          SharedLinkModel(
              id: url,
              userId: 'me',
              url: url,
              platform: 'Instagram',
              placeTitle: '서울숲',
              placeAddress: '서울 성동구',
              createdAt: DateTime(2027))
      ];
  @override
  Future<void> saveSharedLinkPlaces(
      String url, String platform, List<LinkPlacePreview> places) async {
    saved.add(url);
  }
}

class _Push extends PushPermission {
  int requests = 0;
  @override
  Future<AuthorizationStatus?> status() async => requests == 0
      ? AuthorizationStatus.notDetermined
      : AuthorizationStatus.authorized;
  @override
  Future<bool> request() async => ++requests > 0;
}

class _ViewModel extends SharedLinkViewModel {
  _ViewModel(_Service service, PlaceExtractor extract,
      {Future<bool> Function()? aiAgreed})
      : super(
            service: service,
            extractPlaces: extract,
            owner: () => 'me',
            aiAgreed: aiAgreed ?? () async => true);
  @override
  void subscribeToChanges() {}
  @override
  Future<LinkPreviewData> loadPreview(String url) =>
      Completer<LinkPreviewData>().future;
}

const _a = 'https://www.instagram.com/p/a/',
    _b = 'https://www.instagram.com/p/b/',
    _c = 'https://www.instagram.com/p/c/';
final _place = LinkPlacePreview(
    url: '', title: '서울숲', address: '서울 성동구', latitude: 37, longitude: 127);
Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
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

  SharedLinkQueue queue(Future<void> Function(LinkImport) process,
      {String? owner = 'me', Duration limitDelay = const Duration(hours: 1)}) {
    final q = SharedLinkQueue(
        process: process,
        owner: () => owner,
        onChanged: () {},
        retryDelay: Duration.zero,
        limitDelay: limitDelay);
    addTearDown(q.dispose);
    return q;
  }

  test('추출 중에 공유한 링크도 버리지 않고 한 번에 하나씩 순서대로 처리한다', () async {
    final started = <String>[];
    final gates = {
      for (final url in [_a, _b, _c]) url: Completer<void>()
    };
    final q = queue((item) {
      started.add(item.url);
      return gates[item.url]!.future;
    });
    await q.add(_a);
    await _settle();
    await q.add(_b);
    await q.add(_c);
    await q.add(_b);
    await _settle();
    expect(started, [_a]);
    expect(q.items.map((i) => i.url), [_a, _b, _c]);
    gates[_a]!.complete();
    await _settle();
    expect(started, [_a, _b]);
    gates[_b]!.complete();
    gates[_c]!.complete();
    await _settle();
    expect(started, [_a, _b, _c]);
    expect(q.items, isEmpty);
  });

  test('앱이 꺼졌다 켜져도 처리하던 링크부터 이어서 한다', () async {
    final first = queue((_) => Completer<void>().future);
    await first.add(_a, sharedText: '서울숲 $_a');
    await first.add(_b);
    await _settle();
    first.dispose();

    final texts = <String?>[];
    final second = queue((item) async => texts.add(item.sharedText))..resume();
    await _settle();
    expect(texts, ['서울숲 $_a', null]);
    expect(second.items, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  test('로그인 전에 공유한 링크는 로그인한 계정이 이어받는다', () async {
    final done = <String>[];
    final before = queue((item) async => done.add(item.url), owner: null);
    await before.add(_a);
    await _settle();
    expect(done, isEmpty);
    before.dispose();
    queue((item) async => done.add(item.url)).resume();
    await _settle();
    expect(done, [_a]);
  });

  test('다른 계정의 대기 링크는 처리하지 않는다', () async {
    final mine = queue((_) => Completer<void>().future);
    await mine.add(_a);
    mine.dispose();
    final done = <String>[];
    final other =
        queue((item) async => done.add(item.url), owner: 'someone-else')
          ..resume();
    await _settle();
    expect(done, isEmpty);
    expect(other.items, isEmpty);
  });

  test('장소가 없는 글은 실패로 남아 다시 시도할 수 있고 다음 링크를 막지 않는다', () async {
    var fail = true;
    final done = <String>[];
    final q = queue((item) async {
      if (item.url == _a && fail) throw const FormatException('장소가 없어요.');
      done.add(item.url);
    });
    await q.add(_a);
    await q.add(_b);
    await _settle();
    expect(done, [_b]);
    expect(q.items.single.state, LinkImportState.failed);
    expect(q.items.single.message, '장소가 없어요.');
    fail = false;
    await q.retry(_a);
    await _settle();
    expect(done, [_b, _a]);
    expect(q.items, isEmpty);
  });

  test('인터넷 오류는 스스로 세 번까지만 다시 한다', () async {
    var calls = 0;
    final q = queue((_) async {
      calls++;
      throw StateError('offline');
    });
    await q.add(_a);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(calls, 3);
    expect(q.items.single.state, LinkImportState.failed);
  });

  test('시간당 횟수를 넘은 링크는 버리지 않고 기다렸다가 처리한다', () async {
    var limited = true;
    final done = <String>[];
    final q = queue((item) async {
      if (limited) throw const ExtractionLimitException('10회');
      done.add(item.url);
    }, limitDelay: const Duration(milliseconds: 40));
    await q.add(_a);
    await _settle();
    expect(q.items.single.state, LinkImportState.waiting);
    expect(q.items.single.message, contains('이어서'));
    limited = false;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(done, [_a]);
  });

  test('중단된 유료 분석은 같은 요청 번호로 이어받고 끝난 실패만 새로 시작한다', () async {
    final ids = <String>[];
    var mode = 'offline';
    SocialExtractionService service() => SocialExtractionService(
        requests: const ExtractionRequests(),
        pollInterval: Duration.zero,
        invoke: (body) async {
          if (body['action'] == 'start') {
            ids.add(body['requestId'] as String);
            return {'jobId': 'job${ids.length}'};
          }
          if (mode == 'offline') throw StateError('offline');
          if (mode == 'expired' && body['jobId'] != 'job4') {
            throw const FunctionException(
                status: 422, details: {'error': '시간 초과'});
          }
          return {
            'status': 'SUCCEEDED',
            'rows': [
              {'caption': '서울숲'}
            ]
          };
        });
    await expectLater(service().fetch('Instagram', _a), throwsStateError);
    mode = 'ok';
    expect(await service().fetch('Instagram', _a), hasLength(1));
    expect(ids[0], ids[1], reason: '같은 분석을 두 번 결제하지 않습니다.');
    mode = 'expired';
    expect(await service().fetch('Instagram', _a), hasLength(1));
    expect(ids[2], ids[0]);
    expect(ids[3], isNot(ids[0]));
  });

  test('동의 전에는 글을 읽지 않고 보관하며, 지도 링크는 그대로 처리한다', () async {
    var agreed = false;
    final read = <String>[];
    final service = _Service();
    final vm = _ViewModel(service, (url, {sharedText}) async {
      read.add(url);
      if (!agreed) throw const FormatException('지도');
      return [_place];
    }, aiAgreed: () async => agreed);
    addTearDown(vm.dispose);
    const map = 'https://maps.app.goo.gl/x',
        blog = 'https://blog.naver.com/a/1',
        threads = 'https://www.threads.com/@a/post/b';
    for (final url in [_a, threads, blog, map]) {
      await vm.queueIncomingLink(url);
    }
    await _settle();
    expect(read, [map]);
    expect([for (final item in vm.imports.take(3)) item.state],
        everyElement(LinkImportState.needsConsent));
    // 앱을 껐다 켜도 남아 있어야 합니다.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('shared_link_imports:me'), contains(_a));
    agreed = true;
    vm.resumeImports();
    await _settle();
    expect(read, [map, _a, threads, blog]);
    expect(service.saved, [_a, threads, blog]);
  });

  test('동의를 확인하지 못하면 글을 읽지 않는다', () async {
    final read = <String>[];
    final vm = _ViewModel(_Service(), (url, {sharedText}) async {
      read.add(url);
      return [_place];
    }, aiAgreed: () async => throw Exception('offline'));
    addTearDown(vm.dispose);
    await vm.queueIncomingLink(_a);
    await _settle();
    expect(read, isEmpty);
    expect(vm.imports.single.state, isNot(LinkImportState.needsConsent));
  });

  testWidgets('동의 창은 한 번만 열고, 거절해도 버튼으로 이어서 찾을 수 있다', (tester) async {
    var agreed = false, answer = false, asked = 0;
    final service = _Service();
    final vm = _ViewModel(service, (url, {sharedText}) async => [_place],
        aiAgreed: () async => agreed);
    await vm.queueIncomingLink(_a);
    await vm.queueIncomingLink(_b);
    await tester.pumpWidget(ChangeNotifierProvider<SharedLinkViewModel>.value(
        value: vm,
        child: MaterialApp(home: SharedLinkView(ensureConsent: (_) async {
          asked++;
          return agreed = answer;
        }))));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(asked, 1);
    expect(find.text('확인이 필요한 링크'), findsOneWidget);
    expect(find.textContaining('동의가 필요해요'), findsNWidgets(2));
    // 앱으로 돌아와 다시 확인해도 창을 또 열지 않습니다.
    vm.resumeImports();
    await settle();
    expect(asked, 1);
    answer = true;
    await tester.tap(find.text('안내 보고 동의하기'));
    await settle();
    expect(asked, 2);
    expect(service.saved, [_a, _b]);
    expect(find.text('안내 보고 동의하기'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    vm.dispose();
  });

  testWidgets('장소를 찾은 뒤에만 알림을 권하고 동의 창과 겹치지 않는다', (tester) async {
    var agreed = false;
    final answer = Completer<bool>();
    final permission = _Push();
    final vm = _ViewModel(_Service(), (url, {sharedText}) async => [_place],
        aiAgreed: () async => agreed);
    await vm.queueIncomingLink(_a);
    await tester.pumpWidget(ChangeNotifierProvider<SharedLinkViewModel>.value(
        value: vm,
        child: MaterialApp(
            home: SharedLinkView(
                pushPermission: permission,
                ensureConsent: (_) => answer.future))));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    expect(find.text(PushMoment.link.title), findsNothing);
    agreed = true;
    answer.complete(true);
    await settle();
    expect(find.text(PushMoment.link.title), findsOneWidget);
    await tester.tap(find.text('계속'));
    await settle();
    expect(permission.requests, 1);
    await tester.pumpWidget(const SizedBox());
    vm.dispose();
  });

  testWidgets('진행 창이 화면을 막지 않고 목록에서 상태를 보여 준다', (tester) async {
    final gate = Completer<List<LinkPlacePreview>>();
    final service = _Service();
    final vm = _ViewModel(
        service,
        (url, {sharedText}) => url == _a
            ? gate.future
            : Future.error(const FormatException('링크에서 여행 장소를 찾지 못했어요.')));
    await vm.queueIncomingLink(_a);
    await vm.queueIncomingLink(_b);
    expect(vm.hasPendingSharedUrl, isTrue);
    await tester.pumpWidget(ChangeNotifierProvider<SharedLinkViewModel>.value(
        value: vm, child: const MaterialApp(home: SharedLinkView())));
    await tester.pump(const Duration(milliseconds: 100));
    expect(vm.hasPendingSharedUrl, isFalse);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('장소 찾는 중'), findsOneWidget);
    expect(find.text('링크 속 장소를 찾고 있어요'), findsOneWidget);
    expect(find.text('앞 링크가 끝나면 이어서 찾을게요'), findsOneWidget);
    expect(
        tester.widget<TextField>(find.byType(TextField)).enabled, isNot(false));

    gate.complete([_place, _place]);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('장소 2곳을 찾았어요.'), findsOneWidget);
    expect(find.text('확인이 필요한 링크'), findsOneWidget);
    expect(find.text('링크에서 여행 장소를 찾지 못했어요.'), findsOneWidget);
    expect(find.byTooltip('다시 시도'), findsOneWidget);
    await tester.tap(find.byTooltip('목록에서 지우기'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(vm.imports, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    vm.dispose();
  });

  testWidgets('공유하고 돌아오면 홈에서는 목록을 열고 다른 화면은 닫지 않는다', (tester) async {
    const channel = MethodChannel('com.fluttertrip.appgroup');
    var file = '';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'getSharedAddress') return file;
      file = '';
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final vm = _ViewModel(_Service(),
        (_, {sharedText}) => Completer<List<LinkPlacePreview>>().future);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ChangeNotifierProvider<SharedLinkViewModel>.value(
        value: vm,
        child: MaterialApp(navigatorKey: key, initialRoute: '/home', routes: {
          '/': (_) => const Scaffold(),
          '/home': (_) => const Scaffold(body: Text('홈')),
          '/editor': (_) => const Scaffold(body: Text('글쓰기')),
          '/login_option': (_) => const Scaffold(body: Text('로그인')),
          '/shared_link': (_) => const Scaffold(body: Text('공유 링크')),
        })));
    Future<void> share(String url) async {
      file = url;
      await handleIncomingSharedAddress(key.currentContext!);
      await tester.pumpAndSettle();
    }

    await share(_a);
    expect(find.text('공유 링크'), findsOneWidget);
    key.currentState!.pop();
    await tester.pumpAndSettle();

    unawaited(key.currentState!.pushNamed('/editor'));
    await tester.pumpAndSettle();
    await share('$_b\n$_c');
    expect(find.text('글쓰기'), findsOneWidget);
    expect(find.text('공유한 링크 2개를 받았어요.'), findsOneWidget);
    await tester.tap(find.text('보기'));
    await tester.pumpAndSettle();
    expect(find.text('공유 링크'), findsOneWidget);
    expect(vm.imports, hasLength(3));
    vm.dispose();
  });
}
