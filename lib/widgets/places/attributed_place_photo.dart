import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'place_keyword_icon.dart';
import 'package:flutter/material.dart';
import '../../design/app_springs.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/places/place_photo.dart';
import 'no_store_image.dart';
import 'displayed_place_photos.dart';
import 'photo_credit.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class AttributedPlacePhoto extends StatefulWidget {
  const AttributedPlacePhoto(
      {super.key,
      required this.photo,
      required this.placeholder,
      this.fit = BoxFit.cover,
      this.onReady,
      this.keyword,
      this.trailingInset = 0,
      this.labelBottom,
      this.shareKey,
      this.bytes,
      this.clientFactory});
  final http.Client Function()? clientFactory;
  final PlacePhoto photo;
  final String? keyword;
  final double trailingInset;

  /// 값을 주면 카테고리와 출처를 사진 왼쪽 아래, 바닥에서 이만큼 위에 놓습니다.
  /// 없으면 사진 맨 위에 놓습니다.
  final double? labelBottom;

  /// 이 사진이 떠 있는 동안 다음 화면이 [DisplayedPlacePhotos]에서 찾을 키입니다.
  final String? shareKey;

  /// 앞 화면에서 이어받은 사진입니다. 있으면 내려받지 않습니다.
  final Uint8List? bytes;
  final Widget placeholder;
  final BoxFit fit;
  final VoidCallback? onReady;
  @override
  State<AttributedPlacePhoto> createState() => _AttributedPlacePhotoState();
}

class _AttributedPlacePhotoState extends State<AttributedPlacePhoto> {
  late PhotoDisplaySession _session;
  PhotoCreditScopeState? _scope;
  PlacePhoto get photo => widget.photo;
  Widget get placeholder => widget.placeholder;
  BoxFit get fit => widget.fit;
  VoidCallback? get onReady => widget.onReady;
  String? get keyword => widget.keyword;
  double get trailingInset => widget.trailingInset;
  @override
  void initState() {
    super.initState();
    _openSession();
  }

  void _openSession() {
    _session = PhotoDisplaySession(photo.reference,
        clientFactory: widget.clientFactory, bytes: widget.bytes);
    DisplayedPlacePhotos.shared.clear(this);
    final key = widget.shareKey;
    if (key != null) {
      DisplayedPlacePhotos.shared.show(this, key, photo, _session);
    }
  }

  @override
  void didUpdateWidget(covariant AttributedPlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.reference != photo.reference ||
        oldWidget.shareKey != widget.shareKey) {
      _session.dispose();
      _openSession();
    }
  }

  /// 사진 위에 출처를 넣지 못할 때 옆의 [PhotoCredit]에 출처를 표시합니다.
  void _reportCredit(PhotoCreditScopeState? scope, bool shown) {
    if (scope == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        scope.setCredit(this, shown ? () => _details(context) : null);
      }
    });
  }

  @override
  void dispose() {
    DisplayedPlacePhotos.shared.clear(this);
    final scope = _scope;
    if (scope != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => scope.setCredit(this, null));
    }
    _session.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context, String? value) async {
    final uri = Uri.tryParse(value ?? '');
    if (uri == null || !['https', 'http'].contains(uri.scheme)) return;
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('출처 링크를 열지 못했어요.'));
    }
  }

  void _details(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppSpring.sheetStyle(context),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      builder: (sheet) => PhotoSourceSheet(
          photo: photo, session: _session, onOpen: (url) => _open(sheet, url)));
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final sourceWidth = (TextPainter(
          text: const TextSpan(
              text: 'Google Maps',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout())
            .width;
        final minimumWidth = sourceWidth +
            28 +
            trailingInset +
            (widget.labelBottom != null ? 20 : 0) +
            (keyword == null
                ? 0
                : 35 + MediaQuery.textScalerOf(context).scale(12));
        // 왼쪽 아래에 놓을 때는 사진을 덮는 그늘 대신 글자 뒤에만 둥근 배경을 깝니다.
        final floating = widget.labelBottom != null;
        final narrow = photo.isGoogle && constraints.maxWidth < minimumWidth;
        final scope = _scope = PhotoCreditScope.maybeOf(context);
        _reportCredit(scope, narrow);
        if (narrow && scope != null) {
          return SizedBox.expand(
              child: NoStoreImage(
                  url: photo.reference,
                  session: _session,
                  placeholder: placeholder,
                  fit: fit,
                  onReady: onReady));
        }
        if (narrow) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) onReady?.call();
          });
          return IconButton(
              tooltip: '장소 사진과 출처 보기',
              onPressed: () => _details(context),
              icon: const Icon(Icons.photo_outlined));
        }
        // 오른쪽 아래의 사진 순서 표시와 겹치지 않게 자리를 비우고,
        // 큰 글씨라 자리가 모자라면 한 줄 위로 올립니다.
        final counterWidth =
            floating ? 24 + MediaQuery.textScalerOf(context).scale(36) : 0.0;
        final besideCounter =
            constraints.maxWidth >= minimumWidth + counterWidth;
        final labelBottom = floating
            ? widget.labelBottom! +
                (besideCounter
                    ? 0
                    : 24 + MediaQuery.textScalerOf(context).scale(16))
            : null;
        return Stack(fit: StackFit.expand, children: [
          NoStoreImage(
              url: photo.reference,
              session: _session,
              placeholder: placeholder,
              fit: fit,
              onReady: onReady),
          if (!floating && (photo.isGoogle || keyword != null))
            Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 40 + MediaQuery.textScalerOf(context).scale(16),
                child: const IgnorePointer(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                      Colors.black87,
                      Colors.transparent
                    ]))))),
          if (photo.isGoogle || keyword != null)
            Positioned(
                top: floating ? null : 8,
                bottom: labelBottom,
                left: keyword == null ? null : (floating ? 16 : 8),
                right: 8 + trailingInset + (besideCounter ? counterWidth : 0),
                child: Align(
                    alignment: keyword == null
                        ? Alignment.topRight
                        : Alignment.topLeft,
                    widthFactor: keyword == null ? 1 : null,
                    heightFactor: 1,
                    child: DecoratedBox(
                        key: const ValueKey('photo-label'),
                        decoration: BoxDecoration(
                            color: floating ? Colors.black54 : null,
                            borderRadius: BorderRadius.circular(20)),
                        child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: floating ? 6 : 0),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              if (keyword != null) ...[
                                Flexible(
                                    child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 6),
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              ...[
                                                Icon(placeKeywordIcon(keyword!),
                                                    size: 16,
                                                    color: Colors.white),
                                                const SizedBox(width: 3),
                                              ],
                                              Flexible(
                                                  child: Text(keyword!,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                          fontSize: 12,
                                                          color:
                                                              Colors.white))),
                                            ]))),
                                const SizedBox(width: 4),
                              ],
                              if (photo.isGoogle)
                                Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                    child: InkWell(
                                        onTap: () => _details(context),
                                        borderRadius: BorderRadius.circular(20),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 6),
                                            child: Text('Google Maps',
                                                maxLines: 1,
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w400,
                                                    color: Colors.white,
                                                    letterSpacing: 0))))),
                            ]))))),
        ]);
      });
}

/// 사진과 작성자 정보를 하나의 스크롤 영역에 배치해 큰 글씨에서도 접근 가능합니다.
class PhotoSourceSheet extends StatelessWidget {
  const PhotoSourceSheet(
      {super.key, required this.photo, required this.onOpen, this.session});
  final PhotoDisplaySession? session;
  final PlacePhoto photo;
  final ValueChanged<String> onOpen;
  bool _valid(String? value) {
    final uri = Uri.tryParse(value ?? '');
    return uri != null &&
        ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        initialChildSize: MediaQuery.sizeOf(context).height < 500 ||
                MediaQuery.textScalerOf(context).scale(16) > 24
            ? .95
            : .7,
        minChildSize: MediaQuery.sizeOf(context).height < 500 ||
                MediaQuery.textScalerOf(context).scale(16) > 24
            ? .95
            : .45,
        maxChildSize: .95,
        expand: false,
        builder: (context, controller) => SafeArea(
            top: false,
            child: Column(children: [
              const SizedBox(height: 10),
              Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                      color: const Color(0xFFD5D5D5),
                      borderRadius: BorderRadius.circular(4))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                  child: Row(children: [
                    const Expanded(
                        child: Text('사진과 출처',
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F1F1F)))),
                    IconButton(
                        tooltip: '닫기',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close)),
                  ])),
              Expanded(
                  child: SingleChildScrollView(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (photo.isGoogle)
                              Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          10, 10, 10, 5),
                                      child: Image.asset(
                                          'assets/images/google_maps_attribution.png',
                                          height: 18,
                                          semanticLabel: 'Google Maps',
                                          fit: BoxFit.contain))),
                            const SizedBox(height: 12),
                            ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: AspectRatio(
                                    aspectRatio: 4 / 3,
                                    child: NoStoreImage(
                                        url: photo.reference,
                                        session: session,
                                        fit: BoxFit.contain,
                                        placeholder: const ColoredBox(
                                            color: Color(0xFFF2F2F2),
                                            child: Center(
                                                child: Icon(
                                                    Icons.photo_outlined,
                                                    color: Colors.grey,
                                                    size: 32)))))),
                            const SizedBox(height: 20),
                            const Text('사진 작성자',
                                style: TextStyle(
                                    fontSize: 14, color: Color(0xFF666666))),
                            if (photo.authors.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Text('제공된 작성자 정보가 없어요.')),
                            for (final author in photo.authors)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                            width: 40,
                                            height: 40,
                                            child: ClipOval(
                                                child: _valid(author.avatar)
                                                    ? NoStoreImage(
                                                        url: author.avatar!,
                                                        placeholder: const Icon(
                                                            Icons
                                                                .person_outline))
                                                    : const ColoredBox(
                                                        color:
                                                            Color(0xFFF2F2F2),
                                                        child: Icon(Icons
                                                            .person_outline)))),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text(author.name,
                                                  style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w600)),
                                              if (_valid(author.uri))
                                                TextButton(
                                                    onPressed: () =>
                                                        onOpen(author.uri!),
                                                    child:
                                                        const Text('프로필 보기 ↗')),
                                            ])),
                                      ])),
                            const SizedBox(height: 12),
                            if (_valid(photo.googleMapsUri))
                              FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF202020),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 16),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14))),
                                  onPressed: () => onOpen(photo.googleMapsUri!),
                                  child: const Text('Google Maps에서 원본 보기',
                                      textAlign: TextAlign.center)),
                          ]))),
            ])),
      );
}
