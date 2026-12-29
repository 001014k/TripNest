import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../design/tripnest_tokens.dart';
import '../../viewmodels/markers/marker_list_screen_viewmodel.dart';
import 'markerdetail_view.dart';
import '../../models/markers/marker_model.dart';
import '../../mappers/marker_map_adapter.dart';
import '../../widgets/common/travel_shimmer.dart';
import '../../widgets/places/address_photo_preview.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class MarkerListScreen extends StatefulWidget {
  const MarkerListScreen({super.key});

  @override
  State<MarkerListScreen> createState() => _MarkerListScreenState();
}

class _MarkerListScreenState extends State<MarkerListScreen>
    with TickerProviderStateMixin {
  String searchQuery = '';
  Set<String> selectedCategories = {};
  String selectedSort = '최신순';

  bool selectionMode = false;
  bool _deleting = false;
  Set<String> selectedMarkerIds = {};

  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    Future.microtask(() {
      if (!mounted) return;
      context.read<MarkerListViewModel>().fetchMarkers();
    });
  }

  void _initializeAnimations() {
    // 화면 전환이 이미 움직임을 맡으므로 내용은 바로 보여 줍니다.
    // (0.8초 페이드는 누른 뒤 내용이 늦게 보이는 지연이었습니다.)
    _fadeAnimationController = AnimationController(vsync: this, value: 1);
    _fadeAnimation = _fadeAnimationController;
  }

  @override
  void dispose() {
    _fadeAnimationController.dispose();
    super.dispose();
  }

  String formatDate(String? createdAt) {
    if (createdAt == null) return '';
    final date = DateTime.tryParse(createdAt);
    return date != null ? DateFormat('yyyy년 M월 d일').format(date) : '';
  }

  List<Map<String, dynamic>> _applyFilters(List<Map<String, dynamic>> source) {
    return source.where((marker) {
      final title = marker['title']?.toString() ?? '';
      final keyword = marker['keyword']?.toString() ?? '';
      final titleMatch =
          title.toLowerCase().contains(searchQuery.toLowerCase());
      final categoryMatch =
          selectedCategories.isEmpty || selectedCategories.contains(keyword);
      return titleMatch && categoryMatch;
    }).toList();
  }

  DateTime _parseCreatedAt(Map<String, dynamic> m) {
    final raw = m['created_at']?.toString();
    final dt = raw != null ? DateTime.tryParse(raw) : null;
    return dt ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  static const _labels = {'호텔': '숙소'};
  String _label(String? keyword) =>
      _labels[keyword] ?? (keyword == null || keyword.isEmpty ? '기타' : keyword);

  void _exitSelection() => setState(() {
        selectionMode = false;
        selectedMarkerIds.clear();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TN.canvas,
      appBar: AppBar(
        backgroundColor: TN.canvas,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        toolbarHeight: 56,
        foregroundColor: TN.onSurface,
        leading: IconButton(
            tooltip: '뒤로 가기',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
        actions: [
          TextButton(
            onPressed: _deleting
                ? null
                : selectionMode
                    ? _exitSelection
                    : () => setState(() => selectionMode = true),
            style: TextButton.styleFrom(
                foregroundColor: TN.primary,
                minimumSize: const Size(48, 44),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            child: Text(selectionMode ? '취소' : '선택'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: selectionMode ? _selectionBar() : null,
      body: SafeArea(
        top: false,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: RefreshIndicator(
            onRefresh: () => context.read<MarkerListViewModel>().fetchMarkers(),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        TN.pageMargin, 4, TN.pageMargin, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                            header: true,
                            child: const Text('저장한 장소', style: TN.headlineLg)),
                        const SizedBox(height: 4),
                        const Text(
                            '내가 저장한 장소만 표시해요. 지도에는 공유 리스트 장소도 함께 보일 수 있어요.',
                            style: TN.bodyMd),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _buildSearchAndFilters()),
                Consumer<MarkerListViewModel>(
                    builder: (context, vm, _) => SliverToBoxAdapter(
                        child: vm.errorMessage == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: TN.pageMargin),
                                child: TextButton.icon(
                                    onPressed:
                                        vm.isLoading ? null : vm.fetchMarkers,
                                    style: TextButton.styleFrom(
                                        foregroundColor: TN.primary),
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text('${vm.errorMessage} 다시 시도')),
                              ))),
                _buildMarkersSliver(),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 선택 모드 하단 바: 선택 개수 · 모두 선택 · 선택 해제 · 선택 삭제
  Widget _selectionBar() => Consumer<MarkerListViewModel>(
        builder: (context, vm, _) {
          final visibleIds =
              _applyFilters(vm.markers).map((m) => m['id'].toString()).toSet();
          final allSelected = visibleIds.isNotEmpty &&
              visibleIds.difference(selectedMarkerIds).isEmpty;
          return Container(
            decoration: const BoxDecoration(
                color: TN.surface,
                border: Border(top: BorderSide(color: TN.outlineVariant))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    TN.pageMargin, 12, TN.pageMargin, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${selectedMarkerIds.length}개 선택',
                            style: TN.titleMd),
                        GestureDetector(
                          onTap: visibleIds.isEmpty || _deleting
                              ? null
                              : () => setState(() {
                                    if (allSelected) {
                                      selectedMarkerIds.removeAll(visibleIds);
                                    } else {
                                      selectedMarkerIds.addAll(visibleIds);
                                    }
                                  }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                                allSelected
                                    ? '보이는 장소 선택 풀기'
                                    : '보이는 ${visibleIds.length}개 모두 선택',
                                style: TN.bodySm.copyWith(
                                    color: TN.primary,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: selectedMarkerIds.isEmpty || _deleting
                          ? null
                          : () => setState(selectedMarkerIds.clear),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: TN.onSurface,
                          side: TN.hairline,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TN.radiusMd)),
                          textStyle: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      child: const Text('선택 해제'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: _deleting || selectedMarkerIds.isEmpty
                          ? null
                          : () => _showBulkDeleteDialog(vm),
                      style: FilledButton.styleFrom(
                          backgroundColor: TN.error,
                          foregroundColor: TN.onPrimary,
                          disabledBackgroundColor:
                              TN.error.withValues(alpha: .38),
                          disabledForegroundColor: TN.onPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TN.radiusMd)),
                          textStyle: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('선택 삭제'),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      );

  void _showSortBottomSheet() {
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: '정렬 옵션',
              subtitle: '저장한 장소를 원하는 순서로 확인해 보세요.',
              children: [
                for (final sort in ['최신순', '이름순', '날짜순'])
                  AppSheetOption(
                      title: sort,
                      icon: _getSortIcon(sort),
                      selected: selectedSort == sort,
                      onTap: () {
                        setState(() => selectedSort = sort);
                        Navigator.pop(sheet);
                      }),
              ],
            ));
  }

  IconData _getSortIcon(String sort) {
    switch (sort) {
      case '최신순':
        return Icons.schedule;
      case '이름순':
        return Icons.sort_by_alpha;
      case '날짜순':
        return Icons.calendar_today;
      default:
        return Icons.sort;
    }
  }

  Widget _buildSearchAndFilters() =>
      Consumer<MarkerListViewModel>(builder: (context, vm, _) {
        // 저장된 장소에 실제로 있는 카테고리만 개수와 함께 보여 줘요.
        final counts = <String, int>{};
        for (final marker in vm.markers) {
          final keyword = marker['keyword']?.toString() ?? '';
          counts[keyword] = (counts[keyword] ?? 0) + 1;
        }
        final categories = counts.keys.toList()
          ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
        return Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
              child: TextField(
                onChanged: (value) => setState(() => searchQuery = value),
                textInputAction: TextInputAction.search,
                style: TN.bodyLg,
                decoration: InputDecoration(
                  hintText: '장소 검색',
                  hintStyle:
                      const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
                  prefixIcon: const Icon(Icons.search_rounded,
                      size: 22, color: TN.onSurfaceVariant),
                  filled: true,
                  fillColor: TN.surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: TN.hairline),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          const BorderSide(color: TN.primary, width: 1.5)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
                children: [
                  _categoryChip('전체 ${vm.markers.length}',
                      selected: selectedCategories.isEmpty,
                      onTap: () => setState(selectedCategories.clear)),
                  for (final keyword in categories) ...[
                    const SizedBox(width: 8),
                    _categoryChip('${_label(keyword)} ${counts[keyword]}',
                        selected: selectedCategories.contains(keyword),
                        onTap: () => setState(() {
                              selectedCategories.contains(keyword)
                                  ? selectedCategories.remove(keyword)
                                  : selectedCategories.add(keyword);
                            })),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(TN.pageMargin, 16, 8, 4),
              child: Row(children: [
                Expanded(
                    child: Text(
                        vm.isLoading
                            ? '장소를 불러오고 있어요'
                            : '${_applyFilters(vm.markers).length}개 장소',
                        style: TN.labelMd)),
                TextButton(
                  onPressed: _showSortBottomSheet,
                  style: TextButton.styleFrom(
                      foregroundColor: TN.onSurfaceVariant,
                      minimumSize: const Size(48, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(selectedSort,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500)),
                    const SizedBox(width: 2),
                    const Icon(Icons.swap_vert_rounded, size: 18),
                  ]),
                ),
              ]),
            ),
          ]),
        );
      });

  Widget _categoryChip(String label,
          {required bool selected, required VoidCallback onTap}) =>
      Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: TN.stateChange,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? TN.primary : TN.surface,
              borderRadius: BorderRadius.circular(999),
              border:
                  Border.all(color: selected ? TN.primary : TN.outlineVariant),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selected ? TN.onPrimary : TN.onSurface)),
          ),
        ),
      );

  Widget _buildMarkersSliver() {
    return Consumer<MarkerListViewModel>(
      builder: (context, vm, _) {
        if (vm.isLoading) return _buildLoadingSliver();
        final filteredMarkers = _applyFilters(vm.markers);
        _sortMarkers(filteredMarkers);
        if (filteredMarkers.isEmpty) {
          if (vm.errorMessage != null) {
            return const SliverToBoxAdapter(child: SizedBox.shrink());
          }
          return _buildEmptySliver();
        }
        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: TN.card(),
              child: Material(
                type: MaterialType.transparency,
                child: Column(children: [
                  for (var i = 0; i < filteredMarkers.length; i++) ...[
                    if (i > 0)
                      const Divider(
                          height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                    _buildPlaceRow(MarkerModel.fromMap(filteredMarkers[i]),
                        filteredMarkers[i], vm),
                  ],
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaceRow(MarkerModel marker, Map<String, dynamic> markerMap,
      MarkerListViewModel vm) {
    final selected = selectedMarkerIds.contains(marker.id);
    final subtitle = [
      _label(marker.keyword),
      if (formatDate(markerMap['created_at']).isNotEmpty)
        formatDate(markerMap['created_at']),
    ].join(' · ');
    return Dismissible(
      key: Key(marker.id),
      background: _buildDismissBackground(),
      direction:
          selectionMode ? DismissDirection.none : DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await _deletePlace(marker, vm);
        return false;
      },
      child: Semantics(
        selected: selectionMode ? selected : null,
        button: true,
        label: '${marker.title}, $subtitle',
        child: InkWell(
          onTap: () => _handleMarkerTap(marker),
          child: Container(
            color: selected ? const Color(0xFFF5F9FB) : null,
            padding: EdgeInsets.fromLTRB(16, 10, selectionMode ? 16 : 4, 10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(TN.radiusMd),
                child: SizedBox(
                    width: 48, height: 48, child: _buildMarkerPhoto(marker)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(marker.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                  ],
                ),
              ),
              if (selectionMode)
                _buildSelectionCheckbox(marker)
              else
                PopupMenuButton<String>(
                  tooltip: '장소 수정 및 삭제',
                  enabled: !_deleting,
                  icon: const Icon(Icons.more_vert_rounded, color: TN.outline),
                  color: TN.surface,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      side: TN.hairline),
                  onSelected: (action) async {
                    if (action == 'rename') {
                      await _renamePlace(marker, vm);
                    } else {
                      await _deletePlace(marker, vm);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('장소명 수정')),
                    PopupMenuItem(
                        value: 'delete',
                        child:
                            Text('장소 삭제', style: TextStyle(color: TN.error))),
                  ],
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionCheckbox(MarkerModel marker) {
    final isSelected = selectedMarkerIds.contains(marker.id);
    return AnimatedContainer(
      duration: TN.stateChange,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: isSelected ? TN.primary : TN.surface,
        borderRadius: BorderRadius.circular(7),
        border:
            Border.all(color: isSelected ? TN.primary : TN.outline, width: 1.5),
      ),
      child: isSelected
          ? const Icon(Icons.check_rounded, color: TN.onPrimary, size: 16)
          : null,
    );
  }

  Widget _buildMarkerPhoto(MarkerModel marker) {
    return AddressPhotoPreview(
      key: ValueKey('saved-place-photo-${marker.id}'),
      keyword: {'호텔': '숙소', '음식점': '맛집'}[marker.keyword] ?? marker.keyword,
      address: marker.address,
      title: marker.title,
      size: 48,
      fit: BoxFit.cover,
    );
  }

  Widget _buildDismissBackground() => Container(
        color: TN.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.delete_outline_rounded, color: TN.onPrimary, size: 22),
          SizedBox(width: 6),
          Text('삭제',
              style: TextStyle(
                  color: TN.onPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _buildLoadingSliver() => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
          child: Container(
            decoration: TN.card(),
            child: Column(children: [
              for (var i = 0; i < 5; i++)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TravelShimmer(
                    child: Row(children: [
                      Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                              color: TN.surfaceContainerLow,
                              borderRadius:
                                  BorderRadius.circular(TN.radiusMd))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Container(
                              height: 14,
                              decoration: BoxDecoration(
                                  color: TN.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(4)))),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      );

  Widget _buildEmptySliver() => SliverToBoxAdapter(
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(TN.pageMargin, 40, TN.pageMargin, 0),
          child: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                  color: TN.secondaryContainer, shape: BoxShape.circle),
              child: const Icon(Icons.travel_explore_rounded,
                  size: 28, color: TN.primaryContainer),
            ),
            const SizedBox(height: 12),
            const Text('조건에 맞는 장소가 없어요',
                textAlign: TextAlign.center, style: TN.headlineSm),
            const SizedBox(height: 6),
            const Text('다른 검색어나 카테고리를 시도해 보세요',
                textAlign: TextAlign.center, style: TN.bodyMd),
          ]),
        ),
      );

  // 헬퍼 메서드들
  void _sortMarkers(List<Map<String, dynamic>> markers) {
    markers.sort((a, b) {
      switch (selectedSort) {
        case '최신순':
          return _parseCreatedAt(b).compareTo(_parseCreatedAt(a));
        case '이름순':
          return (a['title']?.toString().toLowerCase() ?? '')
              .compareTo((b['title']?.toString().toLowerCase() ?? ''));
        case '날짜순':
          return _parseCreatedAt(a).compareTo(_parseCreatedAt(b));
        default:
          return 0;
      }
    });
  }

  void _handleMarkerTap(MarkerModel marker) async {
    if (_deleting) return;
    if (selectionMode) {
      setState(() {
        if (selectedMarkerIds.contains(marker.id)) {
          selectedMarkerIds.remove(marker.id);
        } else {
          selectedMarkerIds.add(marker.id);
        }
      });
    } else {
      await Navigator.push(
        context,
        AppPageRoute(
          builder: (_) => MarkerDetailView(
            marker: MarkerMapAdapter.toGoogleMarker(marker),
            keyword: marker.keyword,
          ),
        ),
      );
      if (mounted) await context.read<MarkerListViewModel>().fetchMarkers();
    }
  }

  Future<bool> _showDeleteDialog(MarkerModel marker) async =>
      await showDialog<bool>(
          context: context,
          builder: (_) => AppConfirmDialog(
              title: '장소를 삭제할까요?',
              message: "'${marker.title}'을(를) 삭제할까요? 삭제하면 되돌릴 수 없어요.",
              confirmLabel: '삭제',
              destructive: true,
              icon: Icons.delete_outline)) ??
      false;

  Future<void> _showBulkDeleteDialog(MarkerListViewModel vm) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
            title: '선택한 장소를 삭제할까요?',
            message: '장소 ${selectedMarkerIds.length}곳을 삭제할까요? 삭제하면 되돌릴 수 없어요.',
            confirmLabel: '삭제',
            destructive: true,
            icon: Icons.delete_outline));
    if (confirm != true || !mounted || _deleting) return;
    final ids = Set<String>.of(selectedMarkerIds);
    setState(() => _deleting = true);
    final failed = <String>{};
    for (final id in ids) {
      if (!mounted) break;
      if (!await vm.deleteMarker(id)) failed.add(id);
    }
    if (!mounted) return;
    setState(() {
      _deleting = false;
      selectedMarkerIds = failed;
      selectionMode = failed.isNotEmpty;
    });
    ScaffoldMessenger.of(context).showSnackBar(appSnackBar(failed.isEmpty
        ? '${ids.length}개 장소를 삭제했어요.'
        : '${failed.length}개 장소를 삭제하지 못했어요. 다시 시도해 주세요.'));
  }

  Future<void> _deletePlace(MarkerModel marker, MarkerListViewModel vm) async {
    if (_deleting || !await _showDeleteDialog(marker) || !mounted) return;
    setState(() => _deleting = true);
    final deleted = await vm.deleteMarker(marker.id);
    if (!mounted) return;
    setState(() {
      _deleting = false;
      if (deleted) selectedMarkerIds.remove(marker.id);
    });
    ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(deleted ? '장소를 삭제했어요.' : '삭제하지 못했어요. 다시 시도해 주세요.'));
  }

  Future<void> _renamePlace(MarkerModel marker, MarkerListViewModel vm) async {
    final title = await showDialog<String>(
        context: context,
        builder: (_) => _RenamePlaceDialog(title: marker.title));
    if (title == null || !mounted) return;
    final saved = await vm.renameMarker(marker.id, title);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(saved ? '장소명을 수정했어요.' : '수정하지 못했어요. 다시 시도해 주세요.'));
  }
}

class _RenamePlaceDialog extends StatefulWidget {
  const _RenamePlaceDialog({required this.title});
  final String title;
  @override
  State<_RenamePlaceDialog> createState() => _RenamePlaceDialogState();
}

class _RenamePlaceDialogState extends State<_RenamePlaceDialog> {
  late final controller = TextEditingController(text: widget.title);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('장소명 수정', style: TN.headlineMd),
        content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 100,
            decoration: const InputDecoration(labelText: '장소명'),
            onChanged: (_) => setState(() {})),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(
              onPressed: controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, controller.text.trim()),
              child: const Text('저장')),
        ],
      );
}
