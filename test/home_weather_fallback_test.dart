import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/location/location_access.dart';
import 'package:fluttertrip/services/weather/weather_service.dart';
import 'package:fluttertrip/viewmodels/home/home_weather_viewmodel.dart';
import 'package:fluttertrip/widgets/home/home_weather_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final seoul = WeatherService.grid(37.5665, 126.978);
  final busan = WeatherService.grid(35.1796, 129.0756);

  late int asked;
  late bool serviceEnabled;
  late int permission; // 0: 거부, 2: 앱 사용 중 허용
  late bool locationFails;
  late (double, double) position;
  late Set<(int, int)> failing;
  late List<(int, int)> requested;
  late DateTime now;
  late HomeWeatherViewModel model;

  setUp(() {
    LocationAccess.termsCheck = () async => true;
    asked = 0;
    serviceEnabled = true;
    permission = 2;
    locationFails = false;
    position = (35.1796, 129.0756);
    failing = {};
    requested = [];
    now = DateTime.utc(2026, 10, 12, 4);
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isLocationServiceEnabled':
          return serviceEnabled;
        case 'requestPermission':
          asked++;
          return permission;
        case 'checkPermission':
          return permission;
        case 'getCurrentPosition':
          if (locationFails) throw TimeoutException('위치 시간 초과');
          return {
            'latitude': position.$1,
            'longitude': position.$2,
            'timestamp': now.millisecondsSinceEpoch,
          };
      }
      return null;
    });
    model = HomeWeatherViewModel(
      service: WeatherService(
        apiKey: 'test',
        clock: () => now,
        client: MockClient((request) async {
          final query = request.url.queryParameters;
          final point = (int.parse(query['nx']!), int.parse(query['ny']!));
          final observation = request.url.path.endsWith('getUltraSrtNcst');
          if (observation) requested.add(point);
          if (failing.contains(point)) {
            return http.Response('unavailable', 503);
          }
          return http.Response(
              jsonEncode({
                'response': {
                  'header': {'resultCode': '00'},
                  'body': {
                    'items': {
                      'item': observation
                          ? [
                              {
                                'category': 'T1H',
                                'obsrValue': point == seoul ? '3' : '11'
                              },
                              {'category': 'PTY', 'obsrValue': '0'}
                            ]
                          : <Map<String, dynamic>>[]
                    }
                  }
                }
              }),
              200);
        }),
      ),
    );
  });

  tearDown(() {
    model.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  void expectSeoul() {
    expect(model.region, '서울');
    expect(model.weather?.temperature, 3);
    expect(model.error, isNull);
    expect(model.loading, isFalse);
  }

  test('홈 날씨는 권한을 묻지 않고, 약관에 동의하지 않으면 서울을 보여 준다', () async {
    permission = 0;
    await model.initialize();
    await model.reload();
    permission = 2;
    LocationAccess.termsCheck = () async => false;
    await model.reload();
    expect(asked, 0);
    expect(model.region, '서울');
    expect(requested, everyElement(seoul));
    LocationAccess.termsCheck = () async => true;
    await model.reload();
    expect(requested.last, busan);
  });

  test('위치 권한이 없으면 서울 날씨를 보여준다', () async {
    permission = 0;
    await model.initialize();
    expectSeoul();
    await expectLater(model.loadWeek(false), completes);
  });

  test('위치 서비스가 꺼져 있으면 서울 날씨를 보여준다', () async {
    serviceEnabled = false;
    await model.initialize();
    expectSeoul();
  });

  test('위치를 찾지 못하면 서울 날씨를 보여준다', () async {
    locationFails = true;
    await model.initialize();
    expectSeoul();
  });

  test('해외에 있으면 서울 날씨를 보여준다', () async {
    position = (48.8566, 2.3522);
    await model.initialize();
    expectSeoul();
    expect(requested, [seoul]);
  });

  test('현재 위치 날씨를 못 불러오면 서울 날씨를 한 번 더 요청한다', () async {
    failing = {busan};
    await model.initialize();
    expectSeoul();
    expect(requested, [busan, seoul]);
  });

  test('서울 날씨도 못 불러오면 오류를 남긴다', () async {
    permission = 0;
    failing = {seoul};
    await model.initialize();
    expect(model.weather, isNull);
    expect(model.error, isNotNull);
    expect(model.loading, isFalse);
    expect(requested, [seoul]);
  });

  test('위치를 다시 찾으면 현재 위치 날씨로 돌아온다', () async {
    permission = 0;
    await model.initialize();
    expectSeoul();
    permission = 2;
    await model.reload();
    expect(model.region, isNot('서울'));
    expect(model.weather?.temperature, 11);
  });

  test('이미 보이던 현재 위치 날씨는 새로고침에 실패해도 유지한다', () async {
    await model.initialize();
    final region = model.region;
    now = now.add(const Duration(minutes: 21));
    locationFails = true;
    failing = {busan};
    await model.reload();
    expect(model.region, region);
    expect(model.weather?.temperature, 11);
    expect(model.error, isNotNull);
    expect(requested, isNot(contains(seoul)));
  });

  test('직접 고른 지역은 실패해도 서울로 바꾸지 않는다', () async {
    failing = {busan};
    await model.selectRegion('부산', 35.1796, 129.0756);
    expect(model.region, '부산');
    expect(model.weather, isNull);
    expect(model.error, isNotNull);
    expect(requested, [busan]);
  });

  testWidgets('새로고침에 실패해도 마지막 날씨와 다시 시도 버튼을 함께 보여준다', (tester) async {
    var retried = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WeatherPill(
          region: '부산',
          weather: WeatherData(
              temperature: 11, precipitation: 0, sky: 1, observedAt: now),
          loading: false,
          error: '날씨를 불러오지 못했어요.',
          onRegion: () {},
          onForecast: () {},
          onRetry: () => retried = true,
        ),
      ),
    ));
    expect(find.text('맑음 11°'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    expect(retried, isTrue);
  });
}
