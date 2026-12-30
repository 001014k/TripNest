import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../../widgets/common/visible_load_gate.dart';
import '../../widgets/common/press_scale.dart';
import 'dart:async';
import '../../widgets/places/place_star_rating.dart';
import '../../widgets/home/home_skeleton.dart';
import '../../widgets/home/home_date_strip.dart';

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
import '../schedule/schedule_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../mappers/marker_map_adapter.dart';
import 'package:fluttertrip/widgets/places/address_photo_preview.dart';
import 'package:provider/provider.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';
import '../../viewmodels/home/home_viewmodel.dart';
import '../../models/markers/marker_model.dart';
import '../../design/app_design.dart';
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
    if (active && !_tabWasActive) _home.load();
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

  Widget _scheduleSectionHeader() {
    final date = context.watch<HomeScheduleViewModel>().date;
    final today = DateUtils.isSameDay(date, DateTime.now());
    final weekday = const ['월', '화', '수', '목', '금', '토', '일'][date.weekday - 1];
    return Row(children: [
      Expanded(
          child: Semantics(
              header: true,
              child: Text(
                  today ? '오늘 일정' : '${date.month}월 ${date.day}일 ($weekday) 일정',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TN.headlineMd))),
      _ViewAllButton(onPressed: _openSchedule),
    ]);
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
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          extendBody: true,
          backgroundColor: TN.canvas,
          bottomNavigationBar: const TripNestNavigation(currentRoute: '/home'),
          // 콘텐츠가 글래스 탭바 뒤로 흐르도록 하단 안전 영역은 자르지 않고,
          // 대신 스크롤 끝에 탭바 높이만큼 여백을 둠 마지막 항목이 가려지지 않게 합니다.
          body: SafeArea(
              top: false,
              bottom: false,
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
                                  padding: EdgeInsets.fromLTRB(
                                      TN.pageMargin,
                                      MediaQuery.paddingOf(context).top + 8,
                                      TN.pageMargin,
                                      0),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const TripNestHeader(
                                            serifLogo: true,
                                            foregroundColor: TN.onSurface,
                                            trailing: TripNestSocialActions(
                                                outlined: true)),
                                        const SizedBox(height: 16),
                                        _greeting(),
                                        _failureBanner(viewModel),
                                        const SizedBox(height: 20),
                                        Consumer<HomeScheduleViewModel>(
                                          builder: (context, home, _) =>
                                              HomeDateStrip(
                                            pills: true,
                                            start: home.stripStart,
                                            selected: home.date,
                                            eventDates: home.eventDates,
                                            onSelect: home.selectDate,
                                            onPickMonth: home.jumpToMonth,
                                          ),
                                        ),
                                        const SizedBox(height: TN.sectionGap),
                                        _scheduleSectionHeader(),
                                        const SizedBox(height: 4),
                                        _scheduleCard(),
                                        const SizedBox(height: TN.sectionGap),
                                        SectionHeader(
                                            title: '내 여행 리스트',
                                            icon: Icons.list,
                                            onViewAll: () =>
                                                Navigator.pushNamed(
                                                    context, '/list')),
                                        const SizedBox(height: 4),
                                      ])),
                              _travelListCard(),
                              const SizedBox(height: TN.sectionGap),
                              RecentMarkersSection(
                                  markers: viewModel.recentMarkers,
                                  onViewAll: _navigateToList),
                              const SizedBox(height: TN.sectionGap),
                              SharedLinksSection(
                                  sharedLinks: viewModel.sharedLinks,
                                  onViewAll: _navigateToSharedLinks),
                            ]))),
              )),
        ),
      );

  /// 날짜·제목은 왼쪽, 날씨 알약은 오른쪽에 둡니다.
  /// 글자가 커져 한 줄에 들어가지 않으면 날씨를 아래 줄로 내립니다.
  Widget _greeting() => Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        runSpacing: 10,
        spacing: 12,
        children: [
          Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_todayLabel(), style: TN.bodyMd),
                const SizedBox(height: 2),
                Semantics(
                    header: true,
                    child: const Text('오늘의 여행', style: TN.headlineLg)),
              ]),
          const HomeWeatherCard(pill: true),
        ],
      );

  String _todayLabel() {
    final date = DateTime.now();
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return '${date.month}월 ${date.day}일 ${weekdays[date.weekday - 1]}요일';
  }

  Widget _travelListCard() =>
      Consumer<ListViewModel>(builder: (context, vm, _) {
        Widget padded(Widget child) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
            child: child);
        if (vm.isLoading && vm.lists.isEmpty) {
          return padded(const HomeSkeleton(height: 190));
        }
        if (vm.errorMessage != null && vm.lists.isEmpty) {
          // 실패는 상단 배너가 알려요. 보여줄 내용이 없으면 자리만 지켜요.
          return padded(const HomeSkeleton(height: 190));
        }
        if (vm.lists.isEmpty) {
          return padded(_summaryCard(Icons.add, '첫 여행 리스트 만들기',
              '가고 싶은 장소를 모아보세요', () => Navigator.pushNamed(context, '/list')));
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
                  _homeListCard(lists[i]),
                ],
              ],
            ),
          ),
        );
      });

  Widget _homeListCard(ListModel list) {
    final people = list.collaboratorCount + 1;
    return SizedBox(
      // 리스트 순서가 바뀌어도 같은 카드의 사진을 그대로 씁니다.
      key: ValueKey(list.id),
      width: 232,
      child: PressScale(
        child: Semantics(
          button: true,
          label:
              '${list.name}, 장소 ${list.markerCount}개${people > 1 ? ', $people명' : ''}. 리스트 열기',
          excludeSemantics: true,
          child: Material(
            color: TN.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(TN.radiusLg),
                side: TN.hairline),
            child: InkWell(
              onTap: () => Navigator.push(
                  context,
                  AppPageRoute(
                      builder: (_) => MarkerInfoPage(
                          listId: list.id,
                          listName: list.name,
                          collaboratorCount: list.collaboratorCount))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 112,
                    child: ColoredBox(
                      color: TN.secondaryContainer,
                      child: AddressPhotoPreview(
                          address: '',
                          title: list.coverTitle ?? '',
                          keyword: list.keywords.isEmpty
                              ? null
                              : list.keywords.first,
                          size: 112),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(TN.cardPadding),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(list.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.headlineSm),
                        const SizedBox(height: 8),
                        Wrap(spacing: 12, runSpacing: 4, children: [
                          _meta(
                              Icons.place_outlined, '장소 ${list.markerCount}개'),
                          _meta(
                              people > 1
                                  ? Icons.group_outlined
                                  : Icons.person_outline_rounded,
                              people > 1 ? '$people명' : '나만'),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: TN.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(text, style: TN.bodySm),
      ]);

  Widget _scheduleCard() =>
      Consumer<HomeScheduleViewModel>(builder: (context, home, _) {
        if (home.loading) return const HomeSkeleton();
        final date = home.date;
        final data = home.day;
        if (data == null) {
          // 실패는 상단 배너가 알려요. 이전 내용이 없으면 자리만 지켜요.
          return const HomeSkeleton();
        }
        final now = DateTime.now();
        final isToday = DateUtils.isSameDay(date, now);
        final items = [...data.items]
            .where((item) => !isToday || !item.endTime.isBefore(now))
            .toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        if (items.isEmpty) {
          return _summaryCard(Icons.calendar_today_outlined, '선택한 날짜에 일정이 없어요',
              '${date.month}월 ${date.day}일 · 새 일정을 추가해 보세요', _addSchedule,
              shrinkTitle: true);
        }
        final places = data.places;
        final shown = items.take(3).toList();
        final label = isToday
            ? '오늘 남은 일정 ${items.length}개'
            : '${date.month}월 ${date.day}일 일정 ${items.length}개';
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: TN.card(),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.fromLTRB(TN.cardPadding, 10, 8, 4),
                    child: Row(children: [
                      Expanded(
                          child: Text(label,
                              style: TN.labelMd.copyWith(
                                  color: TN.primary,
                                  fontWeight: FontWeight.w600))),
                      TextButton.icon(
                          onPressed: _addSchedule,
                          style: TextButton.styleFrom(
                              foregroundColor: TN.primary,
                              minimumSize: const Size(48, 40),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('일정 추가')),
                    ]),
                  ),
                  for (final item in shown)
                    _timelineRow(item, places, now: now),
                  if (items.length > shown.length) ...[
                    const Divider(
                        height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                    TextButton(
                        onPressed: _openSchedule,
                        style: TextButton.styleFrom(
                            foregroundColor: TN.onSurfaceVariant,
                            minimumSize: const Size.fromHeight(44),
                            shape: const RoundedRectangleBorder()),
                        child: Text('외 ${items.length - shown.length}개 일정 더 보기',
                            style: TN.labelMd)),
                  ] else
                    const SizedBox(height: 8),
                ]),
          ),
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
                horizontal: TN.cardPadding, vertical: 10),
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

  Widget _summaryCard(
          IconData icon, String title, String subtitle, VoidCallback onTap,
          {bool shrinkTitle = false}) =>
      PressScale(
          child: Material(
        color: TN.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            side: TN.hairline),
        child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(TN.radiusLg),
            child: Padding(
                padding: const EdgeInsets.all(TN.cardPadding),
                child: Row(children: [
                  Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                          color: TN.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(TN.radiusMd)),
                      child: Icon(icon, size: 20, color: TN.primary)),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        if (shrinkTitle)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(title, maxLines: 1, style: TN.titleMd),
                          )
                        else
                          Text(title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TN.titleMd),
                        const SizedBox(height: 3),
                        Text(subtitle, style: TN.bodySm),
                      ])),
                  const Icon(Icons.chevron_right_rounded, color: TN.outline),
                ]))),
      ));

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
  final IconData icon;
  final String title;
  final VoidCallback onViewAll;
  final Gradient iconGradient;

  const SectionHeader({
    required this.title,
    required this.icon,
    required this.onViewAll,
    this.iconGradient = AppDesign.homeListIconGradient,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Semantics(
                header: true, child: Text(title, style: TN.headlineMd))),
        _ViewAllButton(onPressed: onViewAll),
      ]);
}

/// 빈 상태는 장식 없이 헤어라인 카드 하나로 안내합니다.
class _HomeEmptyCard extends StatelessWidget {
  const _HomeEmptyCard(
      {required this.icon,
      required this.title,
      required this.message,
      required this.actionIcon,
      required this.actionLabel,
      required this.onAction});
  final IconData icon, actionIcon;
  final String title, message, actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: TN.cardPadding, vertical: 24),
          decoration: TN.card(),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                    color: TN.surfaceContainerLow, shape: BoxShape.circle),
                child: Icon(icon, size: 22, color: TN.primary)),
            const SizedBox(height: 12),
            Text(title, style: TN.headlineSm, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(message, style: TN.bodyMd, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 18),
              label: Text(actionLabel),
              style: FilledButton.styleFrom(
                  backgroundColor: TN.primary,
                  foregroundColor: TN.onPrimary,
                  minimumSize: const Size(0, 44),
                  textStyle: TN.labelLg,
                  shape: const StadiumBorder()),
            ),
          ]),
        ),
      );
}

// ================================
// 최근 저장한 장소 섹션 (항상 표시)
// ================================
class RecentMarkersSection extends StatefulWidget {
  final List<MarkerModel> markers;
  final VoidCallback onViewAll;

  const RecentMarkersSection({
    required this.markers,
    required this.onViewAll,
    super.key,
  });

  @override
  State<RecentMarkersSection> createState() => _RecentMarkersSectionState();
}

class _RecentMarkersSectionState extends State<RecentMarkersSection> {
  bool _firstPhotoReady = false;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
          child: SectionHeader(
            icon: Icons.location_on,
            title: '최근 저장한 장소',
            onViewAll: _handleViewAll,
            iconGradient: AppDesign.homeMapIconGradient,
          ),
        ),
        const SizedBox(height: 8),
        _buildMarkersList(),
      ],
    );
  }

  void _handleViewAll() {
    widget.onViewAll();
  }

  Widget _buildMarkersList() {
    if (context.watch<HomeDashboardViewModel>().loadingRecentMarkers &&
        widget.markers.isEmpty) {
      return const HomePhotoSkeletons();
    }
    if (widget.markers.isEmpty) {
      if (context.watch<HomeDashboardViewModel>().recentMarkersError != null) {
        return const SizedBox.shrink();
      }
      return _HomeEmptyCard(
        icon: Icons.explore_outlined,
        title: '아직 저장한 장소가 없어요',
        message: '지도에서 마음에 드는 곳을 눌러\n저장해 보세요.',
        actionIcon: Icons.add_location_alt_outlined,
        actionLabel: '지도 열기',
        onAction: () => AppTabController.open(context, '/map'),
      );
    }

    return SizedBox(
      height: 88.h + 16.w + MediaQuery.textScalerOf(context).scale(100),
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
        separatorBuilder: (_, __) => const SizedBox(width: AppDesign.spacing8),
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        itemBuilder: (context, index) {
          final marker = widget.markers[index];
          return VisibleLoadGate(
              key: _cardKey(marker),
              onVisible: () =>
                  context.read<HomeDashboardViewModel>().ensureRating(marker),
              builder: (context, visible) =>
                  _buildMarkerCard(marker, visible: visible));
        },
      ),
    );
  }

  static Key _cardKey(MarkerModel marker) =>
      ValueKey((marker.id, marker.title, marker.address));

  Widget _buildMarkerCard(MarkerModel marker, {required bool visible}) {
    final query = marker.title.isEmpty
        ? marker.address
        : '${marker.title} ${marker.address}';
    final rating = context.watch<HomeDashboardViewModel>().getRating(query);
    return SizedBox(
        width:
            (MediaQuery.sizeOf(context).width * .42).clamp(140, 200).toDouble(),
        child: PressScale(
            child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Material(
                    child: InkWell(
                        onTap: () => _navigateToMarkerDetail(marker),
                        child: Stack(fit: StackFit.expand, children: [
                          AppPhotoHero(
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
                                  address: marker.address,
                                  title: marker.title,
                                  size: 180)),
                          const IgnorePointer(
                              child: DecoratedBox(
                                  decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                Colors.transparent,
                                Colors.transparent,
                                Colors.black87
                              ])))),
                          Positioned(
                              left: 10,
                              right: 10,
                              bottom: 10,
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(marker.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    PlaceStarRating(
                                        rating: rating,
                                        starSize: 14,
                                        onDark: true,
                                        textStyle: AppDesign.caption
                                            .copyWith(color: Colors.white)),
                                    const SizedBox(height: 4),
                                    Text(marker.address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 13))
                                  ]))
                        ]))))));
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

// ================================
// 공유한 링크 섹션 (항상 표시)
// ================================
class SharedLinksSection extends StatefulWidget {
  final List<SharedLinkModel> sharedLinks;
  final VoidCallback? onViewAll;

  const SharedLinksSection({
    required this.sharedLinks,
    this.onViewAll,
    super.key,
  });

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(),
        const SizedBox(height: 8),
        context.watch<HomeDashboardViewModel>().loadingSharedLinks &&
                _sourceLinks.isEmpty
            ? const HomePhotoSkeletons()
            : _sourceLinks.isEmpty
                ? context.watch<HomeDashboardViewModel>().sharedLinksError !=
                        null
                    ? const SizedBox.shrink()
                    : _HomeEmptyCard(
                        icon: Icons.share_outlined,
                        title: '공유한 링크가 없어요',
                        message: '인스타그램이나 블로그 글을 공유하면\n장소를 찾아 정리해 드려요.',
                        actionIcon: Icons.add_link,
                        actionLabel: '링크 추가하기',
                        onAction: () =>
                            Navigator.pushNamed(context, '/shared_link'),
                      )
                : _buildLinksList(),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildSectionHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
      child: SectionHeader(
        title: '공유한 링크',
        icon: Icons.share,
        onViewAll: _handleViewAll,
        iconGradient: AppDesign.homeLinkIconGradient,
      ),
    );
  }

  void _handleViewAll() {
    if (widget.onViewAll != null) {
      widget.onViewAll!();
    } else {
      _navigateToSharedLinks();
    }
  }

  Widget _buildLinksList() {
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

  void _navigateToSharedLinks() {
    Navigator.pushNamed(context, '/shared_link');
  }

  void _navigateToLinkDetail(SharedLinkModel link) {
    Navigator.pushNamed(
      context,
      '/shared_link_detail',
      arguments: link,
    );
  }
}
