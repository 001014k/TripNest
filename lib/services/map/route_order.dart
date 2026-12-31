import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

/// 두 지점 사이의 직선거리(미터)입니다. 실제 길을 따라간 거리는 이보다 깁니다.
double straightMeters(LatLng a, LatLng b) {
  double radians(double degrees) => degrees * math.pi / 180;
  final latitude = math.sin(radians(b.latitude - a.latitude) / 2);
  final longitude = math.sin(radians(b.longitude - a.longitude) / 2);
  final h = latitude * latitude +
      math.cos(radians(a.latitude)) *
          math.cos(radians(b.latitude)) *
          longitude *
          longitude;
  return 2 * 6371000 * math.asin(math.min(1, math.sqrt(h)));
}

/// '850m', '1.2km'처럼 짧게 적습니다.
String distanceLabel(double meters) => meters < 1000
    ? '${meters.round()}m'
    : '${(meters / 1000).toStringAsFixed(1)}km';

/// 첫 장소는 그대로 두고, 매번 아직 들르지 않은 가장 가까운 곳을 고른 순서입니다.
/// 돌려주는 값은 [points]의 원래 번호예요.
List<int> nearestOrder(List<LatLng> points) {
  if (points.isEmpty) return [];
  final rest = [for (var i = 1; i < points.length; i++) i];
  final order = [0];
  while (rest.isNotEmpty) {
    final from = points[order.last];
    var best = rest.first;
    for (final index in rest) {
      if (straightMeters(from, points[index]) <
          straightMeters(from, points[best])) {
        best = index;
      }
    }
    rest.remove(best);
    order.add(best);
  }
  return order;
}
