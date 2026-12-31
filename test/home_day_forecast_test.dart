import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/weather/weather_forecast.dart';
import 'package:fluttertrip/services/weather/weather_service.dart';
import 'package:fluttertrip/viewmodels/home/home_weather_viewmodel.dart';
import 'package:fluttertrip/widgets/home/home_weather_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('긴 예보 문구는 비와 눈을 먼저 골라 짧게 줄인다', () {
    String? short(String? condition) =>
        ForecastDay(date: DateTime(2027), condition: condition).shortCondition;
    expect(short('맑음'), '맑음');
    expect(short('구름 많음'), '구름');
    expect(short('맑음 / 흐림'), '흐림');
    expect(short('구름많음 / 흐리고 비'), '비');
    expect(short('흐리고 소나기'), '비');
    expect(short('구름많고 눈'), '눈');
    expect(short('비와 눈'), '비/눈');
    expect(short('강수 없음'), isNull);
    expect(short(null), isNull);
  });

  group('고른 날짜의 예보', () {
    late bool fail;
    late HomeWeatherViewModel model;
    final today = DateUtils.dateOnly(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);

    setUp(() async {
      fail = false;
      model = HomeWeatherViewModel(
          service: WeatherService(
        apiKey: 'test',
        client: MockClient((request) async {
          final path = request.url.path;
          if (fail && !path.endsWith('getUltraSrtNcst')) {
            return http.Response('unavailable', 503);
          }
          Map<String, String> row(String category, String value) => {
                'fcstDate': WeatherService.dateKey(tomorrow),
                'fcstTime': '1200',
                'category': category,
                'fcstValue': value,
              };
          return http.Response(
              jsonEncode({
                'response': {
                  'header': {'resultCode': '00'},
                  'body': {
                    'items': {
                      'item': path.endsWith('getUltraSrtNcst')
                          ? [
                              {'category': 'T1H', 'obsrValue': '3'},
                              {'category': 'PTY', 'obsrValue': '0'}
                            ]
                          : path.endsWith('getVilageFcst')
                              ? [
                                  row('SKY', '4'),
                                  row('PTY', '0'),
                                  row('TMN', '-5'),
                                  row('TMX', '2'),
                                ]
                              : <Map<String, dynamic>>[]
                    }
                  }
                }
              }),
              200);
        }),
      ));
      await model.selectRegion('부산', 35.1796, 129.0756);
    });
    tearDown(() => model.dispose());

    test('예보 기간이 지난 날은 요청하지 않아도 예보 없음이다', () {
      final far = DateTime(today.year, today.month, today.day + 8);
      expect(model.forecastFor(far).status, DayForecastStatus.none);
    });

    test('받는 동안은 확인 중, 받은 뒤에는 그날의 기온을 준다', () async {
      expect(model.forecastFor(tomorrow).status, DayForecastStatus.loading);
      await model.requestForecast();
      final result = model.forecastFor(tomorrow);
      expect(result.status, DayForecastStatus.ready);
      expect((result.day?.low, result.day?.high), (-5, 2));
    });

    test('실패하면 다시 시도할 수 있고, 다시 받으면 예보를 보여준다', () async {
      fail = true;
      await model.requestForecast();
      expect(model.forecastFor(tomorrow).status, DayForecastStatus.failed);
      fail = false;
      await model.requestForecast(force: true);
      expect(model.forecastFor(tomorrow).status, DayForecastStatus.ready);
    });
  });

  testWidgets('날씨 버튼은 예보 상태에 맞는 문구와 동작을 보여준다', (tester) async {
    var opened = 0, retried = 0;
    Future<void> show(DayForecastStatus status, [ForecastDay? day]) =>
        tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: WeatherPill(
          region: '서울특별시',
          weather: null,
          loading: false,
          error: null,
          onRegion: () {},
          onForecast: () => opened++,
          onRetry: () {},
          forecast: (status: status, day: day),
          onForecastRetry: () => retried++,
        ))));

    await show(
        DayForecastStatus.ready,
        ForecastDay(
            date: DateTime(2027, 1, 5),
            condition: '구름많음 / 흐리고 비',
            low: -1,
            high: 6));
    expect(find.text('서울'), findsOneWidget);
    await tester.tap(find.text('비 −1°/6°'));
    expect(opened, 1);

    await show(DayForecastStatus.none);
    expect(find.text('예보 없음'), findsOneWidget);

    await show(DayForecastStatus.failed);
    await tester.tap(find.text('다시 시도'));
    expect(retried, 1);

    await show(DayForecastStatus.loading);
    expect(find.text('확인 중'), findsOneWidget);
  });
}
