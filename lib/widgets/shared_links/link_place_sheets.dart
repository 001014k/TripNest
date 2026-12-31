import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../design/tripnest_tokens.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../navigation/app_page_route.dart';
import '../../services/map/marker_icon_service.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../viewmodels/markers/markercreationscreen_viewmodel.dart';
import '../../viewmodels/shared_links/shared_link_detail_viewmodel.dart';
import '../../views/map/mapsample_view.dart';
import '../../views/markers/markerdetail_view.dart';
import '../common/app_overlays.dart';
import '../common/tn_parts.dart';
import '../places/lazy_place_photo.dart';
import '../places/place_keyword_icon.dart';
import '../places/place_preview_sheet.dart';
import '../places/static_map_preview.dart';

String linkPlaceTitle(SharedLinkModel place) {
  final title = place.placeTitle?.trim() ?? '';
  return title.isEmpty ? '이름을 확인할 수 없는 장소' : title;
}

/// 종류 · 별점 (리뷰 수). 아직 조회 중이면 자리만 비워 둡니다.
class LinkPlaceInfo extends StatelessWidget {
  const LinkPlaceInfo({super.key, required this.vm, required this.place});
  final SharedLinkDetailViewModel vm;
  final SharedLinkModel place;

  @override
  Widget build(BuildContext context) {
    final rating = vm.ratingFor(place);
    return PlaceInfoLine(
        typeLabel: vm.typeLabelFor(place),
        rating: rating?.score,
        reviewCount: rating?.count,
        loading: !vm.isInfoDone(place));
  }
}

/// 장소 미리보기 시트를 엽니다. 선택하면 true, 선택을 풀면 false, 그냥 닫으면 null입니다.
Future<bool?> showLinkPlacePreview(BuildContext context,
        {required SharedLinkDetailViewModel vm,
        required SharedLinkModel place,
        required bool selected}) =>
    showAppSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (_) =>
            _PlacePreview(vm: vm, place: place, selected: selected));

class _PlacePreview extends StatefulWidget {
  const _PlacePreview(
      {required this.vm, required this.place, required this.selected});
  final SharedLinkDetailViewModel vm;
  final SharedLinkModel place;
  final bool selected;
  @override
  State<_PlacePreview> createState() => _PlacePreviewState();
}

class _PlacePreviewState extends State<_PlacePreview> {
  LatLng? _position;
  bool _locating = true, _opening = false;
  String? _hours;

  @override
  void initState() {
    super.initState();
    widget.vm.requestRating(widget.place);
    _locate();
    _loadHours();
  }

  Future<void> _locate() async {
    LatLng? position;
    try {
      position = await widget.vm.resolvePosition(widget.place);
    } catch (_) {
      // 위치를 찾지 못해도 다른 정보는 계속 보여 줍니다.
    }
    if (mounted) {
      setState(() {
        _position = position;
        _locating = false;
      });
    }
  }

  Future<void> _loadHours() async {
    final hours = await widget.vm.loadTodayHours(widget.place);
    if (mounted) setState(() => _hours = hours);
  }

  Future<void> _openMap() async {
    final position = _position;
    if (position == null) return;
    final icon = await MarkerIconService().createSearchMarker();
    if (!mounted) return;
    await Navigator.of(context).push(AppPageRoute(
      builder: (_) => MapPreviewView(
          initialPlace: Marker(
        markerId: MarkerId('shared-link-${widget.vm.placeKey(widget.place)}'),
        icon: icon,
        anchor: const Offset(.5, 44 / 48),
        position: position,
        infoWindow: InfoWindow(
            title: linkPlaceTitle(widget.place),
            snippet: widget.place.placeAddress ?? ''),
      )),
    ));
    // 지도에서 저장하고 돌아왔을 수 있으므로 저장 여부를 다시 확인합니다.
    if (mounted) await widget.vm.refreshSavedMarkers();
  }

  /// 이미 저장한 장소의 상세 화면을 엽니다.
  Future<void> _openDetail() async {
    if (_opening) return;
    setState(() => _opening = true);
    Map<String, dynamic>? marker;
    try {
      marker = await widget.vm.findSavedMarker(widget.place);
    } catch (error) {
      debugPrint('저장한 장소 조회 실패: $error');
    }
    if (!mounted) return;
    setState(() => _opening = false);
    final lat = (marker?['lat'] as num?)?.toDouble();
    final lng = (marker?['lng'] as num?)?.toDouble();
    if (marker == null || lat == null || lng == null) {
      await showDialog<void>(
          context: context,
          builder: (_) => const TNInfoDialog(
              icon: Icons.error_outline_rounded,
              destructive: true,
              title: '장소를 열지 못했어요',
              message: '저장한 장소를 찾지 못했어요. 잠시 후 다시 시도해 주세요.'));
      return;
    }
    final id = marker['id'].toString();
    await Navigator.of(context).push(AppPageRoute(
      builder: (_) => MarkerDetailView(
          marker: Marker(
              markerId: MarkerId(id),
              position: LatLng(lat, lng),
              infoWindow: InfoWindow(title: linkPlaceTitle(widget.place))),
          keyword: widget.vm.keywordFor(widget.place) ?? '기타'),
    ));
    // 상세 화면에서 삭제했을 수 있으므로 저장 여부를 다시 확인합니다.
    if (mounted) await widget.vm.refreshSavedMarkers();
  }

  Widget _map() => _position != null
      ? StaticMapPreview(
          position: _position!,
          pinIcon: Icons.location_on_rounded,
          onTap: _openMap)
      : Container(
          height: 120,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: TN.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TN.radiusLg)),
          child: _locating
              ? const CircularProgressIndicator(color: TN.primary)
              : const Text('지도 위치를 찾지 못했어요.', style: TN.bodyMd),
        );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.vm,
        builder: (context, _) {
          final saved = widget.vm.isSaved(widget.place);
          return PlacePreviewLayout(
            title: linkPlaceTitle(widget.place),
            tags: [
              if (saved)
                const TNTag('내가 저장한 장소',
                    icon: Icons.bookmark_rounded, primary: true)
              else if (widget.vm.isCheckingSavedMarkers)
                const TNTag('저장 여부 확인 중',
                    icon: Icons.hourglass_empty_rounded)
              else if (!widget.vm.savedMarkerLookupFailed)
                const TNTag('아직 저장하지 않았어요',
                    icon: Icons.bookmark_border_rounded),
            ],
            info: LinkPlaceInfo(vm: widget.vm, place: widget.place),
            photos: widget.vm.photosFor(widget.place),
            photoIcon: placeKeywordIcon(widget.vm.keywordFor(widget.place)),
            address: widget.place.placeAddress ?? '',
            hours: _hours,
            map: _map(),
            footer: AppDialogActions(
              cancel: OutlinedButton(
                  style: tnSecondaryButton(height: 52),
                  onPressed: _position == null ? null : _openMap,
                  child: const Text('지도에서 보기')),
              confirm: FilledButton(
                  style: tnPrimaryButton(height: 52),
                  onPressed: _opening
                      ? null
                      : saved
                          ? _openDetail
                          : () => Navigator.pop(context, !widget.selected),
                  child: Text(saved
                      ? '장소 상세 보기'
                      : widget.selected
                          ? '선택 해제'
                          : '이 장소 선택')),
            ),
          );
        },
      );
}

/// 고른 장소를 담을 리스트를 고르는 시트를 엽니다. 닫으면 null입니다.
Future<({String id, String name})?> showLinkListPicker(BuildContext context,
        {required SharedLinkDetailViewModel vm,
        required List<SharedLinkModel> places}) =>
    showAppSheet<({String id, String name})>(
        context: context,
        showDragHandle: true,
        builder: (_) => _ListPicker(vm: vm, places: places));

class _ListPicker extends StatefulWidget {
  const _ListPicker({required this.vm, required this.places});
  final SharedLinkDetailViewModel vm;
  final List<SharedLinkModel> places;
  @override
  State<_ListPicker> createState() => _ListPickerState();
}

class _ListPickerState extends State<_ListPicker> {
  final _source = MarkerCreationScreenViewModel();
  String? _listId;
  bool _loading = true, _failed = false, _creating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    var failed = false;
    try {
      await _source.fetchUserLists();
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = failed;
      if (!_source.lists.any((list) => list['id'] == _listId)) {
        _listId = _source.lists.firstOrNull?['id']?.toString();
      }
    });
  }

  Future<void> _create() async {
    final lists = context.read<ListViewModel>();
    final name = await showDialog<String>(
        context: context,
        builder: (_) => const AppTextInputDialog(
            title: '새 리스트 만들기',
            subtitle: '새로운 여행 계획을 시작해 보세요.',
            label: '리스트 이름',
            hint: '리스트 이름을 입력해 주세요',
            submitLabel: '만들기',
            icon: Icons.create_new_folder_outlined));
    if (!mounted || name == null || name.trim().isEmpty) return;
    setState(() => _creating = true);
    try {
      final id = await _source.createList(name.trim());
      if (!mounted) return;
      _listId = id;
      await _load();
      await lists.loadLists();
    } catch (_) {
      if (mounted) {
        // 시트에 가려지지 않도록 다이얼로그로 알려 줍니다.
        await showDialog<void>(
            context: context,
            builder: (_) => const TNInfoDialog(
                icon: Icons.error_outline_rounded,
                destructive: true,
                title: '리스트를 만들지 못했어요',
                message: '잠시 후 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _submit() {
    final list =
        _source.lists.where((item) => item['id'] == _listId).firstOrNull;
    if (list == null) return;
    Navigator.pop(context, (
      id: list['id'].toString(),
      name: list['name']?.toString() ?? '여행 리스트'
    ));
  }

  Widget _summary() {
    final places = widget.places;
    return TNInner(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(children: [
        TNThumb(
            icon: placeKeywordIcon(widget.vm.keywordFor(places.first)),
            size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('선택한 장소 ${places.length}개', style: TN.labelLg),
            const SizedBox(height: 2),
            Text(places.map(linkPlaceTitle).join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TN.bodySm),
          ]),
        ),
      ]),
    );
  }

  Widget _row(Map<String, dynamic> list, int index, bool shared) {
    final on = list['id'] == _listId;
    final count = (list['list_bookmarks'] as List?)?.length ?? 0;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: InkWell(
          onTap: () => setState(() => _listId = list['id'].toString()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              TNThumb(
                  icon: Icons.bookmark_outline_rounded,
                  tone: const [
                    TNTone.primary,
                    TNTone.warm,
                    TNTone.neutral
                  ][index % 3],
                  size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(list['name']?.toString() ?? '여행 리스트',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text('$count개 장소${shared ? ' · 함께 쓰는 리스트' : ''}',
                          style: TN.bodySm),
                    ]),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: TN.stateChange,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: on ? TN.primary : TN.outline,
                        width: on ? 6.5 : 1.5)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sharedIds = {
      for (final list in context.watch<ListViewModel>().lists)
        if (list.collaboratorCount > 0) list.id
    };
    final lists = _source.lists;
    return PlaceSheetFrame(
      title: '저장할 리스트 선택',
      below: const Text('고른 장소를 어떤 리스트에 저장할까요?', style: TN.bodyMd),
      footer: SizedBox(
        width: double.infinity,
        child: FilledButton(
            style: tnPrimaryButton(height: 52),
            onPressed: _loading || _creating || _listId == null ? null : _submit,
            child: Text('${widget.places.length}개 장소 저장')),
      ),
      children: [
        _summary(),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(color: TN.primary)),
          )
        else if (_failed)
          TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: TN.primary),
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('리스트 다시 불러오기'))
        else if (lists.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('아직 만든 리스트가 없어요. 새 리스트를 만들어 보세요.',
                textAlign: TextAlign.center, style: TN.bodyMd),
          )
        else
          TNCard(dividerIndent: 0, children: [
            for (var i = 0; i < lists.length; i++)
              _row(lists[i], i, sharedIds.contains(lists[i]['id'])),
          ]),
        const SizedBox(height: 12),
        CustomPaint(
          painter: const _DashedBorder(),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(TN.radiusLg),
              onTap: _creating ? null : _create,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  const TNLead(Icons.create_new_folder_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(_creating ? '리스트 만드는 중…' : '새 리스트에 저장하기',
                          style: TN.titleMd.copyWith(color: TN.primary))),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5), const Radius.circular(TN.radiusLg)));
    final paint = Paint()
      ..color = TN.outlineVariant
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}

/// 목록 줄 왼쪽의 56 크기 장소 사진입니다. 출처는 같은 줄의 PhotoCredit에 적어요.
class LinkPlaceThumb extends StatelessWidget {
  const LinkPlaceThumb(
      {super.key,
      required this.vm,
      required this.place,
      required this.visible});
  final SharedLinkDetailViewModel vm;
  final SharedLinkModel place;
  final bool visible;
  @override
  Widget build(BuildContext context) {
    final photo = vm.photoFor(place);
    final placeholder = TNThumb(
        icon: placeKeywordIcon(vm.keywordFor(place)), size: 56, radius: 0);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        child: SizedBox(
          width: 56,
          height: 56,
          child: photo == null
              ? placeholder
              : LazyPlacePhoto(
                  reference: photo.reference,
                  photo: photo,
                  active: visible,
                  placeholder: placeholder),
        ),
      ),
    );
  }
}
