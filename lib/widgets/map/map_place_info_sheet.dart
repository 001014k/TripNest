import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../services/map/marker_icon_service.dart';
import 'package:flutter/material.dart';
import '../../design/app_design.dart';
import '../common/app_overlays.dart';

/// Explains map markers and controls across two pages.
class MapPlaceInfoSheet extends StatefulWidget {
  const MapPlaceInfoSheet({super.key});

  @override
  State<MapPlaceInfoSheet> createState() => _MapPlaceInfoSheetState();
}

class _MapPlaceInfoSheetState extends State<MapPlaceInfoSheet> {
  int _page = 0;
  double _slideDirection = 1;
  double _swipeDistance = 0;

  void _goTo(int page) {
    if (page < 0 || page > 1 || page == _page) return;
    setState(() {
      _slideDirection = page > _page ? 1 : -1;
      _page = page;
    });
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onHorizontalDragStart: (_) => _swipeDistance = 0,
        onHorizontalDragUpdate: (details) => _swipeDistance += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (_swipeDistance < -48 || velocity < -350) {
            _goTo(_page + 1);
          } else if (_swipeDistance > 48 || velocity > 350) {
            _goTo(_page - 1);
          }
        },
        child: AppSheet(
          contentKey: ValueKey(_page),
          slideDirection: _slideDirection,
          title: _page == 0 ? '지도에 보이는 장소는 무엇인가요?' : '지도 버튼은 이렇게 사용해요',
          subtitle: _page == 0 ? '1 / 2 · 장소 표시 안내' : '2 / 2 · 버튼 사용 안내',
          singleLineTitle: true,
          expand: true,
          footer: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(
                    tooltip: '이전 페이지',
                    onPressed: _page == 0 ? null : () => _goTo(0),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.chevron_left_rounded, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                      label: '전체 2페이지 중 ${_page + 1}페이지',
                      liveRegion: true,
                      child: ExcludeSemantics(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                        for (var index = 0; index < 2; index++)
                          Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: index == _page
                                      ? AppDesign.primary
                                      : const Color(0xFFD6D6D9))),
                      ]))),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: '다음 페이지',
                    onPressed: _page == 1 ? null : () => _goTo(1),
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.chevron_right_rounded, size: 28),
                  ),
                ]),
              ]),
          children: _page == 1
              ? const [
                  _ButtonExplanation(
                      icon: Icons.search,
                      title: '장소 검색',
                      description: '장소 이름이나 주소를 입력하고 검색 버튼 또는 키보드의 검색을 눌러 보세요.'),
                  _ButtonExplanation(
                      icon: Icons.edit_location_alt_outlined,
                      title: '장소 관리',
                      description: '내가 저장한 장소를 확인하고 이름을 수정하거나 삭제할 수 있어요.'),
                  _ButtonExplanation(
                      icon: Icons.tune_rounded,
                      title: '장소 필터',
                      description:
                          '카페·맛집 등 원하는 키워드를 선택해 표시할 장소를 좁혀보세요. 상단의 전체 버튼으로 키워드 선택을 해제할 수 있어요.'),
                  _ButtonExplanation(
                      icon: Icons.smart_toy_outlined,
                      title: 'AI 여행 플래너',
                      description: '여행 플래너를 열어 원하는 여행에 대해 이야기하고 추천을 받아보세요.'),
                  _ButtonExplanation(
                      icon: Icons.format_list_bulleted_rounded,
                      title: '여행 리스트',
                      description:
                          '리스트를 선택해 담긴 장소를 지도에서 확인해요. 방문 순서를 바꿔 번호 마커로 볼 수도 있어요. 자동차 길찾기를 시작하는 기능은 아니에요.'),
                  _ButtonExplanation(
                      icon: Icons.my_location_rounded,
                      title: '현재 위치',
                      description:
                          '지도 중심을 확인된 내 위치로 이동해요. 위치 정보가 없으면 먼저 위치 서비스와 앱 권한을 확인해 주세요.'),
                ]
              : [
                  const _PlaceExplanation(
                    marker: _LegendMarker.saved,
                    title: '내가 저장한 장소',
                    description:
                        '작은 북마크 배지는 내가 저장한 장소라는 뜻이에요. 마커 바탕이 흰색이어도 저장된 장소일 수 있어요.',
                  ),
                  const _PlaceExplanation(
                    marker: _LegendMarker.search,
                    title: '검색하거나 선택한 장소',
                    description:
                        '가운데 검은 점이 있는 흰색 핀이에요. 음식점의 키워드 아이콘과 구분해 보세요. 저장 여부는 장소 카드에서 확인하세요.',
                  ),
                  const _PlaceExplanation(
                    marker: _LegendMarker.shared,
                    title: '함께 보는 리스트의 장소',
                    description:
                        '사람 배지는 공유 장소를 뜻해요. 내가 저장한 공유 장소에는 북마크 배지도 함께 표시돼요.',
                  ),
                  const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      child: Text(
                          '저장·공유 배지 예시는 카페 마커 기준이에요. 다른 키워드의 마커에도 같은 배지가 붙어요.',
                          style: AppDesign.bodySmall)),
                ],
        ),
      );
}

class _PlaceExplanation extends StatelessWidget {
  const _PlaceExplanation(
      {required this.marker, required this.title, required this.description});
  final _LegendMarker marker;
  final String title, description;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Column(children: [
            _MarkerPreview(marker: marker),
            if (marker == _LegendMarker.shared)
              const _MarkerPreview(marker: _LegendMarker.savedShared),
          ]),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: AppDesign.bodyMedium
                        .copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(description,
                    style: AppDesign.bodyMedium
                        .copyWith(color: AppDesign.secondaryText)),
              ])),
        ]),
      );
}

enum _LegendMarker { saved, search, shared, savedShared }

/// Uses the same PNG renderer as GoogleMap, rather than approximating its pins.
class _MarkerPreview extends StatefulWidget {
  const _MarkerPreview({required this.marker});
  final _LegendMarker marker;
  @override
  State<_MarkerPreview> createState() => _MarkerPreviewState();
}

class _MarkerPreviewState extends State<_MarkerPreview> {
  static final _service = MarkerIconService();
  late final Future<BitmapDescriptor> _preview =
      widget.marker == _LegendMarker.search
          ? _service.createSearchMarker()
          : _service.createCustomMarkerImage('cafe', 48, 52,
              saved: widget.marker == _LegendMarker.saved ||
                  widget.marker == _LegendMarker.savedShared,
              shared: widget.marker == _LegendMarker.shared ||
                  widget.marker == _LegendMarker.savedShared);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 56,
        height: 60,
        child: FutureBuilder<BitmapDescriptor>(
            future: _preview,
            builder: (_, snapshot) {
              final bitmap = snapshot.data;
              if (bitmap is BytesMapBitmap) {
                return Center(
                    child: Image.memory(bitmap.byteData,
                        width: bitmap.width,
                        height: bitmap.height,
                        excludeFromSemantics: true));
              }
              return const SizedBox.shrink();
            }),
      );
}

class _ButtonExplanation extends StatelessWidget {
  const _ButtonExplanation(
      {required this.icon, required this.title, required this.description});
  final IconData icon;
  final String title, description;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE5E5E7))),
              child: Icon(icon, size: 27, color: const Color(0xFF202020))),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: AppDesign.bodyMedium
                        .copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(description,
                    style: AppDesign.bodyMedium
                        .copyWith(color: AppDesign.secondaryText)),
              ])),
        ]),
      );
}
