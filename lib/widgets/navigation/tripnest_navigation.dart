import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:provider/provider.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../navigation/app_tab_shell.dart';
import '../../design/app_design.dart';
import '../../design/app_springs.dart';
import '../../design/tripnest_tokens.dart';
import '../common/reference_design.dart';
import 'package:flutter/material.dart';

/// 공통 탐색 UI에서도 각 목적지의 기존 화면과 동작을 유지합니다.
class TripNestNavigation extends StatelessWidget {
  /// 채도 1.6배 행렬(휘도 가중치 Rec.709)입니다.
  static const _saturate = <double>[
    1.4724, -0.4291, -0.0433, 0, 0, //
    -0.1276, 1.1709, -0.0433, 0, 0, //
    -0.1276, -0.4291, 1.5567, 0, 0, //
    0, 0, 0, 1, 0,
  ];
  final String currentRoute;
  final ValueChanged<String>? onSelect;
  const TripNestNavigation(
      {super.key, required this.currentRoute, this.onSelect});

  @override
  Widget build(BuildContext context) {
    if (AppTabVisibility.maybeOf(context) != null) {
      // 탭 셸의 extendBody가 전달한 메뉴 높이를 내부 Scaffold에도
      // 확보해 스크롤 끝과 FAB이 공통 메뉴 뒤에 가려지지 않게 합니다.
      return SizedBox(height: MediaQuery.paddingOf(context).bottom);
    }
    const items = [
      ('/home', Icons.home_outlined, '홈'),
      ('/map', Icons.map_outlined, '지도'),
      ('/schedule', Icons.calendar_today_outlined, '일정'),
      ('/community', Icons.forum_outlined, '이야기'),
      ('/profile', Icons.person_outline_rounded, 'MY'),
    ];
    final highContrast = MediaQuery.highContrastOf(context);
    // 선택 표시는 튀김 없는 스프링으로 움직여, 이동 중 다른 탭을 눌러도
    // 현재 위치에서 바로 방향을 바꿉니다.
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSpring.standardCurve.settleDuration;
    final selectedIndex = items.indexWhere((item) => item.$1 == currentRoute);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          // 떠 있는 유리처럼 넓고 옟은 그림자만 둡니다.
          boxShadow: const [
            BoxShadow(
                color: Color(0x1A101418),
                blurRadius: 30,
                offset: Offset(0, 10),
                spreadRadius: -6),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            enabled: !highContrast,
            // 리퀘드 글래스: 블러는 약하게, 채도는 올려
            // 뒤 페이지의 형태와 색이 유리 너머로 비치게 합니다.
            filter: ImageFilter.compose(
                outer: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                inner: const ColorFilter.matrix(_saturate)),
            child: CustomPaint(
              // 가장자리에서 빛이 굴절되는 듯한 림 하이라이트입니다.
              foregroundPainter:
                  highContrast ? null : const _LiquidRimPainter(radius: 40),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: highContrast
                        ? [Colors.white, Colors.white]
                        : [
                            // 위쪽은 빛을 받은 유리처럼 밝고, 아래로 갈수록 맑아집니다.
                            Colors.white.withValues(alpha: .52),
                            Colors.white.withValues(alpha: .30),
                            Colors.white.withValues(alpha: .22),
                          ],
                    stops: highContrast ? null : const [0, .45, 1],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Stack(
                    children: [
                      if (selectedIndex >= 0)
                        Positioned.fill(
                          child: AnimatedAlign(
                            duration: duration,
                            curve: AppSpring.standardCurve,
                            alignment: Alignment(-1 + selectedIndex * .5, 0),
                            child: FractionallySizedBox(
                              widthFactor: 1 / items.length,
                              heightFactor: 1,
                              child: _LiquidSelection(
                                  index: selectedIndex,
                                  duration: duration,
                                  highContrast: highContrast),
                            ),
                          ),
                        ),
                      Material(
                        color: Colors.transparent,
                        child: Row(
                          children: items.map((item) {
                            final selected = item.$1 == currentRoute;
                            final color = selected
                                ? AppDesign.primaryText
                                : AppDesign.homeNavigationText;
                            return Expanded(
                              child: Semantics(
                                selected: selected,
                                button: true,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(32),
                                  onTap: selected
                                      ? null
                                      : () {
                                          if (onSelect != null) {
                                            FocusScope.of(context).unfocus();
                                            onSelect!(item.$1);
                                          } else {
                                            AppTabController.open(
                                                context, item.$1);
                                          }
                                        },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 9),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(item.$2, size: 24, color: color),
                                        const SizedBox(height: 5),
                                        Text(
                                          item.$3,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          softWrap: false,
                                          style: TextStyle(
                                            fontSize: 11,
                                            height: 1.2,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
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

/// 리퀘드 글래스 가장자리입니다. 왼쪽 위는 빛을 직접 받고, 오른쪽 아래는
/// 유리 안에서 굴절된 빛이 다시 맺힌 것처럼 약하게 빛납니다.
class _LiquidRimPainter extends CustomPainter {
  const _LiquidRimPainter({required this.radius, this.strength = 1});
  final double radius;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect =
        RRect.fromRectAndRadius(rect.deflate(.6), Radius.circular(radius));
    // 밝은 배경에서도 유리 윤곽이 보이도록 아주 옟은 어두운 선을 먼저 깔니다.
    canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5
          ..color = Color.fromRGBO(0, 0, 0, .08 * strength));
    canvas.drawRRect(
        rrect.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: .95 * strength),
              Colors.white.withValues(alpha: .18 * strength),
              Colors.white.withValues(alpha: .06 * strength),
              Colors.white.withValues(alpha: .55 * strength),
            ],
            stops: const [0, .35, .65, 1],
          ).createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _LiquidRimPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.strength != strength;
}

/// 선택 탭 아래의 유리 물방울입니다. 다른 탭으로 옮겨 갈 때
/// 가로로 살짝 늘어났다가 제자리에 안착합니다(튀는 반동 없음).
class _LiquidSelection extends StatefulWidget {
  const _LiquidSelection(
      {required this.index,
      required this.duration,
      required this.highContrast});
  final int index;
  final Duration duration;
  final bool highContrast;

  @override
  State<_LiquidSelection> createState() => _LiquidSelectionState();
}

class _LiquidSelectionState extends State<_LiquidSelection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stretch =
      AnimationController(vsync: this, duration: widget.duration, value: 1);

  @override
  void didUpdateWidget(covariant _LiquidSelection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _stretch.duration = widget.duration;
    if (oldWidget.index != widget.index && widget.duration > Duration.zero) {
      _stretch.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _stretch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _stretch,
        builder: (context, child) {
          // 이동 중간에서 가장 길어지고 양 끝에서는 원래 모양입니다.
          final t = math.sin(math.pi * _stretch.value);
          return Transform.scale(
              scaleX: 1 + .22 * t, scaleY: 1 - .08 * t, child: child);
        },
        child: widget.highContrast
            ? DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    color: const Color(0xFFE8E8EB)))
            : DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: .85),
                      Colors.white.withValues(alpha: .55),
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x1F101418),
                        blurRadius: 12,
                        offset: Offset(0, 4)),
                  ],
                ),
                child: const CustomPaint(
                    painter: _LiquidRimPainter(radius: 32, strength: .9)),
              ),
      );
}

/// 탭이 아닌 하위 화면(리스트, 공유 링크 등)의 뒤로가기입니다.
/// 공유 인테트로 진입해 뒤로 갈 화면이 없으면 홈 탭으로 보냅니다.
void tripNestBack(BuildContext context) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.maybePop();
  } else {
    navigator.pushNamedAndRemoveUntil('/home', (_) => false);
  }
}

class TripNestHeader extends StatelessWidget {
  final VoidCallback? onBack;
  final Widget? trailing;
  final Color foregroundColor;

  /// Clean Minimal 홈처럼 워드마크를 세리프체로 보여 줄 때 사용합니다.
  final bool serifLogo;
  const TripNestHeader(
      {super.key,
      this.onBack,
      this.trailing,
      this.serifLogo = false,
      this.foregroundColor = const Color(0xFF202020)});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (onBack != null)
          IconButton(
              tooltip: '뒤로 가기',
              onPressed: onBack,
              color: foregroundColor,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
        // 로고는 본문과 같은 왼쪽 선에서 시작하고 헤더 글자색을 따릅니다.
        // 홈(Clean Minimal)은 스플래시와 같은 앱 로고를 씁니다.
        if (serifLogo)
          const TripNestAppMark(size: 32)
        else
          ReferenceLogo(color: foregroundColor),
        const SizedBox(width: 10),
        Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                    header: true,
                    child: Text('TripNest',
                        style: serifLogo
                            ? TN.logo(color: foregroundColor)
                            : TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: foregroundColor,
                                letterSpacing: -0.8))))),
        trailing ??
            IconButton(
                tooltip: '알림',
                onPressed: () => Navigator.pushNamed(context, '/notifications'),
                icon: Icon(Icons.notifications_none_rounded,
                    color: foregroundColor)),
      ]);
}

/// 지도를 제외한 주요 화면에서 친구 및 알림 버튼을 동일하게 제공합니다.
class TripNestSocialActions extends StatelessWidget {
  const TripNestSocialActions(
      {super.key, this.onDark = false, this.outlined = false});
  final bool onDark;

  /// 밝은 화면에서 헤어라인 원형 버튼으로 표시합니다.
  final bool outlined;
  ButtonStyle? get actionStyle => onDark
      ? IconButton.styleFrom(
          backgroundColor: const Color(0xFF565658),
          minimumSize: const Size(48, 48),
          shape: const CircleBorder())
      : outlined
          ? IconButton.styleFrom(
              backgroundColor: TN.surface,
              minimumSize: const Size(44, 44),
              fixedSize: const Size(44, 44),
              shape: const CircleBorder(side: TN.hairline))
          : null;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Consumer<FriendManagementViewModel>(
            builder: (context, friends, _) => IconButton(
              style: actionStyle,
              tooltip: friends.pendingRequestCount > 0
                  ? '친구 요청 ${friends.pendingRequestCount}개'
                  : '친구',
              onPressed: () async {
                await Navigator.pushNamed(context, '/friend_management');
                await friends.refreshPendingRequestCount();
              },
              icon: Badge.count(
                count: friends.pendingRequestCount,
                isLabelVisible: friends.pendingRequestCount > 0,
                backgroundColor: const Color(0xFFE5484D),
                textColor: Colors.white,
                child: Icon(Icons.people_outline_rounded,
                    color: onDark ? Colors.white : const Color(0xFF202020)),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            style: actionStyle,
            tooltip: '알림',
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
            icon: Icon(Icons.notifications_none_rounded,
                color: onDark ? Colors.white : const Color(0xFF202020)),
          ),
        ],
      );
}
