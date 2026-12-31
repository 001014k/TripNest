import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../design/tripnest_tokens.dart';

/// 지도 위에 바로 얹는 장소 패널입니다.
/// 모달 시트와 달리 지도를 어둡게 덮지 않아 지도를 계속 움직일 수 있어요.
class MapPlacePanel extends StatefulWidget {
  const MapPlacePanel(
      {super.key,
      required this.session,
      required this.animation,
      required this.maxHeight,
      required this.bottomInset,
      required this.onClose,
      required this.onHeight,
      required this.child});

  /// 보여 주는 장소가 바뀌었는지 구분하는 값입니다.
  final Object session;
  final Animation<double> animation;
  final double maxHeight, bottomInset;
  final VoidCallback onClose;

  /// 패널 높이가 정해지거나 바뀔 때마다 알려 줍니다.
  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  State<MapPlacePanel> createState() => _MapPlacePanelState();
}

class _MapPlacePanelState extends State<MapPlacePanel> {
  double _drag = 0;
  bool _dragging = false;
  double? _reported;

  @override
  void initState() {
    super.initState();
    _measureLater();
  }

  @override
  void didUpdateWidget(MapPlacePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _drag = 0;
      _dragging = false;
      _reported = null;
      _measureLater();
    }
  }

  void _measureLater() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final height = context.size?.height;
        if (height == null || height == _reported) return;
        _reported = height;
        widget.onHeight(height);
      });

  void _dragEnd(double velocity) {
    final height = context.size?.height ?? widget.maxHeight;
    if (velocity > 700 || (_drag > height * .25 && velocity > -300)) {
      setState(() => _dragging = false);
      widget.onClose();
    } else {
      setState(() {
        _dragging = false;
        _drag = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(28));
    final media = MediaQuery.of(context);
    return SlideTransition(
      position: widget.animation
          .drive(Tween(begin: const Offset(0, 1), end: Offset.zero)),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _drag),
        duration: _dragging || media.disableAnimations
            ? Duration.zero
            : TN.surfaceExit,
        curve: TN.enterCurve,
        builder: (_, offset, child) =>
            Transform.translate(offset: Offset(0, offset), child: child),
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            _measureLater();
            return true;
          },
          child: SizeChangedLayoutNotifier(
            child: GestureDetector(
              // 빈 곳을 눌러도 아래 지도까지 전달되지 않게 합니다.
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              excludeFromSemantics: true,
              onVerticalDragStart: (_) => setState(() => _dragging = true),
              onVerticalDragUpdate: (details) => setState(
                  () => _drag = math.max(0, _drag + details.delta.dy)),
              onVerticalDragEnd: (details) =>
                  _dragEnd(details.primaryVelocity ?? 0),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                    borderRadius: radius,
                    boxShadow: [
                      BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 16,
                          offset: Offset(0, -2)),
                    ]),
                child: Material(
                  color: TN.surface,
                  borderRadius: radius,
                  clipBehavior: Clip.antiAlias,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: widget.maxHeight),
                    child: MediaQuery(
                      // 탭 바를 숨긴 상태라 기기의 안전 영역만 남깁니다.
                      data: media.copyWith(
                          padding: media.padding
                              .copyWith(bottom: widget.bottomInset)),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 32,
                          height: 4,
                          margin: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                              color: TN.outlineVariant,
                              borderRadius: BorderRadius.circular(2)),
                        ),
                        Flexible(
                          child: SizedBox(
                              width: double.infinity, child: widget.child),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [marker]가 카메라 중심보다 [pixelsAbove]만큼 위에 보이게 하는 카메라 중심입니다.
/// 지도 여백을 바꾸면 지도가 한 번 튀므로, 여백은 두고 중심만 옮깁니다.
LatLng cameraTargetBelow(LatLng marker, double zoom, double pixelsAbove) {
  final world = 256 * math.pow(2, zoom).toDouble();
  final sine =
      math.sin(marker.latitude * math.pi / 180).clamp(-.9999, .9999).toDouble();
  final y = .5 - math.log((1 + sine) / (1 - sine)) / (4 * math.pi);
  final n = math.pi * (1 - 2 * (y + pixelsAbove / world));
  final latitude =
      math.atan((math.exp(n) - math.exp(-n)) / 2) * 180 / math.pi;
  return LatLng(latitude, marker.longitude);
}
