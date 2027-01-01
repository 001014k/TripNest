import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';

/// 여행 리스트 화면의 검색창 · 필터 · 리스트 카드가 들어올 자리입니다.
class TravelListsSkeleton extends StatelessWidget {
  const TravelListsSkeleton({super.key});

  static const _card = Padding(
    padding: EdgeInsets.only(bottom: 12),
    child: TNSkeletonCard(
      child: Column(children: [
        Padding(
          padding: EdgeInsets.all(TN.cardPadding),
          child: Row(children: [
            TNBlock(72, width: 72, radius: TN.radiusMd),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TNBlock(18, widthFactor: .7),
                    SizedBox(height: 10),
                    TNBlock(12, widthFactor: .5),
                    SizedBox(height: 14),
                    TNBlock(12, widthFactor: .4),
                  ]),
            ),
          ]),
        ),
        Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
        SizedBox(
          height: 52,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              TNBlock(24, width: 72, radius: 999),
              Spacer(),
              TNBlock(14, width: 56),
            ]),
          ),
        ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => const TNSkeleton(
        label: '여행 리스트를 불러오는 중',
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(TN.pageMargin, 20, TN.pageMargin, 0),
          child: Column(children: [
            TNBlock(48, width: double.infinity, radius: 999),
            SizedBox(height: 12),
            TNBlock(44, width: double.infinity, radius: TN.radiusMd),
            SizedBox(height: 20),
            _card,
            _card,
            _card,
          ]),
        ),
      );
}

/// 리스트 상세의 장소 줄이 들어올 자리입니다.
class ListPlacesSkeleton extends StatelessWidget {
  const ListPlacesSkeleton({super.key});

  static const _row = Padding(
    padding: EdgeInsets.only(bottom: 10),
    child: TNSkeletonCard(
      padding: EdgeInsets.all(8),
      child: Row(children: [
        TNBlock(80, width: 72, radius: 11),
        SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TNBlock(11, widthFactor: .25),
            SizedBox(height: 10),
            TNBlock(16, widthFactor: .6),
            SizedBox(height: 10),
            TNBlock(12, widthFactor: .85),
          ]),
        ),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => const TNSkeleton(
        label: '장소를 불러오는 중',
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TNBlock(18, width: 120),
            SizedBox(height: 22),
            _row,
            _row,
            _row,
            _row,
          ]),
        ),
      );
}
