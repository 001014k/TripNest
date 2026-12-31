import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';

/// 불러오는 동안 [child]를 은은하게 깜박입니다. 동작 줄이기 설정에서는 멈춰 있어요.
/// 화면 낭독기에는 내용 대신 [label]만 읽어 줍니다.
class TNSkeleton extends StatefulWidget {
  const TNSkeleton(
      {super.key,
      required this.child,
      this.label = '불러오는 중',
      this.animate = true,
      this.liveRegion = false});
  final Widget child;
  final String label;

  /// 불러오는 중이 아니라 자리만 지킬 때는 false로 둡니다.
  final bool animate;
  final bool liveRegion;

  @override
  State<TNSkeleton> createState() => _TNSkeletonState();
}

class _TNSkeletonState extends State<TNSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _opacity =
      Tween<double>(begin: .45, end: 1).animate(_controller);

  void _sync() {
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TNSkeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label,
        liveRegion: widget.liveRegion,
        child: ExcludeSemantics(
            child: FadeTransition(opacity: _opacity, child: widget.child)),
      );
}

/// 글자나 사진이 들어올 자리를 보여 주는 회색 조각입니다.
class TNBlock extends StatelessWidget {
  const TNBlock(this.height,
      {super.key,
      this.width,
      this.widthFactor,
      this.radius = 8,
      this.color = const Color(0xFFEDEEEF)});

  /// 원형 조각입니다.
  const TNBlock.circle(double size, {Key? key})
      : this(size, key: key, width: size, radius: 999);

  final double height;
  final double? width;

  /// 부모 너비에 대한 비율입니다. (예: .6)
  final double? widthFactor;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final block = Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(radius)));
    return widthFactor == null
        ? block
        : FractionallySizedBox(
            widthFactor: widthFactor,
            alignment: Alignment.centerLeft,
            child: block);
  }
}

/// 스켈레톤을 담는 흰 카드입니다. 실제 카드와 같은 테두리와 모서리를 씁니다.
class TNSkeletonCard extends StatelessWidget {
  const TNSkeletonCard(
      {super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: TN.card(),
      child: child);
}
