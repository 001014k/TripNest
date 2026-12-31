import '../onboarding/screen_guide_target.dart';
import '../../services/community/story_saved_places.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../design/tripnest_tokens.dart';
import '../common/tn_parts.dart';
import '../../models/community/community_post_model.dart';
import '../../services/places/geocoding_service.dart';
import '../../services/map/marker_icon_service.dart';
import '../../views/map/mapsample_view.dart';
import '../../navigation/app_page_route.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class StoryPlacePreview extends StatefulWidget {
  const StoryPlacePreview({super.key, required this.post});
  final CommunityPost post;
  @override
  State<StoryPlacePreview> createState() => _StoryPlacePreviewState();
}

class _StoryPlacePreviewState extends State<StoryPlacePreview> {
  LatLng? _point;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final post = widget.post;
    final lat = post.placeLatitude;
    final lng = post.placeLongitude;
    LatLng? point;
    try {
      if (lat != null &&
          lng != null &&
          lat.isFinite &&
          lng.isFinite &&
          lat.abs() <= 90 &&
          lng.abs() <= 180) {
        point = LatLng(lat, lng);
      } else if (post.placeAddress?.trim().isNotEmpty == true) {
        point = await const GeocodingService()
            .findCoordinates(post.placeAddress!)
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {
      // 좌표 조회에 실패해도 주소는 계속 표시합니다.
    }
    if (mounted) {
      setState(() {
        _point = point;
        _loading = false;
      });
    }
  }

  Future<void> _openMap() async {
    if (_point == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('장소 위치를 찾지 못했어요. 잠시 후 다시 눌러 주세요.'));
      setState(() => _loading = true);
      await _resolve();
      return;
    }
    final post = widget.post;
    final icon = await MarkerIconService().createSearchMarker();
    if (!mounted) return;
    await Navigator.of(context).push(AppPageRoute(
      builder: (_) => MapPreviewView(
          initialPlace: Marker(
        markerId: MarkerId('community-place-${post.id}'),
        icon: icon,
        anchor: const Offset(.5, 44 / 48),
        position: _point!,
        infoWindow: InfoWindow(
          title: post.placeTitle ?? post.title,
          snippet: post.placeAddress ?? post.destination ?? '',
        ),
      )),
    ));
    await StorySavedPlaces.refresh();
  }

  @override
  Widget build(BuildContext context) => ScreenGuideTarget(
      guide: FeatureGuide.temporaryMarker,
      showOnArrival: true,
      onTry: _openMap,
      description:
          '이 주소 카드를 누르면 앱의 지도에서 장소를 확인할 수 있어요. 저장하지 않은 장소는 장소 카드를 닫으면 사라지고, 저장한 장소는 그대로 남아요.',
      child: Semantics(
          button: true,
          label: '${widget.post.placeTitle ?? widget.post.title} 지도에서 보기',
          excludeSemantics: true,
          child: Container(
            decoration: TN.card(),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: _loading ? null : _openMap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(children: [
                    TNThumb(
                        icon: _categoryIcon(widget.post.placeCategory),
                        tone: TNTone.warm,
                        size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(widget.post.placeTitle ?? widget.post.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.titleMd),
                          const SizedBox(height: 2),
                          Text(
                              widget.post.placeAddress ??
                                  widget.post.destination ??
                                  '지도에서 장소 확인하기',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.bodySm),
                        ])),
                    const SizedBox(width: 8),
                    _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: TN.primary))
                        : const Text('지도에서 확인',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: TN.primary)),
                  ]),
                ),
              ),
            ),
          )));
}

IconData _categoryIcon(String? category) {
  final c = category ?? '';
  if (c.contains('카페')) return Icons.local_cafe_outlined;
  if (c.contains('맛집') || c.contains('음식') || c.contains('식당')) {
    return Icons.restaurant_outlined;
  }
  if (c.contains('숙소') || c.contains('호텔')) return Icons.hotel_outlined;
  if (c.contains('공원') || c.contains('자연')) return Icons.park_outlined;
  return Icons.location_on_outlined;
}

class StoryActionButton extends StatelessWidget {
  const StoryActionButton(
      {super.key,
      required this.icon,
      required this.label,
      required this.onPressed,
      this.color});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: label,
      enabled: onPressed != null,
      child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xffe9e9ee))),
          child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                  height: 44,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(icon,
                                size: 21,
                                color: onPressed == null
                                    ? Colors.grey
                                    : color ?? Colors.black),
                            const SizedBox(width: 5),
                            Text(label,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: onPressed == null
                                        ? Colors.grey
                                        : Colors.black))
                          ])))))));
}
