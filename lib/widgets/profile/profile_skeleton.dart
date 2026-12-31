import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';

/// MY 화면의 머리말, 프로필 카드, 메뉴 묶음과 같은 모양으로 로딩 자리를 보여 줍니다.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  static const _menuRow = Padding(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(children: [
      TNBlock(40, width: 40, radius: TN.radiusMd),
      SizedBox(width: 12),
      Expanded(child: TNBlock(14, widthFactor: .4)),
    ]),
  );

  static const _menu =
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    SizedBox(height: TN.sectionGap),
    TNBlock(14, width: 60),
    SizedBox(height: 8),
    TNSkeletonCard(child: Column(children: [_menuRow, _menuRow, _menuRow])),
  ]);

  @override
  Widget build(BuildContext context) => SafeArea(
        child: TNSkeleton(
          label: '내 프로필을 불러오는 중',
          liveRegion: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 0, TN.pageMargin, TN.sectionGap),
            children: const [
              SizedBox(
                height: 60,
                child: Row(children: [
                  TNBlock(30, width: 64),
                  Spacer(),
                  SizedBox(
                      width: 48,
                      child: Icon(Icons.notifications_none_rounded,
                          color: TN.outlineVariant)),
                ]),
              ),
              SizedBox(height: 12),
              TNSkeletonCard(
                padding: EdgeInsets.all(TN.cardPadding),
                child: Column(children: [
                  Row(children: [
                    TNBlock.circle(64),
                    SizedBox(width: 16),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          TNBlock(22, widthFactor: .6),
                          SizedBox(height: 8),
                          TNBlock(14, widthFactor: .45),
                          SizedBox(height: 8),
                          TNBlock(24, width: 120, radius: 999),
                        ])),
                  ]),
                  SizedBox(height: 16),
                  TNBlock(64,
                      width: double.infinity,
                      radius: TN.radiusMd,
                      color: TN.surfaceContainerLow),
                ]),
              ),
              _menu,
              _menu,
            ],
          ),
        ),
      );
}
