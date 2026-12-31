import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../design/tripnest_tokens.dart';
import '../../models/markers/place_keywords.dart';
import '../../services/map/route_order.dart';
import '../../services/places/place_text_resolver.dart';
import '../onboarding/screen_guide_target.dart';
import 'map_place_sheets.dart';

class RouteOrderPlace {
  const RouteOrderPlace(
      {required this.id,
      required this.keyword,
      required this.load,
      this.metersToNext});
  final String id, keyword;

  /// 이름과 주소를 불러옵니다. 카드가 화면에 나올 때만 불려요.
  final Future<PlaceText> Function() load;

  /// 다음 장소까지의 직선거리입니다. 마지막 장소면 null입니다.
  final double? metersToNext;
}

/// 지도를 보면서 방문 순서를 정하는 시트입니다.
/// 장소는 카드 하나로 묶고, 다음 장소까지의 거리는 카드 사이에 적어요.
class RouteOrderSheet extends StatelessWidget {
  const RouteOrderSheet(
      {super.key,
      required this.places,
      required this.controller,
      required this.loading,
      required this.onReorder,
      required this.onPlace,
      required this.onSortNearest,
      required this.onClose,
      required this.bottomInset});
  final List<RouteOrderPlace> places;
  final ScrollController controller;
  final bool loading;

  /// 옮길 장소의 번호와 옮긴 뒤의 번호를 넘깁니다.
  final void Function(int from, int to) onReorder;
  final ValueChanged<String> onPlace;
  final VoidCallback onSortNearest, onClose;
  final double bottomInset;

  Widget _card(int index, {bool lifted = false}) => _RouteCard(
        key: ValueKey('card-${places[index].id}'),
        place: places[index],
        index: index,
        lifted: lifted,
        onTap: () => onPlace(places[index].id),
        onMoveUp: index == 0 ? null : () => onReorder(index, index - 1),
        onMoveDown: index == places.length - 1
            ? null
            : () => onReorder(index, index + 1),
      );

  @override
  Widget build(BuildContext context) => MapListSheet(
        controller: controller,
        title: '방문 순서',
        count: loading ? null : places.length,
        caption: '길게 눌러 옮기면 지도에 바로 보여요 · 거리는 직선거리',
        onClose: onClose,
        bottomInset: bottomInset,
        slivers: [
          // 첫 장소는 그대로 두므로 세 곳부터 정리할 것이 생깁니다.
          if (!loading && places.length > 2)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ScreenGuideTarget(
                    guide: FeatureGuide.routeOrder,
                    showOnArrival: true,
                    child: TextButton.icon(
                      onPressed: onSortNearest,
                      style: TextButton.styleFrom(
                          backgroundColor: TN.surfaceContainerLow,
                          foregroundColor: TN.primary,
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                          textStyle: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                          shape: const StadiumBorder()),
                      icon: const Icon(Icons.near_me_outlined, size: 18),
                      label: const Text('가까운 순으로 정리'),
                    ),
                  ),
                ),
              ),
            ),
          if (loading)
            const SliverToBoxAdapter(
                child: MapRowsSkeleton(label: '방문 순서를 불러오는 중', count: 4))
          else
            SliverReorderableList(
              itemCount: places.length,
              onReorderItem: onReorder,
              // 들고 있는 동안에는 거리 줄을 빼고 카드만 보여 줍니다.
              proxyDecorator: (child, index, animation) => Material(
                type: MaterialType.transparency,
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: 1,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _card(index, lifted: true)),
                ),
              ),
              itemBuilder: (_, index) {
                final meters = places[index].metersToNext;
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(places[index].id),
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _card(index),
                          if (meters != null) _Distance(meters: meters),
                        ]),
                  ),
                );
              },
            ),
        ],
      );
}

/// 두 카드를 잇는 선과 거리입니다.
class _Distance extends StatelessWidget {
  const _Distance({required this.meters});
  final double meters;

  @override
  Widget build(BuildContext context) => CustomPaint(
        // 카드 안 번호의 가운데에 맞춰 세로선을 긋습니다.
        painter: const _LinkPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(53, 6, 12, 6),
          child: Text.rich(TextSpan(style: TN.bodySm, children: [
            const TextSpan(text: '다음 장소까지 '),
            TextSpan(
                text: distanceLabel(meters),
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: TN.onSurface)),
          ])),
        ),
      );
}

class _LinkPainter extends CustomPainter {
  const _LinkPainter();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
      const Offset(27, 0),
      Offset(27, size.height),
      Paint()
        ..color = TN.outlineVariant
        ..strokeWidth = 2);

  @override
  bool shouldRepaint(_LinkPainter oldDelegate) => false;
}

class _RouteCard extends StatefulWidget {
  const _RouteCard(
      {super.key,
      required this.place,
      required this.index,
      required this.lifted,
      required this.onTap,
      this.onMoveUp,
      this.onMoveDown});
  final RouteOrderPlace place;
  final int index;
  final bool lifted;
  final VoidCallback onTap;
  final VoidCallback? onMoveUp, onMoveDown;

  @override
  State<_RouteCard> createState() => _RouteCardState();
}

class _RouteCardState extends State<_RouteCard> {
  late final Future<PlaceText> _text = widget.place.load();

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        side: BorderSide(
            color: widget.lifted ? TN.primary : TN.outlineVariant));
    final keyword = canonicalPlaceKeyword(widget.place.keyword);
    return Semantics(
      button: true,
      customSemanticsActions: {
        if (widget.onMoveUp != null)
          const CustomSemanticsAction(label: '앞 순서로 옮기기'): widget.onMoveUp!,
        if (widget.onMoveDown != null)
          const CustomSemanticsAction(label: '뒤 순서로 옮기기'):
              widget.onMoveDown!,
      },
      child: Material(
        color: TN.surface,
        shape: shape,
        elevation: widget.lifted ? 8 : 0,
        shadowColor: const Color(0x401A1C1D),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
              child: Row(children: [
                Container(
                  alignment: Alignment.center,
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                      color: TN.primary, shape: BoxShape.circle),
                  child: Text('${widget.index + 1}',
                      textScaler: TextScaler.noScaling,
                      semanticsLabel: '${widget.index + 1}번째',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: FutureBuilder<PlaceText>(
                    future: _text,
                    builder: (_, snapshot) {
                      final text = snapshot.data;
                      final name = text?.name.trim() ?? '';
                      final details = [
                        if (keyword != null) mapKeywordLabel(keyword),
                        if (text != null && text.address.trim().isNotEmpty)
                          text.address.trim(),
                      ].join(' · ');
                      return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                name.isNotEmpty
                                    ? name
                                    : snapshot.connectionState ==
                                            ConnectionState.done
                                        ? '저장한 장소'
                                        : '장소 이름 확인 중…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TN.titleMd),
                            if (details.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(details,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TN.bodySm),
                            ],
                          ]);
                    },
                  ),
                ),
                // 손잡이는 길게 누르지 않아도 바로 끌립니다.
                if (widget.lifted)
                  const _Handle()
                else
                  ReorderableDragStartListener(
                      index: widget.index, child: const _Handle()),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();
  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: SizedBox(
            width: 48,
            height: 44,
            child: Icon(Icons.drag_indicator_rounded,
                size: 24, color: TN.outline)),
      );
}
