import '../../services/infrastructure/server_time.dart';

class SharedLinkModel {
  final String? id; // nullable로 변경
  final String userId;
  final String url;
  final String platform;
  final DateTime createdAt;
  final String? placeTitle;
  final String? placeAddress;
  final double? placeLatitude;
  final double? placeLongitude;

  /// DB에 저장된 값입니다. Google 장소면 글자 대신 장소 ID 표기입니다.
  final String? storedTitle, storedAddress;

  SharedLinkModel({
    this.id, // nullable이므로 required 제거
    required this.userId,
    required this.url,
    required this.platform,
    required this.createdAt,
    this.placeTitle,
    this.placeAddress,
    this.placeLatitude,
    this.placeLongitude,
    String? storedTitle,
    String? storedAddress,
  })  : storedTitle = storedTitle ?? placeTitle,
        storedAddress = storedAddress ?? placeAddress;

  factory SharedLinkModel.fromMap(Map<String, dynamic> map) {
    return SharedLinkModel(
      id: map['id'] as String?, // null 가능
      userId: map['user_id'] as String,
      url: map['url'] as String,
      platform: map['platform'] ?? 'unknown',
      createdAt: parseServerTime(map['created_at'])!,
      placeTitle: map['place_title'] as String?,
      placeAddress: map['place_address'] as String?,
      placeLatitude: (map['place_latitude'] as num?)?.toDouble(),
      placeLongitude: (map['place_longitude'] as num?)?.toDouble(),
      storedTitle: map['place_title_ref'] as String?,
      storedAddress: map['place_address_ref'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      // 'id': id,  // 제거: insert 시 자동 생성되므로 제외
      'user_id': userId,
      'url': url,
      'platform': platform,
      'created_at': createdAt.toIso8601String(),
      'place_title': storedTitle,
      'place_address': storedAddress,
      'place_latitude': placeLatitude,
      'place_longitude': placeLongitude,
    };
  }
}
