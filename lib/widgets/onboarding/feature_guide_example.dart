import 'package:flutter/material.dart';
import '../../design/app_springs.dart';
import '../../models/onboarding/feature_guide.dart';
import '../../design/tripnest_tokens.dart';
import '../common/app_overlays.dart';
import '../common/tn_parts.dart';

/// 로컬 전용 예시로, 프로바이더·서비스·API 호출이나 권한 요청을 사용하지 않습니다.
class FeatureGuideExample extends StatefulWidget {
  const FeatureGuideExample(
      {super.key, required this.guide, this.last = true, this.canTry = false});
  final FeatureGuide guide;
  final bool last, canTry;

  static Future<String?> show(BuildContext context, FeatureGuide guide,
          {bool last = true, bool canTry = false}) =>
      showModalBottomSheet<String>(
          context: context,
          sheetAnimationStyle: AppSpring.sheetStyle(context),
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
          builder: (_) =>
              FeatureGuideExample(guide: guide, last: last, canTry: canTry));

  @override
  State<FeatureGuideExample> createState() => _FeatureGuideExampleState();
}

class _FeatureGuideExampleState extends State<FeatureGuideExample> {
  final places = ['골목 속 작은 카페', '바다가 보이는 산책길', '작은 전시 공간'];
  final keywords = <String>{};
  bool editor = false,
      saved = false,
      editing = false,
      markerVisible = true,
      sheetOpen = true;
  int step = 0;

  Widget card(Widget child) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: TN.card(),
      child: DefaultTextStyle.merge(style: TN.bodyMd, child: child));

  static const _routeIcons = [
    (Icons.local_cafe_outlined, TNTone.warm),
    (Icons.beach_access_outlined, TNTone.primary),
    (Icons.museum_outlined, TNTone.neutral),
  ];

  Widget _num(int n, {bool onMap = false}) => Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: TN.primary,
          shape: BoxShape.circle,
          border: onMap ? Border.all(color: Colors.white, width: 2) : null,
          boxShadow: onMap
              ? const [BoxShadow(color: Color(0x33000000), blurRadius: 4)]
              : null),
      child: Text('$n',
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)));

  Widget _routeMap() => Container(
        height: 150,
        decoration: BoxDecoration(
            color: const Color(0xFFEAF0EE),
            borderRadius: BorderRadius.circular(TN.radiusLg),
            border: Border.all(color: TN.outlineVariant)),
        child: LayoutBuilder(builder: (context, box) {
          const spots = [Offset(.18, .27), Offset(.49, .53), Offset(.74, .33)];
          return Stack(children: [
            Positioned.fill(
                child: CustomPaint(
                    painter: _RoutePath([
              for (final o in spots)
                Offset(o.dx * box.maxWidth + 13, o.dy * 150 + 13)
            ]))),
            for (var i = 0; i < spots.length; i++)
              Positioned(
                  left: spots[i].dx * box.maxWidth,
                  top: spots[i].dy * 150,
                  child: _num(i + 1, onMap: true)),
          ]);
        }),
      );

  Widget demo() {
    switch (widget.guide) {
      case FeatureGuide.routeOrder:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _routeMap(),
          const SizedBox(height: 12),
          Container(
            decoration: TN.card(),
            clipBehavior: Clip.antiAlias,
            child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: places.length,
                onReorderItem: (oldIndex, newIndex) => setState(() {
                      places.insert(newIndex, places.removeAt(oldIndex));
                    }),
                itemBuilder: (_, i) {
                  final icon = _routeIcons[
                      ['골목 속 작은 카페', '바다가 보이는 산책길', '작은 전시 공간']
                              .indexOf(places[i])
                              .clamp(0, 2)];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(places[i]),
                    index: i,
                    child: Material(
                      color: Colors.white,
                      child: ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 12),
                          leading: Row(mainAxisSize: MainAxisSize.min, children: [
                            _num(i + 1),
                            const SizedBox(width: 12),
                            TNThumb(icon: icon.$1, tone: icon.$2, size: 40),
                          ]),
                          title: Text(places[i], style: TN.titleMd),
                          trailing: const Icon(Icons.drag_indicator_rounded,
                              color: TN.outline)),
                    ),
                  );
                }),
          ),
          const SizedBox(height: 12),
          const Text(
              '장소를 길게 눌러 순서를 바꿔보세요. 이 순서대로 지도에 번호가 표시돼요. 자동차 길찾기를 시작하는 기능은 아니에요.',
              style: TN.bodySm),
          const SizedBox(height: 12),
          OutlinedButton(
              style: tnSecondaryButton(),
              onPressed: () => setState(() => step = 1),
              child: const Text('번호 핀으로 보기')),
          if (step == 1) ...[
            const SizedBox(height: 12),
            TNInner(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  for (var i = 0; i < places.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${i + 1} → ${places[i]}', style: TN.bodyMd),
                    ),
                  const SizedBox(height: 4),
                  const Text('이 순서대로 지도에 번호가 표시돼요.', style: TN.bodySm),
                ])),
          ],
        ]);
      case FeatureGuide.storySave:
        return card(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.storefront_outlined, size: 48),
          Row(children: [
            const Expanded(child: Text('골목 속 작은 카페 · 예시 게시물')),
            IconButton(
                tooltip: '예시 장소 저장',
                onPressed: saved ? null : () => setState(() => editing = true),
                icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border))
          ]),
          if (!editing && !saved) const Text('북마크를 눌러 장소 저장 과정을 확인해 보세요.'),
          if (editing && !saved) ...[
            const Divider(),
            const Text('장소 저장 · 예시'),
            const Text('장소명: 골목 속 작은 카페'),
            const Chip(label: Text('카페')),
            FilledButton(
                onPressed: () => setState(() => saved = true),
                child: const Text('예시 장소 저장')),
          ],
          if (saved) const Text('저장됨 · 체험 상태만 변경됐어요.'),
        ]));
      case FeatureGuide.temporaryMarker:
        return card(Column(children: [
          const Text('지도 예시'),
          const SizedBox(height: 12),
          if (markerVisible)
            Icon(saved ? Icons.bookmark : Icons.location_on_outlined, size: 52),
          if (!markerVisible) const Text('저장하지 않은 임시 핀이 사라졌어요.'),
          if (sheetOpen) ...[
            const Text('골목 속 작은 카페'),
            TextButton(
                onPressed: () => setState(() => saved = true),
                child: Text(saved ? '저장됨 · 예시' : '내 지도에 저장 · 예시')),
            OutlinedButton(
                onPressed: () => setState(() {
                      sheetOpen = false;
                      markerVisible = saved;
                    }),
                child: const Text('장소 카드 닫기')),
          ] else ...[
            if (saved) const Text('저장한 장소는 장소 카드를 닫아도 남아요.'),
            TextButton(
                onPressed: () => setState(() {
                      sheetOpen = true;
                      markerVisible = true;
                      saved = false;
                    }),
                child: const Text('다시 체험하기')),
          ],
        ]));
      case FeatureGuide.collaboration:
        return card(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('주말 여행 · 예시 리스트'),
          const SizedBox(height: 12),
          const ListTile(
              leading: Icon(Icons.person_outline),
              title: Text('여행 친구 · 예시 멤버')),
          Wrap(spacing: 8, children: [
            ChoiceChip(
                label: const Text('게스트'),
                selected: !editor,
                onSelected: (_) => setState(() => editor = false)),
            ChoiceChip(
                label: const Text('편집자'),
                selected: editor,
                onSelected: (_) => setState(() => editor = true)),
          ]),
          const SizedBox(height: 12),
          Text(editor ? '장소 추가·삭제가 가능해요.' : '리스트와 장소를 읽기만 할 수 있어요.'),
          const Text('친구 초대와 역할 변경은 소유자가 할 수 있어요.'),
        ]));
      case FeatureGuide.keywords:
        return card(Column(children: [
          const Text('지도에서 보고 싶은 키워드를 골라보세요.'),
          Wrap(spacing: 8, children: [
            for (final label in ['카페', '맛집', '숙소', '전시회'])
              FilterChip(
                  label: Text(label),
                  selected: keywords.contains(label),
                  onSelected: (value) => setState(() {
                        if (value) {
                          keywords.add(label);
                        } else {
                          keywords.remove(label);
                        }
                      }))
          ]),
          Text(keywords.isEmpty
              ? '전체 장소 표시 · 예시'
              : '${keywords.join(', ')} 장소만 표시 · 예시'),
        ]));
      case FeatureGuide.nearby:
        return card(Column(children: [
          const Icon(Icons.near_me_outlined, size: 48),
          const Text('내 주변 · 위치 권한 없이 보는 예시'),
          const ListTile(
              title: Text('골목 속 작은 카페'), subtitle: Text('예시 거리 500m')),
          const Text('실제 실행할 때 위치 권한을 요청할 수 있어요. 허용하지 않아도 최근·인기 게시물은 볼 수 있어요.'),
        ]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = FilledButton(
        style: tnPrimaryButton(height: 52),
        onPressed: () => Navigator.pop(context, 'next'),
        child: Text(widget.last ? '안내 마치기' : '다음 안내',
            textAlign: TextAlign.center));
    return SafeArea(
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                TNTag('예시', primary: true),
                                Text('체험용 예시 · 실제로 저장되지 않아요',
                                    style: TN.bodySm),
                              ]),
                          const SizedBox(height: 8),
                          Semantics(
                              header: true,
                              child: Text(widget.guide.title,
                                  style: TN.headlineMd)),
                          const SizedBox(height: 4),
                          Text(widget.guide.description, style: TN.bodyMd),
                        ])),
                    IconButton(
                        tooltip: '예시 안내 닫기',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded))
                  ]),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          demo(),
                          const SizedBox(height: 20),
                          if (widget.canTry)
                            AppDialogActions(
                                cancel: OutlinedButton(
                                    style: tnSecondaryButton(height: 52),
                                    onPressed: () =>
                                        Navigator.pop(context, 'try'),
                                    child: const Text('직접 해보기',
                                        textAlign: TextAlign.center)),
                                confirm: next)
                          else
                            next,
                        ]),
                  ),
                ])));
  }
}

class _RoutePath extends CustomPainter {
  const _RoutePath(this.points);
  final List<Offset> points;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = TN.primary.withValues(alpha: .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RoutePath oldDelegate) => oldDelegate.points != points;
}
