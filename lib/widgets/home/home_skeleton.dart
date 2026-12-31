import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';

/// 홈의 작은 카드(사진 또는 한 줄 정보)가 들어올 자리입니다.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key, this.photo = false, this.height = 108});
  final bool photo;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: TNSkeleton(
          child: photo
              ? const TNSkeletonCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: TNBlock(double.infinity, radius: 0)),
                        Padding(
                          padding: EdgeInsets.all(TN.cardPadding),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                TNBlock(14, widthFactor: .7),
                                SizedBox(height: 6),
                                TNBlock(12, widthFactor: .4),
                              ]),
                        ),
                      ]))
              : const TNSkeletonCard(
                  padding: EdgeInsets.symmetric(horizontal: TN.cardPadding),
                  child: Row(children: [
                    TNBlock.circle(56),
                    SizedBox(width: 16),
                    Expanded(
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          TNBlock(24, width: 70),
                          SizedBox(height: 8),
                          TNBlock(14, widthFactor: .6),
                        ])),
                  ])),
        ),
      );
}

/// 옆으로 넘기는 사진 카드가 들어올 자리입니다.
class HomePhotoSkeletons extends StatelessWidget {
  const HomePhotoSkeletons({super.key, this.width = 230, this.height = 220});
  final double width, height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => SizedBox(
              width: width, child: HomeSkeleton(photo: true, height: height)),
        ),
      );
}

/// 오늘 일정 카드가 들어올 자리입니다. 시간 · 점 · 제목과 설명 세 줄이에요.
class HomeScheduleSkeleton extends StatelessWidget {
  const HomeScheduleSkeleton({super.key, this.loading = true});

  /// 불러오기에 실패해 자리만 지킬 때는 false입니다.
  final bool loading;

  static const _head = Padding(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 10),
    child: TNBlock(16, width: 128),
  );

  static const _row = Padding(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(children: [
      TNBlock(16, width: 44),
      SizedBox(width: 12),
      TNBlock.circle(10),
      SizedBox(width: 12),
      Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNBlock(14, widthFactor: .7),
        SizedBox(height: 6),
        TNBlock(12, widthFactor: .4),
      ])),
    ]),
  );

  @override
  Widget build(BuildContext context) => TNSkeleton(
        label: loading ? '일정을 불러오는 중' : '일정을 표시할 수 없어요',
        animate: loading,
        child: const TNSkeletonCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_head, _row, _row, _row])),
      );
}

/// 여행 리스트 카드(너비 232)가 들어올 자리입니다.
class HomeListSkeleton extends StatelessWidget {
  const HomeListSkeleton({super.key, this.loading = true});
  final bool loading;

  static const _card = SizedBox(
    width: 232,
    child: TNSkeletonCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNBlock(112, width: double.infinity, radius: 0),
        Padding(
          padding: EdgeInsets.all(TN.cardPadding),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TNBlock(18, widthFactor: .7),
            SizedBox(height: 12),
            TNBlock(14, widthFactor: .5),
          ]),
        ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => TNSkeleton(
        label: loading ? '여행 리스트를 불러오는 중' : '여행 리스트를 표시할 수 없어요',
        animate: loading,
        child: const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: NeverScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: TN.pageMargin),
          child: Row(children: [_card, SizedBox(width: 12), _card]),
        ),
      );
}
