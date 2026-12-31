import '../../widgets/onboarding/screen_guide_target.dart';
import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/onboarding/guide_topic.dart';
import '../../navigation/app_page_route.dart';
import '../../navigation/app_tab_shell.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/common/tn_parts.dart';
import 'onboarding_view.dart';

class AppGuideView extends StatelessWidget {
  const AppGuideView({super.key});
  static const icons = [
    Icons.add_location_alt_outlined,
    Icons.link_rounded,
    Icons.group_outlined,
    Icons.event_outlined
  ];

  static IconData featureIcon(FeatureGuide guide) => switch (guide) {
        FeatureGuide.keywords => Icons.tune_rounded,
        FeatureGuide.routeOrder => Icons.route_outlined,
        FeatureGuide.storySave => Icons.bookmark_add_outlined,
        FeatureGuide.collaboration => Icons.manage_accounts_outlined,
        FeatureGuide.temporaryMarker => Icons.wrong_location_outlined,
        FeatureGuide.nearby => Icons.near_me_outlined,
      };

  /// 주제 안내 시트: 아이콘 · 제목 · 한 줄 설명 · 번호 단계 카드 · 바로가기 버튼.
  static void showTopic(BuildContext context, int index) {
    final topic = GuideTopic.topics[index];
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TNLead(icons[index]),
                          const SizedBox(height: 12),
                          Semantics(
                              header: true,
                              child: Text(topic.title, style: TN.headlineMd)),
                          const SizedBox(height: 4),
                          Text(topic.subtitle, style: TN.bodyMd),
                        ]),
                  ),
                  IconButton(
                      tooltip: '닫기',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded)),
                ]),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          decoration: TN.card(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(children: [
                            for (var i = 0; i < topic.steps.length; i++)
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                    border: i == 0
                                        ? null
                                        : const Border(
                                            top: BorderSide(
                                                color: Color(0xFFE8E8E9)))),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _StepNumber(i + 1),
                                      const SizedBox(width: 12),
                                      Expanded(
                                          child: Text(topic.steps[i],
                                              style: TN.bodyLg)),
                                    ]),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                            style: tnPrimaryButton(height: 52).copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                    Size.fromHeight(52))),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              if (AppTabController.routes
                                  .contains(topic.route)) {
                                AppTabController.open(context, topic.route);
                              } else {
                                Navigator.pushNamed(context, topic.route);
                              }
                            },
                            child: Text(topic.action)),
                      ]),
                ),
              ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TN.canvas,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  IconButton(
                      tooltip: '뒤로 가기',
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 20)),
                  Expanded(
                      child: Semantics(
                          header: true,
                          child: const Text('앱 사용 가이드',
                              textAlign: TextAlign.center,
                              style: TN.titleMd))),
                  const SizedBox(width: 48),
                ]),
              ),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('TripNest,\n이렇게 사용해요', style: TN.headlineLg),
                        SizedBox(height: 4),
                        Text('필요한 순간에, 필요한 만큼', style: TN.bodyMd),
                      ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  child: TNCard(children: [
                    for (var i = 0; i < GuideTopic.topics.length; i++)
                      InkWell(
                        onTap: () => showTopic(context, i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(children: [
                            TNLead(icons[i]),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(GuideTopic.topics[i].title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TN.titleMd),
                                  const SizedBox(height: 2),
                                  Text(GuideTopic.topics[i].subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TN.bodySm),
                                ])),
                            const Icon(Icons.chevron_right_rounded,
                                color: TN.outline),
                          ]),
                        ),
                      ),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 28, 20, 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('기능별 화면 안내', style: TN.headlineMd),
                        SizedBox(height: 2),
                        Text('필요한 설명만 다시 확인해 보세요.', style: TN.bodySm),
                      ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: TNCard(children: [
                    for (final guide in FeatureGuide.values)
                      InkWell(
                        onTap: () => ScreenGuide.start(context, only: guide),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Row(children: [
                              Icon(featureIcon(guide), color: TN.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                  child:
                                      Text(guide.title, style: TN.bodyLg)),
                              const Icon(Icons.chevron_right_rounded,
                                  color: TN.outline),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: TNInner(
                    child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('설명이 다시 필요하신가요?', style: TN.labelLg),
                                SizedBox(height: 2),
                                Text('MY에서 언제든 확인할 수 있어요.',
                                    style: TN.bodySm),
                              ]),
                          OutlinedButton(
                              style: tnSecondaryButton(height: 36).copyWith(
                                  shape: const WidgetStatePropertyAll(
                                      StadiumBorder()),
                                  textStyle: const WidgetStatePropertyAll(
                                      TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600))),
                              onPressed: () => Navigator.push(
                                  context,
                                  AppPageRoute(
                                      builder: (introContext) => OnboardingView(
                                          onFinished: () =>
                                              Navigator.pop(introContext)))),
                              child: const Text('첫 실행 소개 다시 보기')),
                        ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// 단계 번호 원(24, primary).
class _StepNumber extends StatelessWidget {
  const _StepNumber(this.number);
  final int number;
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        margin: const EdgeInsets.only(top: 1),
        alignment: Alignment.center,
        decoration:
            const BoxDecoration(color: TN.primary, shape: BoxShape.circle),
        child: Text('$number',
            style: TN.monoMd(color: Colors.white).copyWith(fontSize: 12)),
      );
}
