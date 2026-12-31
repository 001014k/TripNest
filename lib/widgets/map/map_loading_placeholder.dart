import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_skeleton.dart';

/// 지도가 처음 뜨기 전까지 보여 주는 화면입니다.
class MapLoadingPlaceholder extends StatelessWidget {
  const MapLoadingPlaceholder({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xFFEEF0F1),
        child: Center(
          child: Semantics(
            label: '지도를 준비하고 있어요',
            liveRegion: true,
            excludeSemantics: true,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                    color: TN.surface,
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(TN.hairline)),
                child: const Icon(Icons.map_outlined,
                    size: 28, color: TN.primary),
              ),
              const SizedBox(height: 16),
              const Text('지도를 준비하고 있어요',
                  textAlign: TextAlign.center, style: TN.titleMd),
              const SizedBox(height: 16),
              SizedBox(
                width: 140,
                child: LinearProgressIndicator(
                    // 동작 줄이기 설정에서는 멈춘 막대로 보여 줍니다.
                    value: MediaQuery.disableAnimationsOf(context) ? .45 : null,
                    minHeight: 3,
                    borderRadius: BorderRadius.circular(2),
                    color: TN.primary,
                    backgroundColor: const Color(0xFFE2E2E4)),
              ),
            ]),
          ),
        ),
      );
}

/// 장소 미리보기 시트가 열릴 자리입니다. 미리보기와 같은 배치예요.
class MapPlaceLoadingSheet extends StatelessWidget {
  const MapPlaceLoadingSheet({super.key});
  @override
  Widget build(BuildContext context) => const SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: TNSkeleton(
            label: '장소 정보를 불러오는 중',
            liveRegion: true,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TNBlock(24, widthFactor: .5),
                  SizedBox(height: 8),
                  TNBlock(14, widthFactor: .35),
                  SizedBox(height: 20),
                  TNBlock(168, width: double.infinity, radius: 12),
                  SizedBox(height: 16),
                  TNBlock(14, widthFactor: .7),
                  SizedBox(height: 12),
                  TNBlock(14, widthFactor: .5),
                  SizedBox(height: 24),
                  TNBlock(52, width: double.infinity, radius: 12),
                ]),
          ),
        ),
      );
}
