import '../../models/places/place_photo.dart';
import 'attributed_place_photo.dart';
import 'displayed_place_photos.dart';
import 'package:flutter/material.dart';
import '../../services/places/place_photo_resolver.dart';

/// PageView의 인접 페이지가 미리 생성되어도 사진 요청은 아직 보내지 않습니다.
class LazyPlacePhoto extends StatefulWidget {
  const LazyPlacePhoto(
      {super.key,
      required this.reference,
      required this.active,
      required this.placeholder,
      this.resolver,
      this.photo,
      this.shown,
      this.keyword,
      this.labelBottom});
  final String reference;
  final PlacePhoto? photo;

  /// 앞 화면에 떠 있던 같은 장소의 사진입니다. 있으면 새로 요청하지 않습니다.
  final ShownPlacePhoto? shown;
  final String? keyword;
  final double? labelBottom;
  final bool active;
  final Widget placeholder;
  final PlacePhotoResolver? resolver;

  @override
  State<LazyPlacePhoto> createState() => _LazyPlacePhotoState();
}

class _LazyPlacePhotoState extends State<LazyPlacePhoto>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => _url != null || widget.shown != null;
  Future<String>? _url;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LazyPlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference != widget.reference) _url = null;
    _load();
  }

  void _load() {
    if (!widget.active || widget.shown != null) return;
    if (widget.active) {
      _url ??= (widget.resolver ?? PlacePhotoResolver.shared)
          .resolve(widget.reference);
      updateKeepAlive();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final shown = widget.shown;
    if (shown != null) {
      return AttributedPlacePhoto(
          keyword: widget.keyword,
          labelBottom: widget.labelBottom,
          photo: shown.photo,
          bytes: shown.bytes,
          placeholder: widget.placeholder);
    }
    return _url == null
        ? widget.placeholder
        : FutureBuilder<String>(
            future: _url,
            builder: (_, snapshot) => snapshot.hasData
                ? AttributedPlacePhoto(
                    keyword: widget.keyword,
                    labelBottom: widget.labelBottom,
                    shareKey: widget.reference,
                    photo: (widget.photo ??
                            PlacePhoto(
                                reference: widget.reference,
                                isGoogle:
                                    Uri.tryParse(widget.reference)?.host ==
                                        'places.googleapis.com'))
                        .withReference(snapshot.data!),
                    placeholder: widget.placeholder)
                : widget.placeholder,
          );
  }
}
