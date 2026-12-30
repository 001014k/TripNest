import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/widgets/home/home_weather_card.dart';

void main() {
  testWidgets(
      'Failed location keeps region picker separate from retry in narrow space',
      (tester) async {
    var regions = 0;
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
      child: Align(
          alignment: Alignment.topRight,
          child: SizedBox(
              width: 130,
              child: CompactWeatherContent(
                  region: '지역 선택',
                  weather: null,
                  loading: false,
                  error: '현재 위치를 확인할 수 없어요.',
                  onRegion: () => regions++,
                  onRetry: () => retries++,
                  onForecast: () =>
                      fail('Missing weather must not open forecast')))),
    ))));
    expect(find.text('날씨 확인 불가'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('compact-weather-region')));
    expect(regions, 1);
    expect(retries, 0);
    await tester.tap(find.text('다시 시도'));
    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });
}
