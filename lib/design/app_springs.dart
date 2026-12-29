import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Apple의 Fluid Interfaces 기준 스프링 값입니다.
///
/// 고정 시간 곡선 대신 스프링을 써서 움직임이 끝나기 전에 다시 눌러도
/// 현재 위치에서 자연스럽게 이어지게 합니다.
/// - [standard]: 버튼으로 연 화면·탭 이동처럼 손의 속도가 없는 움직임. 튕김 없음.
/// - [momentum]: 끌어서 던진 뒤처럼 손의 속도가 실린 움직임. 살짝 튕김.
abstract final class AppSpring {
  /// 튕김 없는 기본 스프링(감쇠 1.0, 반응 0.35초).
  static final SpringDescription standard =
      SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 350), bounce: 0);

  /// 던지는 동작 뒤에만 쓰는 스프링(감쇠 약 0.8, 반응 0.35초).
  static final SpringDescription momentum =
      SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 350), bounce: 0.2);

  /// 기본 스프링을 곡선 API(AnimatedAlign, 하단 시트 등)에 쓰기 위한 곡선입니다.
  static final SpringCurve standardCurve = SpringCurve(standard);

  /// 누르는 즉시 줄어드는 반응 시간입니다. 반응은 손을 떼기 전에 보여야 합니다.
  static const Duration pressIn = Duration(milliseconds: 100);

  /// 닫힐 때는 열린 길을 그대로 되돌아가되 조금 더 빠르게 빠집니다.
  static const Duration exit = Duration(milliseconds: 220);

  /// 모든 하단 시트가 같은 스프링으로 열리고 닫히도록 공통으로 씁니다.
  /// 끌어서 닫을 때는 Flutter가 손의 위치와 속도에서 이어서 처리합니다.
  static AnimationStyle sheetStyle(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : AnimationStyle(
              curve: standardCurve,
              duration: standardCurve.settleDuration,
              reverseCurve: Curves.easeInCubic,
              reverseDuration: exit);
}

/// 스프링이 0에서 1로 멈출 때까지의 움직임을 곡선으로 옮긴 것입니다.
///
/// 곡선 API는 길이가 고정되어 있으므로 [settleDuration]을 함께 지정해야
/// 스프링과 같은 속도로 움직입니다.
class SpringCurve extends Curve {
  SpringCurve(this.spring)
      : settleDuration = _settleTime(spring),
        _simulation = SpringSimulation(spring, 0, 1, 0,
            tolerance: const Tolerance(distance: .001, velocity: .01));

  final SpringDescription spring;

  /// 스프링이 목표 위치에 사실상 멈추는 시간입니다.
  final Duration settleDuration;
  final SpringSimulation _simulation;

  static Duration _settleTime(SpringDescription spring) {
    final simulation = SpringSimulation(spring, 0, 1, 0,
        tolerance: const Tolerance(distance: .001, velocity: .01));
    const step = 1 / 240;
    var t = 0.0;
    while (t < 2 && !simulation.isDone(t)) {
      t += step;
    }
    return Duration(microseconds: (t * Duration.microsecondsPerSecond).round());
  }

  @override
  double transformInternal(double t) => _simulation
      .x(t * settleDuration.inMicroseconds / Duration.microsecondsPerSecond);
}
