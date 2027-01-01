import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';
import 'home_list_cards.dart' show homeListCardWidth, homeListCoverHeight;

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

/// 최근 저장한 장소(작은 사진과 두 줄 글자)가 들어올 자리입니다.
class HomePlaceSkeletons extends StatelessWidget {
  const HomePlaceSkeletons({super.key, this.loading = true});

  /// 불러오기에 실패해 자리만 지킬 때는 false입니다.
  final bool loading;

  static const _tile = SizedBox(
    width: 104,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TNBlock(104, width: 104, radius: TN.radiusMd),
      SizedBox(height: 11),
      TNBlock(14, widthFactor: .8),
      SizedBox(height: 6),
      TNBlock(12, widthFactor: .6),
    ]),
  );

  @override
  Widget build(BuildContext context) => TNSkeleton(
        label: loading ? '저장한 장소를 불러오는 중' : '저장한 장소를 표시할 수 없어요',
        animate: loading,
        child: const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: NeverScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: TN.pageMargin),
          child: Row(children: [
            _tile,
            SizedBox(width: 12),
            _tile,
            SizedBox(width: 12),
            _tile,
            SizedBox(width: 12),
            _tile,
          ]),
        ),
      );
}

/// 공유한 링크 두 줄이 들어올 자리입니다.
class HomeLinkSkeletons extends StatelessWidget {
  const HomeLinkSkeletons({super.key, this.loading = true});
  final bool loading;

  static const _row = Padding(
    padding: EdgeInsets.all(12),
    child: Row(children: [
      TNBlock(52, width: 52, radius: TN.radiusMd),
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
        label: loading ? '공유한 링크를 불러오는 중' : '공유한 링크를 표시할 수 없어요',
        animate: loading,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: TN.pageMargin),
          child: TNSkeletonCard(child: Column(children: [_row, _row])),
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

/// 여행 리스트 카드가 들어올 자리입니다.
class HomeListSkeleton extends StatelessWidget {
  const HomeListSkeleton({super.key, this.loading = true});
  final bool loading;

  static const _card = SizedBox(
    width: homeListCardWidth,
    child: TNSkeletonCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNBlock(homeListCoverHeight, width: double.infinity, radius: 0),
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
