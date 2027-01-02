import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../../widgets/common/visible_load_gate.dart';
import '../../widgets/common/press_scale.dart';
import 'dart:async';
import '../../widgets/home/home_skeleton.dart';
import '../../widgets/home/home_date_strip.dart';
import '../../widgets/home/home_list_cards.dart';
import '../../widgets/home/home_sample_list.dart';
import '../../services/places/address_photo_preview_service.dart';
import '../../widgets/home/home_saved_parts.dart';
import '../../widgets/places/photo_credit.dart';
import '../../widgets/home/home_schedule_card.dart';
import '../../widgets/lists/create_list_dialog.dart';
import '../../widgets/common/tn_parts.dart' show TNChip, TNChipRow;

import '../../navigation/app_tab_shell.dart';
import '../../widgets/common/app_photo_hero.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/home/home_weather_card.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../models/lists/list_model.dart';
import '../../viewmodels/schedule/schedule_viewmodel.dart';
import '../../models/schedule/schedule_model.dart';
import '../lists/marker_info_view.dart';
import '../lists/sample_list_view.dart';
import '../schedule/schedule_view.dart';
import 'package:flutter/material.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../mappers/marker_map_adapter.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:provider/provider.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';
import '../../viewmodels/home/home_viewmodel.dart';
import '../../models/markers/marker_model.dart';
import '../../design/tripnest_tokens.dart';
import '../markers/markerdetail_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

String _hhmm(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

// ================================
// 메인 홈 대시보드 뷰 (TripNest Clean Minimal)
class HomeDashboardView extends StatelessWidget {
  const HomeDashboardView({super.key});

  // 일정 카드와 날짜 줄 상태는 홈 화면이 살아 있는 동안만 유지합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => HomeScheduleViewModel()..load(),
        child: const _HomeDashboardBody(),
      );
}

class _HomeDashboardBody extends StatefulWidget {
  const _HomeDashboardBody();

  @override
  State<_HomeDashboardBody> createState() => _HomeDashboardViewState();
}

class _HomeDashboardViewState extends State<_HomeDashboardBody>
    with TickerProviderStateMixin {
  late HomeDashboardViewModel _viewModel;
  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;
  HomeScheduleViewModel get _home => context.read<HomeScheduleViewModel>();

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<HomeDashboardViewModel>();
    _viewModel.subscribeToChanges();
    _initializeAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 초기 빌드가 끝난 뒤 조회를 시작해 Provider의 로딩 알림과 충돌하지 않게 합니다.
      _initializeData();
      context.read<ListViewModel>().loadLists();
      if (!mounted ||
          !context.read<SharedLinkViewModel>().hasPendingSharedUrl) {
        return;
      }
      Navigator.pushNamed(context, '/shared_link');
    });
  }

  void _initializeAnimations() {
    _fadeAnimationController = AnimationController(
      duration: TN.surfaceEnter,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeAnimationController, curve: TN.enterCurve),
    );
    _fadeAnimationController.forward();
  }

  void _initializeData() {
    _viewModel.ensureRecentMarkers();
    _viewModel.loadSharedLinks();
  }

  bool _tabWasActive = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _fadeAnimationController.value = 1;
    }
    final active = AppTabVisibility.maybeOf(context)?.active ?? true;
    if (active && !_tabWasActive) {
      // 화면을 그리는 중에는 변경 알림을 보낼 수 없어, 그린 뒤에 다시 불러옵니다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _home.load();
      });
    }
    _tabWasActive = active;
  }

  @override
  void dispose() {
    _fadeAnimationController.dispose();
    super.dispose();
  }

  // 홈 불러오기 실패는 상단 배너 하나로 알리고, 각 섹션은 마지막으로 불러온 내용을 보여줘요.
  void _retryFailedSections(
      HomeDashboardViewModel dashboard, ListViewModel lists) {
    if (_home.failed) _home.load();
    if (lists.errorMessage != null) lists.loadLists();
    if (dashboard.recentMarkersError != null) dashboard.loadRecentMarkers();
    if (dashboard.sharedLinksError != null) dashboard.loadSharedLinks();
  }

  Widget _failureBanner(HomeDashboardViewModel dashboard) {
    final lists = context.watch<ListViewModel>();
    final failed = context.watch<HomeScheduleViewModel>().failed ||
        lists.errorMessage != null ||
        dashboard.recentMarkersError != null ||
        dashboard.sharedLinksError != null;
    return AnimatedSize(
      duration: TN.surfaceEnter,
      curve: TN.enterCurve,
      alignment: Alignment.topCenter,
      child: !failed
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                  decoration: BoxDecoration(
                    color: TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TN.radiusMd),
                    border: Border.all(color: const Color(0xFFE8E8E9)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 20, color: TN.onSurfaceVariant),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('일부 정보를 불러오지 못했어요', style: TN.labelLg),
                          Text('마지막으로 불러온 내용을 보여드려요', style: TN.bodySm),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: TN.primary,
                          minimumSize: const Size(48, 44)),
                      onPressed: () => _retryFailedSections(
                          dashboard, context.read<ListViewModel>()),
                      child: const Text('다시 시도',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              ),
            ),
    );
  }

  Future<void> _openSchedule() async {
    await AppTabController.open(context, '/schedule');
    if (mounted) _home.load();
  }

  Future<void> _addSchedule() async {
    await Navigator.push(
        context,
        AppPageRoute(
            motion: AppMotion.editor,
            builder: (_) => ScheduleEditView(date: _home.date)));
    if (mounted) _home.load();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        // 진한 상단바 위라 시계와 배터리를 흰색으로 보여 줍니다.
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          extendBody: true,
          backgroundColor: TN.canvas,
          bottomNavigationBar: const TripNestNavigation(currentRoute: '/home'),
          // 콘텐츠가 글래스 탭바 뒤로 흐르도록 하단 안전 영역은 자르지 않고,
          // 대신 스크롤 끝에 탭바 높이만큼 여백을 둠 마지막 항목이 가려지지 않게 합니다.
          body: SafeArea(
              top: false,
              bottom: false,
              child: Column(children: [
                _topBar(),
                Expanded(
                    child: Consumer<HomeDashboardViewModel>(
                builder: (context, viewModel, child) => FadeTransition(
                    opacity: _fadeAnimation,
                    // 대시보드는 소수의 정해진 섹션으로 구성되므로 위젯을 유지합니다.
                    // 스크롤할 때 날씨·미리보기 로더를 다시 만들거나
                    // 화면 밖 섹션의 높이를 다시 계산하지 않도록 합니다.
                    child: SingleChildScrollView(
                        key: const PageStorageKey('home-dashboard-scroll'),
                        padding: EdgeInsets.only(
                            bottom: MediaQuery.paddingOf(context).bottom + 8),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: TN.pageMargin),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _failureBanner(viewModel),
                                        const SizedBox(height: 20),
                                        // 제목·날씨·날짜·일정 카드를 한 묶음으로 보여 줍니다.
                                        Consumer<HomeScheduleViewModel>(
                                          builder: (context, home, _) =>
                                              HomeDateStrip(
                                            pills: true,
                                            start: home.stripStart,
                                            selected: home.date,
                                            eventDates: home.eventDates,
                                            onSelect: home.selectDate,
                                            onPickMonth: home.jumpToMonth,
                                            trailing: HomeWeatherCard(
                                                pill: true, date: home.date),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        _scheduleCard(),
                                        const SizedBox(height: TN.sectionGap),
                                      ])),
                              _travelLists(),
                              const SizedBox(height: TN.sectionGap),
                              HomeSavedSection(
                                  markers: viewModel.recentMarkers,
                                  sharedLinks: viewModel.sharedLinks,
                                  onViewPlaces: _navigateToList,
                                  onViewLinks: _navigateToSharedLinks),
                              const SizedBox(height: 20),
                            ]))),
              )),
              ])),
        ),
      );

  /// 로고와 친구·알림 버튼이 있는 상단바입니다. 화면을 내려도 위에 고정되며,
  /// 색은 상태바까지 이어집니다.
  Widget _topBar() => ColoredBox(
        color: TN.primary,
        child: Padding(
          padding: EdgeInsets.fromLTRB(TN.pageMargin,
              MediaQuery.paddingOf(context).top + 8, TN.pageMargin, 12),
          child: const TripNestHeader(
              serifLogo: true,
              foregroundColor: TN.onPrimary,
              trailing: TripNestSocialActions(onDark: true)),
        ),
      );

  Widget _travelLists() => Consumer<ListViewModel>(
      builder: (context, vm, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: TN.pageMargin),
                  child: SectionHeader(
                      title: '내 여행 리스트',
                      // 볼 것이 없을 때는 빈 화면으로 보내지 않습니다.
                      onViewAll: vm.lists.isEmpty
                          ? null
                          : () => Navigator.pushNamed(context, '/list')),
                ),
                const SizedBox(height: 4),
                _travelListCards(vm),
              ]));

  Widget _travelListCards(ListViewModel vm) {
    if (vm.lists.isEmpty) {
      if (vm.isLoading) return const HomeListSkeleton();
      // 실패는 상단 배너가 알려요. 보여줄 내용이 없으면 자리만 지켜요.
      if (vm.errorMessage != null) return const HomeListSkeleton(loading: false);
      return HomeSampleList(
          onBrowse: () => Navigator.push(context,
              AppPageRoute(builder: (_) => const SampleListView())),
          onCreate: () => showCreateListDialog(context));
    }
    final lists = vm.lists.take(6).toList();
    // 카드 높이를 글자 크기에 맞춰 같게 두고 옆으로 넘겨 봅니다.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < lists.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              HomeListCard(
                  key: ValueKey(lists[i].id),
                  list: lists[i],
                  onTap: () => _openList(lists[i])),
            ],
          ],
        ),
      ),
    );
  }

  void _openList(ListModel list) => Navigator.push(
      context,
      AppPageRoute(
          builder: (_) => MarkerInfoPage(
              listId: list.id,
              listName: list.name,
              collaboratorCount: list.collaboratorCount)));

  Widget _scheduleCard() =>
      Consumer<HomeScheduleViewModel>(builder: (context, home, _) {
        if (home.loading) return const HomeScheduleSkeleton();
        final date = home.date;
        final data = home.day;
        if (data == null) {
          // 실패는 상단 배너가 알려요. 이전 내용이 없으면 자리만 지켜요.
          return const HomeScheduleSkeleton(loading: false);
        }
        final now = DateTime.now();
        final isToday = DateUtils.isSameDay(date, now);
        final items = [...data.items]
            .where((item) => !isToday || !item.endTime.isBefore(now))
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        final weekday =
            const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1];
        return HomeScheduleCard(
          dateLabel:
              isToday ? '오늘' : '${date.month}월 ${date.day}일 ($weekday)',
          today: isToday,
          count: items.length,
          // 오늘 일정이 있었는데 모두 지났으면 빈 날과 다르게 안내합니다.
          finished: isToday && items.isEmpty && data.items.isNotEmpty,
          onAdd: _addSchedule,
          onViewAll: _openSchedule,
          children: [
            for (final item in items.take(HomeScheduleCard.visibleItems))
              _timelineRow(item, data.places, now: now),
          ],
        );
      });

  Widget _timelineRow(ScheduleModel item, Map<String, String> places,
      {required DateTime now}) {
    final start = item.startTime.toLocal();
    final end = item.endTime.toLocal();
    final ongoing = !now.isBefore(start) && now.isBefore(end);
    final place = places[item.placeId];
    final together = item.collaboratorIds?.length ?? 0;
    final details = [
      if (ongoing) '진행 중',
      if (place != null) place,
      if (together > 0) '$together명과 함께',
    ];
    final subtitle = details.isEmpty ? '~${_hhmm(end)}' : details.join(' · ');
    return Semantics(
      button: true,
      label: '${_hhmm(start)} ${item.title}, $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: () async {
          // 일정 탭과 같은 상세 시트로 열어 공유받은 일정은 읽기 전용으로 보여 줍니다.
          await openScheduleDetail(context, item);
          if (mounted) _home.load();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: TN.cardPadding, vertical: 7),
            child: Row(children: [
              SizedBox(
                  width: 44,
                  child: Text(_hhmm(start),
                      style: TN.monoMd(
                          color: ongoing ? TN.primary : TN.onSurface))),
              const SizedBox(width: 12),
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ongoing ? TN.primary : TN.surface,
                      border: Border.all(
                          color: ongoing ? TN.primary : TN.outline,
                          width: 1.5))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _navigateToList() async {
    await Navigator.pushNamed(context, '/marker_list');
    if (mounted) _viewModel.loadRecentMarkers();
  }

  Future<void> _navigateToSharedLinks() async {
    await Navigator.pushNamed(context, '/shared_link');
    if (mounted) _viewModel.loadSharedLinks();
  }
}

class _ViewAllButton extends StatelessWidget {
  const _ViewAllButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
          foregroundColor: TN.onSurfaceVariant,
          minimumSize: const Size(48, 48),
          // 오른쪽 끝을 아래 카드 가장자리와 맞춥니다.
          padding: const EdgeInsets.only(left: 8)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Text('전체 보기', style: TN.labelMd),
        Icon(Icons.chevron_right_rounded, size: 17, color: TN.outline),
      ]));
}

// ================================
// 섹션 헤더
// ================================
class SectionHeader extends StatelessWidget {
  final String title;

  /// 비워 두면 '전체 보기'를 숨깁니다.
  final VoidCallback? onViewAll;

  const SectionHeader({required this.title, this.onViewAll, super.key});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        // '전체 보기'가 없어도 제목 줄의 높이를 같게 둡니다.
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true, child: Text(title, style: TN.headlineMd))),
          if (onViewAll != null) _ViewAllButton(onPressed: onViewAll),
        ]),
      );
}

// ================================
// 최근 저장 섹션 (장소와 링크를 한곳에서 봅니다)
// ================================
enum _SavedTab { places, links }

class HomeSavedSection extends StatefulWidget {
  const HomeSavedSection({
    required this.markers,
    required this.sharedLinks,
    required this.onViewPlaces,
    required this.onViewLinks,
    super.key,
  });
  final List<MarkerModel> markers;
  final List<SharedLinkModel> sharedLinks;
  final VoidCallback onViewPlaces, onViewLinks;

  @override
  State<HomeSavedSection> createState() => _HomeSavedSectionState();
}

class _HomeSavedSectionState extends State<HomeSavedSection> {
  /// 사용자가 직접 고른 쪽입니다. 고르기 전에는 내용이 있는 쪽을 엽니다.
  _SavedTab? _picked;

  /// 한 번 연 쪽은 화면에 남겨 둡니다.
  /// 오갈 때마다 장소 사진을 다시 부르지 않게 하기 위해서입니다.
  final Set<_SavedTab> _opened = {};

  void _openMap() => AppTabController.open(context, '/map');
  void _openLinks() => widget.onViewLinks();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeDashboardViewModel>();
    final noPlaces = widget.markers.isEmpty, noLinks = widget.sharedLinks.isEmpty;
    final loading = vm.loadingRecentMarkers || vm.loadingSharedLinks;
    final failed = vm.recentMarkersError != null || vm.sharedLinksError != null;
    if (noPlaces && noLinks) {
      return _frame(
        // 실패는 상단 배너가 알려요. 보여줄 내용이 없으면 자리만 지켜요.
        child: loading || failed
            ? HomePlaceSkeletons(loading: loading)
            : _padded(Column(children: [
                HomeSavedStartRow.places(onTap: _openMap),
                const SizedBox(height: 8),
                HomeSavedStartRow.links(onTap: _openLinks),
              ])),
      );
    }
    final tab = _picked ??
        // 링크를 보던 중에 다시 불러와도 장소 쪽으로 튀지 않게 합니다.
        (noPlaces &&
                (!vm.loadingRecentMarkers ||
                    _opened.contains(_SavedTab.links))
            ? _SavedTab.links
            : _SavedTab.places);
    final places = tab == _SavedTab.places;
    if (places ? !noPlaces : !noLinks) _opened.add(tab);
    return _frame(
      onViewAll: places
          ? (noPlaces ? null : widget.onViewPlaces)
          : (noLinks ? null : widget.onViewLinks),
      tabs: TNChipRow(children: [
        TNChip(
            label: '장소',
            selected: places,
            onTap: () => setState(() => _picked = _SavedTab.places)),
        TNChip(
            label: '링크',
            selected: !places,
            onTap: () => setState(() => _picked = _SavedTab.links)),
      ]),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (places && noPlaces)
              vm.loadingRecentMarkers || vm.recentMarkersError != null
                  ? HomePlaceSkeletons(loading: vm.loadingRecentMarkers)
                  : _padded(HomeSavedStartRow.places(onTap: _openMap)),
            if (!places && noLinks)
              vm.loadingSharedLinks || vm.sharedLinksError != null
                  ? HomeLinkSkeletons(loading: vm.loadingSharedLinks)
                  : _padded(HomeSavedStartRow.links(onTap: _openLinks)),
            if (!noPlaces && _opened.contains(_SavedTab.places))
              Offstage(
                  key: const ValueKey('home-saved-places'),
                  offstage: !places,
                  child: RecentMarkersSection(markers: widget.markers)),
            if (!noLinks && _opened.contains(_SavedTab.links))
              Offstage(
                  key: const ValueKey('home-saved-links'),
                  offstage: places,
                  child: SharedLinksSection(sharedLinks: widget.sharedLinks)),
          ]),
    );
  }

  Widget _padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
      child: child);

  Widget _frame({VoidCallback? onViewAll, Widget? tabs, required Widget child}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _padded(SectionHeader(title: '최근 저장', onViewAll: onViewAll)),
        const SizedBox(height: 4),
        if (tabs != null) ...[tabs, const SizedBox(height: 12)],
        child,
      ]);
}

/// 최근 저장한 장소를 작은 사진으로 옆으로 넘겨 봅니다.
class RecentMarkersSection extends StatefulWidget {
  final List<MarkerModel> markers;

  /// 테스트에서 네트워크 대신 쓸 사진 서비스입니다.
  final AddressPhotoPreviewService? photoService;

  const RecentMarkersSection(
      {required this.markers, this.photoService, super.key});

  @override
  State<RecentMarkersSection> createState() => _RecentMarkersSectionState();
}

class _RecentMarkersSectionState extends State<RecentMarkersSection> {
  bool _firstPhotoReady = false;

  /// 옆으로 넘기기 전에는 온전히 보이는 칸의 사진만 부릅니다.
  bool _scrolled = false;
  String? _firstPhotoId;
  Timer? _photoPriorityTimer;

  void _preparePhotoPriority() {
    final first = widget.markers.isEmpty ? null : widget.markers.first.id;
    if (first == _firstPhotoId) return;
    _firstPhotoId = first;
    _firstPhotoReady = false;
    _photoPriorityTimer?.cancel();
    if (first != null) {
      _photoPriorityTimer = Timer(const Duration(seconds: 2), _releasePhotos);
    }
  }

  void _releasePhotos() {
    if (!mounted || _firstPhotoReady) return;
    _photoPriorityTimer?.cancel();
    setState(() => _firstPhotoReady = true);
  }

  @override
  void dispose() {
    _photoPriorityTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _preparePhotoPriority();
  }

  @override
  void didUpdateWidget(covariant RecentMarkersSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _preparePhotoPriority();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = 104 * scaler.scale(1).clamp(1.0, 1.6);
    // 끝에 살짝 걸친 칸까지 유료 사진을 부르지 않도록 온전히 보이는 수를 셉니다.
    final fitting =
        ((MediaQuery.sizeOf(context).width - TN.pageMargin + 12) / (width + 12))
            .floor();
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (_) {
        if (!_scrolled) setState(() => _scrolled = true);
        return false;
      },
      child: SizedBox(
        height: width +
            8 +
            scaler.scale(14) * 20 / 14 +
            2 +
            scaler.scale(12) * 17 / 12 +
            // 사진 아래에 적는 'Google Maps' 출처 자리입니다.
            scaler.scale(12) * 1.5 +
            8,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
          scrollDirection: Axis.horizontal,
          itemCount: widget.markers.length.clamp(0, 5),
          // 새 장소가 앞에 추가돼 자리가 밀려도 같은 카드의 사진을 그대로 씁니다.
          findItemIndexCallback: (key) {
            final index = widget.markers
                .take(5)
                .toList()
                .indexWhere((m) => _cardKey(m) == key);
            return index < 0 ? null : index;
          },
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          itemBuilder: (context, index) {
            final marker = widget.markers[index];
            return VisibleLoadGate(
                key: _cardKey(marker),
                onVisible: () {},
                builder: (context, visible) => _buildMarkerCard(marker,
                    width: width,
                    visible: visible && (_scrolled || index < fitting)));
          },
        ),
      ),
    );
  }

  static Key _cardKey(MarkerModel marker) =>
      ValueKey((marker.id, marker.title, marker.address));

  Widget _buildMarkerCard(MarkerModel marker,
      {required double width, required bool visible}) {
    final subtitle = homePlaceSubtitle(marker.keyword, marker.address);
    return SizedBox(
      width: width,
      // 칸이 좁아 사진 위에 출처를 넣을 수 없으므로 사진 아래에 적습니다.
      // 이 범위가 없으면 사진 대신 아이콘만 나옵니다.
      child: PhotoCreditScope(
          child: PressScale(
        child: Semantics(
          button: true,
          label: [marker.title, if (subtitle.isNotEmpty) subtitle].join(', '),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _navigateToMarkerDetail(marker),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: width,
                    height: width,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      child: AppPhotoHero(
                          tag: 'home-place-${marker.id}',
                          child: AddressPhotoPreview(
                              key: ValueKey('recent-photo-${marker.id}'),
                              keyword: marker.keyword.trim().isEmpty
                                  ? '기타'
                                  : marker.keyword.trim(),
                              enabled: visible &&
                                  (marker.id == _firstPhotoId ||
                                      _firstPhotoReady),
                              onReady: marker.id == _firstPhotoId
                                  ? () {
                                      if (_firstPhotoId == marker.id) {
                                        _releasePhotos();
                                      }
                                    }
                                  : null,
                              service: widget.photoService,
                              address: marker.address,
                              title: marker.title,
                              size: width)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ExcludeSemantics(
                    child: Text(marker.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd
                            .copyWith(fontSize: 14, height: 20 / 14)),
                  ),
                  const SizedBox(height: 2),
                  ExcludeSemantics(
                    child: Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                  ),
                  const PhotoCredit(),
                ]),
          ),
        ),
      )),
    );
  }

  void _navigateToMarkerDetail(MarkerModel markerModel) {
    final googleMarker = MarkerMapAdapter.toGoogleMarker(markerModel);
    Navigator.push(
      context,
      AppPageRoute(
        builder: (context) => MarkerDetailView(
          marker: googleMarker,
          keyword: markerModel.keyword,
          photoHeroTag: 'home-place-${markerModel.id}',
        ),
      ),
    );
  }
}

/// 공유한 링크를 최근 것부터 두 줄로 보여 줍니다.
class SharedLinksSection extends StatefulWidget {
  final List<SharedLinkModel> sharedLinks;

  const SharedLinksSection({required this.sharedLinks, super.key});

  @override
  State<SharedLinksSection> createState() => _SharedLinksSectionState();
}

class _SharedLinksSectionState extends State<SharedLinksSection> {
  bool _isLoadingPreviews = false;
  bool _previewErrorNotified = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensurePreviewDataLoaded();
    });
  }

  @override
  void didUpdateWidget(covariant SharedLinksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sourceLinks.isEmpty) return;

    // 홈 화면은 기존 원본 URL에서 새로 추출된 장소를 받을 수 있습니다.
    // 새 원본 URL이 추가된 경우에만 미리보기를 조회합니다.
    final vm = context.read<HomeDashboardViewModel>();
    if (_sourceLinks.any((link) => !vm.hasPreview(link.url))) {
      _loadAllPreviewData();
    }
  }

  /// 하나의 게시물에서 추출한 여러 장소는 각각 별도 기록으로 저장됩니다.
  /// 홈 캐러셀에서는 해당 게시물을 한 번만 표시합니다.
  List<SharedLinkModel> get _sourceLinks {
    final linksByUrl = <String, SharedLinkModel>{};
    for (final link in widget.sharedLinks) {
      linksByUrl.putIfAbsent(link.url, () => link);
    }
    return linksByUrl.values.toList();
  }

  // sharedLinks가 늦게 세팅되어도 안전하게 preview 데이터 로드
  void _ensurePreviewDataLoaded() {
    if (_sourceLinks.isNotEmpty) {
      _loadAllPreviewData();
    }
  }

  Future<void> _loadAllPreviewData() async {
    if (_isLoadingPreviews) return;

    final linksToLoad = _sourceLinks
        .where((link) =>
            !context.read<HomeDashboardViewModel>().hasPreview(link.url))
        .toList();
    if (linksToLoad.isEmpty) {
      return;
    }

    _isLoadingPreviews = true;
    try {
      await Future.wait(
        linksToLoad.map(_loadPreviewForLink),
      );
    } finally {
      _isLoadingPreviews = false;
    }
  }

  Future<void> _loadPreviewForLink(SharedLinkModel link) async {
    try {
      final preview =
          await context.read<HomeDashboardViewModel>().loadPreview(link.url);
      if (preview == null) _notifyPreviewLoadIssue();
    } catch (_) {
      _notifyPreviewLoadIssue();
    }
  }

  // 미리보기 로드 실패는 섹션당 1번만 조용히 안내합니다(스팸 방지).
  void _notifyPreviewLoadIssue() {
    if (_previewErrorNotified || !mounted) return;
    _previewErrorNotified = true;
    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar('일부 링크의 미리보기를 불러오지 못했어요'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final links = _sourceLinks.take(2).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
      child: Material(
        color: TN.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            side: TN.hairline),
        child: Column(children: [
          for (var i = 0; i < links.length; i++) ...[
            if (i > 0)
              const Divider(
                  height: 1,
                  indent: TN.cardPadding,
                  endIndent: TN.cardPadding,
                  color: TN.surfaceContainerLow,
                  thickness: 1),
            _buildLinkRow(links[i]),
          ],
        ]),
      ),
    );
  }

  Widget _buildLinkRow(SharedLinkModel link) {
    final preview =
        context.watch<HomeDashboardViewModel>().previewFor(link.url);
    final count = widget.sharedLinks
        .where((item) =>
            item.url == link.url &&
            (item.placeAddress?.trim().isNotEmpty ?? false))
        .length;
    return InkPressScale(
        builder: (context, onHighlight) => InkWell(
              onHighlightChanged: onHighlight,
              onTap: () => _navigateToLinkDetail(link),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  SizedBox(
                      width: 52, height: 52, child: _buildLinkImage(preview)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(preview?.title ?? link.placeTitle ?? link.url,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TN.titleMd.copyWith(fontSize: 14)),
                        const SizedBox(height: 3),
                        Text('${link.platform} · 장소 $count개', style: TN.bodySm),
                      ])),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right_rounded,
                      size: 20, color: TN.outline),
                ]),
              ),
            ));
  }

  Widget _buildLinkImage(LinkPreviewData? previewData) {
    final url = previewData?.image;
    const fallback = ColoredBox(
        color: TN.surfaceContainerLow,
        child: Center(
            child: Icon(Icons.image_outlined, size: 24, color: TN.outline)));
    return ClipRRect(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        child: SizedBox(
            height: 100,
            width: double.infinity,
            child: url == null || url.isEmpty
                ? fallback
                : Image.network(url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback)));
  }

  void _navigateToLinkDetail(SharedLinkModel link) {
    Navigator.pushNamed(
      context,
      '/shared_link_detail',
      arguments: link,
    );
  }
}
