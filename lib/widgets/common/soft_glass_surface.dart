import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

/// 플로팅 패널 영역에만 흐림 효과를 적용하며, 고대비 모드에서는 불투명 배경을 사용합니다.
class SoftGlassSurface extends StatelessWidget {
  const SoftGlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.liquid = false,
  });
  final Widget child;
  final double radius;
  final bool liquid;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final surface = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        enabled: !highContrast,
        filter:
            ImageFilter.blur(sigmaX: liquid ? 22 : 8, sigmaY: liquid ? 22 : 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: liquid
                ? null
                : Colors.white.withValues(alpha: highContrast ? 1 : .85),
            gradient: liquid
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: highContrast
                        ? [Colors.white, Colors.white]
                        : [
                            Colors.white.withValues(alpha: .90),
                            Colors.white.withValues(alpha: .65),
                            const Color(0xFFF2F2F4).withValues(alpha: .82),
                          ],
                  )
                : null,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
                color: liquid
                    ? Colors.white.withValues(alpha: .9)
                    : const Color(0x14202023)),
          ),
          child: child,
        ),
      ),
    );
    if (!liquid) return surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14202020),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: surface,
    );
  }
}
