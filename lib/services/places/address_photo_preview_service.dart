import 'place_lookup_repository.dart';
import 'place_photo_resolver.dart';
import 'package:http/http.dart' as http;
import '../../models/places/place_photo.dart';

class AddressPhotoPreviewService {
  const AddressPhotoPreviewService(
      {http.Client? client, PlacePhotoResolver? resolver})
      : _client = client,
        _resolver = resolver;
  final PlacePhotoResolver? _resolver;
  final http.Client? _client;
  // 완료된 사진 참조·URL은 보관하지 않고 진행 중인 요청만 공유합니다.
  static final _pending =
      <(http.Client?, PlacePhotoResolver?, String), Future<PlacePhoto?>>{};
  static final _pendingLists =
      <(http.Client?, String), Future<List<PlacePhoto>>>{};

  String cacheKey(String address, String? title) =>
      '${address.trim().toLowerCase()}|${title?.trim().toLowerCase() ?? ''}';

  Future<List<PlacePhoto>> loadPhotoEntries(String address, String? title) {
    final key = (_client, cacheKey(address, title));
    final pending = _pendingLists[key];
    if (pending != null) return pending;
    late final Future<List<PlacePhoto>> request;
    request = Future<List<PlacePhoto>>.sync(() async {
      if (address.trim().isEmpty && (title?.trim().isEmpty ?? true)) return [];
      final query =
          title != null && title.isNotEmpty ? '$title, $address' : address;
      final repository = _client == null
          ? PlaceLookupRepository.shared
          : PlaceLookupRepository(client: _client);
      return PlaceLookupRepository.photos(
          await repository.lookup(query, PlaceLookupRepository.photoFields));
    }).whenComplete(() {
      if (identical(_pendingLists[key], request)) _pendingLists.remove(key);
    });
    _pendingLists[key] = request;
    return request;
  }

  Future<PlacePhoto?> loadPhoto(String address, String? title) {
    final key = (_client, _resolver, cacheKey(address, title));
    final pending = _pending[key];
    if (pending != null) return pending;
    late final Future<PlacePhoto?> request;
    request = Future<PlacePhoto?>.sync(() async {
      final photos = await loadPhotoEntries(address, title);
      if (photos.isEmpty) return null;
      final photo = photos.first;
      return photo.withReference(await (_resolver ?? PlacePhotoResolver.shared)
          .resolve(photo.reference));
    }).whenComplete(() {
      if (identical(_pending[key], request)) _pending.remove(key);
    });
    _pending[key] = request;
    return request;
  }

  Future<String?> load(String address, String? title) async =>
      (await loadPhoto(address, title))?.reference;
  Future<List<String>> loadPhotos(String address, String? title) async =>
      (await loadPhotoEntries(address, title)).map((p) => p.reference).toList();
  // 이전 호출자 호환용. 삭제할 완료 캐시는 더 이상 없습니다.
  Future<void> clear(String address, String? title) async {}
}
