import '../../models/places/place_photo.dart';
import 'dart:async';
import '../../widgets/onboarding/screen_guide_target.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/community/story_saved_places.dart';
import '../../widgets/community/community_feed_skeleton.dart';
import '../../widgets/community/community_marker_picker.dart';
import '../../widgets/community/nearby_location_notice.dart';
import '../../widgets/places/place_keyword_icon.dart';
import 'package:geolocator/geolocator.dart';
import '../../widgets/community/story_actions.dart';
import '../../navigation/app_page_route.dart';
import '../../navigation/app_tab_shell.dart';
import '../../widgets/community/community_post_photo.dart';
import '../../widgets/common/app_photo_hero.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/markers/place_keywords.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/common/tn_parts.dart';
import '../../widgets/common/tn_skeleton.dart';
import '../../widgets/map/map_place_sheets.dart' show mapKeywordLabel, mapKeywordTone;
import '../../widgets/places/lazy_place_photo.dart';
import '../../services/places/place_lookup_repository.dart';
import '../../widgets/places/place_preview_sheet.dart' show PlacePreviewLoader;
import '../../design/tripnest_tokens.dart';
import '../../design/app_springs.dart';
import '../../widgets/common/press_scale.dart';
import '../../models/community/community_post_model.dart';
import '../../viewmodels/community/community_board_viewmodel.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'community_post_detail_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class CommunityBoardView extends StatelessWidget {
  const CommunityBoardView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        StorySavedPlaces.refresh();
        return CommunityBoardViewModel()..loadPosts();
      },
      child: const _CommunityBoardBody(),
    );
  }
}

/// 내 주변 이야기를 못 보여 준 까닭입니다.
enum _LocationIssue { settings, notFound }

class _CommunityBoardBody extends StatefulWidget {
  const _CommunityBoardBody();
  @override
  State<_CommunityBoardBody> createState() => _CommunityBoardBodyState();
}

class _CommunityBoardBodyState extends State<_CommunityBoardBody> {
  int _tab = 0;
  String _topic = '전체';
  int _nearbyRequest = 0;
  bool _locating = false;
  String _locationProgress = '현재 위치를 확인하고 있어요…';
  _LocationIssue? _locationIssue;
  Future<void> _selectTab(int tab) async {
    final vm = context.read<CommunityBoardViewModel>();
    StorySavedPlaces.refresh();
    final reload = tab == 2
        ? Future<void>.value()
        : vm.filterPosts(
            order: tab == 1 ? 'popular' : 'recent', category: '전체');
    final request = ++_nearbyRequest;
    setState(() {
      _tab = tab;
      _topic = '전체';
      _locating = tab == 2;
    });
    if (tab != 2) {
      await reload;
      return;
    }
    setState(() {
      _locating = true;
      _locationIssue = null;
      _locationProgress = '현재 위치를 확인하고 있어요…';
    });
    // 권한 문제일 때만 설정을 안내하고, 단순히 못 찾았으면 다시 시도를 권합니다.
    var issue = _LocationIssue.notFound;
    try {
      if (!await Geolocator.isLocationServiceEnabled()
          .timeout(const Duration(seconds: 2))) {
        issue = _LocationIssue.settings;
        throw StateError('위치 서비스를 켜주세요.');
      }
      var permission = await Geolocator.checkPermission()
          .timeout(const Duration(seconds: 2));
      if (!mounted || request != _nearbyRequest) return;
      if (permission == LocationPermission.denied) {
        setState(() => _locationProgress = '위치 권한을 허용하면 주변 이야기를 볼 수 있어요.');
        permission = await Geolocator.requestPermission();
        if (!mounted || request != _nearbyRequest) return;
        setState(() => _locationProgress = '현재 위치를 확인하고 있어요…');
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        issue = _LocationIssue.settings;
        throw StateError('내 주변 이야기를 보려면 위치 권한이 필요해요.');
      }
      final position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.medium,
                  timeLimit: Duration(seconds: 5)))
          .timeout(const Duration(seconds: 5));
      await reload;
      if (!mounted || request != _nearbyRequest) return;
      setState(() => _locating = false);
      await vm.filterPosts(
          order: 'nearby',
          category: '전체',
          lat: position.latitude,
          lng: position.longitude);
    } catch (_) {
      if (mounted && request == _nearbyRequest) {
        setState(() => _locationIssue = issue);
      }
    } finally {
      if (mounted && request == _nearbyRequest) {
        setState(() => _locating = false);
      }
      await reload;
    }
  }

  List<CommunityPost> _filtered(CommunityBoardViewModel vm) => vm.posts;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CommunityBoardViewModel>();
    final posts = _filtered(viewModel);

    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'community-share-place',
        tooltip: '장소 공유',
        elevation: 2,
        highlightElevation: 4,
        backgroundColor: TN.primary,
        foregroundColor: TN.onPrimary,
        shape: const StadiumBorder(),
        onPressed: () => _showPostComposer(context),
        icon: const Icon(Icons.edit_outlined, size: 22),
        label: const Text('글쓰기',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      ),
      bottomNavigationBar: const TripNestNavigation(currentRoute: '/community'),
      backgroundColor: TN.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  TN.pageMargin, 16, TN.pageMargin, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        header: true,
                        child: const Text('이야기', style: TN.headlineLg)),
                    const SizedBox(height: 4),
                    ScreenGuideTarget(
                        guide: FeatureGuide.temporaryMarker,
                        priority: -1,
                        description:
                            '장소가 포함된 게시물을 열고 주소 카드를 눌러 보세요. 지도에 임시 핀이 표시되고 장소 카드를 닫으면 사라져요. 저장한 장소는 그대로 남아요.',
                        child: ScreenGuideTarget(
                            guide: FeatureGuide.storySave,
                            priority: -1,
                            description:
                                '장소가 포함된 게시물의 북마크 버튼으로 내 지도에 저장할 수 있어요. 게시물이 보이지 않으면 최근 탭에서 다시 확인해 주세요.',
                            child: const Text('여행자들이 발견한 장소를 만나보세요',
                                style: TN.bodyMd))),
                  ]),
            ),
            // 최근 · 인기 · 내 주변 (밑줄 탭)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: TN.pageMargin),
              decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFE8E8E9)))),
              child: Row(
                  children: List.generate(
                      3,
                      (i) => Expanded(
                          child: ScreenGuideTarget(
                              guide: i == 2 ? FeatureGuide.nearby : null,
                              onTry: () => _selectTab(i),
                              child: Semantics(
                                  selected: _tab == i,
                                  button: true,
                                  child: InkWell(
                                      onTap: () => _selectTab(i),
                                      child: AnimatedContainer(
                                          duration: TN.stateChange,
                                          height: 48,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                              border: Border(
                                                  bottom: BorderSide(
                                                      color: _tab == i
                                                          ? TN.primary
                                                          : Colors.transparent,
                                                      width: 2))),
                                          child: Text(['최근', '인기', '내 주변'][i],
                                              style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: _tab == i
                                                      ? FontWeight.w600
                                                      : FontWeight.w500,
                                                  color: _tab == i
                                                      ? TN.primary
                                                      : TN.onSurfaceVariant))))))))),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _selectTab(_tab),
                child: Builder(
                  builder: (context) {
                    // 다른 피드를 불러오는 중이더라도 위치 오류 안내를 가리면 안 돼요.
                    if (_tab == 2 && _locationIssue != null) {
                      return NearbyLocationNotice(
                          needsSettings:
                              _locationIssue == _LocationIssue.settings,
                          onRetry: () => _selectTab(2));
                    }
                    if (_tab == 2 && _locating) {
                      return Column(children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            child: Semantics(
                                liveRegion: true,
                                child: Text(_locationProgress,
                                    textAlign: TextAlign.center,
                                    style: TN.bodyMd))),
                        Expanded(
                            child: CommunityFeedSkeleton(
                                key: ValueKey(_tab), tab: _tab)),
                      ]);
                    }
                    if (viewModel.isLoading) {
                      return CommunityFeedSkeleton(
                          key: ValueKey(_tab), tab: _tab);
                    }

                    if (viewModel.errorMessage != null) {
                      // ===== 디버깅 로그 추가 =====
                      debugPrint('🚨 Error Screen Shown');
                      debugPrint(
                          '   - errorMessage: ${viewModel.errorMessage}');
                      debugPrint(
                          '   - posts.length: ${viewModel.posts.length}');
                      debugPrint(
                          '   - posts.isEmpty: ${viewModel.posts.isEmpty}');
                      // ============================

                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          _StoryEmptyState(
                            icon: Icons.cloud_off_outlined,
                            title: viewModel.errorMessage!,
                            actionIcon: Icons.refresh_rounded,
                            actionLabel: '다시 시도',
                            onAction: () => _selectTab(_tab),
                          ),
                        ],
                      );
                    }

                    if (viewModel.posts.isEmpty &&
                        _topic == '전체' &&
                        _tab != 2) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          _StoryEmptyState(
                            icon: Icons.forum_outlined,
                            title: '아직 공유된 이야기가 없어요.',
                            message: '여행에서 발견한 장소를 처음으로 소개해 보세요.',
                            actionLabel: '첫 여행 이야기를 남겨보세요',
                            onAction: () => _showPostComposer(context),
                          ),
                        ],
                      );
                    }

                    return CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        if (_tab == 2)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                  TN.pageMargin, 12, TN.pageMargin, 8),
                              child: Row(children: [
                                Container(
                                  height: 28,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  decoration: BoxDecoration(
                                      color: TN.secondaryContainer,
                                      borderRadius: BorderRadius.circular(999)),
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.near_me_rounded,
                                            size: 14,
                                            color: TN.primaryContainer),
                                        const SizedBox(width: 4),
                                        Text('현재 위치 기준 · 반경 20km',
                                            style: TN.labelMd.copyWith(
                                                color: TN.primaryContainer)),
                                      ]),
                                ),
                              ]),
                            ),
                          ),
                        if (_tab == 1 && posts.isNotEmpty)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                  TN.pageMargin, 16, TN.pageMargin, 12),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TNTag('좋아요가 많은 이야기',
                                    icon: Icons.local_fire_department_rounded,
                                    primary: true),
                              ),
                            ),
                          ),
                        if (_tab != 1)
                          SliverToBoxAdapter(
                              child: _TopicFilters(
                                  selected: _topic,
                                  onChanged: (topic) {
                                    setState(() => _topic = topic);
                                    viewModel.filterPosts(category: topic);
                                  })),
                        if (posts.isEmpty)
                          SliverFillRemaining(
                              hasScrollBody: false,
                              child: _StoryEmptyState(
                                icon: Icons.forum_outlined,
                                title: _tab == 2
                                    ? '주변 20km 이내에 공유된 이야기가 없어요.'
                                    : '이 주제의 이야기가 아직 없어요.',
                                message: _tab == 2
                                    ? '이 근처에서 발견한 장소를 처음으로 소개해 보세요.'
                                    : '다른 주제를 고르거나 첫 이야기를 남겨 보세요.',
                                actionLabel: '첫 여행 이야기를 남겨보세요',
                                onAction: () => _showPostComposer(context),
                              )),
                        SliverPadding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                            sliver: _tab == 1
                                ? SliverGrid(
                                    delegate: SliverChildBuilderDelegate(
                                        (context, i) => _PopularCard(
                                            key: ValueKey(posts[i].id),
                                            post: posts[i]),
                                        childCount: posts.length),
                                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount:
                                            MediaQuery.sizeOf(context).width <
                                                        360 ||
                                                    MediaQuery.textScalerOf(context)
                                                            .scale(1) >
                                                        1.3
                                                ? 1
                                                : 2,
                                        mainAxisExtent:
                                            communityPopularExtent(context),
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12))
                                : SliverList(delegate: SliverChildBuilderDelegate((context, i) => Padding(padding: const EdgeInsets.only(bottom: 12), child: _PostCard(key: ValueKey(posts[i].id), post: posts[i])), childCount: posts.length))),
                        if (viewModel.hasMorePosts)
                          SliverToBoxAdapter(
                              child: Center(
                                  // 다음 페이지를 불러오는 동안에도 피드는 그대로 두고, 이 자리에만 로딩을 보여요.
                                  child: viewModel.isLoadingMore
                                      ? const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2)))
                                      : TextButton(
                                          onPressed: viewModel.isLoading
                                              ? null
                                              : () async {
                                                  await viewModel
                                                      .loadMorePosts();
                                                  final error =
                                                      viewModel.actionError;
                                                  if (error == null ||
                                                      !context.mounted) {
                                                    return;
                                                  }
                                                  viewModel.clearActionError();
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                          appSnackBar(error));
                                                },
                                          style: TextButton.styleFrom(
                                              foregroundColor: TN.primary),
                                          child: const Text('이전 이야기 더 보기')))),
                        const SliverToBoxAdapter(child: SizedBox(height: 96)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPostComposer(BuildContext context) async {
    final viewModel = context.read<CommunityBoardViewModel>();
    final created = await showAppSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (_) => _PostComposerSheet(viewModel: viewModel),
    );

    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('여행 이야기를 공유했어요'),
      );
    }
  }
}

const _placeKeywords = [
  '전체',
  '카페',
  '음식점',
  '호텔',
  '사진',
  '전시회',
  '자연',
  '관광명소',
  '쇼핑',
  '체험'
];

class _TopicFilters extends StatelessWidget {
  const _TopicFilters({required this.selected, required this.onChanged});
  final String selected;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final label in {'전체', selected == '전체' ? '카페' : selected})
          ChoiceChip(
            selected: selected == label,
            showCheckmark: false,
            avatar: Icon(
                label == '전체' ? Icons.apps_rounded : placeKeywordIcon(label),
                size: 16,
                color: selected == label ? TN.onPrimary : TN.onSurfaceVariant),
            label: Text(label),
            selectedColor: TN.primary,
            backgroundColor: TN.surface,
            side: selected == label ? BorderSide.none : TN.hairline,
            shape: const StadiumBorder(),
            labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: selected == label ? TN.onPrimary : TN.onSurface),
            onSelected: (_) => onChanged(label),
          ),
        ActionChip(
          avatar: const Icon(Icons.tune, size: 16, color: TN.onSurfaceVariant),
          label: const Text('전체 필터'),
          labelStyle: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w500, color: TN.onSurface),
          backgroundColor: TN.surface,
          side: TN.hairline,
          shape: const StadiumBorder(),
          onPressed: () => showModalBottomSheet<void>(
              context: context,
              sheetAnimationStyle: AppSpring.sheetStyle(context),
              showDragHandle: true,
              isScrollControlled: true,
              builder: (sheet) => SafeArea(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('이야기 카테고리',
                                style: TN.headlineSm),
                            const SizedBox(height: 12),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final label in _placeKeywords)
                                ChoiceChip(
                                    label: Text(label),
                                    selected: selected == label,
                                    onSelected: (_) {
                                      onChanged(label);
                                      Navigator.pop(sheet);
                                    }),
                            ]),
                          ])))),
        ),
      ]));
}

class _PopularCard extends StatelessWidget {
  const _PopularCard({super.key, required this.post});
  final CommunityPost post;

  @override
  Widget build(BuildContext context) {
    final board = context.watch<CommunityBoardViewModel>();
    final liked = board.likedPosts.contains(post.id);
    final likes = board.likeCounts[post.id] ?? 0;
    final comments = board.commentCounts[post.id] ?? 0;
    final place = post.placeAddress ?? post.destination ?? '여행 이야기';
    return ScreenGuideTarget(
      guide: post.isMarkerShare ? FeatureGuide.temporaryMarker : null,
      priority: 1,
      onTry: () => _PostCard(post: post)._open(context),
      child: InkPressScale(
        builder: (context, onHighlight) => Material(
          color: TN.surface,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TN.radiusLg),
              side: TN.hairline),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onHighlightChanged: onHighlight,
            onTap: () => _PostCard(post: post)._open(context),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: communityPopularPhotoHeight,
                    child: Stack(fit: StackFit.expand, children: [
                      CommunityPostPhoto(post: post),
                      if (post.isMarkerShare)
                        Positioned(
                          // 사진 위쪽의 키워드와 Google Maps 출처를 가리지 않게 아래에 둡니다.
                          bottom: 4,
                          right: 4,
                          // 사진이 밝아도 보이도록 흰 원 위에 놓습니다.
                          child: Stack(alignment: Alignment.center, children: [
                            Container(
                                width: 34,
                                height: 34,
                                decoration: const BoxDecoration(
                                    color: Color(0xEBFFFFFF),
                                    shape: BoxShape.circle)),
                            Material(
                              type: MaterialType.transparency,
                              child: StorySaveButton(
                                  key: ValueKey(post.id),
                                  post: post,
                                  color: TN.primary),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(post.displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TN.titleMd),
                            const SizedBox(height: 4),
                            Row(children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 14, color: TN.onSurfaceVariant),
                              const SizedBox(width: 2),
                              Expanded(
                                  child: Text(place,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TN.bodySm)),
                            ]),
                            const Spacer(),
                            Row(children: [
                              Icon(
                                  liked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 14,
                                  color:
                                      liked ? TN.error : TN.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text('$likes',
                                  semanticsLabel: '좋아요 $likes개',
                                  style: TN.bodySm),
                              const SizedBox(width: 12),
                              const Icon(Icons.chat_bubble_outline_rounded,
                                  size: 14, color: TN.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text('$comments',
                                  semanticsLabel: '댓글 $comments개',
                                  style: TN.bodySm),
                            ]),
                          ]),
                    ),
                  ),
                ]),
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({super.key, required this.post});
  final CommunityPost post;

  Future<void> _open(BuildContext context) async {
    final board = context.read<CommunityBoardViewModel>();
    await Navigator.of(context).push(
        AppPageRoute(builder: (_) => CommunityPostDetailView(post: post)));
    if (context.mounted) {
      await StorySavedPlaces.refresh();
      await board.loadPosts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = context.watch<CommunityBoardViewModel>();
    final date = DateFormat('M월 d일').format(post.createdAt.toLocal());
    final location = post.placeAddress ?? post.destination;
    // 큰 피드 카드는 조금만 줄여 무겁게 눌리는 느낌을 피합니다.
    return InkPressScale(
        scale: .985,
        builder: (context, onHighlight) => Material(
              color: TN.surface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TN.radiusLg),
                  side: TN.hairline),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onHighlightChanged: onHighlight,
                onTap: () => _open(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          _PostAvatar(nickname: post.authorNickname),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(post.authorNickname,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TN.labelLg),
                                const SizedBox(height: 2),
                                Text(date, style: TN.bodySm),
                              ])),
                          Container(
                            height: 24,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: post.isMarkerShare
                                    ? TN.secondaryContainer
                                    : TN.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(999)),
                            child: Text(post.isMarkerShare ? '장소 공유' : '여행 이야기',
                                style: TN.labelMd.copyWith(
                                    color: post.isMarkerShare
                                        ? TN.primaryContainer
                                        : TN.onSurfaceVariant)),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        if (post.isMarkerShare) ...[
                          ScreenGuideTarget(
                              guide: FeatureGuide.temporaryMarker,
                              priority: 1,
                              onTry: () => _open(context),
                              description:
                                  '게시물 사진이나 제목을 누르면 상세 페이지가 열려요. 상세 페이지에서 장소 주소 카드를 선택하면 지도로 이동할 수 있어요.',
                              child: AppPhotoHero(
                                tag: 'community-photo-${post.id}',
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: AspectRatio(
                                        aspectRatio: 1.85,
                                        child: CommunityPostPhoto(post: post))),
                              )),
                          const SizedBox(height: 12),
                        ],
                        if (post.sourceCaption != null)
                          Text('출처 · ${post.sourceCaption}', style: TN.labelMd),
                        Text(post.displayTitle, style: TN.headlineSm),
                        if (location != null && location.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: TN.surfaceContainerLow,
                                borderRadius:
                                    BorderRadius.circular(TN.radiusMd)),
                            child: Row(children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 20, color: TN.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    // 제목이 이미 장소명이면 한 번만 보여 줘요.
                                    if ((post.placeTitle?.trim().isNotEmpty ??
                                            false) &&
                                        post.placeTitle!.trim() !=
                                            post.displayTitle)
                                      Text(post.placeTitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TN.labelLg),
                                    Text(location,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TN.bodySm),
                                  ])),
                            ]),
                          ),
                        ],
                        if (post.content.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(post.content,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TN.bodyMd.copyWith(color: TN.onSurface)),
                        ],
                        const SizedBox(height: 14),
                        StoryTags(post: post, showIcons: true),
                        Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TextButton.icon(
                                onPressed: board.pendingLikes.contains(post.id)
                                    ? null
                                    : () async {
                                        // 누른 순간 바로 손끝으로 알려 줍니다.
                                        HapticFeedback.lightImpact();
                                        final error =
                                            await board.toggleLike(post.id);
                                        if (context.mounted && error != null) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(appSnackBar(error));
                                        }
                                      },
                                style: TextButton.styleFrom(
                                    foregroundColor:
                                        board.likedPosts.contains(post.id)
                                            ? TN.error
                                            : TN.onSurfaceVariant),
                                icon: Icon(
                                    board.likedPosts.contains(post.id)
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    size: 22),
                                label: Text('${board.likeCounts[post.id] ?? 0}',
                                    semanticsLabel:
                                        '좋아요 ${board.likeCounts[post.id] ?? 0}개'),
                              ),
                              const SizedBox(width: 6),
                              TextButton.icon(
                                onPressed: () => _open(context),
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.onSurfaceVariant),
                                icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 21),
                                label: Text(
                                    '${board.commentCounts[post.id] ?? 0}',
                                    semanticsLabel:
                                        '댓글 ${board.commentCounts[post.id] ?? 0}개'),
                              ),
                              StorySaveButton(
                                  key: ValueKey('save-${post.id}'), post: post),
                              IconButton(
                                  tooltip: '이야기 공유',
                                  onPressed: () => shareStory(context, post),
                                  icon: const Icon(Icons.ios_share_outlined,
                                      size: 21)),
                            ]),
                      ]),
                ),
              ),
            ));
  }
}

class _PostAvatar extends StatelessWidget {
  const _PostAvatar({required this.nickname});
  final String nickname;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: 18,
        backgroundColor: TN.secondaryContainer,
        child: Text(nickname.trim().isEmpty ? '?' : nickname.characters.first,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: TN.primaryContainer)),
      );
}

/// 빈 상태 · 오류 안내: 원형 아이콘 · 제목 · 설명 · 기본 버튼
class _StoryEmptyState extends StatelessWidget {
  const _StoryEmptyState({
    required this.icon,
    required this.title,
    this.message,
    this.actionIcon = Icons.edit_outlined,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final IconData actionIcon;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            const EdgeInsets.fromLTRB(TN.pageMargin, 56, TN.pageMargin, 96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                  color: TN.secondaryContainer, shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: TN.primaryContainer),
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: TN.headlineSm),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: TN.bodyMd),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                    backgroundColor: TN.primary,
                    foregroundColor: TN.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TN.radiusMd)),
                    textStyle: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                icon: Icon(actionIcon, size: 20),
                label: Text(actionLabel),
              ),
            ),
          ],
        ),
      );
}

class _PostComposerSheet extends StatefulWidget {
  const _PostComposerSheet({required this.viewModel});

  final CommunityBoardViewModel viewModel;

  @override
  State<_PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends State<_PostComposerSheet> {
  final _contentController = TextEditingController();
  CommunityMarker? _selectedMarker;
  bool _isSubmitting = false;

  void _onViewModelChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModelChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.viewModel.loadMyMarkers();
    });
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (_selectedMarker == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('공유할 장소를 골라 주세요'),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final success = await widget.viewModel.createMarkerPost(
      marker: _selectedMarker!,
      content: _contentController.text,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      Navigator.pop(context, true);
      return;
    }

    final error = widget.viewModel.actionError;
    widget.viewModel.clearActionError();
    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar(error ?? '게시물을 등록하지 못했어요.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final marker = _selectedMarker;
    return SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        header: true,
                        child: const Text('장소 공유하기', style: TN.headlineMd)),
                    const SizedBox(height: 4),
                    const Text('내가 저장한 장소를 다른 여행자에게 추천해 보세요',
                        style: TN.bodyMd),
                  ]),
            ),
            const SizedBox(width: 12),
            IconButton(
                tooltip: '닫기',
                onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                style: IconButton.styleFrom(
                    backgroundColor: TN.surfaceContainerLow,
                    foregroundColor: TN.onSurface),
                icon: const Icon(Icons.close_rounded, size: 24)),
          ]),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const TNFieldLabel('공유할 장소'),
                  const SizedBox(height: 8),
                  _MarkerSelector(
                    enabled: !_isSubmitting,
                    markers: viewModel.myMarkers,
                    value: marker,
                    isLoading: viewModel.isLoadingMarkers,
                    error: viewModel.markersError,
                    onRetry: viewModel.loadMyMarkers,
                    onChanged: (marker) =>
                        setState(() => _selectedMarker = marker),
                  ),
                  if (marker != null) ...[
                    const SizedBox(height: 20),
                    const TNFieldLabel('장소 사진'),
                    const SizedBox(height: 8),
                    _MarkerPhotos(key: ValueKey(marker.id), marker: marker),
                  ],
                  const SizedBox(height: 20),
                  const Row(children: [
                    TNFieldLabel('추천 이유'),
                    SizedBox(width: 4),
                    Text('(선택)', style: TN.bodySm),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                      controller: _contentController,
                      enabled: !_isSubmitting,
                      minLines: 4,
                      maxLines: 6,
                      maxLength: 200,
                      style: const TextStyle(
                          fontSize: 15, height: 1.45, color: TN.onSurface),
                      decoration:
                          tnInputDecoration(hint: '이 장소를 추천하는 이유를 적어보세요.')),
                ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
                style: tnPrimaryButton(height: 52),
                onPressed: _isSubmitting ||
                        viewModel.isLoadingMarkers ||
                        marker == null
                    ? null
                    : _submit,
                child: _isSubmitting
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2)),
                            SizedBox(width: 8),
                            Text('공유하는 중…'),
                          ])
                    : const Text('이야기 공유')),
          ),
        ),
      ]),
    );
  }
}

/// 고른 장소의 사진 미리보기입니다. 이야기에는 이 사진이 자동으로 붙어요.
class _MarkerPhotos extends StatelessWidget {
  const _MarkerPhotos({super.key, required this.marker});
  final CommunityMarker marker;

  static const _gap = 6.0, _height = 104.0;

  @override
  Widget build(BuildContext context) {
    final own = marker.imagePath;
    final ownUrl = own != null && own.startsWith('http') && !isGooglePhotoUrl(own)
        ? own
        : null;
    return LayoutBuilder(builder: (context, box) {
      // 사진마다 Google 출처 글자가 들어갈 만큼만 나눠 보여 줍니다.
      final needed = 40 + MediaQuery.textScalerOf(context).scale(72);
      var fit = 3;
      while (fit > 1 && (box.maxWidth - _gap * (fit - 1)) / fit < needed) {
        fit--;
      }
      return PlacePreviewLoader(
        query: '${marker.title} ${marker.address}',
        // 사진만 쓰므로 별점까지 받지 않고 무료 항목만 요청합니다.
        fetch: (query) => PlaceLookupRepository.shared
            .lookup(query, PlaceLookupRepository.photoFields),
        builder: (context, data) {
          final placeholder = ColoredBox(
              color: TN.secondaryContainer,
              child: Center(
                  child: Icon(placeKeywordIcon(marker.category),
                      size: 24, color: TN.primaryContainer)));
          final photos = <Widget>[
            if (ownUrl != null)
              CachedNetworkImage(
                  imageUrl: ownUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => placeholder,
                  errorWidget: (_, __, ___) => placeholder),
            for (final photo in data.photos)
              LazyPlacePhoto(
                  key: ValueKey(photo.reference),
                  reference: photo.reference,
                  photo: photo,
                  active: true,
                  placeholder: placeholder),
          ].take(fit).toList();
          if (data.loading && photos.isEmpty) {
            return const TNSkeleton(
                label: '장소 사진을 불러오는 중',
                child:
                    TNBlock(_height, width: double.infinity, radius: 12));
          }
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (photos.isNotEmpty) ...[
                  SizedBox(
                    height: _height,
                    child: Row(children: [
                      for (var i = 0; i < photos.length; i++) ...[
                        if (i > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(TN.radiusMd),
                              child: SizedBox.expand(child: photos[i])),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                    photos.isEmpty
                        ? '이 장소의 사진을 찾지 못했어요. 사진 없이 공유할 수 있어요.'
                        : '장소 사진은 지도 정보에서 자동으로 가져와요.',
                    style: TN.bodySm),
              ]);
        },
      );
    });
  }
}

class _MarkerSelector extends StatelessWidget {
  const _MarkerSelector({
    this.enabled = true,
    required this.markers,
    required this.value,
    required this.isLoading,
    required this.onChanged,
    this.error,
    this.onRetry,
  });

  final bool enabled;
  final List<CommunityMarker> markers;
  final CommunityMarker? value;
  final bool isLoading;
  final ValueChanged<CommunityMarker?> onChanged;

  /// 내 장소를 불러오지 못했을 때의 안내입니다. "장소가 없어요"와 구분해 보여 줘요.
  final String? error;
  final VoidCallback? onRetry;

  Future<void> _pick(BuildContext context) async {
    final selected = await showModalBottomSheet<CommunityMarker>(
        context: context,
        sheetAnimationStyle: AppSpring.sheetStyle(context),
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) =>
            CommunityMarkerPicker(markers: markers, selected: value));
    if (selected != null && context.mounted) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const TNSkeleton(
        label: '저장한 장소를 불러오는 중',
        liveRegion: true,
        child: TNBlock(74, width: double.infinity, radius: 16),
      );
    }

    if (error != null && markers.isEmpty) {
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        decoration: TN.card(),
        child: Row(children: [
          const TNLead(Icons.cloud_off_outlined),
          const SizedBox(width: 12),
          Expanded(child: Text(error!, style: TN.bodyMd)),
          if (onRetry != null)
            TextButton(
                style: TextButton.styleFrom(foregroundColor: TN.primary),
                onPressed: enabled ? onRetry : null,
                child: const Text('다시 시도')),
        ]),
      );
    }

    if (markers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: TN.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(children: [
              TNLead(Icons.place_outlined),
              SizedBox(width: 12),
              Expanded(
                child: Text('공유할 장소가 없어요. 먼저 지도에서 장소를 저장해 주세요.',
                    style: TN.bodyMd),
              ),
            ]),
            const SizedBox(height: 12),
            // 글쓰기 창을 닫고 직접 지도 탭을 찾아가지 않아도 되게 바로 이동합니다.
            OutlinedButton.icon(
              style: tnSecondaryButton(),
              onPressed: () => AppTabController.open(context, '/map'),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('지도에서 장소 찾기'),
            ),
          ],
        ),
      );
    }

    final marker = value;
    final keyword = canonicalPlaceKeyword(marker?.category);
    return Semantics(
      button: true,
      child: Material(
        color: TN.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            side: TN.hairline),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => _pick(context) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              TNThumb(
                  icon: marker == null
                      ? Icons.add_location_alt_outlined
                      : placeKeywordIcon(keyword),
                  size: 48,
                  tone: marker == null
                      ? TNTone.neutral
                      : mapKeywordTone(keyword)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(marker?.title ?? '공유할 장소 고르기',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text(
                          marker == null
                              ? '저장한 장소 ${markers.length}곳에서 골라요'
                              : [
                                  if (keyword != null) mapKeywordLabel(keyword),
                                  if (marker.address.trim().isNotEmpty)
                                    marker.address.trim(),
                                ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.bodySm),
                    ]),
              ),
              const SizedBox(width: 12),
              if (marker == null)
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: TN.outline)
              else
                const Text('변경',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TN.primary)),
            ]),
          ),
        ),
      ),
    );
  }
}
