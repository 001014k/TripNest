import '../../services/places/place_reference.dart';

class MarkerModel {
  final String id;
  final String? ownerId;
  final Set<String> listIds;
  final String title;
  final String keyword;
  final String address;
  final double lat;
  final double lng;
  final String markerImagePath;

  MarkerModel({
    required this.id,
    this.ownerId,
    this.listIds = const {},
    required this.title,
    required this.keyword,
    required this.address,
    required this.lat,
    required this.lng,
    required this.markerImagePath,
  });

  // Supabase에서 받은 Map<String, dynamic>용
  factory MarkerModel.fromMap(Map<String, dynamic> data) {
    return MarkerModel(
      id: data['id'] as String,
      ownerId: data['user_id'] as String?,
      listIds: (data['list_bookmarks'] as List? ?? [])
          .whereType<Map>()
          .where((row) => row['deleted_at'] == null)
          .map((row) => row['list_id']?.toString())
          .whereType<String>()
          .toSet(),
      // 이름을 조회하지 않은 행이면 장소 ID가 화면에 보이지 않게 비웁니다.
      title: PlaceReference.visible(data['title'] ?? 'No Title'),
      keyword: data['keyword'] ?? 'default',
      address: PlaceReference.visible(data['address'] ?? 'No Address'),
      lat: (data['lat'] ?? 0.0).toDouble(),
      lng: (data['lng'] ?? 0.0).toDouble(),
      markerImagePath: data['marker_image_path'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'keyword': keyword,
      'address': address,
      'lat': lat,
      'lng': lng,
      'markerImagePath': markerImagePath,
    };
  }
}
