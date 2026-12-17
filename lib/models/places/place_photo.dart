/// 현재 화면에 표시할 사진과 함께 받은 출처 정보. 영구 저장하지 않습니다.
class PlacePhoto {
  const PlacePhoto(
      {required this.reference,
      this.authors = const [],
      this.googleMapsUri,
      this.isGoogle = true});
  final String reference;
  final List<PhotoAuthor> authors;
  final String? googleMapsUri;
  final bool isGoogle;
  PlacePhoto withReference(String url) => PlacePhoto(
      reference: url,
      authors: authors,
      googleMapsUri: googleMapsUri,
      isGoogle: isGoogle);
}

class PhotoAuthor {
  const PhotoAuthor({required this.name, this.uri, this.avatar});
  final String name;
  final String? uri, avatar;
  factory PhotoAuthor.fromMap(Map value) => PhotoAuthor(
      name: value['displayName']?.toString() ?? '사진 작성자',
      uri: value['uri']?.toString(),
      avatar: value['photoUri']?.toString());
}

bool isGooglePhotoUrl(String value) {
  final host = Uri.tryParse(value)?.host.toLowerCase() ?? '';
  return ['googleapis.com', 'googleusercontent.com', 'ggpht.com', 'gstatic.com']
      .any((domain) => host == domain || host.endsWith('.$domain'));
}
