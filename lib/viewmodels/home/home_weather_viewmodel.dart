import 'dart:async' show unawaited;
import 'package:flutter/foundation.dart';
import 'dart:ui' show Locale;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../../services/weather/weather_service.dart';
import '../../models/weather/weather_forecast.dart';

/// 앱 범위의 날씨 상태는 홈 화면이 제거되었다가 다시 생성되어도 유지됩니다.
class HomeWeatherViewModel extends ChangeNotifier {
  HomeWeatherViewModel({WeatherService? service})
      : _service = service ?? WeatherService();
  final WeatherService _service;

  /// 현재 위치의 날씨를 보여줄 수 없을 때 대신 사용하는 지역입니다.
  static const _fallbackName = '서울';
  static const _fallbackLat = 37.5665, _fallbackLon = 126.978;

  bool _disposed = false;
  bool _initialized = false;
  double _lat = _fallbackLat, _lon = _fallbackLon;
  String _region = '위치 확인 중';
  bool _automaticRegion = true;
  bool _hasRegion = false;

  /// 지금 지역이 실제 현재 위치에서 찾은 곳인지 나타냅니다.
  bool _located = false;
  WeatherData? _weather;
  String? _error;
  bool _loading = false;
  int _requestId = 0;

  String get region => _region;
  WeatherData? get weather => _weather;
  String? get error => _error;
  bool get loading => _loading;

  /// 주간 예보가 다루는 날수입니다(오늘 포함).
  static const forecastDays = 8;
  WeeklyWeather? _week;

  /// 예보를 받은 지역과 지금 받고 있는 지역의 격자입니다.
  (int, int)? _weekPoint, _weekLoadingPoint;
  bool _weekFailed = false;

  /// 오늘이 아닌 날짜를 한 번이라도 골랐는지입니다.
  /// 그 전에는 예보를 요청하지 않습니다.
  bool _wantsForecast = false;

  /// [date]의 예보와 상태입니다.
  ({DayForecastStatus status, ForecastDay? day}) forecastFor(DateTime date) {
    final now = DateTime.now();
    final offset = DateTime.utc(date.year, date.month, date.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    if (offset < 0 || offset >= forecastDays) {
      return (status: DayForecastStatus.none, day: null);
    }
    final point = WeatherService.grid(_lat, _lon);
    if (_hasRegion && _weekPoint == point) {
      final day = _week?.days
          .where((d) =>
              d.date.year == date.year &&
              d.date.month == date.month &&
              d.date.day == date.day)
          .firstOrNull;
      if (day != null && day.hasData) {
        return (status: DayForecastStatus.ready, day: day);
      }
      if (_weekLoadingPoint == null && !_weekFailed) {
        // 일부만 받은 경우에는 다시 시도할 수 있게 합니다.
        return (
          status: _week?.notice != null
              ? DayForecastStatus.failed
              : DayForecastStatus.none,
          day: null
        );
      }
    }
    return (
      status: _weekFailed && _weekLoadingPoint == null
          ? DayForecastStatus.failed
          : DayForecastStatus.loading,
      day: null
    );
  }

  /// 오늘이 아닌 날짜를 골랐을 때 부릅니다.
  /// 20분 안에 받은 예보는 서비스가 저장해 둔 것을 씁니다.
  Future<void> requestForecast({bool force = false}) {
    _wantsForecast = true;
    return _loadForecast(force: force);
  }

  Future<void> _loadForecast({bool force = false}) async {
    // 지역을 찾는 중이면 지역이 정해진 뒤 [_reload]가 다시 부릅니다.
    if (_disposed || !_hasRegion) return;
    final point = WeatherService.grid(_lat, _lon);
    if (_weekLoadingPoint == point) return;
    _weekLoadingPoint = point;
    _weekFailed = false;
    notifyListeners();
    WeeklyWeather? week;
    try {
      week = await _service.loadWeek(_lat, _lon, force: force);
    } catch (_) {/* 아래에서 실패로 표시합니다. */}
    // 기다리는 사이 지역이 바뀌었으면 새 지역의 요청에 맡깁니다.
    if (_disposed || _weekLoadingPoint != point) return;
    _weekLoadingPoint = null;
    if (week == null) {
      _weekFailed = true;
    } else {
      _week = week;
      _weekPoint = point;
    }
    notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) {
      await reload();
      return;
    }
    _initialized = true;
    await useCurrentLocation();
  }

  Future<void> reload({bool force = false}) => _automaticRegion
      ? useCurrentLocation(force: force)
      : _reload(force: force);

  Future<void> selectRegion(
      String name, double latitude, double longitude) async {
    _initialized = true;
    _automaticRegion = false;
    _hasRegion = true;
    _located = false;
    _requestId++;
    _loading = false;
    _lat = latitude;
    _lon = longitude;
    _region = name;
    _weather = _service.cachedWeather(latitude, longitude);
    await _reload();
  }

  Future<WeeklyWeather> loadWeek(bool force) {
    if (!_hasRegion) throw WeatherException('현재 위치를 확인하거나 지역을 선택해 주세요.');
    return _service.loadWeek(_lat, _lon, force: force);
  }

  Future<void> useCurrentLocation({bool force = false}) async {
    if (_disposed || _loading) return;
    _automaticRegion = true;
    final request = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('위치 서비스를 켜거나 지역을 직접 선택해 주세요.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw StateError('위치 접근을 허용하거나 지역을 직접 선택해 주세요.');
      }
      final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 7)));
      final grid = WeatherService.grid(position.latitude, position.longitude);
      if (grid.$1 < 1 || grid.$1 > 149 || grid.$2 < 1 || grid.$2 > 253) {
        throw StateError('국내 지역을 선택해 주세요.');
      }
      String name = '현재 위치';
      try {
        final geocoder = Geocoding();
        final places = await geocoder
            .placemarkFromCoordinates(position.latitude, position.longitude,
                locale: const Locale('ko', 'KR'))
            .timeout(const Duration(seconds: 5));
        if (places.isNotEmpty) {
          final place = places.first;
          name = [
            place.locality,
            place.administrativeArea,
            place.subAdministrativeArea
          ].whereType<String>().firstWhere((value) => value.trim().isNotEmpty,
              orElse: () => '현재 위치');
        }
      } catch (_) {/* 날씨 조회에는 계속 실제 좌표를 사용합니다. */}
      if (_disposed || request != _requestId) return;
      _lat = position.latitude;
      _lon = position.longitude;
      _region = name;
      _hasRegion = true;
      _located = true;
      _weather = _service.cachedWeather(_lat, _lon);
      _loading = false;
      await _reload(force: force);
    } catch (_) {
      if (_disposed || request != _requestId) return;
      _loading = false;
      // 앞서 찾은 현재 위치가 있으면 그 지역을 유지하고, 없으면 서울을 보여줍니다.
      if (!_located) {
        _useFallbackRegion(_service.cachedWeather(_fallbackLat, _fallbackLon));
      }
      await _reload(force: force);
    }
  }

  void _useFallbackRegion(WeatherData? weather) {
    _lat = _fallbackLat;
    _lon = _fallbackLon;
    _region = _fallbackName;
    _hasRegion = true;
    _located = false;
    _weather = weather;
  }

  /// 현재 위치의 날씨가 없을 때만 서울 날씨를 한 번 더 요청합니다.
  /// 직접 고른 지역이나 이미 보여준 날씨는 바꾸지 않습니다.
  Future<WeatherData?> _loadFallback({required bool force}) async {
    if (!_automaticRegion ||
        _weather != null ||
        WeatherService.grid(_lat, _lon) ==
            WeatherService.grid(_fallbackLat, _fallbackLon)) {
      return null;
    }
    try {
      return await _service.load(_fallbackLat, _fallbackLon, force: force);
    } catch (_) {
      return null;
    }
  }

  Future<void> _reload({bool force = false}) async {
    if (_disposed || _loading) return;
    final request = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _service.load(_lat, _lon, force: force);
      if (_disposed || request != _requestId) return;
      _weather = data;
      notifyListeners();
    } catch (error) {
      if (_disposed || request != _requestId) return;
      final fallback = await _loadFallback(force: force);
      if (_disposed || request != _requestId) return;
      if (fallback != null) {
        _useFallbackRegion(fallback);
        notifyListeners();
        return;
      }
      _error = error is WeatherException ? error.message : '날씨를 불러오지 못했어요.';
      notifyListeners();
    } finally {
      if (!_disposed && request == _requestId) {
        _loading = false;
        notifyListeners();
        // 지역이 바뀌었거나 시간이 지났으면 예보도 함께 새로 받습니다.
        if (_wantsForecast) unawaited(_loadForecast(force: force));
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _service.dispose();
    super.dispose();
  }
}
