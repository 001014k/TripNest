import '../../services/places/place_reference.dart';

class LinkPlacePreview {
  const LinkPlacePreview({
    required this.url,
    required this.title,
    required this.address,
    this.latitude,
    this.longitude,
    this.placeId,
    this.googleTitle = false,
  });

  final String url;
  final String title;
  final String address;
  final double? latitude;
  final double? longitude;

  /// Google 장소 ID입니다. 이름·주소와 달리 기한 없이 저장할 수 있습니다.
  final String? placeId;

  /// 이름이 게시물이 아니라 Google에서 온 것인지입니다.
  final bool googleTitle;

  /// DB에 저장할 값입니다. Google에서 받은 글자는 장소 ID로 바꿉니다.
  String get storedTitle =>
      googleTitle && placeId != null ? PlaceReference.place(placeId!) : title;
  String get storedAddress =>
      placeId != null ? PlaceReference.place(placeId!) : address;

  LinkPlacePreview copyWith({
    String? url,
    String? title,
    String? address,
    bool clearLocation = false,
  }) {
    return LinkPlacePreview(
      url: url ?? this.url,
      title: title ?? this.title,
      address: address ?? this.address,
      latitude: clearLocation ? null : latitude,
      longitude: clearLocation ? null : longitude,
      placeId: placeId,
      // 이름을 바꾸면 더는 Google에서 받은 이름이 아닙니다.
      googleTitle: googleTitle && title == null,
    );
  }
}
