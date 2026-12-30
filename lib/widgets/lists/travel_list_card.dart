import 'package:fluttertrip/widgets/places/photo_credit.dart';
import '../onboarding/screen_guide_target.dart';
import 'package:flutter/material.dart';
import '../../models/lists/list_model.dart';
import '../../design/tripnest_tokens.dart';
import '../places/address_photo_preview.dart';

/// 내 여행 리스트 카드(Clean Minimal)
///
/// 위: 72px 썸네일 · 이름 · 장소 수 · 함께하는 사람
/// 아래(헤어라인으로 구분): 내 리스트/공유 리스트 태그 · 바로 보기 · 관리
class TravelListCard extends StatelessWidget {
  final ListModel list;
  final VoidCallback onTap;
  final VoidCallback onOpen;
  const TravelListCard(
      {super.key,
      required this.list,
      required this.onTap,
      required this.onOpen});

  String get _subtitle {
    final keywords = list.keywords.take(2).join('·');
    return keywords.isEmpty
        ? '저장한 장소 ${list.markerCount}개'
        : '저장한 장소 ${list.markerCount}개 · $keywords';
  }

  @override
  Widget build(BuildContext context) {
    final people = list.collaboratorCount + 1;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(TN.cardPadding),
                child: PhotoCreditScope(
                    child: Row(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(TN.radiusMd),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: ColoredBox(
                        color: TN.secondaryContainer,
                        child: AddressPhotoPreview(
                            address: '',
                            title: list.coverTitle ?? '',
                            keyword: list.keywords.isEmpty
                                ? null
                                : list.keywords.first,
                            size: 72),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(list.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.headlineSm),
                        const SizedBox(height: 4),
                        Text(_subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.bodySm),
                        const PhotoCredit(),
                        const SizedBox(height: 8),
                        Row(children: [
                          if (people > 1) ...[
                            _AvatarStack(count: people),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                                people > 1 ? '$people명이 함께 편집 중' : '나만 보는 리스트',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TN.labelMd),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ])),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              child: Row(children: [
                // 좁은 화면에서 글자를 키우면 태그가 먼저 줄어듭니다.
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Tag(
                        label: list.isOwner ? '내 리스트' : '공유 리스트',
                        highlighted: list.isOwner),
                  ),
                ),
                const SizedBox(width: 4),
                TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    foregroundColor: TN.primary,
                    minimumSize: const Size(48, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  child: Text('바로 보기', semanticsLabel: '${list.name} 바로 보기'),
                ),
                ScreenGuideTarget(
                  guide: list.isOwner ? FeatureGuide.collaboration : null,
                  priority: 2,
                  onTry: onTap,
                  description:
                      '리스트를 열고 상단의 친구 초대를 눌러 보세요. 게스트는 읽기 전용이며 편집자는 장소 추가·삭제가 가능해요.',
                  child: IconButton(
                    tooltip: '리스트 관리',
                    onPressed: onTap,
                    icon: const Icon(Icons.more_horiz_rounded,
                        size: 22, color: TN.onSurfaceVariant),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.highlighted = false});
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
            color: highlighted ? TN.secondaryContainer : TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(999)),
        child: Center(
          widthFactor: 1,
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TN.labelMd.copyWith(
                  color:
                      highlighted ? TN.primaryContainer : TN.onSurfaceVariant)),
        ),
      );
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.count});
  final int count;

  static const _colors = [
    (TN.secondaryContainer, TN.primaryContainer),
    (Color(0xFFEFE4D6), Color(0xFF634119)),
    (Color(0xFFE8E8E9), TN.onSurfaceVariant),
  ];

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(1, 3);
    return ExcludeSemantics(
      child: SizedBox(
        width: 24 + (shown - 1) * 16,
        height: 24,
        child: Stack(children: [
          for (var i = 0; i < shown; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                    color: _colors[i].$1,
                    shape: BoxShape.circle,
                    border: Border.all(color: TN.surface, width: 2)),
                child:
                    Icon(Icons.person_rounded, size: 14, color: _colors[i].$2),
              ),
            ),
        ]),
      ),
    );
  }
}
