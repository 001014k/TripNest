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

/// 지도 확대 정도에 맞춰, 번호가 가려질 만큼 겹치는 핀을 묶습니다.
/// 돌려주는 값은 [points]의 원래 번호이고, 묶음의 첫 번호가 핀을 놓을 자리예요.
/// 첫 핀과의 거리만 보므로 길게 늘어선 장소가 한 덩어리로 이어지지 않습니다.
List<List<int>> groupOverlappingPins(List<LatLng> points, double zoom,
    {double minGap = 30}) {
  // 구글 지도는 zoom 0에서 세계 전체를 256 크기로 그립니다.
  final world = 256 * math.pow(2, zoom).toDouble();
  math.Point<double> onScreen(LatLng point) {
    final sin = math.sin(point.latitude * math.pi / 180);
    return math.Point(
        (point.longitude + 180) / 360 * world,
        (.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * world);
  }

  final spots = [for (final point in points) onScreen(point)];
  final groups = <List<int>>[];
  for (var i = 0; i < spots.length; i++) {
    List<int>? nearest;
    var best = minGap;
    for (final group in groups) {
      final gap = spots[group.first].distanceTo(spots[i]);
      if (gap < best) {
        best = gap;
        nearest = group;
      }
    }
    nearest == null ? groups.add([i]) : nearest.add(i);
  }
  return groups;
}

/// 핀에 적을 번호입니다. '5·6', 셋 이상 이어지면 '1–4'처럼 줄이고
/// 그래도 길면 '1·3 +2'처럼 남은 장소 수를 적습니다.
String routeNumbersLabel(List<int> numbers) {
  final parts = <(String, int)>[];
  for (var i = 0; i < numbers.length;) {
    var end = i;
    while (end + 1 < numbers.length && numbers[end + 1] == numbers[end] + 1) {
      end++;
    }
    if (end - i >= 2) {
      parts.add(('${numbers[i]}–${numbers[end]}', end - i + 1));
    } else {
      for (var j = i; j <= end; j++) {
        parts.add(('${numbers[j]}', 1));
      }
    }
    i = end + 1;
  }
  String join(Iterable<(String, int)> items) =>
      items.map((item) => item.$1).join('·');
  if (parts.length <= 3) return join(parts);
  final rest = parts.skip(2).fold(0, (sum, item) => sum + item.$2);
  return '${join(parts.take(2))} +$rest';
}
