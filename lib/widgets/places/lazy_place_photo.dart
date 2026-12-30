import '../../models/places/place_photo.dart';
import 'attributed_place_photo.dart';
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
      this.keyword,
      this.labelBottom});
  final String reference;
  final PlacePhoto? photo;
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
  bool get wantKeepAlive => _url != null;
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
    if (!widget.active) return;
    if (widget.active) {
      _url ??= (widget.resolver ?? PlacePhotoResolver.shared)
          .resolve(widget.reference);
      updateKeepAlive();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _url == null
        ? widget.placeholder
        : FutureBuilder<String>(
            future: _url,
            builder: (_, snapshot) => snapshot.hasData
                ? AttributedPlacePhoto(
                    keyword: widget.keyword,
                    labelBottom: widget.labelBottom,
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
