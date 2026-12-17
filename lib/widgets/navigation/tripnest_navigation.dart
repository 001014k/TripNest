import 'dart:ui' show ImageFilter;
import 'package:provider/provider.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../navigation/app_tab_shell.dart';
import '../../design/app_design.dart';
import '../common/reference_design.dart';
import 'package:flutter/material.dart';

/// 공통 탐색 UI에서도 각 목적지의 기존 화면과 동작을 유지합니다.
class TripNestNavigation extends StatelessWidget {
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
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final selectedIndex = items.indexWhere((item) => item.$1 == currentRoute);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14202020),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            enabled: !highContrast,
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: highContrast
                      ? [Colors.white, Colors.white]
                      : [
                          Colors.white.withValues(alpha: .90),
                          Colors.white.withValues(alpha: .65),
                          const Color(0xFFF2F2F4).withValues(alpha: .82),
                        ],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: .9)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Stack(
                  children: [
                    if (selectedIndex >= 0)
                      Positioned.fill(
                        child: AnimatedAlign(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          alignment: Alignment(-1 + selectedIndex * .5, 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / items.length,
                            heightFactor: 1,
                            // 선택 탭은 진한 배경 + 흰 아이콘으로 뚜렷하게 구분합니다.
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(32),
                                color: AppDesign.primaryText,
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x29202020),
                                    blurRadius: 10,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    Material(
                      color: Colors.transparent,
                      child: Row(
                        children: items.map((item) {
                          final selected = item.$1 == currentRoute;
                          final color = selected
                              ? Colors.white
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
    );
  }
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
  const TripNestHeader(
      {super.key,
      this.onBack,
      this.trailing,
      this.foregroundColor = const Color(0xFF202020)});
  @override
  Widget build(BuildContext context) => Row(children: [
        if (onBack != null)
          IconButton(
              tooltip: '뒤로 가기',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20))
        else
          const Padding(padding: EdgeInsets.all(10), child: ReferenceLogo()),
        if (onBack != null) ...[
          const ReferenceLogo(),
          const SizedBox(width: 10)
        ],
        Expanded(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('TripNest',
                    style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: foregroundColor,
                        letterSpacing: -0.8)))),
        trailing ??
            IconButton(
                tooltip: '알림',
                onPressed: () => Navigator.pushNamed(context, '/notifications'),
                icon: const Icon(Icons.notifications_none_rounded,
                    color: Color(0xFF202020))),
      ]);
}

/// 지도를 제외한 주요 화면에서 친구 및 알림 버튼을 동일하게 제공합니다.
class TripNestSocialActions extends StatelessWidget {
  const TripNestSocialActions({super.key, this.onDark = false});
  final bool onDark;
  ButtonStyle? get actionStyle => onDark
      ? IconButton.styleFrom(
          backgroundColor: const Color(0xFF565658),
          minimumSize: const Size(48, 48),
          shape: const CircleBorder())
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
