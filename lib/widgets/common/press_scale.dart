import 'package:flutter/widgets.dart';

import '../../design/app_springs.dart';

/// 손가락이 닿는 순간 카드가 살짝 줄어들고, 떼면 스프링으로 돌아옵니다.
///
/// 누르는 동작은 그대로 자식 위젯(InkWell 등)에 전달됩니다.
/// 손가락이 10px 넘게 움직이면 스크롤로 보고 바로 원래 크기로 돌아옵니다.
/// 동작 줄이기 설정이 켜져 있으면 크기 변화 없이 자식만 그립니다.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = .97});

  final Widget child;

  /// 눌렀을 때의 크기 비율입니다. 큰 카드일수록 1에 가깝게 둡니다.
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  static const double _slop = 10;
  bool _pressed = false;
  Offset? _origin;

  void _down(PointerDownEvent event) {
    _origin = event.position;
    setState(() => _pressed = true);
  }

  void _move(PointerMoveEvent event) {
    final origin = _origin;
    if (!_pressed || origin == null) return;
    if ((event.position - origin).distance > _slop) _release();
  }

  void _release([PointerEvent? _]) {
    _origin = null;
    if (_pressed) setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _release,
      onPointerCancel: _release,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: _pressed
            ? AppSpring.pressIn
            : AppSpring.standardCurve.settleDuration,
        curve: _pressed ? Curves.easeOut : AppSpring.standardCurve,
        child: widget.child,
      ),
    );
  }
}

/// 카드의 InkWell이 강조될 때만 줄어드는 누름 반응입니다.
///
/// 카드 안의 저장·좋아요 버튼을 누를 때는 Flutter가 바깥 InkWell 강조를
/// 막으므로 카드가 함께 줄어들지 않습니다. 스크롤이 시작되면 강조가 풀려
/// 바로 원래 크기로 돌아옵니다. builder가 넘겨 주는 콜백을 InkWell의
/// `onHighlightChanged`에 연결하세요.
class InkPressScale extends StatefulWidget {
  const InkPressScale({super.key, required this.builder, this.scale = .97});

  final Widget Function(
      BuildContext context, ValueChanged<bool> onHighlightChanged) builder;
  final double scale;

  @override
  State<InkPressScale> createState() => _InkPressScaleState();
}

class _InkPressScaleState extends State<InkPressScale> {
  bool _pressed = false;

  void _highlight(bool value) {
    if (mounted && value != _pressed) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.builder(context, (_) {});
    }
    return AnimatedScale(
      scale: _pressed ? widget.scale : 1,
      duration:
          _pressed ? AppSpring.pressIn : AppSpring.standardCurve.settleDuration,
      curve: _pressed ? Curves.easeOut : AppSpring.standardCurve,
      child: widget.builder(context, _highlight),
    );
  }
}
