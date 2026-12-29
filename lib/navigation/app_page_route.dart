import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../design/app_springs.dart';

enum AppMotion { detail, editor, fade }

/// Material 경로 동작과 Cupertino의 대화형 뒤로가기 제스처를 유지합니다.
///
/// - detail: iOS 기본 밀어 넣기. 화면 가장자리를 끌어 언제든 되돌릴 수 있습니다.
/// - editor/fade: 튕김 없는 스프링으로 들어오고, 들어온 길을 그대로 되짚어 나갑니다.
class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute(
      {required super.builder,
      super.settings,
      this.motion = AppMotion.detail,
      super.fullscreenDialog});
  final AppMotion motion;

  // 매 프레임 새로 만들면 리스너가 쌓이므로 경로당 하나만 둡니다.
  CurvedAnimation? _curved;

  @override
  void dispose() {
    _curved?.dispose();
    super.dispose();
  }

  @override
  Duration get transitionDuration => switch (motion) {
        AppMotion.detail => const Duration(milliseconds: 280),
        _ => AppSpring.standardCurve.settleDuration,
      };

  @override
  Duration get reverseTransitionDuration => switch (motion) {
        AppMotion.detail => const Duration(milliseconds: 280),
        _ => AppSpring.exit,
      };

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    if (motion == AppMotion.detail) {
      return const CupertinoPageTransitionsBuilder().buildTransitions<T>(
          this, context, animation, secondaryAnimation, child);
    }
    final curved = _curved ??= CurvedAnimation(
        parent: animation,
        curve: AppSpring.standardCurve,
        reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curved,
      child: motion == AppMotion.editor
          ? SlideTransition(
              position: curved
                  .drive(Tween(begin: const Offset(0, .06), end: Offset.zero)),
              child: child)
          : child,
    );
  }
}
