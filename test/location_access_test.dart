import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/auth/legal_document.dart';
import 'package:fluttertrip/services/auth/consent_service.dart';
import 'package:fluttertrip/services/location/location_access.dart';
import 'package:fluttertrip/services/lists/list_bookmark_service.dart';
import 'package:fluttertrip/services/map/map_marker_repository.dart';
import 'package:fluttertrip/services/markers/marker_service.dart';
import 'package:fluttertrip/viewmodels/map/mapsample_viewmodel.dart';
import 'package:fluttertrip/widgets/location/ensure_location.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // 0: 거부, 1: 영구 거부, 2: 앱 사용 중 허용
  late int permission, answer, asked, settings;
  late bool service, terms;
  setUp(() {
    (permission, answer, asked, settings) = (0, 2, 0, 0);
    (service, terms) = (true, true);
    LocationAccess.termsCheck = () async => terms;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return service;
        case 'checkPermission':
          return permission;
        case 'requestPermission':
          asked++;
          return permission = answer;
        case 'openAppSettings' || 'openLocationSettings':
          settings++;
          return true;
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<LocationStatus?> press(WidgetTester tester,
      {List<String> taps = const [], Future<void> Function()? save}) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: Text('화면'))));
    LocationStatus? result;
    ensureLocation(tester.element(find.text('화면')),
            saveTerms: save ?? () async => terms = true)
        .then((v) => result = v);
    await tester.pumpAndSettle();
    for (final text in taps) {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }
    return result;
  }

  testWidgets('약관, 권한 순서로 빠진 것만 묻는다', (tester) async {
    terms = false;
    expect(await press(tester), isNull);
    expect(asked, 0);
    expect(find.text('위치기반서비스 약관'), findsOneWidget);
    await tester.tap(find.text('약관에 동의하기'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(await press(tester), LocationStatus.ready);
    expect(asked, 1);
    expect(await LocationAccess.ready(), isTrue);
  });

  testWidgets('약관에 동의하지 않거나 저장에 실패하면 권한을 묻지 않는다', (tester) async {
    terms = false;
    expect(await press(tester, taps: ['동의하지 않기']), LocationStatus.needsTerms);
    expect(
        await press(tester,
            taps: ['약관에 동의하기'], save: () async => throw Exception('offline')),
        LocationStatus.needsTerms);
    expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
    expect(asked, 0);
  });

  testWidgets('방금 거절하면 재촉하지 않고, 전에 꺼 둔 경우에만 설정을 안내한다', (tester) async {
    answer = 1;
    expect(await press(tester), LocationStatus.deniedForever);
    expect(find.text('설정 열기'), findsNothing);
    expect(await press(tester, taps: ['설정 열기']), LocationStatus.deniedForever);
    expect((asked, settings), (1, 1));
    service = false;
    expect(await press(tester, taps: ['설정 열기']), LocationStatus.serviceOff);
    expect(settings, 2);
  });

  testWidgets('약관 창은 작은 화면과 큰 글자에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    terms = false;
    await press(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('약관에 동의하기'), findsOneWidget);
  });

  testWidgets('권한을 확인하다 오류가 나도 거절한 것으로 처리한다', (tester) async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isLocationServiceEnabled') return true;
      throw PlatformException(code: 'PERMISSION_REQUEST_IN_PROGRESS');
    });
    expect(await press(tester), LocationStatus.denied);
    expect(tester.takeException(), isNull);
  });

  test('자동 확인은 아무것도 묻지 않고, 확인하지 못하면 쓰지 않는다', () async {
    expect(await LocationAccess.ready(), isFalse);
    permission = 2;
    LocationAccess.termsCheck = () async => throw Exception('offline');
    expect(await LocationAccess.ready(), isFalse);
    expect(asked, 0);
  });

  test('지도의 현재 위치는 누를 때마다 새로 찾는다', () async {
    var latitude = 37.5;
    var fail = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'getCurrentPosition') return null;
      if (fail) throw PlatformException(code: 'LOCATION_UPDATE_FAILURE');
      return {'latitude': latitude, 'longitude': 127.0, 'timestamp': 0};
    });
    final client = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    addTearDown(client.dispose);
    final map = MapSampleViewModel(
        markerService: MarkerService(client: client),
        markerRepository: MapMarkerRepository(client),
        bookmarkService: ListBookmarkService(client: client));
    expect(await map.moveToMyLocation(), isTrue);
    latitude = 35.1;
    expect(await map.moveToMyLocation(), isTrue);
    expect(map.currentLocation?.latitude, 35.1);
    fail = true;
    expect(await map.moveToMyLocation(), isFalse);
  });

  test('권한을 묻는 코드는 한 곳에만 있다', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) =>
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('Geolocator.requestPermission'))
        .map((file) => file.path);
    expect(files, ['lib/widgets/location/ensure_location.dart']);
  });

  test('위치 약관 동의를 기록하고, 가입 때 선택하지 않으면 동의로 보지 않는다', () async {
    SharedPreferences.setMockInitialValues({});
    final rows = <dynamic>[];
    var down = false;
    final client = SupabaseClient('https://example.supabase.co', 'test',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body);
        body is List ? rows.addAll(body) : rows.add(body);
      }
      return http.Response(down ? '{}' : jsonEncode(rows), down ? 500 : 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    addTearDown(client.dispose);
    final service = ConsentService(client: client);
    final required = LegalDocument.values.where((d) => d.required).toSet();
    await service.save('me', required);
    expect(await service.isLocationAgreed('me'), isFalse);
    await service.saveLocation('me');
    down = true;
    expect(await service.isLocationAgreed('me'), isTrue);
    await expectLater(service.isLocationAgreed('other'), throwsException);
    down = false;
    // 약관을 다시 받을 때 선택을 빼면 이 기기의 기억도 지웁니다.
    await service.save('me', required);
    expect(await service.isLocationAgreed('me'), isFalse);
  });
}
