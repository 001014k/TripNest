import '../../models/places/place_photo.dart';
import 'package:flutter/foundation.dart';

import '../../services/places/address_photo_preview_service.dart';

class AddressPhotoPreviewViewModel extends ChangeNotifier {
  AddressPhotoPreviewViewModel(this.address, this.title,
      {AddressPhotoPreviewService? service})
      : _service = service ?? const AddressPhotoPreviewService() {
    _loadPhotoUrl();
  }

  final String address;
  final String? title;
  final AddressPhotoPreviewService _service;

  PlacePhoto? _photo;
  PlacePhoto? get photo => _photo;
  bool _isLoading = true;
  String? _error;
  bool _disposed = false;

  String? get photoUrl => _photo?.reference;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _loadPhotoUrl() async {
    _isLoading = true;
    _error = null;
    _notify();
    try {
      _photo = await _service.loadPhoto(address, title);
      if (_photo == null) _error = '장소 사진이 없어요.';
    } catch (error) {
      _error = error.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> refresh() async {
    await _service.clear(address, title);
    await _loadPhotoUrl();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
