import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../design/tripnest_tokens.dart';
import '../../models/weather/weather_forecast.dart';

/// 오늘부터 다음 주까지의 예보입니다.
/// 날짜 · 날씨 아이콘 · 강수확률 · 최저/최고 기온을 한 줄에 보여 주고,
/// 막대로 주간 전체 기온 범위 안에서 그날의 기온 위치를 나타내요.
class WeatherForecastSheet extends StatefulWidget {
  const WeatherForecastSheet(
      {super.key, required this.region, required this.load});
  final String region;
  final Future<WeeklyWeather> Function(bool force) load;
  @override
  State<WeatherForecastSheet> createState() => _WeatherForecastSheetState();
}

class _WeatherForecastSheetState extends State<WeatherForecastSheet> {
  late Future<WeeklyWeather> _forecast = widget.load(false);

  void _refresh() {
    final nextForecast = widget.load(true);
    setState(() {
      _forecast = nextForecast;
    });
  }

  Widget _headerButton(String tooltip, IconData icon, VoidCallback onPressed) =>
      IconButton(
          tooltip: tooltip,
          style: IconButton.styleFrom(
              backgroundColor: TN.surfaceContainerLow,
              foregroundColor: TN.onSurface,
              fixedSize: const Size(44, 44)),
          onPressed: onPressed,
          icon: Icon(icon, size: 22));

  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .8,
          child: Column(children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 16, 16),
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Semantics(
                            header: true,
                            child: Text('주간 예보 · ${widget.region}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TN.headlineMd)),
                        const SizedBox(height: 4),
                        const Text('오늘부터 다음 주까지', style: TN.bodyMd),
                      ])),
                  const SizedBox(width: 8),
                  _headerButton('새로고침', Icons.refresh_rounded, _refresh),
                  const SizedBox(width: 4),
                  _headerButton('닫기', Icons.close_rounded,
                      () => Navigator.pop(context)),
                ])),
            Expanded(
                child: FutureBuilder<WeeklyWeather>(
                    future: _forecast,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                            child:
                                CircularProgressIndicator(color: TN.primary));
                      }
                      if (!snapshot.hasData) {
                        return Center(
                            child: TextButton(
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.primary),
                                onPressed: _refresh,
                                child: const Text('예보를 불러오지 못했어요 · 다시 시도')));
                      }
                      return _WeekList(forecast: snapshot.data!);
                    })),
          ])));
}

class _WeekList extends StatelessWidget {
  const _WeekList({required this.forecast});
  final WeeklyWeather forecast;

  @override
  Widget build(BuildContext context) {
    final temperatures = [
      for (final day in forecast.days) ...[
        if (day.low != null) day.low!,
        if (day.high != null) day.high!,
      ]
    ];
    final weekLow = temperatures.isEmpty ? 0.0 : temperatures.reduce(math.min);
    final weekHigh = temperatures.isEmpty ? 0.0 : temperatures.reduce(math.max);
    // 칸 너비가 정해진 표라 글자가 너무 커지면 잘려서 1.3배까지만 키웁니다.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          _Columns(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            date: const Text('날짜 / 날씨',
                maxLines: 1, softWrap: false, style: TN.labelMd),
            icon: const SizedBox.shrink(),
            rain: const Text('강수', style: TN.labelMd),
            temperatures: const Text('최저 / 최고',
                textAlign: TextAlign.right, style: TN.labelMd),
          ),
          Container(
            decoration: TN.card(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(children: [
              for (final (index, day) in forecast.days.indexed) ...[
                if (index > 0)
                  const Divider(
                      height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                _DayRow(
                    day: day,
                    today: index == 0,
                    weekLow: weekLow,
                    weekHigh: weekHigh),
              ]
            ]),
          ),
          const SizedBox(height: 12),
          if (forecast.notice != null) ...[
            Text(forecast.notice!, style: TN.bodySm),
            const SizedBox(height: 4),
          ],
          Text(
              '기상청 제공 · 중기예보는 ${forecast.midRegion} 대표 지역 기준이에요. '
              '강수확률은 하루 중 가장 높은 값이고, 예보는 발표에 따라 달라질 수 있어요.',
              style: TN.bodySm),
        ],
      ),
    );
  }
}

/// 제목 줄과 날짜 줄의 칸 너비를 똑같이 맞춥니다.
class _Columns extends StatelessWidget {
  const _Columns(
      {required this.date,
      required this.icon,
      required this.rain,
      required this.temperatures,
      this.padding = EdgeInsets.zero});
  final Widget date, icon, rain, temperatures;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: padding,
      child: LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 290;
        return Row(children: [
          SizedBox(
              width: (narrow ? 42 : 66) * scale,
              child: OverflowBox(
                  fit: OverflowBoxFit.deferToChild,
                  alignment: Alignment.centerLeft,
                  maxWidth: 100 * scale,
                  child: date)),
          SizedBox(width: 22, child: icon),
          SizedBox(
              width: 42 * scale,
              child: Align(alignment: Alignment.centerRight, child: rain)),
          SizedBox(width: narrow ? 6 : 10),
          Expanded(child: temperatures),
        ]);
      }),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow(
      {required this.day,
      required this.today,
      required this.weekLow,
      required this.weekHigh});
  final ForecastDay day;
  final bool today;
  final double weekLow, weekHigh;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  static String _degree(double? value) =>
      value == null ? '–' : '${value.round()}°'.replaceFirst('-', '−');

  (IconData, Color) get _icon {
    final condition = day.condition;
    if (condition == null) return (Icons.cloud_off_outlined, TN.outline);
    if (condition.contains('눈')) return (Icons.ac_unit_rounded, TN.primary);
    if (condition.contains('비') || condition.contains('소나기')) {
      return (Icons.water_drop_outlined, TN.primary);
    }
    if (condition == '맑음') return (Icons.wb_sunny_rounded, TN.starGold);
    return (Icons.cloud_outlined, TN.onSurfaceVariant);
  }

  Widget _temperature(BuildContext context, double? value, Color color) =>
      SizedBox(
        width: 36 * MediaQuery.textScalerOf(context).scale(1),
        child: Text(_degree(value),
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()])),
      );

  @override
  Widget build(BuildContext context) {
    final condition = day.condition ?? '예보 미제공';
    final (icon, color) = _icon;
    final rain = day.rainProbability;
    final wet = rain != null && rain >= 50;
    final name = today ? '오늘' : _weekdays[day.date.weekday - 1];
    return Semantics(
      label: [
        today ? '오늘' : '$name요일',
        '${day.date.month}월 ${day.date.day}일',
        condition,
        if (rain != null) '강수확률 $rain%',
        if (day.low != null) '최저 ${day.low!.round()}도',
        if (day.high != null) '최고 ${day.high!.round()}도',
      ].join(', '),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: _Columns(
          padding: const EdgeInsets.symmetric(vertical: 6),
          date: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: TN.labelLg),
                Text('${day.date.month}/${day.date.day}', style: TN.bodySm),
              ]),
          icon: Tooltip(
              message: condition, child: Icon(icon, size: 20, color: color)),
          rain: Text(rain == null ? '–' : '$rain%',
              style: TN.bodySm.copyWith(
                  color: wet ? TN.primary : TN.onSurfaceVariant,
                  fontWeight: wet ? FontWeight.w600 : FontWeight.w400)),
          temperatures: Row(children: [
            _temperature(context, day.low, TN.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
                child: _RangeBar(
                    low: day.low,
                    high: day.high,
                    weekLow: weekLow,
                    weekHigh: weekHigh)),
            _temperature(context, day.high, TN.onSurface),
          ]),
        ),
      ),
    );
  }
}

/// 주간 최저~최고 기온 안에서 그날의 기온 범위를 보여 주는 막대입니다.
class _RangeBar extends StatelessWidget {
  const _RangeBar(
      {required this.low,
      required this.high,
      required this.weekLow,
      required this.weekHigh});
  final double? low, high;
  final double weekLow, weekHigh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth;
        // 자리가 너무 좁으면 막대가 의미 없으므로 숫자만 보여 줍니다.
        if (width < 24) return const SizedBox.shrink();
        final span = weekHigh - weekLow;
        final from = low == null || span <= 0
            ? 0.0
            : ((low! - weekLow) / span).clamp(0.0, 1.0).toDouble();
        final to = high == null || span <= 0
            ? 1.0
            : ((high! - weekLow) / span).clamp(from, 1.0).toDouble();
        final barWidth = math.max(6.0, width * (to - from));
        return Container(
          height: 6,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: const Color(0xFFE8E8E9),
              borderRadius: BorderRadius.circular(3)),
          child: low == null || high == null
              ? null
              : Stack(children: [
                  Positioned(
                    left: math.min(width * from, width - barWidth),
                    width: barWidth,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: TN.primaryContainer,
                            borderRadius: BorderRadius.circular(3))),
                  ),
                ]),
        );
      });
}
