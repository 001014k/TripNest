import '../common/visible_load_gate.dart';
import '../../models/places/place_photo.dart';
import '../places/lazy_place_photo.dart';
import 'package:flutter/material.dart';
import '../../models/community/community_post_model.dart';
import '../../services/places/address_photo_preview_service.dart';

class CommunityPostGallery extends StatefulWidget {
  const CommunityPostGallery(
      {super.key, required this.post, this.service, this.topInset = 0});
  final CommunityPost post;
  final double topInset;
  final AddressPhotoPreviewService? service;

  @override
  State<CommunityPostGallery> createState() => _CommunityPostGalleryState();
}

class _CommunityPostGalleryState extends State<CommunityPostGallery>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => _started;
  List<PlacePhoto> _photos = [];
  int _index = 0;
  bool _loading = true;
  bool _started = false;
  bool _failed = false;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _revision++;
    _photos = [];
    _index = 0;
    _loading = true;
    _started = false;
    _failed = false;
    final cover = widget.post.placeImagePath ?? '';
    if (!isGooglePhotoUrl(cover) &&
        ['http', 'https'].contains(Uri.tryParse(cover)?.scheme)) {
      _photos = [PlacePhoto(reference: cover, isGoogle: false)];
    }
  }

  @override
  void didUpdateWidget(covariant CommunityPostGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id ||
        oldWidget.post.placeTitle != widget.post.placeTitle ||
        oldWidget.post.placeAddress != widget.post.placeAddress ||
        oldWidget.post.placeImagePath != widget.post.placeImagePath) {
      _reset();
    }
  }

  Future<void> _load() async {
    if (_started) return;
    _started = true;
    updateKeepAlive();
    final revision = _revision;
    try {
      final photos =
          await (widget.service ?? const AddressPhotoPreviewService())
              .loadPhotoEntries(
                  widget.post.placeAddress ?? '', widget.post.placeTitle);
      if (!mounted || revision != _revision) return;
      if (photos.isNotEmpty) {
        setState(() => _photos = photos.take(5).toList());
      }
    } catch (_) {
      if (mounted && revision == _revision) _failed = true;
    } finally {
      if (mounted && revision == _revision) setState(() => _loading = false);
    }
  }

  Widget _placeholder() => const ColoredBox(
        color: Color(0xFFF0F0F2),
        child: Center(
            child: Icon(Icons.photo_outlined, color: Colors.grey, size: 32)),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return VisibleLoadGate(
        key: ValueKey(_revision),
        onVisible: _load,
        builder: (context, visible) {
          if (_failed && _photos.isEmpty) {
            return Stack(fit: StackFit.expand, children: [
              _placeholder(),
              Center(
                  child: IconButton(
                      tooltip: '사진 다시 불러오기',
                      icon: const Icon(Icons.refresh),
                      onPressed: () {
                        setState(() {
                          _failed = false;
                          _started = false;
                          _loading = true;
                        });
                        _load();
                      })),
            ]);
          }
          if (_photos.isEmpty) return _placeholder();
          return Stack(fit: StackFit.expand, children: [
            PageView.builder(
              itemCount: _photos.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (_, index) => Semantics(
                label: '장소 미리보기 사진 ${index + 1}, 전체 ${_photos.length}장',
                child: LazyPlacePhoto(
                  reference: _photos[index].reference,
                  photo: _photos[index],
                  keyword: widget.post.placeCategory,
                  topInset: widget.topInset,
                  active: visible && index == _index,
                  placeholder: _placeholder(),
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 34,
              child: IgnorePointer(
                  child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20)),
                child: Text(
                    _loading
                        ? '장소 사진 불러오는 중'
                        : '${_index + 1}/${_photos.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
              )),
            ),
          ]);
        });
  }
}
