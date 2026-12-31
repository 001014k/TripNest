import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/models/weather/weather_forecast.dart';
import 'package:fluttertrip/widgets/weather/weather_forecast_sheet.dart';

WeeklyWeather forecast(String condition) =>
    WeeklyWeather(midRegion: '서울', days: [
      ForecastDay(
          date: DateTime(2026, 10, 10),
          condition: condition,
          low: 12,
          high: 22),
    ]);

void main() {
  testWidgets(
      'Refresh loads new forecast without returning a Future from setState',
      (tester) async {
    final pending = Completer<WeeklyWeather>();
    final requests = <bool>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: WeatherForecastSheet(
                region: '서울',
                load: (force) {
                  requests.add(force);
                  return force ? pending.future : Future.value(forecast('맑음'));
                }))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('맑음'), findsOneWidget);
    await tester.tap(find.byTooltip('새로고침'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(requests, [false, true]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(forecast('흐림'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('흐림'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Retry recovers from a failed forecast request', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: WeatherForecastSheet(
                region: '서울',
                load: (force) {
                  return force
                      ? Future.value(forecast('맑음'))
                      : Future.error(Exception('offline'));
                }))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('예보를 불러오지 못했어요 · 다시 시도'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('맑음'), findsOneWidget);
  });

  testWidgets('Weekly rows fit narrow screens with enlarged text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final scale in [1.0, 1.6]) {
      await tester.pumpWidget(MaterialApp(
          key: ValueKey(scale),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: Scaffold(
              body: WeatherForecastSheet(
                  region: '서울특별시 종로구',
                  load: (_) async => WeeklyWeather(midRegion: '서울', days: [
                        for (var i = 0; i < 3; i++)
                          ForecastDay(
                              date: DateTime(2026, 12, 21 + i),
                              condition: i == 1 ? '눈' : '맑음',
                              low: -10.0 + i,
                              high: 4.0 - i,
                              rainProbability: i == 1 ? 100 : 0),
                      ])))));
      await tester.pumpAndSettle();
      expect(find.text('−10°'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
