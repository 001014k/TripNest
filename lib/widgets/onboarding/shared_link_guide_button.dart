import 'screen_guide_target.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/onboarding/onboarding_service.dart';
import '../../design/tripnest_tokens.dart';
import '../common/tn_parts.dart';

class SharedLinkGuideButton extends StatefulWidget {
  const SharedLinkGuideButton(
      {super.key,
      required this.onPressed,
      this.forceGuide = false,
      this.enabled = true,
      this.deferGuide = false,
      this.floating = false});
  final VoidCallback onPressed;
  final bool forceGuide, enabled;

  /// 버튼은 쓸 수 있지만 안내는 나중에 보여 줄 때 켭니다.
  final bool deferGuide;
  bool get _canGuide => enabled && !deferGuide;
  final bool floating;
  @override
  State<SharedLinkGuideButton> createState() => _SharedLinkGuideButtonState();
}

class _SharedLinkGuideButtonState extends State<SharedLinkGuideButton> {
  final _anchor = GlobalKey();
  bool _checked = false;
  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant SharedLinkGuideButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget._canGuide && widget._canGuide) _schedule();
  }

  void _schedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _showIfNeeded());
  }

  Future<void> _showIfNeeded() async {
    if (!mounted || !widget._canGuide || _checked) return;
    final service = OnboardingService();
    try {
      if (!widget.forceGuide &&
          await service.hasSeen(OnboardingService.sharedLinkKey)) {
        _checked = true;
        return;
      }
    } catch (_) {
      return;
    }
    if (!mounted ||
        !widget._canGuide ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final target = _anchor.currentContext;
    if (target == null || !target.mounted) return;
    final box = target.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    _checked = true;
    final action = await showGeneralDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierLabel: '안내 닫기',
        barrierColor: Colors.transparent,
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        pageBuilder: (dialogContext, animation, secondaryAnimation) =>
            _SharedLinkCoach(
                rect: rect,
                replay: widget.forceGuide,
                floating: widget.floating));
    try {
      await service.markSeen(OnboardingService.sharedLinkKey);
    } catch (_) {/* 다음 방문 시 다시 시도합니다. */}
    if (mounted && action == true) {
      if (widget.forceGuide) {
        await ScreenGuide.start(context);
      } else {
        widget.onPressed();
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.floating
      ? FloatingActionButton.extended(
          key: _anchor,
          heroTag: 'shared-link-add',
          elevation: 3,
          highlightElevation: 4,
          shape: const StadiumBorder(),
          onPressed: widget.enabled ? widget.onPressed : null,
          backgroundColor:
              widget.enabled ? TN.primary : const Color(0xFFE8E8E9),
          foregroundColor: widget.enabled ? Colors.white : TN.outline,
          icon: const Icon(Icons.add_rounded),
          label: const Text('링크 추가하기',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        )
      : FilledButton(
          key: _anchor,
          style: tnPrimaryButton(),
          onPressed: widget.enabled ? widget.onPressed : null,
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.add_rounded, size: 18),
            SizedBox(width: 6),
            Text('링크 추가하기'),
          ]));
}

class _SharedLinkCoach extends StatefulWidget {
  const _SharedLinkCoach(
      {required this.rect, this.replay = false, this.floating = false});
  final bool floating;
  final bool replay;
  final Rect rect;
  @override
  State<_SharedLinkCoach> createState() => _SharedLinkCoachState();
}

class _SharedLinkCoachState extends State<_SharedLinkCoach> {
  int _step = 0;
  @override
  Widget build(BuildContext context) => Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(builder: (context, constraints) {
        final rect = widget.rect.inflate(6);
        final above = rect.center.dy > constraints.maxHeight / 2;
        final safe = MediaQuery.paddingOf(context);
        final top = above
            ? safe.top + 12
            : math.max(safe.top + 12,
                math.min(rect.bottom + 18, constraints.maxHeight * .45));
        return Stack(children: [
          Positioned.fill(
              child: GestureDetector(
                  onTap: () => Navigator.pop(context, false),
                  child: CustomPaint(
                      painter: _Spotlight(rect, round: widget.floating)))),
          Positioned(
              left: 20,
              right: 20,
              top: top,
              bottom: above
                  ? constraints.maxHeight - rect.top + 16
                  : safe.bottom + 20,
              child: Align(
                  alignment:
                      above ? Alignment.bottomCenter : Alignment.topCenter,
                  child: SingleChildScrollView(
                      child: Container(
                          padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(TN.radiusLg + 4),
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0x291A1C1D),
                                    blurRadius: 24,
                                    offset: Offset(0, 8))
                              ]),
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Text('${_step + 1} / 2',
                                      style: TN
                                          .monoMd(color: TN.onSurfaceVariant)
                                          .copyWith(fontSize: 12)),
                                  const Spacer(),
                                  IconButton(
                                      tooltip: '안내 닫기',
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      icon: const Icon(Icons.close_rounded,
                                          size: 20)),
                                ]),
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (_step == 1) ...[
                                          TNInner(
                                            padding: const EdgeInsets.all(12),
                                            child: Row(children: [
                                              const Icon(
                                                  Icons.ios_share_rounded,
                                                  color: TN.primary),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text.rich(TextSpan(
                                                    style: TN.bodySm,
                                                    children: const [
                                                      TextSpan(
                                                          text: '게시물 공유 → '),
                                                      TextSpan(
                                                          text: 'TripNest',
                                                          style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: TN
                                                                  .onSurface)),
                                                      TextSpan(text: ' 선택'),
                                                    ])),
                                              ),
                                            ]),
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                        Text(
                                            _step == 0
                                                ? '링크로 장소를 가져오세요'
                                                : '다른 앱에서 바로 공유해도 돼요',
                                            style: TN.headlineSm),
                                        const SizedBox(height: 6),
                                        Text(
                                            _step == 0
                                                ? '인스타그램·Threads·블로그 글을 붙여넣으면 장소를 찾아드려요.'
                                                : '게시물의 공유 버튼을 누르고 TripNest를 선택해 보세요.',
                                            style: TN.bodyMd),
                                      ]),
                                ),
                                const SizedBox(height: 12),
                                Row(children: [
                                  TextButton(
                                      style: TextButton.styleFrom(
                                          foregroundColor: TN.onSurfaceVariant,
                                          textStyle: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600)),
                                      onPressed: () => _step == 0
                                          ? Navigator.pop(context, false)
                                          : setState(() => _step = 0),
                                      child: Text(_step == 0 ? '닫기' : '이전')),
                                  const Spacer(),
                                  FilledButton(
                                      style: tnPillButton().copyWith(
                                          minimumSize:
                                              const WidgetStatePropertyAll(
                                                  Size(0, 40))),
                                      onPressed: () {
                                        if (_step == 0) {
                                          setState(() => _step = 1);
                                        } else {
                                          Navigator.pop(context, true);
                                        }
                                      },
                                      child: Text(_step == 0
                                          ? '다음'
                                          : widget.replay
                                              ? '다음 화면'
                                              : '링크 추가')),
                                ]),
                              ]))))),
        ]);
      }));
}

class _Spotlight extends CustomPainter {
  const _Spotlight(this.rect, {this.round = false});
  final Rect rect;
  final bool round;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
        rect, Radius.circular(round ? rect.height / 2 : 16));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(r);
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .48));
    // 강조 대상 둘레의 연한 파란 링.
    canvas.drawRRect(
        r.inflate(2),
        Paint()
          ..color = const Color(0xFFA0CDE1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(_Spotlight oldDelegate) =>
      rect != oldDelegate.rect || round != oldDelegate.round;
}
