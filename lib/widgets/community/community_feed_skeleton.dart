import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';

/// 인기 카드의 사진 높이입니다.
const communityPopularPhotoHeight = 150.0;

/// 인기 카드 하나의 높이(사진 + 제목 · 위치 · 반응 줄)입니다. 글자 크기에 맞춰 늘어나요.
double communityPopularExtent(BuildContext context) =>
    communityPopularPhotoHeight +
    40 +
    MediaQuery.textScalerOf(context).scale(58);

/// 선택한 피드를 불러오는 동안 목록 및 격자 배치와 같은 임시 화면을 표시합니다.
class CommunityFeedSkeleton extends StatelessWidget {
  const CommunityFeedSkeleton({super.key, required this.tab});
  final int tab;

  /// 최근·내 주변: 작성자 줄 · 사진 · 제목과 본문.
  static const _feedCard = TNSkeletonCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          TNBlock.circle(36),
          SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                TNBlock(14, widthFactor: .4),
                SizedBox(height: 6),
                TNBlock(12, widthFactor: .25),
              ])),
        ]),
      ),
      TNBlock(180, radius: 0),
      Padding(
        padding: EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TNBlock(18, widthFactor: .7),
          SizedBox(height: 8),
          TNBlock(12, width: double.infinity),
          SizedBox(height: 8),
          TNBlock(12, widthFactor: .8),
        ]),
      ),
    ]),
  );

  /// 인기: 사진이 큰 격자 카드.
  static const _gridCard = TNSkeletonCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: TNBlock(double.infinity, radius: 0)),
      Padding(
        padding: EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TNBlock(16, widthFactor: .8),
          SizedBox(height: 8),
          TNBlock(12, widthFactor: .5),
        ]),
      ),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final popular = tab == 1;
    final columns = MediaQuery.sizeOf(context).width < 360 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? 1
        : 2;
    return TNSkeleton(
      label: '${['최근', '인기', '내 주변'][tab]} 여행 이야기 불러오는 중',
      liveRegion: true,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 16, TN.pageMargin, 24),
            sliver: popular
                ? SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: communityPopularExtent(context),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    delegate: SliverChildBuilderDelegate((_, __) => _gridCard,
                        childCount: 4),
                  )
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: _feedCard,
                      ),
                      childCount: 3,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
