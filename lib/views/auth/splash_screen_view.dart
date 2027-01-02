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
    with SingleTickerProviderStateMixin {
  /// 로딩 바입니다. 실제 진행률까지만 부드럽게 차오릅니다.
  late final AnimationController _bar;
  bool _alreadyNavigated = false;
  SplashViewModel? _splashViewModel;

  @override
  void initState() {
    super.initState();
    _bar = AnimationController(vsync: this)
      ..addStatusListener((_) => _openNextWhenFull());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = _splashViewModel = context.read<SplashViewModel>();
      vm.addListener(_followProgress);
      vm.startSplash(tasks: _loadHomeData);
    });
  }

  void _followProgress() {
    if (!mounted) return;
    final progress = _splashViewModel!.progress;
    if (progress > _bar.value) {
      _bar.animateTo(progress,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
    _openNextWhenFull();
  }

  /// 데이터 준비가 끝나고 바도 끝까지 찼을 때만 다음 화면으로 넘어갑니다.
  void _openNextWhenFull() {
    final vm = _splashViewModel;
    final route = vm?.nextRoute;
    if (!mounted || _alreadyNavigated || route == null || _bar.value < 1) {
      return;
    }
    _alreadyNavigated = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        navigatorKey.currentState?.pushNamedAndRemoveUntil(
            route, (route) => false,
            arguments: vm!.arguments);
      })
      ..ensureVisualUpdate();
  }

  /// 홈에 처음 보이는 데이터입니다. 사진·평점·현재 위치는 기다리지 않습니다.
  List<Future<void>> _loadHomeData(String userId) {
    if (!mounted) return const [];
    unawaited(
      context.read<MapSampleViewModel>().checkLocationPermissionAndFetch(),
    );
    return [
      handleIncomingSharedAddress(context, navigateToSharedLink: false)
          .timeout(const Duration(seconds: 3)),
      context.read<ListViewModel>().loadLists(),
      context.read<HomeDashboardViewModel>().ensureRecentMarkers(),
      context.read<ProfileViewModel>().fetchUserStats(userId),
    ];
  }

  @override
  void dispose() {
    _splashViewModel
      ?..removeListener(_followProgress)
      ..stopWatchingAuth();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: TN.canvas,
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const ReferenceLogo(size: 64, color: TN.primary),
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
                          animation: _bar,
                          builder: (context, _) => LinearProgressIndicator(
                            minHeight: 3,
                            value: _bar.value,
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
            ]),
          ),
        ),
      );
}
