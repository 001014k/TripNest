import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../services/places/address_photo_preview_service.dart';
import '../places/address_photo_preview.dart';
import '../places/displayed_place_photos.dart';
import '../places/place_star_rating.dart';

/// AI 답변 안의 추천 장소 카드입니다.
/// 사진을 주소까지 채우고 그 위에 이름·별점·주소를 겹쳐 보여 줘요.
/// 사진이 없으면 위에 사진 자리, 아래에 밝은 바탕의 글자를 둡니다.
class PlannerPlaceCard extends StatefulWidget {
  const PlannerPlaceCard(
      {super.key, required this.place, required this.onAdd, this.photoService});
  final Map<String, dynamic> place;
  final VoidCallback onAdd;

  /// 테스트에서 네트워크 대신 쓸 사진 서비스입니다.
  final AddressPhotoPreviewService? photoService;

  @override
  State<PlannerPlaceCard> createState() => _PlannerPlaceCardState();
}

class _PlannerPlaceCardState extends State<PlannerPlaceCard> {
  /// 글자와 겹치지 않는 사진 윗부분과, 글자 쪽으로 어두워지는 부분의 높이입니다.
  static const _clear = 120.0, _fade = 40.0;

  /// 사진이 실제로 화면에 떴는지입니다. 그전에는 글자를 겹치지 않습니다.
  bool _photoShown = false;

  String get _title => widget.place['title']?.toString() ?? '장소 이름';
  String get _address => widget.place['address']?.toString() ?? '';

  @override
  void didUpdateWidget(PlannerPlaceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place['title'] != widget.place['title'] ||
        oldWidget.place['address'] != widget.place['address']) {
      _photoShown = false;
    }
  }

  /// 사진을 받지 못했을 때도 불리므로, 정말 떠 있는지 확인합니다.
  void _onPhotoReady() {
    final shown = DisplayedPlacePhotos.shared
            .find(DisplayedPlacePhotos.placeKey(_title, _address)) !=
        null;
    if (shown != _photoShown) setState(() => _photoShown = shown);
  }

  Widget _info() {
    final rating = (widget.place['rating'] as num?)?.toDouble();
    final category =
        (widget.place['category'] ?? widget.place['type'])?.toString().trim();
    final text = _photoShown ? Colors.white : null;
    return Container(
      padding: EdgeInsets.fromLTRB(14, _photoShown ? 0 : 12, 14, 12),
      decoration: BoxDecoration(
          gradient: _photoShown
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x99000000), Color(0xB3000000)])
              : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (category != null && category.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(category, style: TN.labelMd),
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(_title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TN.titleMd.copyWith(color: text)),
          if (rating != null && rating.isFinite) ...[
            const SizedBox(height: 4),
            PlaceStarRating(
              rating: rating,
              starSize: 14,
              onDark: _photoShown,
              textStyle: TN.bodySm.copyWith(color: text),
            ),
          ],
          if (_address.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(_address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TN.bodySm.copyWith(color: text)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(children: [
            // 사진이 뜨면 주소까지 늘립니다. 위젯은 그대로라 다시 요청하지 않아요.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: _photoShown ? 0 : null,
              height: _photoShown ? null : _clear + _fade,
              child: AddressPhotoPreview(
                  address: _address,
                  title: _title,
                  size: double.infinity,
                  service: widget.photoService,
                  onReady: _onPhotoReady),
            ),
            // 사진의 출처와 다시 불러오기 버튼을 누를 수 있게 손가락은 통과시킵니다.
            IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: _clear),
                  Container(
                    height: _fade,
                    decoration: BoxDecoration(
                        gradient: _photoShown
                            ? const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00000000), Color(0x99000000)])
                            : null),
                  ),
                  _info(),
                ],
              ),
            ),
          ]),
          Padding(
            padding: EdgeInsets.fromLTRB(14, _photoShown ? 10 : 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FilledButton.icon(
                  onPressed: widget.onAdd,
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
