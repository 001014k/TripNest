import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../services/places/place_reference.dart';
import '../common/tn_parts.dart';
import '../onboarding/screen_guide_target.dart';
import '../places/place_keyword_icon.dart';
import '../places/place_preview_sheet.dart';

/// 지도에서 검색 결과나 임시 핀을 눌렀을 때의 장소 미리보기입니다.
/// 링크 상세의 미리보기와 같은 디자인이고, 이미 지도 위라 작은 지도만 뺐어요.
class SelectedLocationSheet extends StatelessWidget {
  const SelectedLocationSheet(
      {super.key,
      required this.marker,
      required this.onAdd,
      this.metadata,
      this.actionLabel,
      this.isTemporary = false,
      this.isSaved,
      this.checkingSaved = false,
      this.currentLocation,
      this.fetch});
  final Marker marker;
  final bool isTemporary;

  /// 저장한 장소면 true, 아니면 false, 아직 모르면 null입니다.
  final bool? isSaved;

  /// 저장 여부를 조회하는 중입니다.
  final bool checkingSaved;
  final String? actionLabel;
  final VoidCallback onAdd;
  final Map<String, dynamic>? metadata;
  final LatLng? currentLocation;

  /// 테스트에서 네트워크 대신 쓸 조회 함수입니다.
  final PlacePreviewFetch? fetch;

  String? get _distance {
    final origin = currentLocation;
    if (origin == null) return null;
    final meters = Geolocator.distanceBetween(origin.latitude, origin.longitude,
        marker.position.latitude, marker.position.longitude);
    return meters < 1000
        ? '${meters.round()}m'
        : '${(meters / 1000).toStringAsFixed(1)}km';
  }

  @override
  Widget build(BuildContext context) {
    final title = marker.infoWindow.title?.trim() ?? '';
    final address = marker.infoWindow.snippet?.trim() ?? '';
    // 검색 결과면 장소 ID를 이미 알고 있어 다시 검색하지 않습니다.
    final id = metadata?['id']?.toString() ?? '';
    // 검색 응답에 들어 있던 별점·종류는 조회가 끝나기 전에 먼저 보여 줍니다.
    final known = PlacePreviewData.fromPlace(metadata);
    return PlacePreviewLoader(
      query: id.isNotEmpty ? PlaceReference.place(id) : '$title $address',
      fetch: fetch,
      builder: (context, data) {
        final type = data.typeLabel ?? known.typeLabel;
        return PlacePreviewLayout(
          title: title.isEmpty ? '선택한 장소' : title,
          tags: [
            if (isSaved == true)
              const TNTag('내가 저장한 장소',
                  icon: Icons.bookmark_rounded, primary: true)
            else if (checkingSaved)
              const TNTag('저장 여부 확인 중', icon: Icons.hourglass_empty_rounded)
            else if (isSaved == false || isTemporary)
              const TNTag('아직 저장하지 않았어요',
                  icon: Icons.bookmark_border_rounded),
          ],
          info: PlaceInfoLine(
              typeLabel: type,
              rating: data.rating ?? known.rating,
              reviewCount: data.reviewCount ?? known.reviewCount,
              distance: _distance,
              loading: data.loading),
          photos: data.photos,
          photoIcon: placeKeywordIcon(type),
          address: address.isEmpty ? '주소 정보 없음' : address,
          hours: data.hours,
          footer: SizedBox(
            width: double.infinity,
            child: ScreenGuideTarget(
              guide: isTemporary ? FeatureGuide.temporaryMarker : null,
              showOnArrival: isTemporary,
              child: FilledButton(
                  style: tnPrimaryButton(height: 52).copyWith(
                      minimumSize:
                          const WidgetStatePropertyAll(Size.fromHeight(52))),
                  onPressed: onAdd,
                  child: Text(actionLabel ?? '이 장소로 추가하기')),
            ),
          ),
        );
      },
    );
  }
}
