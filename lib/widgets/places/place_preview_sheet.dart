import 'dart:async';
import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../models/places/place_photo.dart';
import '../../services/places/place_hours.dart';
import '../../services/places/place_lookup_repository.dart';
import 'google_maps_text.dart';
import 'lazy_place_photo.dart';

/// 장소 시트를 닫는 방법입니다. 지도 위 패널처럼 화면 이동이 아닌 곳에서만 감싸고,
/// 감싸지 않은 일반 시트는 그대로 pop으로 닫습니다.
class PlaceSheetScope extends InheritedWidget {
  const PlaceSheetScope({super.key, required this.onClose, required super.child});
  final VoidCallback onClose;

  static void close(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<PlaceSheetScope>();
    if (scope == null) {
      Navigator.pop(context);
    } else {
      scope.onClose();
    }
  }

  @override
  bool updateShouldNotify(PlaceSheetScope oldWidget) => false;
}

/// 제목 · 닫기 줄, 스크롤되는 본문, 아래 고정 버튼으로 된 시트 틀입니다.
class PlaceSheetFrame extends StatelessWidget {
  const PlaceSheetFrame(
      {super.key,
      required this.title,
      required this.below,
      required this.children,
      required this.footer,
      this.tags = const [],
      this.menu});
  final String title;
  final Widget below;
  final List<Widget> tags;
  final List<Widget> children;
  final Widget footer;

  /// 닫기 버튼 왼쪽에 놓는 더보기 메뉴입니다.
  final Widget? menu;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (tags.isNotEmpty) ...[
                        Wrap(spacing: 6, runSpacing: 6, children: tags),
                        const SizedBox(height: 6),
                      ],
                      Semantics(
                          header: true,
                          child: Text(title, style: TN.headlineMd)),
                      const SizedBox(height: 4),
                      below,
                    ]),
              ),
              if (menu != null) menu!,
              IconButton(
                  tooltip: '닫기',
                  onPressed: () => PlaceSheetScope.close(context),
                  icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: footer,
          ),
        ]),
      );
}

/// 종류 · 별점 (리뷰 수) · 거리. 아직 조회 중이면 자리만 비워 둡니다.
class PlaceInfoLine extends StatelessWidget {
  const PlaceInfoLine(
      {super.key,
      this.typeLabel,
      this.rating,
      this.reviewCount,
      this.distance,
      this.loading = false});
  final String? typeLabel, distance;
  final double? rating;
  final int? reviewCount;
  final bool loading;

  static String _comma(int value) => value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]},');

  @override
  Widget build(BuildContext context) {
    final label = typeLabel?.trim().isEmpty ?? true ? null : typeLabel!.trim();
    final score = rating?.toStringAsFixed(1);
    if (label == null && score == null && distance == null) {
      return loading
          ? const ExcludeSemantics(child: Text(' ', style: TN.bodySm))
          : const SizedBox.shrink();
    }
    const strong = TextStyle(fontWeight: FontWeight.w600, color: TN.onSurface);
    return Text.rich(
      TextSpan(style: TN.bodySm, children: [
        if (label != null) TextSpan(text: label, style: strong),
        if (label != null && score != null) const TextSpan(text: ' · '),
        if (score != null) ...[
          const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(Icons.star_rounded, size: 14, color: TN.starGold)),
          TextSpan(text: ' $score', style: strong),
          if (reviewCount != null) TextSpan(text: ' (${_comma(reviewCount!)})'),
        ],
        if (distance != null)
          TextSpan(
              text: label == null && score == null ? distance : ' · $distance'),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: [
        if (label != null) label,
        if (score != null) '별점 $score점',
        if (score != null && reviewCount != null) '리뷰 $reviewCount개',
        if (distance != null) '현재 위치에서 $distance',
      ].join(', '),
    );
  }
}

/// 사진과 별점 아래에 적는 출처입니다.
class PlaceInfoSource extends StatelessWidget {
  const PlaceInfoSource({super.key});
  @override
  Widget build(BuildContext context) => const Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('사진·별점 정보 제공', style: TN.bodySm),
            GoogleMapsText(),
          ]);
}

/// 지도 마커와 링크 상세가 함께 쓰는 장소 미리보기 시트의 내용입니다.
/// 이름 → 종류·별점 → 사진 → 주소 → 영업 시간 → (작은 지도) → 버튼 순서예요.
class PlacePreviewLayout extends StatelessWidget {
  const PlacePreviewLayout(
      {super.key,
      required this.title,
      required this.info,
      required this.photos,
      required this.photoIcon,
      required this.address,
      required this.footer,
      this.hours,
      this.tags = const [],
      this.menu,
      this.map,
      this.extra = const []});
  final String title, address;
  final Widget info, footer;
  final List<PlacePhoto> photos;
  final IconData photoIcon;
  final String? hours;
  final List<Widget> tags;
  final Widget? menu;

  /// 작은 지도입니다. 이미 지도를 보고 있을 때는 넣지 않습니다.
  final Widget? map;

  /// 출처 아래에 더 보여 줄 내용입니다.
  final List<Widget> extra;

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: TN.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TN.bodyMd)),
        ]),
      );

  Widget _photo(int index) {
    final (background, foreground) = const [
      (TN.secondaryContainer, TN.primaryContainer),
      (Color(0xFFEFE4D6), Color(0xFF634119)),
      (Color(0xFFE8E8E9), TN.onSurfaceVariant),
    ][index % 3];
    final placeholder = ColoredBox(
        color: background,
        child: Center(child: Icon(photoIcon, size: 28, color: foreground)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(TN.radiusMd),
      child: SizedBox.expand(
        child: index >= photos.length
            ? placeholder
            : LazyPlacePhoto(
                key: ValueKey(photos[index].reference),
                reference: photos[index].reference,
                photo: photos[index],
                active: true,
                placeholder: placeholder),
      ),
    );
  }

  Widget _photos() => LayoutBuilder(builder: (context, box) {
        // 작은 칸에 사진 출처가 들어가지 않으면 큰 사진 하나만 보여 줍니다.
        final small = (box.maxWidth - 8) / 3;
        final roomy = small >= 40 + MediaQuery.textScalerOf(context).scale(72);
        return SizedBox(
          height: 168,
          child: Row(children: [
            Expanded(child: _photo(0)),
            if (roomy && photos.length >= 3) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: small,
                child: Column(children: [
                  Expanded(child: _photo(1)),
                  const SizedBox(height: 8),
                  Expanded(child: _photo(2)),
                ]),
              ),
            ],
          ]),
        );
      });

  @override
  Widget build(BuildContext context) => PlaceSheetFrame(
        title: title,
        below: info,
        tags: tags,
        menu: menu,
        footer: footer,
        children: [
          _photos(),
          const SizedBox(height: 16),
          _line(Icons.location_on_outlined, address),
          if (hours != null) _line(Icons.schedule_rounded, hours!),
          if (map != null) ...[
            const SizedBox(height: 8),
            map!,
            const SizedBox(height: 4),
          ],
          const SizedBox(height: 8),
          const PlaceInfoSource(),
          ...extra,
        ],
      );
}

/// 미리보기에 필요한 Google 장소 정보입니다. 화면에만 쓰고 저장하지 않습니다.
class PlacePreviewData {
  const PlacePreviewData(
      {this.typeLabel,
      this.rating,
      this.reviewCount,
      this.hours,
      this.photos = const [],
      this.place,
      this.loading = false});

  factory PlacePreviewData.fromPlace(Map<String, dynamic>? place) =>
      PlacePreviewData(
          typeLabel:
              (place?['primaryTypeDisplayName'] as Map?)?['text']?.toString(),
          rating: (place?['rating'] as num?)?.toDouble(),
          reviewCount: (place?['userRatingCount'] as num?)?.toInt(),
          hours: PlaceHours.todayLabel(place),
          photos: PlaceLookupRepository.photos(place),
          place: place);

  final String? typeLabel, hours;
  final double? rating;
  final int? reviewCount;
  final List<PlacePhoto> photos;

  /// 상세 화면에 그대로 넘겨 같은 정보를 다시 조회하지 않게 하는 원래 응답입니다.
  final Map<String, dynamic>? place;
  final bool loading;
}

typedef PlacePreviewFetch = Future<Map<String, dynamic>?> Function(
    String query);

/// [query](이름과 주소)로 장소 정보를 한 번 조회해 [builder]에 넘깁니다.
/// [query]가 비어 있으면 조회하지 않고, 실패하면 빈 정보로 그립니다.
class PlacePreviewLoader extends StatefulWidget {
  const PlacePreviewLoader(
      {super.key,
      required this.query,
      required this.builder,
      this.fetch,
      this.delay = const Duration(milliseconds: 300)});
  final String query;
  final Widget Function(BuildContext, PlacePreviewData) builder;

  /// 테스트에서 네트워크 대신 쓸 조회 함수입니다.
  final PlacePreviewFetch? fetch;

  /// 잘못 눌러 바로 닫거나 다른 장소로 넘어가면 요금이 들지 않게 잠깐 기다립니다.
  final Duration delay;

  @override
  State<PlacePreviewLoader> createState() => _PlacePreviewLoaderState();
}

class _PlacePreviewLoaderState extends State<PlacePreviewLoader> {
  PlacePreviewData _data = const PlacePreviewData(loading: true);
  int _revision = 0;
  Timer? _timer;

  static Future<Map<String, dynamic>?> _fetch(String query) =>
      // 상세 화면과 같은 항목을 받아 두면 이어서 열 때 다시 조회하지 않습니다.
      PlaceLookupRepository.shared
          .lookup(query, PlaceLookupRepository.detailFields);

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(PlacePreviewLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    if (widget.query.trim().isEmpty) return;
    _timer = Timer(widget.delay, _load);
  }

  Future<void> _load() async {
    final revision = ++_revision;
    if (widget.query.trim().isEmpty) return;
    Map<String, dynamic>? place;
    try {
      place = await (widget.fetch ?? _fetch)(widget.query);
    } catch (error) {
      // 장소 정보가 없어도 이름·주소와 버튼은 그대로 쓸 수 있습니다.
      debugPrint('장소 미리보기 조회 실패: $error');
    }
    if (!mounted || revision != _revision) return;
    setState(() => _data = PlacePreviewData.fromPlace(place));
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _data);
}
