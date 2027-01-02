import '../../services/location/location_access.dart';
import '../../widgets/location/ensure_location.dart';
import '../../widgets/common/tn_skeleton.dart';
import '../../models/places/place_photo.dart';
import '../../widgets/places/lazy_place_photo.dart';
import '../../widgets/places/displayed_place_photos.dart';
import '../../widgets/markers/marker_delete_dialog.dart';
import '../../widgets/markers/place_memo_sheet.dart';
import '../../widgets/places/place_keyword_icon.dart';
import '../../widgets/places/static_map_preview.dart';
import '../../widgets/common/app_photo_hero.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import 'package:flutter/material.dart';
import '../../widgets/places/google_maps_text.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../design/app_design.dart';
import '../../design/tripnest_tokens.dart';
import '../../services/places/place_hours.dart';
import '../../viewmodels/markers/markerdetail_viewmodel.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../map/mapsample_view.dart';
import '../lists/marker_info_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

// ─────────────────────────────────────────
// 메인 뷰
// ─────────────────────────────────────────
class MarkerDetailView extends StatefulWidget {
  final Marker marker;
  final String keyword;
  final Object? photoHeroTag;

  /// 앞 화면에서 이미 받은 장소 정보와 사진입니다. 있으면 다시 요청하지 않습니다.
  final PlaceDetailHandoff? handoff;
  final MarkerDetailViewModel Function(Marker)? viewModelFactory;

  const MarkerDetailView({
    required this.marker,
    required this.keyword,
    this.viewModelFactory,
    this.photoHeroTag,
    this.handoff,
    super.key,
  });

  @override
  State<MarkerDetailView> createState() => _MarkerDetailViewState();
}

class _MarkerDetailViewState extends State<MarkerDetailView> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _pageController.addListener(() {
      final p = _pageController.page?.round() ?? 0;
      if (p != _currentPage) setState(() => _currentPage = p);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ── 길찾기 바텀시트 ──────────────────────
  void _showNavigationSheet(BuildContext ctx, MarkerDetailViewModel vm) {
    showAppSheet<void>(
      context: ctx,
      builder: (_) => _NavigationSheet(vm: vm, host: context),
    );
  }

  // ── 빌드 ────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final vm = widget.viewModelFactory?.call(widget.marker) ??
            MarkerDetailViewModel(widget.marker,
                details: widget.handoff?.details);
        vm.fetchUserMarkerDetail(widget.marker.markerId.value);
        return vm;
      },
      child: Consumer<MarkerDetailViewModel>(
        builder: (ctx, vm, _) {
          final keyword = vm.keyword ?? widget.keyword;
          final topInset = MediaQuery.paddingOf(ctx).top;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: TN.canvas,
              body: CustomScrollView(
                slivers: [
                  // ── 히어로 사진 + 떠 있는 뒤로 가기 / 더보기 ──
                  SliverToBoxAdapter(
                    child: Stack(children: [
                      AppPhotoHero(
                          tag: widget.photoHeroTag,
                          child: _ReferencePlaceHero(
                              vm: vm,
                              shown: widget.handoff?.photos ?? const {},
                              height: 300 + topInset,
                              controller: _pageController,
                              currentPage: _currentPage)),
                      Positioned(
                          left: 14,
                          top: topInset + 12,
                          child: _FloatingIconButton(
                              tooltip: '뒤로 가기',
                              icon: Icons.arrow_back_ios_new_rounded,
                              onPressed: () => Navigator.pop(ctx))),
                      Positioned(
                          right: 14,
                          top: topInset + 12,
                          child: _FloatingIconButton(
                              tooltip: '더보기',
                              icon: Icons.more_horiz_rounded,
                              onPressed: () => _showMoreMenu(ctx, vm))),
                    ]),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(TN.pageMargin, 20,
                        TN.pageMargin, 32 + MediaQuery.paddingOf(ctx).bottom),
                    sliver: SliverList.list(children: [
                      // ── 제목 · 카테고리 · 평점 ──
                      Row(children: [
                        _Pill(text: keyword, highlighted: true),
                        if (vm.distance != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                              child: Text('현재 위치에서 ${vm.distance}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TN.bodySm)),
                        ],
                      ]),
                      const SizedBox(height: 8),
                      Semantics(
                          header: true,
                          child: Text(vm.title, style: TN.headlineLg)),
                      if (vm.rating != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                            spacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 18, color: TN.starGold),
                              Text(vm.rating!.toStringAsFixed(1),
                                  style: TN.labelLg),
                              if (vm.reviewCount != null)
                                Text('(리뷰 ${vm.reviewCount}개)',
                                    style: TN.bodySm),
                              const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: GoogleMapsText()),
                            ]),
                      ] else if (vm.isLoadingPlaceDetails) ...[
                        // 별점이 뜰 때 아래 버튼이 밀리지 않게 한 줄을 비워 둡니다.
                        const SizedBox(height: 8),
                        const SizedBox(
                            height: 20,
                            child: TNSkeleton(
                                label: '별점을 불러오는 중',
                                child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: TNBlock(14, width: 168)))),
                      ],
                      const SizedBox(height: 20),
                      // ── 길찾기 · 공유 · 저장됨 ──
                      Row(children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: () => _showNavigationSheet(ctx, vm),
                              style: FilledButton.styleFrom(
                                  backgroundColor: TN.primary,
                                  foregroundColor: TN.onPrimary,
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(TN.radiusMd)),
                                  textStyle: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600)),
                              icon: const Icon(Icons.directions_rounded,
                                  size: 22),
                              label: const Text('길찾기'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 52,
                          height: 48,
                          child: Builder(
                            builder: (buttonContext) => OutlinedButton(
                              onPressed: () => _sharePlace(buttonContext, vm),
                              style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  foregroundColor: TN.onSurface,
                                  backgroundColor: TN.surface,
                                  side: TN.hairline,
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(TN.radiusMd))),
                              child: const Icon(Icons.ios_share_rounded,
                                  size: 22, semanticLabel: '공유'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _showSavedLists(ctx, vm),
                            style: FilledButton.styleFrom(
                                backgroundColor: TN.surfaceContainerLow,
                                foregroundColor: TN.primary,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(TN.radiusMd)),
                                textStyle: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                            icon: const Icon(Icons.bookmark_rounded, size: 20),
                            label: const Text('저장됨'),
                          ),
                        ),
                      ]),
                      const SizedBox(height: TN.sectionGap),
                      // ── 설명과 태그 ──
                      // 고칠 수 없는 장소에 내용이 없으면 섹션을 숨깁니다.
                      if (vm.canEditMemo ||
                          vm.memo != null ||
                          vm.tags.isNotEmpty) ...[
                        _MemoSection(
                            memo: vm.memo,
                            tags: vm.tags,
                            onEdit: vm.canEditMemo
                                ? () => _editMemo(ctx, vm)
                                : null),
                        const SizedBox(height: TN.sectionGap),
                      ],
                      if (vm.placeDetailsError != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(children: [
                            Expanded(
                                child: Text(vm.placeDetailsError!,
                                    style: TN.bodySm)),
                            TextButton(
                                onPressed: vm.isLoadingPlaceDetails
                                    ? null
                                    : vm.retryPlaceDetails,
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.primary),
                                child: const Text('다시 시도')),
                          ]),
                        ),
                      // ── 영업시간 · 주소 · 전화 ──
                      _InfoCard(
                          vm: vm,
                          onHours: () => _showFullBusinessHours(ctx, vm)),
                      const SizedBox(height: TN.sectionGap),
                      // ── 저장된 리스트 ──
                      const _SectionTitle('저장된 리스트'),
                      const SizedBox(height: 2),
                      const Text('이 장소를 담아둔 여행 리스트예요.', style: TN.bodyMd),
                      const SizedBox(height: 12),
                      if (vm.savedLists.isEmpty)
                        const Text('아직 리스트에 추가하지 않은 장소예요.', style: TN.bodySm)
                      else
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final list in vm.savedLists)
                            ActionChip(
                              avatar: const Icon(Icons.folder_outlined,
                                  size: 18, color: TN.primary),
                              label: Text(list['name'] ?? '리스트'),
                              labelStyle: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: TN.onSurfaceVariant),
                              backgroundColor: TN.surface,
                              side: TN.hairline,
                              shape: const StadiumBorder(),
                              onPressed: () => _openList(ctx, list),
                            ),
                        ]),
                      const SizedBox(height: TN.sectionGap),
                      // ── 위치 ──
                      _SectionTitle('위치',
                          trailing: TextButton(
                            onPressed: () => _openMap(ctx, vm),
                            style: TextButton.styleFrom(
                                foregroundColor: TN.onSurfaceVariant,
                                minimumSize: const Size(48, 36),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4)),
                            child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('지도에서 보기',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500)),
                                  Icon(Icons.chevron_right_rounded, size: 16),
                                ]),
                          )),
                      const SizedBox(height: 12),
                      StaticMapPreview(
                          position: vm.marker.position,
                          pinIcon: _categoryIcon(vm.keyword),
                          onTap: () => _openMap(ctx, vm)),
                      if (vm.rating != null || vm.reviewCount != null) ...[
                        const SizedBox(height: TN.sectionGap),
                        // ── 방문자 리뷰 ──
                        _SectionTitle('방문자 리뷰',
                            trailing: vm.reviewCount == null
                                ? null
                                : Text('리뷰 ${vm.reviewCount}개',
                                    style: TN.labelMd)),
                        const SizedBox(height: 12),
                        _ReviewCard(
                            vm: vm,
                            onOpen: () =>
                                _runExternalAction(ctx, vm.openGoogleReview)),
                      ],
                      const SizedBox(height: TN.sectionGap),
                      // ── 장소 삭제 ──
                      SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: () => _deletePlace(ctx, vm),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: TN.error,
                              backgroundColor: TN.surface,
                              side: TN.hairline,
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TN.radiusMd)),
                              textStyle: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('장소 삭제'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('장소와 사진·메모를 함께 삭제해요.',
                          textAlign: TextAlign.center, style: TN.bodySm),
                    ]),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openList(BuildContext context, Map<String, String> list) {
    final id = list['id'];
    if (id == null) return;
    Navigator.push(
        context,
        AppPageRoute(
            builder: (_) =>
                MarkerInfoPage(listId: id, listName: list['name'])));
  }

  void _openMap(BuildContext context, MarkerDetailViewModel vm) =>
      Navigator.of(context).push(AppPageRoute(
          builder: (_) => MapPreviewView(initialMarkerId: vm.marker.markerId)));

  void _showFullBusinessHours(BuildContext context, MarkerDetailViewModel vm) {
    if (vm.businessHours == null || vm.businessHours == '영업시간 정보 없음') {
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('영업시간 정보가 없어요'),
      );
      return;
    }
    showAppSheet<void>(
      context: context,
      builder: (_) => _FullBusinessHoursSheet(vm: vm),
    );
  }

  void _showSavedLists(BuildContext context, MarkerDetailViewModel vm) {
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: '저장된 리스트',
              subtitle: '이 장소를 담아둔 여행 리스트예요.',
              children: [
                if (vm.savedLists.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('아직 리스트에 추가하지 않은 장소예요.',
                          style: AppDesign.bodyMedium)),
                for (final list in vm.savedLists)
                  AppSheetOption(
                      title: list['name']!,
                      icon: Icons.format_list_bulleted,
                      onTap: () {
                        Navigator.pop(sheet);
                        Navigator.push(
                            context,
                            AppPageRoute(
                                builder: (_) => MarkerInfoPage(
                                    listId: list['id']!,
                                    listName: list['name'])));
                      }),
              ],
            ));
  }

  // ── 설명·태그 수정 ──────────────────────
  bool _openingMemo = false;
  Future<void> _editMemo(BuildContext ctx, MarkerDetailViewModel vm) async {
    if (_openingMemo) return;
    _openingMemo = true;
    try {
      final current = await vm.loadEditableMemo();
      if (!ctx.mounted) return;
      final saved = await showAppSheet<bool>(
          context: ctx,
          builder: (_) => PlaceMemoSheet(
              placeTitle: vm.title,
              memo: current.memo,
              tags: current.tags,
              onSave: vm.saveMemo));
      if (saved == true && ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(appSnackBar('설명과 태그를 저장했어요.'));
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(appSnackBar('장소 정보를 불러오지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      _openingMemo = false;
    }
  }

  // ── 더보기 메뉴 ─────────────────────────
  void _showMoreMenu(BuildContext ctx, MarkerDetailViewModel vm) {
    showAppSheet<void>(
      context: ctx,
      builder: (sheet) => _MoreMenuSheet(
        onDelete: () {
          Navigator.pop(sheet);
          _deletePlace(ctx, vm);
        },
      ),
    );
  }

  Future<void> _deletePlace(BuildContext ctx, MarkerDetailViewModel vm) async {
    final ok = await _confirmDelete(ctx, vm);
    if (ok != true || !ctx.mounted) return;
    try {
      await vm.deleteMarker();
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(appSnackBar('장소를 삭제했어요.'));
      Navigator.pushNamedAndRemoveUntil(ctx, '/map', (route) => false);
    } catch (e) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(appSnackBar('장소를 삭제하지 못했어요. 다시 시도해 주세요.'));
      }
    }
  }

  Future<bool?> _confirmDelete(BuildContext ctx, MarkerDetailViewModel vm) =>
      showDialog<bool>(
        context: ctx,
        builder: (_) => MarkerDeleteDialog(
          title: vm.title,
          address: vm.address ?? '',
          imageUrl: vm.imageUrls.isEmpty ? null : vm.imageUrls.first,
          tags: [
            if ((vm.keyword ?? widget.keyword).trim().isNotEmpty)
              vm.keyword ?? widget.keyword,
            ...vm.tags
          ],
        ),
      );

  Future<void> _sharePlace(
      BuildContext context, MarkerDetailViewModel vm) async {
    final position = vm.marker.position;
    final title = vm.title;
    final address = vm.address?.trim();
    final mapUrl = Uri.https(
      'www.google.com',
      '/maps/search/',
      {
        'api': '1',
        'query': '${position.latitude},${position.longitude}',
      },
    );
    final message = [
      '$title 공유',
      if (address != null && address.isNotEmpty) address,
      mapUrl.toString(),
    ].join('\n');
    final box = context.findRenderObject() as RenderBox?;

    await SharePlus.instance.share(
      ShareParams(
        text: message,
        title: title,
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }
}

// ─────────────────────────────────────────
// 히어로 사진
// ─────────────────────────────────────────
class _ReferencePlaceHero extends StatefulWidget {
  final MarkerDetailViewModel vm;
  final double height;
  final PageController controller;
  final int currentPage;
  final Map<String, ShownPlacePhoto> shown;
  const _ReferencePlaceHero(
      {required this.vm,
      required this.shown,
      required this.height,
      required this.controller,
      required this.currentPage});
  @override
  State<_ReferencePlaceHero> createState() => _ReferencePlaceHeroState();
}

class _ReferencePlaceHeroState extends State<_ReferencePlaceHero> {
  late Future<List<PlacePhoto>> _photos;
  String _key = '';
  ShownPlacePhoto? _shown;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(covariant _ReferencePlaceHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  void _load() {
    final key =
        '${widget.vm.title}|${widget.vm.address}|${widget.vm.photoRevision}';
    if (_key == key) return;
    _key = key;
    // 바로 앞 화면에 떠 있는 같은 장소의 사진을 첫 장으로 이어서 씁니다.
    _shown = DisplayedPlacePhotos.shared.find(
        DisplayedPlacePhotos.placeKey(widget.vm.title, widget.vm.address));
    _photos = widget.vm.fetchPhotos(widget.vm.address ?? '', widget.vm.title);
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
        color: TN.secondaryContainer,
        child: Center(
            child: Icon(_categoryIcon(widget.vm.keyword),
                size: 48, color: TN.primaryContainer)));
    return SizedBox(
        height: widget.height,
        child: FutureBuilder<List<PlacePhoto>>(
            future: _photos,
            builder: (context, snapshot) {
              final photos = snapshot.data ?? [];
              return Stack(fit: StackFit.expand, children: [
                if (snapshot.connectionState != ConnectionState.done)
                  const ColoredBox(
                      color: TN.surfaceContainerLow,
                      child: TNSkeleton(
                          label: '장소 사진을 불러오는 중',
                          child: TNBlock(double.infinity, radius: 0)))
                else if (snapshot.hasError ||
                    widget.vm.placeDetailsError != null)
                  ColoredBox(
                      color: TN.surfaceContainerLow,
                      child: Center(
                          child: TextButton.icon(
                              onPressed: widget.vm.retryPlaceDetails,
                              style: TextButton.styleFrom(
                                  foregroundColor: TN.primary),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('사진 다시 불러오기'))))
                else if (photos.isEmpty)
                  Semantics(label: '등록된 장소 사진이 없어요.', child: placeholder)
                else
                  PageView.builder(
                      controller: widget.controller,
                      itemCount: photos.length,
                      itemBuilder: (_, index) => LazyPlacePhoto(
                          reference: photos[index].reference,
                          photo: photos[index],
                          // 앞 화면에서 본 사진은 그대로 쓰고, 나머지는 넘겼을 때만 요청합니다.
                          shown: widget.shown[photos[index].reference] ??
                              (index == 0 ? _shown : null),
                          keyword: widget.vm.keyword,
                          labelBottom: 14,
                          active: index == widget.currentPage,
                          placeholder: placeholder)),
                if (photos.length > 1)
                  Positioned(
                      right: 16,
                      bottom: 16,
                      child: Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: TN.onSurface.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(999)),
                          child: Text(
                              '${widget.currentPage + 1} / ${photos.length}',
                              semanticsLabel:
                                  '사진 ${photos.length}장 중 ${widget.currentPage + 1}번째',
                              style: TN
                                  .monoMd(color: Colors.white)
                                  .copyWith(fontSize: 12)))),
              ]);
            }));
  }
}

/// 사진 위에 뜨는 44px 흰 원형 버튼입니다.
class _FloatingIconButton extends StatelessWidget {
  const _FloatingIconButton(
      {required this.tooltip, required this.icon, required this.onPressed});
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: TN.surface,
          foregroundColor: TN.onSurface,
          fixedSize: const Size(44, 44),
          shadowColor: Colors.black26,
          elevation: 1,
        ),
        icon: Icon(icon, size: 20),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.highlighted = false});
  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
            color: highlighted ? TN.secondaryContainer : TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(999)),
        // 폭은 글자 길이에 맞추고 세로로만 가운데에 둡니다.
        child: Center(
          widthFactor: 1,
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TN.labelMd.copyWith(
                  color:
                      highlighted ? TN.primaryContainer : TN.onSurfaceVariant)),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 32,
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true, child: Text(title, style: TN.headlineMd))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// 사용자가 남긴 설명과 태그를 한곳에 모아 보여 줍니다.
class _MemoSection extends StatelessWidget {
  const _MemoSection({required this.memo, required this.tags, this.onEdit});
  final String? memo;
  final List<String> tags;

  /// 내 장소가 아니면 없습니다.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final empty = memo == null && tags.isEmpty;
    final editable = onEdit != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _SectionTitle('설명과 태그',
          trailing: editable
              ? TextButton(
                  onPressed: onEdit,
                  style: TextButton.styleFrom(
                      foregroundColor: TN.primary,
                      minimumSize: const Size(48, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  child: Text(empty ? '추가' : '수정', semanticsLabel: '설명과 태그 수정'))
              : null),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(TN.cardPadding),
        decoration: TN.card(),
        child: empty
            ? const Text('설명과 태그를 남겨보세요', style: TN.bodyMd)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (memo != null || editable) ...[
                  const Text('설명', style: TN.labelMd),
                  const SizedBox(height: 4),
                  memo == null
                      ? const Text('설명을 추가해 보세요', style: TN.bodyMd)
                      : Text(memo!, style: TN.bodyLg),
                ],
                if ((memo != null || editable) && (tags.isNotEmpty || editable))
                  const SizedBox(height: 16),
                if (tags.isNotEmpty || editable) ...[
                  const Text('태그', style: TN.labelMd),
                  const SizedBox(height: 6),
                  tags.isEmpty
                      ? const Text('태그를 추가해 보세요', style: TN.bodyMd)
                      : Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final tag in tags) _Pill(text: tag),
                        ]),
                ],
              ]),
      ),
    ]);
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.vm, required this.onHours});
  final MarkerDetailViewModel vm;
  final VoidCallback onHours;

  @override
  Widget build(BuildContext context) {
    final hasHours =
        vm.businessHours != null && vm.businessHours != '영업시간 정보 없음';
    final todayHours = hasHours ? vm.businessHours!.split('\n').last : null;
    // 확인하기 전에 '정보 없음'이라고 먼저 말하지 않습니다.
    final loadingHours = vm.isLoadingPlaceDetails && !hasHours;
    final openLabel = vm.isOpen == null
        ? '영업시간'
        : vm.isOpen!
            ? '영업 중'
            : '영업 종료';
    final rows = <Widget>[
      _InfoRow(
        icon: Icons.schedule_rounded,
        onTap: loadingHours ? null : onHours,
        trailing: hasHours
            ? const Icon(Icons.expand_more_rounded, color: TN.outline)
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(openLabel,
              style: TN.titleMd.copyWith(
                  color: vm.isOpen == false ? TN.onSurfaceVariant : null)),
          const SizedBox(height: 2),
          if (loadingHours) ...const [
            SizedBox(height: 4),
            TNSkeleton(
                label: '영업시간을 불러오는 중', child: TNBlock(12, widthFactor: .6)),
            SizedBox(height: 22),
          ] else
            Text(todayHours ?? '영업시간 정보 없음', style: TN.bodySm),
          if (hasHours) const GoogleMapsText(),
        ]),
      ),
      _InfoRow(
        icon: Icons.location_on_outlined,
        trailing: vm.address == null
            ? null
            : TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: vm.address!));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(appSnackBar('주소를 복사했어요'));
                },
                style: TextButton.styleFrom(
                    foregroundColor: TN.primary,
                    minimumSize: const Size(48, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
                child: const Text('복사', semanticsLabel: '주소 복사'),
              ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(vm.address ?? '주소 정보 없음', style: TN.bodyLg),
          if (vm.walkTime != null) ...[
            const SizedBox(height: 2),
            Text(vm.walkTime!, style: TN.bodySm),
          ],
        ]),
      ),
      if (vm.phone != null)
        _InfoRow(
          icon: Icons.call_outlined,
          onTap: () => launchUrl(Uri.parse('tel:${vm.phone}')),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(vm.phone!, style: TN.bodyLg),
            const GoogleMapsText(),
          ]),
        ),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            rows[i],
          ],
        ]),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(
      {required this.icon, required this.child, this.trailing, this.onTap});
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          Icon(icon, size: 22, color: TN.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: child),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
    return onTap == null ? content : InkWell(onTap: onTap, child: content);
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.vm, required this.onOpen});
  final MarkerDetailViewModel vm;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final rating = vm.rating;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(TN.cardPadding),
            child: Row(children: [
              if (rating != null) ...[
                Text(rating.toStringAsFixed(1),
                    style: const TextStyle(
                        fontSize: 28,
                        height: 34 / 28,
                        fontWeight: FontWeight.w700,
                        color: TN.onSurface)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (rating != null)
                      ExcludeSemantics(
                        child: Row(children: [
                          for (var i = 1; i <= 5; i++)
                            Icon(
                                rating >= i
                                    ? Icons.star_rounded
                                    : rating >= i - .5
                                        ? Icons.star_half_rounded
                                        : Icons.star_outline_rounded,
                                size: 16,
                                color: rating >= i - .5
                                    ? TN.starGold
                                    : TN.outlineVariant),
                        ]),
                      ),
                    const SizedBox(height: 4),
                    Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const GoogleMapsText(),
                          Text(
                              vm.reviewCount == null
                                  ? '리뷰'
                                  : '리뷰 ${vm.reviewCount}개',
                              style: TN.bodySm),
                        ]),
                  ],
                ),
              ),
              const Text('리뷰 보기',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: TN.primary)),
              const Icon(Icons.chevron_right_rounded,
                  size: 18, color: TN.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

// 다른 화면과 같은 카테고리 아이콘을 씁니다.
IconData _categoryIcon(String? category) => placeKeywordIcon(category);

// ─────────────────────────────────────────
// 전체 영업시간 BottomSheet (월~일)
// ─────────────────────────────────────────
class _FullBusinessHoursSheet extends StatelessWidget {
  const _FullBusinessHoursSheet({required this.vm});
  final MarkerDetailViewModel vm;

  @override
  Widget build(BuildContext context) {
    final today = PlaceHours.days[DateTime.now().weekday % 7];
    final rows = [
      for (final hours in vm.weeklyHours)
        (
          day: hours.split('\n').first,
          time: hours.contains('\n')
              ? hours.split('\n').skip(1).join(' ')
              : '정보 없음',
        )
    ];
    return AppSheet(
      title: '영업시간',
      subtitle: vm.title,
      children: [
        if (vm.isOpen != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: vm.isOpen!
                        ? TN.secondaryContainer
                        : TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(vm.isOpen! ? '영업 중' : '영업 종료',
                    style: TN.labelMd.copyWith(
                        color: vm.isOpen!
                            ? TN.primaryContainer
                            : TN.onSurfaceVariant)),
              ),
            ]),
          ),
        if (rows.isEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('영업시간 정보 없음', style: TN.bodyMd))
        else
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: TN.card(),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++)
                _WeeklyHoursRow(
                  day: rows[i].day,
                  time: rows[i].time,
                  today: rows[i].day == today,
                  divider: i > 0,
                ),
            ]),
          ),
        const SizedBox(height: 12),
        const Text('Google 지도 정보 기준이에요. 공휴일에는 달라질 수 있어요.', style: TN.bodySm),
      ],
    );
  }
}

class _WeeklyHoursRow extends StatelessWidget {
  const _WeeklyHoursRow(
      {required this.day,
      required this.time,
      required this.today,
      required this.divider});

  final String day;
  final String time;
  final bool today;
  final bool divider;

  static final _clock = RegExp(r'^[0-9:\s~–-]+$');

  @override
  Widget build(BuildContext context) {
    final display = time.replaceAll(' - ', ' – ');
    // HH:MM 형태의 시간만 고정폭 숫자로 정렬합니다.
    final timeStyle = _clock.hasMatch(display)
        ? TN
            .monoMd(color: today ? TN.primary : TN.onSurface)
            .copyWith(fontWeight: today ? FontWeight.w600 : FontWeight.w500)
        : TN.bodyLg.copyWith(
            color: today ? TN.primary : TN.onSurface,
            fontWeight: today ? FontWeight.w600 : FontWeight.w400);
    return Semantics(
      label: '$day${today ? ', 오늘' : ''}, $time',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: today ? const Color(0xFFF5F9FB) : null,
          border: divider
              ? const Border(top: BorderSide(color: Color(0xFFE8E8E9)))
              : null,
        ),
        child: Row(children: [
          Text(today ? '$day · 오늘' : day,
              style:
                  today ? TN.labelLg.copyWith(color: TN.primary) : TN.bodyLg),
          const SizedBox(width: 12),
          Expanded(
              child: Text(display, textAlign: TextAlign.end, style: timeStyle)),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────
// 메모 카드
// ─────────────────────────────────────────
class _MoreMenuSheet extends StatelessWidget {
  const _MoreMenuSheet({required this.onDelete});
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => AppSheet(
        title: '장소 관리',
        children: [
          AppSheetOption(
              title: '장소 삭제',
              subtitle: '장소와 사진·메모를 함께 삭제해요.',
              icon: Icons.delete_outline,
              destructive: true,
              onTap: onDelete)
        ],
      );
}

Future<void> _runExternalAction(
  BuildContext context,
  Future<String?> Function() action,
) async {
  final error = await action();
  if (error != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar(error),
    );
  }
}

class _NavigationSheet extends StatelessWidget {
  const _NavigationSheet({required this.vm, required this.host});
  final MarkerDetailViewModel vm;

  /// 이 시트는 앱을 고르면 바로 닫히므로, 안내는 아래 화면에 띄웁니다.
  final BuildContext host;

  Future<void> _openRoute(Future<String?> Function() open) async {
    if (await ensureLocation(host) != LocationStatus.ready) return;
    if (host.mounted) await _runExternalAction(host, open);
  }

  @override
  Widget build(BuildContext context) {
    final apps = [
      _NavApp('구글맵', 'assets/GoogleMap.png',
          () => _openRoute(vm.openGoogleMaps)),
      _NavApp('카카오맵', 'assets/kakaomap.png',
          () => _openRoute(vm.openKakaoMap)),
      _NavApp('네이버맵', 'assets/NaverMap.png',
          () => _openRoute(vm.openNaverMap)),
      _NavApp('티맵', 'assets/Tmap.png',
          () => _openRoute(vm.openTmap)),
    ];

    return AppSheet(
      title: '어디로 안내할까요?',
      subtitle: vm.address ?? vm.title,
      children: [
        for (final app in apps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _NavAppTile(app: app),
          )
      ],
    );
  }
}

class _NavApp {
  const _NavApp(this.name, this.asset, this.onTap);
  final String name;
  final String asset;
  final VoidCallback onTap;
}

class _NavAppTile extends StatelessWidget {
  const _NavAppTile({required this.app});
  final _NavApp app;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppDesign.lightGray,
      borderRadius: const BorderRadius.all(AppDesign.r12),
      child: InkWell(
        borderRadius: const BorderRadius.all(AppDesign.r12),
        onTap: () {
          Navigator.pop(context);
          app.onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: Image.asset(app.asset, fit: BoxFit.contain),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  app.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppDesign.label1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
