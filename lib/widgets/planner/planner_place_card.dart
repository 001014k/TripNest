import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../places/address_photo_preview.dart';
import '../places/place_star_rating.dart';

/// AI 답변 안의 추천 장소 카드입니다. 위에 사진, 아래에 이름·주소와 "지도에 추가" 버튼을 둬요.
class PlannerPlaceCard extends StatelessWidget {
  const PlannerPlaceCard({super.key, required this.place, required this.onAdd});
  final Map<String, dynamic> place;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final title = place['title']?.toString() ?? '장소 이름';
    final address = place['address']?.toString() ?? '';
    final rating = (place['rating'] as num?)?.toDouble();
    final category = (place['category'] ?? place['type'])?.toString().trim();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 112,
            child: AddressPhotoPreview(
                address: address, title: title, size: double.infinity),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (category != null && category.isNotEmpty) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: TN.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(999)),
                    child: Text(category, style: TN.labelMd),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TN.titleMd),
                if (rating != null && rating.isFinite) ...[
                  const SizedBox(height: 4),
                  PlaceStarRating(
                    rating: rating,
                    starSize: 14,
                    textStyle: TN.bodySm,
                  ),
                ],
                if (address.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TN.bodySm),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: onAdd,
                  style: FilledButton.styleFrom(
                      backgroundColor: TN.surfaceContainerLow,
disabledBackgroundColor: TN.surfaceContainerLow,
disabledForegroundColor: TN.outline,
                      foregroundColor: TN.primary,
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      shape: const StadiumBorder()),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 18),
                  label: const Text('지도에 추가'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
