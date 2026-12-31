import 'dart:async';
import '../../widgets/common/tn_parts.dart';
import '../../widgets/common/visible_load_gate.dart';
import '../../widgets/places/photo_credit.dart';
import '../../widgets/places/place_preview_sheet.dart';
import '../../widgets/shared_links/link_place_sheets.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../viewmodels/map/mapsample_viewmodel.dart';
import '../../viewmodels/shared_links/shared_link_detail_viewmodel.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class SharedLinkDetailView extends StatefulWidget {
  const SharedLinkDetailView({required this.link, super.key});

  final SharedLinkModel link;

  @override
  State<SharedLinkDetailView> createState() => _SharedLinkDetailViewState();
}

class _SharedLinkDetailViewState extends State<SharedLinkDetailView> {
  late final SharedLinkDetailViewModel _viewModel;
  final Set<String> _selected = {};
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _viewModel = SharedLinkDetailViewModel(widget.link);
    _viewModel.load();
    _viewModel.loadPlaces();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _viewModel,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final link = widget.link;
    final placesWithAddress = _viewModel.places
        .where((place) => place.placeAddress?.trim().isNotEmpty ?? false)
        .toList();
    final unknown = _viewModel.places
        .where((place) => place.placeAddress?.trim().isEmpty ?? true)
        .toList();
    final keys = {for (final p in placesWithAddress) _viewModel.placeKey(p)};
    _selected.removeWhere((k) => !keys.contains(k));
    // 처음 목록이 오면 아직 저장하지 않은 장소를 모두 골라 둡니다.
    if (!_initialized &&
        !_viewModel.isLoadingPlaces &&
        !_viewModel.isCheckingSavedMarkers &&
        placesWithAddress.isNotEmpty) {
      _initialized = true;
      _selected.addAll(placesWithAddress
          .where((p) => !_viewModel.isSaved(p))
          .map(_viewModel.placeKey));
    }
    final toSave = placesWithAddress
        .where((p) =>
            _selected.contains(_viewModel.placeKey(p)) && !_viewModel.isSaved(p))
        .toList();
    final busy = _viewModel.isAdding || _viewModel.isCheckingSavedMarkers;

    return Scaffold(
      backgroundColor: TN.canvas,
      bottomNavigationBar: placesWithAddress.isEmpty
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                  color: TN.canvas,
                  border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(children: [
                    OutlinedButton(
                        style: tnSecondaryButton(height: 52),
                        onPressed: busy || toSave.isEmpty
                            ? null
                            : () => _saveToList(toSave),
                        child: const Text('리스트에 저장')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                          style: tnPrimaryButton(height: 52),
                          onPressed: busy || toSave.isEmpty
                              ? null
                              : () => _saveAll(toSave),
                          child: _viewModel.isAdding
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : Text(toSave.isEmpty
                                  ? '장소를 골라 주세요'
                                  : '내 지도에 ${toSave.length}개 저장')),
                    ),
                  ]),
                ),
              ),
            ),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 56,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    IconButton(
                        tooltip: '뒤로 가기',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            size: 20)),
                    Expanded(
                        child: Semantics(
                            header: true,
                            child: const Text('링크 상세',
                                textAlign: TextAlign.center,
                                style: TN.titleMd))),
                    IconButton(
                        tooltip: '원본 링크 보기',
                        onPressed: _openOriginalPost,
                        icon: const Icon(Icons.open_in_new_rounded)),
                  ]),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _OriginalPreviewCard(
                  preview: _viewModel.preview,
                  link: link,
                  onTap: _openOriginalPost,
                ),
              ),
            ),
            SliverToBoxAdapter(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                                _viewModel.isLoadingPlaces
                                    ? '추출된 장소'
                                    : '추출된 장소 ${placesWithAddress.isEmpty ? 0 : placesWithAddress.length + unknown.length}',
                                style: TN.headlineMd),
                          ),
                          const SizedBox(height: 4),
                          Text(
                              _viewModel.isLoadingPlaces
                                  ? '링크에서 장소를 확인하고 있어요.'
                                  : '장소를 누르면 어떤 곳인지 볼 수 있어요.',
                              style: TN.bodyMd),
                        ]))),
            if (!_viewModel.isLoadingPlaces &&
                (_viewModel.placeLoadFailed ||
                    _viewModel.savedMarkerLookupFailed) &&
                placesWithAddress.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                sliver: SliverToBoxAdapter(
                  child: TNInner(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              _viewModel.placeLoadFailed
                                  ? '일부 장소 정보를 불러오지 못했어요.'
                                  : '저장 여부를 확인하지 못했어요.',
                              style: TN.bodyMd)),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: TN.primary),
                        onPressed: _viewModel.placeLoadFailed
                            ? _viewModel.loadPlaces
                            : _viewModel.refreshSavedMarkers,
                        child: const Text('다시 시도'),
                      ),
                    ]),
                  ),
                ),
              ),
            if (_viewModel.isLoadingPlaces)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                      child: CircularProgressIndicator(color: TN.primary)),
                ),
              )
            else if (placesWithAddress.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverToBoxAdapter(
                  child: _MissingPlaceCard(
                    loadFailed: _viewModel.placeLoadFailed,
                    onRetry: _viewModel.loadPlaces,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverToBoxAdapter(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TNCard(dividerIndent: 0, children: [
                          for (final place in placesWithAddress)
                            VisibleLoadGate(
                              key: ValueKey(_viewModel.placeKey(place)),
                              onVisible: () => _viewModel.requestRating(place),
                              onHidden: () =>
                                  _viewModel.cancelQueuedPreview(place),
                              builder: (context, visible) => _ExtractedPlaceRow(
                                vm: _viewModel,
                                place: place,
                                visible: visible,
                                selected: _selected
                                    .contains(_viewModel.placeKey(place)),
                                onOpen: () => _preview(place),
                                onChanged: busy
                                    ? null
                                    : (value) => _setSelected(place, value),
                              ),
                            ),
                          for (final place in unknown) _UnknownRow(place),
                        ]),
                        const SizedBox(height: 8),
                        const PlaceInfoSource(),
                      ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 고른 장소를 한 번에 저장합니다. 저장하지 못한 장소는 선택한 채로 둡니다.
  Future<void> _saveAll(List<SharedLinkModel> places,
      {String? listId, String? listName}) async {
    if (_viewModel.isAdding || places.isEmpty) return;
    final map = context.read<MapSampleViewModel>();
    final lists = context.read<ListViewModel>();
    _viewModel.setAdding(true);
    final int saved;
    try {
      saved = await _viewModel.savePlaces(
          places,
          (
                  {required title,
                  required address,
                  required position,
                  required keyword}) =>
              map.addMarker(
                  title: title,
                  snippet: '',
                  position: position,
                  keyword: keyword,
                  address: address,
                  listId: listId,
                  onTapCallback: (_) {}));
    } finally {
      _viewModel.setAdding(false);
    }
    if (listId != null && saved > 0) unawaited(lists.loadLists());
    if (!mounted) return;
    final failed = places.length - saved;
    final target = listName == null ? '내 지도' : "'$listName'";
    ScaffoldMessenger.of(context).showSnackBar(appSnackBar(saved == 0
        ? '장소를 저장하지 못했어요. 다시 시도해 주세요.'
        : failed == 0
            ? '장소 $saved곳을 $target에 저장했어요.'
            : '장소 $saved곳을 저장했어요. $failed곳은 저장하지 못했으니 다시 시도해 주세요.'));
  }

  Future<void> _saveToList(List<SharedLinkModel> places) async {
    final list =
        await showLinkListPicker(context, vm: _viewModel, places: places);
    if (list == null || !mounted) return;
    await _saveAll(places, listId: list.id, listName: list.name);
  }

  void _setSelected(SharedLinkModel place, bool value) => setState(() {
        final key = _viewModel.placeKey(place);
        if (value) {
          _selected.add(key);
        } else {
          _selected.remove(key);
        }
      });

  Future<void> _preview(SharedLinkModel place) async {
    final choice = await showLinkPlacePreview(context,
        vm: _viewModel,
        place: place,
        selected: _selected.contains(_viewModel.placeKey(place)));
    if (choice != null && mounted) _setSelected(place, choice);
  }

  Future<void> _openOriginalPost() async {
    final uri = Uri.tryParse(widget.link.url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _OriginalPreviewCard extends StatelessWidget {
  const _OriginalPreviewCard(
      {required this.preview, required this.link, required this.onTap});
  final LinkPreviewData? preview;
  final SharedLinkModel link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final instagram = link.platform == 'Instagram';
    final icon = instagram
        ? Icons.photo_camera_outlined
        : link.platform == 'Threads'
            ? Icons.alternate_email_rounded
            : Icons.article_outlined;
    final host = Uri.tryParse(link.url)?.host.replaceFirst('www.', '') ?? '';
    final placeholder = ColoredBox(
        color: instagram ? const Color(0xFFEFE4D6) : TN.secondaryContainer,
        child: Center(
            child: Icon(icon,
                size: 32,
                color: instagram
                    ? const Color(0xFF634119)
                    : TN.primaryContainer)));
    return Container(
      decoration: TN.card(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 160,
              child: preview?.image == null
                  ? placeholder
                  : Image.network(preview!.image!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => placeholder),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(icon, size: 14, color: TN.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                            [_platformName(link.platform), if (host.isNotEmpty) host]
                                .join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.labelMd),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(preview?.title ?? link.placeTitle ?? '원본 링크 보기',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TN.headlineSm),
                    const SizedBox(height: 4),
                    Text('${tnMonthDay(link.createdAt)}에 공유한 링크',
                        style: TN.bodySm),
                  ]),
            ),
          ]),
        ),
      ),
    );
  }
}

String _platformName(String platform) => switch (platform) {
      'Naver' => '네이버 블로그',
      'Daum' => '티스토리·다음',
      'Blogger' => '블로그',
      'unknown' => '링크',
      _ => platform,
    };

/// 네모 체크 상자(22).
class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.on});
  final bool on;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: TN.stateChange,
        width: 22,
        height: 22,
        decoration: BoxDecoration(
            color: on ? TN.primary : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                color: on ? TN.primary : TN.outline, width: 1.5)),
        child: on
            ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
            : null,
      );
}

/// 사진 · 이름 · 종류와 별점 · 주소. 줄을 누르면 미리보기, 오른쪽 체크박스는 선택입니다.
class _ExtractedPlaceRow extends StatelessWidget {
  const _ExtractedPlaceRow({
    required this.vm,
    required this.place,
    required this.visible,
    required this.selected,
    required this.onOpen,
    required this.onChanged,
  });

  final SharedLinkDetailViewModel vm;
  final SharedLinkModel place;
  final bool visible, selected;
  final VoidCallback onOpen;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final title = linkPlaceTitle(place);
    final saved = vm.isSaved(place);
    return PhotoCreditScope(
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            hint: '장소 미리보기',
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(children: [
                  LinkPlaceThumb(vm: vm, place: place, visible: visible),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.titleMd),
                          const SizedBox(height: 2),
                          // 종류와 별점이 없는 장소도 한 줄 높이를 지킵니다.
                          ConstrainedBox(
                            constraints: BoxConstraints(
                                minHeight: MediaQuery.textScalerOf(context)
                                        .scale(12) *
                                    17 /
                                    12),
                            child: LinkPlaceInfo(vm: vm, place: place),
                          ),
                          const SizedBox(height: 2),
                          Text(place.placeAddress ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.bodySm),
                          // 사진이 늦게 떠도 아래 줄이 밀리지 않게 출처 자리를 비워 둡니다.
                          const PhotoCredit(),
                        ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
        if (saved)
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: TNTag('저장됨', icon: Icons.bookmark_rounded, primary: true),
          )
        else if (vm.isCheckingSavedMarkers)
          const SizedBox(
              width: 48,
              height: 48,
              child: Padding(
                padding: EdgeInsets.all(15),
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: TN.primary),
              ))
        else
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Semantics(
              checked: selected,
              enabled: onChanged != null,
              label: '$title 선택',
              child: InkResponse(
                radius: 24,
                onTap: onChanged == null ? null : () => onChanged!(!selected),
                child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(child: _CheckBox(on: selected))),
              ),
            ),
          ),
      ]),
    );
  }
}

/// 주소를 찾지 못해 저장할 수 없는 장소입니다.
class _UnknownRow extends StatelessWidget {
  const _UnknownRow(this.place);
  final SharedLinkModel place;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          const TNThumb(
              icon: Icons.help_outline_rounded,
              tone: TNTone.neutral,
              size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(linkPlaceTitle(place),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TN.titleMd.copyWith(color: TN.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  const Text('주소 위치를 찾지 못했어요.', style: TN.bodySm),
                ]),
          ),
        ]),
      );
}

class _MissingPlaceCard extends StatelessWidget {
  const _MissingPlaceCard({required this.loadFailed, required this.onRetry});

  final bool loadFailed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => TNEmptyCard(
        icon: loadFailed ? Icons.error_outline_rounded : Icons.help_outline_rounded,
        title: loadFailed ? '장소 정보를 불러오지 못했어요' : '주소가 확인된 장소가 없어요',
        message: loadFailed
            ? '잠시 후 다시 시도해 주세요.'
            : '지도 대신 장소 후기가 담긴 글의 링크를 공유해 보세요.',
        children: [
          if (loadFailed)
            FilledButton(
                style: tnPrimaryButton(),
                onPressed: onRetry,
                child: const Text('다시 시도')),
        ],
      );
}
