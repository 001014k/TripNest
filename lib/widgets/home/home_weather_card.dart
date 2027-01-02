import '../../services/location/location_access.dart';
import '../location/ensure_location.dart';
import 'home_skeleton.dart';
import '../common/app_overlays.dart';
import '../weather/weather_forecast_sheet.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../design/app_springs.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/weather/weather_forecast.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/home/home_weather_viewmodel.dart';
import '../../services/weather/weather_service.dart';

class HomeWeatherCard extends StatefulWidget {
  const HomeWeatherCard(
      {super.key, this.compact = false, this.pill = false, this.date});
  final bool compact;

  /// Clean Minimal 홈 제목 옆에 놓는 밝은 알약형 날씨입니다.
  final bool pill;

  /// 고른 날짜입니다. 오늘이 아니면 [pill]에 그날의 예보를 보여 줍니다.
  /// 비워 두면 항상 지금 날씨를 보여 줍니다.
  final DateTime? date;
  @override
  State<HomeWeatherCard> createState() => _HomeWeatherCardState();
}

class _HomeWeatherCardState extends State<HomeWeatherCard>
    with WidgetsBindingObserver {
  late final HomeWeatherViewModel _model;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _model = context.read<HomeWeatherViewModel>();
    WidgetsBinding.instance.addObserver(this);
    // 프로바이더 트리 구성이 끝난 뒤 변경 알림을 보냅니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _model.initialize();
      if (_otherDay != null) _model.requestForecast();
    });
    _timer = Timer.periodic(const Duration(minutes: 20), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _model.reload();
      }
    });
  }

  /// 오늘이 아닌 날짜를 골랐을 때만 그 날짜를 돌려줍니다.
  DateTime? get _otherDay {
    final date = widget.date;
    return date == null || DateUtils.isSameDay(date, DateTime.now())
        ? null
        : date;
  }

  @override
  void didUpdateWidget(covariant HomeWeatherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date == widget.date || _otherDay == null) return;
    // 화면을 그리는 중에는 변경 알림을 보낼 수 없어 그린 뒤에 요청합니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _model.requestForecast();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _model.reload();
  }

  Future<void> _pickRegion() async {
    const cities = [
      ('서울', 37.5665, 126.978),
      ('부산', 35.1796, 129.0756),
      ('인천', 37.4563, 126.7052),
      ('대전', 36.3504, 127.3845),
      ('대구', 35.8714, 128.6014),
      ('광주', 35.1595, 126.8526),
      ('강릉', 37.7519, 128.8761),
      ('제주', 33.4996, 126.5312)
    ];
    final city = await showAppSheet<(String, double, double)>(
      context: context,
      builder: (sheet) => AppSheet(
        title: '날씨 지역 선택',
        subtitle: '날씨를 확인할 지역을 선택해 주세요.',
        children: [
          AppSheetOption(
            title: '현재 위치로 설정',
            icon: Icons.my_location,
            onTap: () => Navigator.pop(sheet, ('현재 위치', 0.0, 0.0)),
          ),
          for (final city in cities)
            AppSheetOption(
              title: city.$1,
              icon: Icons.location_on_outlined,
              selected: _model.region == city.$1,
              onTap: () => Navigator.pop(sheet, city),
            )
        ],
      ),
    );
    if (city == null || !mounted) return;
    if (city.$1 == '현재 위치') {
      if (await ensureLocation(context) != LocationStatus.ready) return;
      await _model.useCurrentLocation();
    } else {
      await _model.selectRegion(city.$1, city.$2, city.$3);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openForecast() {
    showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: AppSpring.sheetStyle(context),
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (_) =>
            WeatherForecastSheet(region: _model.region, load: _model.loadWeek));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: _model,
      builder: (context, _) => GestureDetector(
          onTap: widget.compact || widget.pill ? null : _openForecast,
          child: widget.pill
              ? WeatherPill(
                  region: _model.region,
                  weather: _model.weather,
                  loading: _model.loading,
                  error: _model.error,
                  onRegion: _pickRegion,
                  onForecast: _openForecast,
                  onRetry: () => _model.reload(force: true),
                  forecast: switch (_otherDay) {
                    final day? => _model.forecastFor(day),
                    null => null,
                  },
                  onForecastRetry: () => _model.requestForecast(force: true),
                )
              : widget.compact
                  ? CompactWeatherContent(
                      region: _model.region,
                      weather: _model.weather,
                      loading: _model.loading,
                      error: _model.error,
                      onRegion: _pickRegion,
                      onForecast: _openForecast,
                      onRetry: () => _model.reload(force: true),
                    )
                  : WeatherCardContent(
                      region: _model.region,
                      weather: _model.weather,
                      loading: _model.loading,
                      error: _model.error,
                      onRegion: _pickRegion,
                      onForecast: _openForecast,
                      onRetry: () => _model.reload(force: true))));
}

IconData _weatherIcon(WeatherData? data,
        {required bool loading, required bool failed}) =>
    loading
        ? Icons.cloud_outlined
        : failed
            ? Icons.cloud_off_outlined
            : data == null
                ? Icons.cloud_outlined
                : data.precipitation == 3 || data.precipitation == 7
                    ? Icons.ac_unit
                    : data.precipitation != 0
                        ? Icons.water_drop_outlined
                        : data.sky == 1
                            ? Icons.wb_sunny_rounded
                            : Icons.cloud_rounded;

/// 밝은 화면용 날씨 알약입니다. 지역을 누르면 지역을 바꾸고,
/// 날씨를 누르면 주간 예보(실패 시 다시 시도)를 엽니다.
class WeatherPill extends StatelessWidget {
  const WeatherPill(
      {super.key,
      required this.region,
      required this.weather,
      required this.loading,
      required this.error,
      required this.onRegion,
      required this.onForecast,
      required this.onRetry,
      this.forecast,
      this.onForecastRetry});
  final String region;
  final WeatherData? weather;
  final bool loading;
  final String? error;
  final VoidCallback onRegion, onForecast, onRetry;

  /// 오늘이 아닌 날짜의 예보입니다. 비어 있으면 지금 날씨를 보여 줍니다.
  final ({DayForecastStatus status, ForecastDay? day})? forecast;
  final VoidCallback? onForecastRetry;

  /// 제목 옆 좁은 자리라 '서울특별시'는 '서울'로 줄입니다.
  String get _shortRegion => region == '위치 확인 중'
      ? '지역 선택'
      : region.replaceFirst(RegExp(r'(특별자치시|특별자치도|특별시|광역시)$'), '');

  static String _degree(double value) =>
      '${value.round()}°'.replaceFirst('-', '−');

  /// '비 1°/6°'처럼 짧은 날씨와 최저/최고 기온입니다.
  static String _forecastText(ForecastDay day) {
    final temperatures = [
      if (day.low != null) _degree(day.low!),
      if (day.high != null) _degree(day.high!),
    ].join('/');
    return [
      if (day.shortCondition != null) day.shortCondition!,
      if (temperatures.isNotEmpty) temperatures,
    ].join(' ');
  }

  static String _forecastLabel(ForecastDay day) => [
        '${day.date.month}월 ${day.date.day}일 예보',
        if (day.condition != null) day.condition!,
        if (day.low != null) '최저 ${day.low!.round()}도',
        if (day.high != null) '최고 ${day.high!.round()}도',
      ].join(', ');

  static IconData _forecastIcon(ForecastDay? day) =>
      switch (day?.shortCondition) {
        '비' || '비/눈' => Icons.water_drop_outlined,
        '눈' => Icons.ac_unit,
        '맑음' => Icons.wb_sunny_rounded,
        _ => Icons.cloud_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final selected = forecast;
    if (selected != null) {
      final day = selected.day;
      return switch (selected.status) {
        DayForecastStatus.loading => _pill(
            icon: Icons.cloud_outlined, status: '확인 중', muted: true),
        DayForecastStatus.failed => _pill(
            icon: Icons.cloud_off_outlined,
            status: '다시 시도',
            muted: true,
            refresh: true,
            tooltip: '예보 다시 불러오기',
            onStatus: onForecastRetry),
        DayForecastStatus.none => _pill(
            icon: Icons.cloud_off_outlined,
            status: '예보 없음',
            muted: true,
            tooltip: '아직 예보가 나오지 않은 날이에요. 주간 예보 보기',
            onStatus: onForecast),
        DayForecastStatus.ready => _pill(
            icon: _forecastIcon(day),
            status: _forecastText(day!),
            statusLabel: _forecastLabel(day),
            tooltip: '주간 예보 보기',
            onStatus: onForecast),
      };
    }
    final failed = error != null && !loading;
    final data = weather;
    final status = loading
        ? '확인 중'
        // 새로고침에 실패해도 마지막 날씨는 다시 시도 아이콘과 함께 남깁니다.
        : data != null
            ? '${data.condition} ${data.temperature.round()}°'
            : failed
                ? '다시 시도'
                : '날씨 보기';
    final icon =
        _weatherIcon(data, loading: loading, failed: failed && data == null);
    return _pill(
      icon: icon,
      status: status,
      muted: failed || loading,
      refresh: failed,
      tooltip: error ?? (data == null ? '날씨 지역 선택' : '주간 예보 보기'),
      onStatus: loading
          ? null
          : failed
              ? onRetry
              : data == null
                  ? onRegion
                  : onForecast,
    );
  }

  Widget _pill(
      {required IconData icon,
      required String status,
      String? statusLabel,
      bool muted = false,
      bool refresh = false,
      String tooltip = '',
      VoidCallback? onStatus}) {
    final sunny = icon == Icons.wb_sunny_rounded;
    const shape = StadiumBorder();
    return Material(
      color: TN.surface,
      shape: const StadiumBorder(side: TN.hairline),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: IntrinsicHeight(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Tooltip(
                message: '날씨 지역 선택',
                child: InkWell(
                  key: const ValueKey('home-weather-region'),
                  customBorder: shape,
                  onTap: onRegion,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon,
                          size: 17,
                          color: sunny ? TN.starGold : TN.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Flexible(
                          child: Text(_shortRegion,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.labelLg.copyWith(fontSize: 13))),
                    ]),
                  ),
                ),
              ),
            ),
            const VerticalDivider(
                width: 1, indent: 13, endIndent: 13, color: TN.outlineVariant),
            Tooltip(
              message: tooltip,
              child: InkWell(
                customBorder: shape,
                onTap: onStatus,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (refresh) ...[
                      const Icon(Icons.refresh_rounded,
                          size: 15, color: TN.onSurfaceVariant),
                      const SizedBox(width: 3),
                    ],
                    Text(status,
                        semanticsLabel: statusLabel,
                        style: TN.labelLg.copyWith(
                            fontSize: 13,
                            color: muted
                                ? TN.onSurfaceVariant
                                : TN.onSurface,
                            fontFeatures: const [
                              FontFeature.tabularFigures()
                            ])),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class CompactWeatherContent extends StatelessWidget {
  const CompactWeatherContent(
      {super.key,
      required this.region,
      required this.weather,
      required this.loading,
      required this.error,
      required this.onRegion,
      required this.onForecast,
      required this.onRetry});
  final String region;
  final WeatherData? weather;
  final bool loading;
  final String? error;
  final VoidCallback onRegion, onForecast, onRetry;

  @override
  Widget build(BuildContext context) {
    final failed = error != null && !loading;
    final data = weather;
    final status = loading
        ? '날씨 확인 중'
        : failed
            ? '날씨 확인 불가'
            : data == null
                ? '지역을 선택해 주세요'
                : '${data.temperature.round()}° · ${data.condition}';
    final icon = loading
        ? Icons.cloud_outlined
        : failed
            ? Icons.cloud_off_outlined
            : data == null
                ? Icons.cloud_outlined
                : data.precipitation == 3 || data.precipitation == 7
                    ? Icons.ac_unit
                    : data.precipitation != 0
                        ? Icons.water_drop_outlined
                        : data.sky == 1
                            ? Icons.wb_sunny_rounded
                            : Icons.cloud_rounded;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .09),
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
          borderRadius: BorderRadius.circular(18)),
      child: LayoutBuilder(builder: (context, constraints) {
        final regionButton = TextButton(
          key: const ValueKey('compact-weather-region'),
          onPressed: onRegion,
          style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 52),
              padding: const EdgeInsets.symmetric(horizontal: 8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.location_on_outlined, size: 18),
            const SizedBox(width: 6),
            Flexible(
                child: Text(region == '위치 확인 중' ? '지역 선택' : region,
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ]),
        );
        final weatherButton = Tooltip(
            message: error ?? (data == null ? status : '주간 예보 보기'),
            child: TextButton(
              onPressed: loading
                  ? null
                  : failed
                      ? onRetry
                      : data == null
                          ? onRegion
                          : onForecast,
              style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  disabledForegroundColor: const Color(0xFFD7D7DA),
                  minimumSize: const Size(48, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                Icon(icon, size: 20),
                const SizedBox(width: 7),
                Expanded(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                      Text(status,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      if (failed)
                        const Text('다시 시도',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFFD7D7DA))),
                    ])),
                if (!loading) ...[
                  const SizedBox(width: 5),
                  Icon(
                      failed
                          ? Icons.refresh_rounded
                          : Icons.chevron_right_rounded,
                      size: 18)
                ],
              ]),
            ));
        if (constraints.maxWidth < 240 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.4) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: Alignment.centerLeft, child: regionButton),
                weatherButton,
              ]);
        }
        return Row(children: [
          Expanded(
              flex: 4,
              child:
                  Align(alignment: Alignment.centerLeft, child: regionButton)),
          const SizedBox(width: 8),
          Expanded(flex: 6, child: weatherButton),
        ]);
      }),
    );
  }
}

class WeatherCardContent extends StatelessWidget {
  const WeatherCardContent(
      {super.key,
      required this.region,
      required this.weather,
      required this.loading,
      required this.error,
      required this.onRegion,
      this.onForecast,
      required this.onRetry});
  final String region;
  final WeatherData? weather;
  final bool loading;
  final String? error;
  final VoidCallback onRegion, onRetry;
  final VoidCallback? onForecast;

  @override
  Widget build(BuildContext context) {
    final data = weather;
    if (loading && data == null) {
      // 일반 화면 높이에 맞춥니다: 날씨 행 48px + 하단 영역 44px + 여백.
      return HomeSkeleton(
        height: 112 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
      );
    }
    if (data == null && error != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.cloud_off_outlined, size: 22),
          const SizedBox(width: 8),
          Expanded(
              child: Tooltip(
                  message: error!,
                  child: const Text('날씨를 불러오지 못했어요',
                      style: TextStyle(fontSize: 13)))),
          TextButton(
              onPressed: loading ? null : onRetry, child: const Text('다시 시도')),
        ]),
        Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                  onPressed: onRegion,
                  icon: const Icon(Icons.location_on_outlined, size: 16),
                  label: Text('$region ▾')),
              if (onForecast != null)
                TextButton(onPressed: onForecast, child: const Text('주간 예보')),
            ]),
      ]);
    }
    final icon = data == null
        ? Icons.cloud_outlined
        : data.precipitation == 3 || data.precipitation == 7
            ? Icons.ac_unit
            : data.precipitation != 0
                ? Icons.water_drop_outlined
                : data.sky == 1
                    ? Icons.wb_sunny_rounded
                    : Icons.cloud_rounded;
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, size: 27),
                const SizedBox(width: 8),
                if (data != null)
                  Text('${data.temperature.round()}°',
                      style: const TextStyle(
                          fontSize: 29, fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        data == null
                            ? '날씨 정보 없음'
                            : '${data.condition}\n최고 ${data.high?.round() ?? '–'}° · 최저 ${data.low?.round() ?? '–'}°',
                        style: const TextStyle(fontSize: 13, height: 1.5))),
                const SizedBox(width: 8),
                Expanded(
                    child: Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: onRegion,
                          icon:
                              const Icon(Icons.location_on_outlined, size: 16),
                          label: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(
                                child: Text(region,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis)),
                            const Icon(Icons.keyboard_arrow_down, size: 16),
                          ]),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ))),
              ]),
              const SizedBox(height: 8),
              if (error != null)
                Row(children: [
                  Expanded(
                      child: Text(error!,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF767E8D)))),
                  TextButton(
                      onPressed: loading ? null : onRetry,
                      child: const Text('다시 시도')),
                ]),
              Row(key: const ValueKey('weather-footer'), children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (error == null)
                        Text(data?.advice ?? '잠시만 기다려주세요.',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF767E8D))),
                      if (data != null) ...[
                        if (error == null) const SizedBox(height: 4),
                        Text(
                          '기상청 · ${data.observedAt.month}/${data.observedAt.day} ${data.observedAt.hour.toString().padLeft(2, '0')}:00 관측',
                          style: const TextStyle(
                              fontSize: 9, color: Color(0xFF8C95A1)),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onForecast != null)
                  TextButton(
                    onPressed: onForecast,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: const Color(0xFF60788C),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('주간 예보'),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, size: 16),
                      ],
                    ),
                  ),
              ]),
            ]));
  }
}
