import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../navigation/app_tab_shell.dart';

/// 세로·가로 스크롤의 실제 표시 영역과 겹칠 때만 조회를 허용합니다.
class VisibleLoadGate extends StatefulWidget {
  const VisibleLoadGate(
      {super.key,
      required this.builder,
      required this.onVisible,
      this.onHidden});
  final Widget Function(BuildContext, bool) builder;
  final VoidCallback onVisible;
  final VoidCallback? onHidden;
  @override
  State<VisibleLoadGate> createState() => _VisibleLoadGateState();
}

class _VisibleLoadGateState extends State<VisibleLoadGate> {
  Animation<double>? _routeAnimation;
  final _positions = <ScrollPosition>{};
  bool _visible = false, _scheduled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeAnimation?.removeListener(_schedule);
    _routeAnimation = ModalRoute.of(context)?.animation;
    _routeAnimation?.addListener(_schedule);
    for (final position in _positions) {
      position.removeListener(_schedule);
    }
    _positions.clear();
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        _positions.add((element.state as ScrollableState).position);
      }
      return true;
    });
    for (final position in _positions) {
      position.addListener(_schedule);
    }
    _schedule();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      var rect = box.localToGlobal(Offset.zero) & box.size;
      rect = rect.intersect(Offset.zero & MediaQuery.sizeOf(context));
      context.visitAncestorElements((element) {
        final render =
            element is RenderObjectElement ? element.renderObject : null;
        if (render is RenderAbstractViewport && render is RenderBox) {
          final viewport = render as RenderBox;
          if (viewport.hasSize) {
            rect = rect
                .intersect(viewport.localToGlobal(Offset.zero) & viewport.size);
          }
        }
        return true;
      });
      final visible = (AppTabVisibility.maybeOf(context)?.active ?? true) &&
          rect.width > 1 &&
          rect.height > 1;
      if (visible != _visible) {
        setState(() => _visible = visible);
        if (visible) {
          widget.onVisible();
        } else {
          widget.onHidden?.call();
        }
      }
    });
  }

  @override
  void dispose() {
    widget.onHidden?.call();
    _routeAnimation?.removeListener(_schedule);
    for (final position in _positions) {
      position.removeListener(_schedule);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTabVisibility.maybeOf(context);
    _schedule();
    return widget.builder(context, _visible);
  }
}
