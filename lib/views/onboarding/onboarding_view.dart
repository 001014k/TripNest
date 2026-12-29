import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/onboarding/onboarding_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/auth/auth_ui.dart';
import '../../widgets/onboarding/intro_preview.dart';

class OnboardingView extends StatelessWidget {
  const OnboardingView({super.key, required this.onFinished});
  final VoidCallback onFinished;

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => OnboardingViewModel(),
        child: _OnboardingBody(onFinished: onFinished),
      );
}

class _OnboardingBody extends StatefulWidget {
  const _OnboardingBody({required this.onFinished});
  final VoidCallback onFinished;
  @override
  State<_OnboardingBody> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<_OnboardingBody> {
  OnboardingViewModel get _vm => context.read<OnboardingViewModel>();
  final _pages = PageController();
  static const _titles = [
    '발견한 장소를\n나만의 여행으로',
    '후기 속 장소를\n링크 하나로 모아요',
    '함께 준비하면\n여행이 더 즐거워요'
  ];
  static const _descriptions = [
    '마음에 드는 장소를 저장하고\n나만의 여행 리스트로 모아보세요.',
    '인스타그램·Threads·블로그의 글을\n공유하면 장소를 찾아드려요.',
    '리스트에 친구를 초대하고\n가고 싶은 장소를 함께 모아보세요.'
  ];
  Future<void> _finish() async {
    if (await _vm.finish() && mounted) widget.onFinished();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_vm.page == 2) {
      _finish();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_vm.page + 1);
    } else {
      _pages.nextPage(duration: TN.surfaceEnter, curve: TN.enterCurve);
    }
  }

  @override
  Widget build(BuildContext context) => Consumer<OnboardingViewModel>(
        builder: (context, viewModel, child) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && !_vm.saving) _finish();
          },
          child: Scaffold(
            backgroundColor: TN.canvas,
            body: SafeArea(
              child: Column(children: [
                SizedBox(
                  height: 56,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(TN.pageMargin, 0, 8, 0),
                    child: Row(children: [
                      Expanded(
                          child: Semantics(
                              label: '소개 ${_vm.page + 1} / 3',
                              excludeSemantics: true,
                              child: Text('${_vm.page + 1} / 3',
                                  style: TN
                                      .monoMd(color: TN.onSurfaceVariant)
                                      .copyWith(fontSize: 13)))),
                      TextButton(
                          onPressed: _vm.saving ? null : _finish,
                          style: TextButton.styleFrom(
                              foregroundColor: TN.onSurfaceVariant,
                              minimumSize: const Size(48, 44),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          child: const Text('건너뛰기')),
                    ]),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: 3,
                    onPageChanged: _vm.select,
                    itemBuilder: (context, index) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 16, TN.pageMargin, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            height: (MediaQuery.sizeOf(context).height * .43)
                                .clamp(220.0, 360.0),
                            clipBehavior: Clip.antiAlias,
                            decoration: TN.card(),
                            child: IntroPreview(page: index),
                          ),
                          const SizedBox(height: 32),
                          Semantics(
                              header: true,
                              child:
                                  Text(_titles[index], style: TN.headlineLg)),
                          const SizedBox(height: 12),
                          Text(_descriptions[index],
                              style: TN.bodyMd
                                  .copyWith(fontSize: 15, height: 22 / 15)),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      TN.pageMargin, 12, TN.pageMargin, 16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Row(
                            children: List.generate(
                              3,
                              (index) => AnimatedContainer(
                                duration: TN.stateChange,
                                margin: const EdgeInsets.only(right: 6),
                                width: index == _vm.page ? 20 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color: index == _vm.page
                                        ? TN.primary
                                        : TN.outlineVariant),
                              ),
                            ),
                          ),
                        ),
                        if (_vm.error != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(_vm.error!,
                                  style: TN.bodySm.copyWith(color: TN.error))),
                        const SizedBox(height: 24),
                        AuthPrimaryButton(
                          label: _vm.saving
                              ? '저장 중…'
                              : _vm.page == 2
                                  ? '여행 시작하기'
                                  : '다음',
                          onPressed: _vm.saving ? null : _next,
                        ),
                      ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
