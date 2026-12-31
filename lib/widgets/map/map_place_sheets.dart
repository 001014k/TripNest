import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../models/markers/place_keywords.dart';
import '../../services/places/place_text_resolver.dart';
import '../common/tn_parts.dart';
import '../common/tn_skeleton.dart';
import '../places/place_keyword_icon.dart';

/// 화면에 보여 주는 키워드 이름입니다.
String mapKeywordLabel(String keyword) =>
    const {'호텔': '숙소', '음식점': '맛집'}[keyword] ?? keyword;

/// 지도 아래에 붙어 끌어 올리는 시트의 공통 틀입니다. 제목 줄은 위에 고정돼요.
class MapListSheet extends StatelessWidget {
  const MapListSheet(
      {super.key,
      required this.controller,
      required this.title,
      required this.caption,
      required this.slivers,
      required this.bottomInset,
      this.count,
      this.countSuffix = '',
      this.onClose});
  final ScrollController controller;
  final String title, caption, countSuffix;

  /// 아직 세지 못했으면 null입니다.
  final int? count;
  final List<Widget> slivers;
  final double bottomInset;

  /// 있으면 오른쪽에 닫기 버튼을 두고, 설명은 제목 아래로 내립니다.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 12,
                  offset: Offset(0, -2)),
            ]),
        child: Material(
          color: TN.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: CustomScrollView(controller: controller, slivers: [
            PinnedHeaderSliver(
              child: ColoredBox(
                color: TN.surface,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 32,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        color: TN.outlineVariant,
                        borderRadius: BorderRadius.circular(2)),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        20, onClose == null ? 6 : 0, onClose == null ? 20 : 8, 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Semantics(
                          header: true,
                          child: Text.rich(
                              TextSpan(children: [
                                TextSpan(text: title),
                                if (count != null) ...[
                                  const TextSpan(text: ' '),
                                  TextSpan(
                                      text: '$count',
                                      style:
                                          const TextStyle(color: TN.primary)),
                                  TextSpan(text: countSuffix),
                                ],
                              ]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 17,
                                  height: 23 / 17,
                                  fontWeight: FontWeight.w600,
                                  color: TN.onSurface)),
                        ),
                          if (onClose != null) ...[
                            const SizedBox(height: 2),
                            Text(caption, style: TN.labelMd),
                          ],
                        ]),
                      ),
                      if (onClose == null) ...[
                        const SizedBox(width: 12),
                        Text(caption, style: TN.labelMd),
                      ] else
                        IconButton(
                            tooltip: '목록 닫기',
                            onPressed: onClose,
                            icon: const Icon(Icons.close_rounded)),
                    ]),
                  ),
                ]),
              ),
            ),
            ...slivers,
            SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
          ]),
        ),
      );
}

/// 탭 바 위에 놓는 목록 버튼입니다.
class MapListButton extends StatelessWidget {
  const MapListButton({super.key, required this.count, required this.onPressed})
      : _nearest = false,
        _route = false;

  /// 여행 리스트를 보는 동안 방문 순서를 여는 버튼입니다.
  const MapListButton.route(
      {super.key, required this.count, required this.onPressed})
      : _nearest = false,
        _route = true;

  /// 이 화면에는 저장한 장소가 없어 가까운 곳으로 안내하는 버튼입니다.
  const MapListButton.nearest({super.key, required this.onPressed})
      : count = 0,
        _nearest = true,
        _route = false;

  /// 아직 세지 못했으면 null입니다.
  final int? count;
  final VoidCallback onPressed;
  final bool _nearest, _route;

  @override
  Widget build(BuildContext context) {
    const strong = TextStyle(
        fontSize: 15, fontWeight: FontWeight.w600, color: TN.onSurface);
    return Semantics(
      button: true,
      excludeSemantics: true,
      onTap: onPressed,
      label: _nearest
          ? '이 화면에 저장한 장소 없음, 가까운 곳 보기'
          : _route
              ? '방문 순서${count == null ? '' : ' $count곳'} 열기'
              : count == null
                  ? '저장한 장소 목록 열기'
              : '이 화면의 저장한 장소 $count곳, 목록 열기',
      child: DecoratedBox(
        decoration: const ShapeDecoration(shape: StadiumBorder(), shadows: [
          BoxShadow(
              color: Color(0x1F1A1C1D), blurRadius: 12, offset: Offset(0, 4)),
        ]),
        child: Material(
          color: TN.surface,
          shape: const StadiumBorder(side: TN.hairline),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 18, 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      _nearest
                          ? Icons.near_me_outlined
                          : _route
                              ? Icons.format_list_numbered_rounded
                              : Icons.format_list_bulleted_rounded,
                      size: 22,
                      color: TN.primary),
                  SizedBox(width: _nearest ? 8 : 6),
                  if (_nearest)
                    Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('이 화면에 장소 없음',
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 16 / 12,
                                  color: TN.onSurfaceVariant)),
                          Text('가까운 곳 보기',
                              style: strong.copyWith(
                                  fontSize: 14,
                                  height: 19 / 14,
                                  color: TN.primary)),
                        ])
                  else
                    Text.rich(TextSpan(style: strong, children: [
                      TextSpan(text: _route ? '방문 순서' : '목록'),
                      if (count != null)
                        TextSpan(
                            text: ' $count',
                            style: const TextStyle(color: TN.primary)),
                    ])),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 목록 시트가 처음 나타날 때 아래에서 올라오게 합니다.
class MapListReveal extends StatelessWidget {
  const MapListReveal({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : TN.surfaceEnter,
        curve: TN.enterCurve,
        builder: (_, value, child) =>
            FractionalTranslation(translation: Offset(0, value), child: child),
        child: child,
      );
}

/// 지도 시트의 장소 한 줄입니다.
class MapPlaceRow extends StatelessWidget {
  const MapPlaceRow(
      {super.key,
      required this.icon,
      required this.tone,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.trailing,
      this.leading,
      this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 8)});
  final IconData icon;
  final TNTone tone;
  final String title, subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  /// 아이콘 칸 대신 보여 줄 표시입니다.
  final Widget? leading;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: padding,
                child: Row(children: [
                  leading ?? TNThumb(icon: icon, size: 44, tone: tone),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.titleMd),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TN.bodySm),
                          ],
                        ]),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 12),
                    trailing!,
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}

/// 키워드에 따라 달라지는 아이콘 칸의 색입니다.
TNTone mapKeywordTone(String? keyword) =>
    switch (canonicalPlaceKeyword(keyword)) {
      '카페' || '음식점' || '쇼핑' => TNTone.warm,
      '호텔' || '자연' || '체험' => TNTone.primary,
      _ => TNTone.neutral,
    };

/// 지도의 번호 핀과 같은 모양의 방문 순서입니다.
class RouteNumber extends StatelessWidget {
  const RouteNumber(this.number, {super.key});
  final int number;

  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        width: 30,
        height: 30,
        decoration:
            const BoxDecoration(color: TN.primary, shape: BoxShape.circle),
        child: Text('$number',
            textScaler: TextScaler.noScaling,
            semanticsLabel: '$number번째',
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white)),
      );
}

/// 저장한 장소 한 줄입니다. 이름과 주소는 줄이 화면에 나올 때만 불러와요.
class MapSavedPlaceRow extends StatefulWidget {
  const MapSavedPlaceRow(
      {super.key,
      required this.keyword,
      required this.isOwn,
      required this.load,
      required this.onTap,
      this.number,
      this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 8)});

  /// 방문 순서입니다. 있으면 종류 아이콘 대신 보여 줍니다.
  final int? number;
  final EdgeInsets padding;
  final String keyword;
  final bool isOwn;
  final Future<PlaceText> Function() load;
  final VoidCallback onTap;

  @override
  State<MapSavedPlaceRow> createState() => _MapSavedPlaceRowState();
}

class _MapSavedPlaceRowState extends State<MapSavedPlaceRow> {
  late final Future<PlaceText> _text = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<PlaceText>(
        future: _text,
        builder: (context, snapshot) {
          final text = snapshot.data;
          final keyword = canonicalPlaceKeyword(widget.keyword);
          final name = text?.name.trim() ?? '';
          return MapPlaceRow(
            icon: placeKeywordIcon(keyword),
            tone: mapKeywordTone(keyword),
            padding: widget.padding,
            leading: widget.number == null
                ? null
                : RouteNumber(widget.number!),
            title: name.isNotEmpty
                ? name
                : snapshot.connectionState == ConnectionState.done
                    ? '저장한 장소'
                    : '장소 이름 확인 중…',
            subtitle: [
              if (keyword != null) mapKeywordLabel(keyword),
              if (text != null && text.address.trim().isNotEmpty)
                text.address.trim(),
            ].join(' · '),
            trailing: Icon(
                widget.isOwn
                    ? Icons.bookmark_rounded
                    : Icons.people_outline_rounded,
                size: 24,
                semanticLabel: widget.isOwn ? '내가 저장한 장소' : '공유받은 장소',
                color: TN.primary),
            onTap: widget.onTap,
          );
        },
      );
}

/// 목록에 보여 줄 장소가 없을 때의 안내 한 줄입니다.
class MapSheetNotice extends StatelessWidget {
  const MapSheetNotice(
      {super.key,
      required this.icon,
      required this.title,
      required this.message});
  final IconData icon;
  final String title, message;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            TNLead(icon, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text(message, style: TN.bodySm),
                  ]),
            ),
          ]),
        ),
      );
}

/// 장소를 불러오는 동안의 자리입니다.
class MapRowsSkeleton extends StatelessWidget {
  const MapRowsSkeleton({super.key, required this.label, this.count = 1});
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => TNSkeleton(
        label: label,
        liveRegion: true,
        child: Column(children: [
          for (var i = 0; i < count; i++)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(children: [
                TNBlock(44, width: 44, radius: 12),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TNBlock(14, widthFactor: .5),
                        SizedBox(height: 8),
                        TNBlock(12, widthFactor: .8),
                      ]),
                ),
              ]),
            ),
        ]),
      );
}

/// 지도 위에 놓는 흰 원형 버튼입니다.
class MapRoundButton extends StatelessWidget {
  const MapRoundButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.onPressed,
      this.size = 44,
      this.color = TN.onSurface,
      this.dot = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;
  final Color color;

  /// 숨긴 레이어처럼 적용 중인 설정이 있음을 알리는 점입니다.
  final bool dot;

  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: dot,
        smallSize: 8,
        backgroundColor: TN.primary,
        offset: const Offset(-10, 10),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 24),
          style: IconButton.styleFrom(
              backgroundColor: TN.surface,
              foregroundColor: color,
              fixedSize: Size.square(size),
              minimumSize: Size.square(size),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const CircleBorder(side: TN.hairline)),
        ),
      );
}

/// 지도 검색창입니다. 검색 중에는 테두리가 진해지고 지우기 버튼이 나와요.
class MapSearchField extends StatelessWidget {
  const MapSearchField(
      {super.key,
      required this.controller,
      required this.focusNode,
      required this.active,
      required this.onChanged,
      required this.onSubmitted,
      required this.onClear});
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool active;
  final ValueChanged<String> onChanged, onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: ShapeDecoration(
          color: TN.surface,
          shadows: const [
            BoxShadow(
                color: Color(0x0F1A1C1D), blurRadius: 8, offset: Offset(0, 2)),
          ],
          shape: StadiumBorder(
              side: BorderSide(
                  color: active ? TN.primary : TN.outlineVariant,
                  width: active ? 1.5 : 1)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            IconButton(
                tooltip: '장소 검색',
                onPressed: () => controller.text.trim().isEmpty
                    ? focusNode.requestFocus()
                    : onSubmitted(controller.text),
                icon: const Icon(Icons.search_rounded,
                    size: 24, color: TN.onSurfaceVariant)),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 15, color: TN.onSurface),
                decoration: const InputDecoration(
                    hintText: '어디로 떠날까요?',
                    hintStyle:
                        TextStyle(fontSize: 15, color: TN.onSurfaceVariant),
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12)),
                onChanged: onChanged,
                onSubmitted: onSubmitted,
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (_, __) => controller.text.isEmpty
                  ? const SizedBox(width: 16)
                  : IconButton(
                      tooltip: '검색어 지우기',
                      onPressed: onClear,
                      icon: const Icon(Icons.cancel_rounded,
                          size: 20, color: TN.outline)),
            ),
          ]),
        ),
      );
}
