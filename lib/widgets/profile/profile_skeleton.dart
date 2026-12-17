import 'package:flutter/material.dart';
import '../../design/app_design.dart';

/// Mirrors the MY profile header, statistics and account menu.
class ProfileSkeleton extends StatefulWidget {
  const ProfileSkeleton({super.key});

  @override
  State<ProfileSkeleton> createState() => _ProfileSkeletonState();
}

class _ProfileSkeletonState extends State<ProfileSkeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late final _opacity = Tween<double>(begin: .45, end: 1).animate(_controller);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _block(double height, {double? width, double radius = 8}) => Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
            color: const Color(0xFFE8EAED),
            borderRadius: BorderRadius.circular(radius)),
      );

  @override
  Widget build(BuildContext context) => Semantics(
        label: '내 프로필을 불러오는 중',
        liveRegion: true,
        child: ExcludeSemantics(
            child: SafeArea(
                child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            FadeTransition(
                opacity: _opacity,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          height: 48,
                          child: Row(children: [
                            _block(24, width: 110),
                            const Spacer(),
                            _block(32, width: 32, radius: 16),
                            const SizedBox(width: 12),
                            _block(32, width: 32, radius: 16),
                          ])),
                      const SizedBox(height: 18),
                      Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                              color: AppDesign.cardBg,
                              borderRadius: BorderRadius.circular(20)),
                          child: Column(children: [
                            Row(children: [
                              _block(80, width: 80, radius: 40),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    FractionallySizedBox(
                                        widthFactor: .65, child: _block(23)),
                                    const SizedBox(height: 10),
                                    _block(13),
                                  ])),
                            ]),
                            const SizedBox(height: 32),
                            Row(children: [
                              for (var i = 0; i < 3; i++)
                                Expanded(
                                    child: Column(children: [
                                  FractionallySizedBox(
                                      widthFactor: .65, child: _block(13)),
                                  const SizedBox(height: 10),
                                  _block(25, width: 30),
                                ])),
                            ]),
                          ])),
                      const SizedBox(height: 30),
                      for (var i = 0; i < 4; i++) ...[
                        _block(48),
                        const SizedBox(height: 12),
                      ],
                      const SizedBox(height: 16),
                    ])),
          ],
        ))),
      );
}
