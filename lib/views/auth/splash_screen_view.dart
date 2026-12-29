import 'dart:async';

import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import 'package:flutter/services.dart';
import '../../main.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth/splash_viewmodel.dart';
import '../../viewmodels/map/mapsample_viewmodel.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../viewmodels/profile/profile_viewmodel.dart';
import '../../viewmodels/home/home_viewmodel.dart';
import '../shared_links/shared_address_handler.dart';
import '../../widgets/common/reference_design.dart';

class SplashScreenView extends StatefulWidget {
  const SplashScreenView({super.key});

  @override
  State<SplashScreenView> createState() => _SplashScreenViewState();
}

class _SplashScreenViewState extends State<SplashScreenView>
    with TickerProviderStateMixin {
  late final AnimationController _dotsController;
  bool _alreadyNavigated = false;
  SplashViewModel? _splashViewModel;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _dotsController.repeat();
      }
      // 3️⃣ SplashViewModel startSplash 호출
      final splashVM = context.read<SplashViewModel>();
      _splashViewModel = splashVM;
      splashVM.startSplash(prepareAuthenticatedUser: _prepareAuthenticatedUser);
    });
  }

  Future<void> _prepareAuthenticatedUser(String userId) async {
    if (!mounted) return;
    // 최근 장소 데이터만 준비합니다. 사진·평점 API 호출과 홈 이동은 기다리지 않습니다.
    unawaited(context
        .read<HomeDashboardViewModel>()
        .ensureRecentMarkers(loadRatings: false));
    try {
      await handleIncomingSharedAddress(
        context,
        navigateToSharedLink: false,
      ).timeout(const Duration(seconds: 3));
    } on TimeoutException {
      debugPrint('⚠️ Splash 공유 주소 확인 시간 초과');
    }
    if (!mounted) return;

    // 현재 위치는 홈 진입에 필수 데이터가 아니므로 Splash를 막지 않는다.
    unawaited(
      context.read<MapSampleViewModel>().checkLocationPermissionAndFetch(),
    );

    await Future.wait([
      context
          .read<ListViewModel>()
          .loadLists()
          .timeout(const Duration(seconds: 8)),
      context
          .read<ProfileViewModel>()
          .fetchUserStats(userId)
          .timeout(const Duration(seconds: 8)),
    ]);
  }

  void _initializeAnimations() {
    _dotsController = AnimationController(
        duration: const Duration(milliseconds: 1500), vsync: this);
  }

  @override
  void dispose() {
    _splashViewModel?.stopWatchingAuth();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: TN.canvas,
          body: SafeArea(
            child: Consumer<SplashViewModel>(builder: (context, vm, _) {
              if (!_alreadyNavigated && vm.nextRoute != null) {
                _alreadyNavigated = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  navigatorKey.currentState?.pushNamedAndRemoveUntil(
                      vm.nextRoute!, (route) => false,
                      arguments: vm.arguments);
                });
              }
              return Column(children: [
                Expanded(
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const TripNestAppMark(),
                      const SizedBox(height: 20),
                      Semantics(
                        header: true,
                        child: Text('TripNest',
                            style: TN.logo().copyWith(
                                fontSize: 48,
                                height: 54 / 48,
                                letterSpacing: -1)),
                      ),
                      const SizedBox(height: 12),
                      const Text('여행을 더 쉽게', style: TN.bodyMd),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 72),
                  child: Semantics(
                    label: '앱을 준비하고 있어요',
                    child: SizedBox(
                      width: 200,
                      child: Column(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: AnimatedBuilder(
                            animation: _dotsController,
                            builder: (context, _) => LinearProgressIndicator(
                              minHeight: 3,
                              value: MediaQuery.disableAnimationsOf(context)
                                  ? null
                                  : (.15 + _dotsController.value * .85),
                              backgroundColor: const Color(0xFFE8E8E9),
                              color: TN.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const ExcludeSemantics(
                            child: Text('나만의 여행 지도를 만드는 중', style: TN.bodySm)),
                      ]),
                    ),
                  ),
                ),
              ]);
            }),
          ),
        ),
      );
}
