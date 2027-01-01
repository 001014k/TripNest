import 'dart:typed_data';
import '../../models/places/place_photo.dart';
import '../../services/places/place_lookup_repository.dart';
import 'no_store_image.dart';

/// 화면에 떠 있는 사진 한 장입니다.
typedef ShownPlacePhoto = ({PlacePhoto photo, Uint8List bytes});

/// 장소를 보던 화면이 상세 화면을 열 때 넘겨주는 내용입니다.
/// 상세 화면이 한 번 쓰고 나면 남겨 두지 않습니다.
class PlaceDetailHandoff {
  const PlaceDetailHandoff({this.details, this.photos = const {}});
  final Map<String, dynamic>? details;

  /// 앞 화면에 떠 있던 사진들입니다. 키는 [details]에 들어 있는 사진의 주소입니다.
  final Map<String, ShownPlacePhoto> photos;
}

/// 지금 화면에 떠 있는 장소 사진을 다음 화면이 다시 요청하지 않고 이어서 쓰게 합니다.
///
/// 저장소가 아닙니다. 사진을 보여 주는 위젯이 사라지면 여기서도 바로 사라집니다.
class DisplayedPlacePhotos {
  static final shared = DisplayedPlacePhotos();

  final _entries =
      <Object, ({String key, PlacePhoto photo, PhotoDisplaySession session})>{};

  /// 이름과 주소로 찾을 때 쓰는 키입니다.
  static String placeKey(String? title, String? address) =>
      PlaceLookupRepository.queryKey('${title ?? ''} ${address ?? ''}');

  void show(
      Object owner, String key, PlacePhoto photo, PhotoDisplaySession session) {
    if (key.isNotEmpty) {
      _entries[owner] = (key: key, photo: photo, session: session);
    }
  }

  void clear(Object owner) => _entries.remove(owner);

  /// 아직 내려받는 중이거나 화면에서 사라진 사진은 null입니다.
  ShownPlacePhoto? find(String key) {
    for (final entry in _entries.values) {
      final bytes = entry.session.bytes;
      if (entry.key == key && bytes != null) {
        return (photo: entry.photo, bytes: bytes);
      }
    }
    return null;
  }
}
