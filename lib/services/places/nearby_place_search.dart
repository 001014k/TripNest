import 'place_lookup_repository.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

class NearbySearchException implements Exception {
  const NearbySearchException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The preset's coordinates are authoritative; the model never guesses a center.
class NearbySearchRequest {
  const NearbySearchRequest(
      this.latitude, this.longitude, this.radius, this.categories);
  final double latitude;
  final double longitude;
  final double radius;
  final List<String> categories;

  static const categoryTypes = {
    '산책·공원': ['park'],
    '볼거리·문화': ['tourist_attraction', 'museum', 'art_gallery'],
    '맛집': ['restaurant'],
    '카페': ['cafe'],
  };

  static NearbySearchRequest? fromPrompt(String prompt) {
    if (!prompt.contains('메뉴: 근처 명소') || !prompt.contains('현재 위치:')) {
      return null;
    }
    final coordinates =
        RegExp(r'위도\s*(-?\d+(?:\.\d+)?),\s*경도\s*(-?\d+(?:\.\d+)?)')
            .firstMatch(prompt);
    final radiusMatch =
        RegExp(r'희망 반경:\s*(\d+(?:\.\d+)?)\s*km').firstMatch(prompt);
    final categoriesMatch =
        RegExp(r'^종류:\s*(.+)$', multiLine: true).firstMatch(prompt);
    if (coordinates == null || radiusMatch == null || categoriesMatch == null) {
      throw const NearbySearchException(
          '검색 조건을 확인하지 못했어요. 현재 위치와 검색 반경을 다시 선택해주세요.');
    }
    final lat = double.parse(coordinates.group(1)!);
    final lng = double.parse(coordinates.group(2)!);
    final radius = double.parse(radiusMatch.group(1)!) * 1000;
    final categories =
        categoriesMatch.group(1)!.split(',').map((s) => s.trim()).toList();
    if (!lat.isFinite ||
        lat.abs() > 90 ||
        !lng.isFinite ||
        lng.abs() > 180 ||
        !radius.isFinite ||
        radius <= 0 ||
        radius > 50000 ||
        categories.any((c) => !categoryTypes.containsKey(c))) {
      throw const NearbySearchException(
          '위치 또는 검색 조건이 올바르지 않아요. 조건을 다시 선택해주세요.');
    }
    return NearbySearchRequest(lat, lng, radius, categories);
  }
}

class NearbyPlaceSearch {
  const NearbyPlaceSearch(this.client, {this.repository});
  final PlaceLookupRepository? repository;
  final http.Client client;

  Future<List<Map<String, dynamic>>> search(NearbySearchRequest request) async {
    final http.Response response;
    try {
      response = await client
          .post(
            Uri.https('places.googleapis.com', '/v1/places:searchNearby'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': 'server-managed',
              'X-Goog-FieldMask':
                  'places.id,places.displayName,places.formattedAddress,places.location,places.rating,places.types',
            },
            body: jsonEncode({
              'includedTypes': request.categories
                  .expand((c) => NearbySearchRequest.categoryTypes[c]!)
                  .toSet()
                  .toList(),
              'maxResultCount': 20,
              'languageCode': 'ko',
              'rankPreference': 'DISTANCE',
              'locationRestriction': {
                'circle': {
                  'center': {
                    'latitude': request.latitude,
                    'longitude': request.longitude
                  },
                  'radius': request.radius,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const NearbySearchException(
          '주변 장소 검색 시간이 초과됐어요. 연결을 확인하고 다시 시도해주세요.');
    } on http.ClientException {
      throw const NearbySearchException('주변 장소 검색에 연결하지 못했어요. 네트워크를 확인해주세요.');
    }
    if (response.statusCode != 200) {
      throw NearbySearchException(switch (response.statusCode) {
        401 => '로그인 상태를 확인한 뒤 주변 장소 검색을 다시 시도해주세요.',
        429 => '장소 검색 요청이 많아요. 잠시 후 다시 시도해주세요.',
        _ => '주변 장소 검색 서비스에 연결하지 못했어요. 잠시 후 다시 시도해주세요.',
      });
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const NearbySearchException('장소 검색 결과를 읽지 못했어요. 다시 시도해주세요.');
    }
    if (decoded is! Map ||
        (decoded['places'] != null && decoded['places'] is! List)) {
      throw const NearbySearchException('장소 검색 결과 형식이 올바르지 않아요. 다시 시도해주세요.');
    }
    final results = <Map<String, dynamic>>[];
    final ids = <String>{};
    for (final place in (decoded['places'] as List? ?? []).whereType<Map>()) {
      final location = place['location'];
      final name =
          place['displayName'] is Map ? place['displayName']['text'] : null;
      final address = place['formattedAddress'];
      if (location is! Map ||
          location['latitude'] is! num ||
          location['longitude'] is! num ||
          name is! String ||
          name.trim().isEmpty ||
          address is! String ||
          address.trim().isEmpty) {
        continue;
      }
      final lat = (location['latitude'] as num).toDouble();
      final lng = (location['longitude'] as num).toDouble();
      if (!lat.isFinite || lat.abs() > 90 || !lng.isFinite || lng.abs() > 180) {
        continue;
      }
      final distance = _distance(request.latitude, request.longitude, lat, lng);
      if (distance > request.radius) continue;
      final types = (place['types'] as List? ?? []).whereType<String>().toSet();
      final matching = request.categories
          .where(
              (c) => NearbySearchRequest.categoryTypes[c]!.any(types.contains))
          .toList();
      if (matching.isEmpty) continue;
      if (!ids.add(place['id']?.toString() ?? '$name:$lat:$lng')) continue;
      await (repository ?? PlaceLookupRepository.shared)
          .rememberSearchResult(place);
      results.add({
        'placeId': place['id'],
        'placeName': name,
        'address': address,
        'location': {'latitude': lat, 'longitude': lng},
        'rating': place['rating'],
        'found': true,
        'distanceMeters': distance,
        'description': '${matching.join('·')} 유형으로 검색된 가까운 장소입니다.',
      });
    }
    results.sort((a, b) => (a['distanceMeters'] as double)
        .compareTo(b['distanceMeters'] as double));
    return results.take(5).toList();
  }

  static double _distance(double lat1, double lng1, double lat2, double lng2) {
    const rad = math.pi / 180;
    final a = math.pow(math.sin((lat2 - lat1) * rad / 2), 2) +
        math.cos(lat1 * rad) *
            math.cos(lat2 * rad) *
            math.pow(math.sin((lng2 - lng1) * rad / 2), 2);
    return 6371000 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
  }

  static String answer(
      NearbySearchRequest request, List<Map<String, dynamic>> places) {
    final radius = '${request.radius / 1000}'.replaceFirst(RegExp(r'\.0$'), '');
    if (places.isEmpty) {
      return '현재 위치에서 반경 ${radius}km 안에 선택한 종류의 장소를 찾지 못했어요. 검색 반경을 넓히거나 다른 종류를 선택해주세요.';
    }
    return [
      '[현재 위치 반경 ${radius}km 주변 장소]',
      for (final place in places) ...[
        '• ${place['placeName']} (검증됨)',
        ' → 주소: ${place['address']}',
        ' → 설명: ${place['description']} 현재 위치에서 직선거리 약 ${(place['distanceMeters'] as double).round()}m.',
      ],
      '\n가까운 순서이며 거리는 직선거리로, 실제 도보 거리와 달라요. 검증됨은 Google 지도상 장소 존재 확인을 뜻하며 영업 여부는 방문 전 확인해주세요.',
    ].join('\n');
  }
}
