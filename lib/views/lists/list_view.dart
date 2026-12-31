import '../../widgets/onboarding/screen_guide_target.dart';
import '../onboarding/app_guide_view.dart';
import '../../widgets/onboarding/guide_art.dart';
import 'list_collaboration_view.dart';
import '../../widgets/lists/travel_list_card.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import 'marker_info_view.dart';
import '../../design/tripnest_tokens.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class ListPage extends StatefulWidget {
  final int initialFilter;
  const ListPage({super.key, this.initialFilter = 0});

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> with TickerProviderStateMixin {
  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;
  int _filter = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _initializeAnimations();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = context.read<ListViewModel>();
      viewModel.loadLists();
    });
  }

  void _initializeAnimations() {
    // 화면 전환이 이미 움직임을 맡으므로 내용은 바로 보여 줍니다.
    // (0.6초 페이드는 누른 뒤 내용이 늦게 보이는 지연이었습니다.)
    _fadeAnimationController = AnimationController(vsync: this, value: 1);
    _fadeAnimation = _fadeAnimationController;
  }

  @override
  void dispose() {
    _fadeAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TN.canvas,
      floatingActionButton: ScreenGuideTarget(
          guide: FeatureGuide.collaboration,
          priority: -1,
          description:
              '먼저 여행 리스트를 만들어주세요. 리스트를 열고 친구 초대를 누르면 게스트·편집자 역할로 초대할 수 있어요.',
          onTry: () => _showCreateListDialog(context),
          child: FloatingActionButton.extended(
              heroTag: 'create-travel-list',
              tooltip: '리스트 만들기',
              backgroundColor: TN.primary,
              foregroundColor: TN.onPrimary,
              elevation: 2,
              highlightElevation: 4,
              shape: const StadiumBorder(),
              onPressed: () => _showCreateListDialog(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('새 리스트',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w600)))),
      body: SafeArea(
        child: Consumer<ListViewModel>(
          builder: (context, viewModel, child) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _buildAppBar()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 4, TN.pageMargin, 0),
                      child: _buildPageHeader(viewModel),
                    ),
                  ),
                  if (viewModel.isLoading)
                    SliverToBoxAdapter(child: _buildLoadingState())
                  else if (viewModel.errorMessage != null)
                    SliverToBoxAdapter(
                        child: _buildErrorState(viewModel.errorMessage!))
                  else if (viewModel.lists.isEmpty)
                    SliverToBoxAdapter(child: _buildEmptyState())
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 20, TN.pageMargin, 0),
                      sliver: _buildListGrid(viewModel),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton.icon(
                          onPressed: () => AppGuideView.showTopic(context, 2),
                          style: TextButton.styleFrom(
                              foregroundColor: TN.onSurfaceVariant,
                              minimumSize: const Size(48, 44)),
                          icon:
                              const Icon(Icons.help_outline_rounded, size: 18),
                          label: const Text('리스트는 어떻게 사용하나요?',
                              style: TextStyle(fontSize: 13)),
                        ),
                      ),
                    ),
                  ],
                  // 새 리스트 버튼에 가리지 않도록 남기는 여백
                  const SliverToBoxAdapter(child: SizedBox(height: 96)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAppBar() => SizedBox(
        height: 56,
        child: Padding(
          // 하위 화면 뒤로가기 위치는 모든 화면에서 왼쪽 8로 통일합니다.
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            IconButton(
                tooltip: '뒤로 가기',
                onPressed: () => tripNestBack(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
            const Spacer(),
            IconButton(
                tooltip: '리스트 만들기',
                onPressed: () => _showCreateListDialog(context),
                icon: const Icon(Icons.add_rounded)),
          ]),
        ),
      );

  int _count(ListViewModel viewModel, int filter) => viewModel.lists
      .where(
          (list) => filter == 0 || (filter == 1 ? list.isOwner : !list.isOwner))
      .length;

  Widget _buildPageHeader(ListViewModel viewModel) {
    final hasLists = !viewModel.isLoading && viewModel.lists.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
            header: true, child: const Text('내 여행 리스트', style: TN.headlineLg)),
        const SizedBox(height: 4),
        const Text('저장한 여행 리스트를 확인하고 관리해 보세요.', style: TN.bodyMd),
        if (hasLists) ...[
          const SizedBox(height: 20),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            style: TN.bodyLg,
            decoration: InputDecoration(
              hintText: '여행 리스트 검색',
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
                  borderSide: const BorderSide(color: TN.primary, width: 1.5)),
            ),
          ),
          const SizedBox(height: 12),
          _Segmented(
            labels: [
              '전체 ${_count(viewModel, 0)}',
              '내 리스트 ${_count(viewModel, 1)}',
              '공유 리스트 ${_count(viewModel, 2)}',
            ],
            selected: _filter,
            onChanged: (index) => setState(() => _filter = index),
          ),
        ],
      ],
    );
  }

  Widget _buildLoadingState() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Column(children: [
          SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: TN.primary)),
          SizedBox(height: 16),
          Text('리스트를 불러오는 중…', style: TN.bodyMd),
        ]),
      );

  Widget _buildErrorState(String errorMessage) => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 20, TN.pageMargin, 0),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: TN.card(),
          child: Column(children: [
            const Icon(Icons.error_outline_rounded, size: 32, color: TN.error),
            const SizedBox(height: 12),
            const Text('리스트를 불러오지 못했어요', style: TN.headlineSm),
            const SizedBox(height: 6),
            Text(errorMessage, style: TN.bodyMd, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => context.read<ListViewModel>().loadLists(),
              style: OutlinedButton.styleFrom(
                  foregroundColor: TN.onSurface,
                  side: TN.hairline,
                  minimumSize: const Size(120, 44),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd))),
              child: const Text('다시 시도'),
            ),
          ]),
        ),
      );

  Widget _buildEmptyState() => Padding(
        padding: const EdgeInsets.fromLTRB(
            TN.pageMargin, TN.sectionGap, TN.pageMargin, 0),
        child: Column(children: [
          const GuideArt(compact: true),
          const SizedBox(height: 24),
          const Text('첫 여행을 만들어볼까요?',
              textAlign: TextAlign.center, style: TN.headlineMd),
          const SizedBox(height: 8),
          const Text('가고 싶은 장소를 모으고\n친구와 함께 계획해 보세요.',
              textAlign: TextAlign.center, style: TN.bodyMd),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: () => _showCreateListDialog(context),
              style: FilledButton.styleFrom(
                  backgroundColor: TN.primary,
                  foregroundColor: TN.onPrimary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd))),
              icon: const Icon(Icons.add_rounded),
              label: const Text('리스트 만들기',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => AppGuideView.showTopic(context, 2),
            style: TextButton.styleFrom(
                foregroundColor: TN.onSurfaceVariant,
                minimumSize: const Size(48, 44)),
            icon: const Icon(Icons.help_outline_rounded, size: 18),
            label:
                const Text('리스트는 어떻게 사용하나요?', style: TextStyle(fontSize: 13)),
          ),
        ]),
      );

  Widget _buildListGrid(ListViewModel viewModel) {
    final lists = viewModel.lists
        .where((list) =>
            (_filter == 0 || (_filter == 1 ? list.isOwner : !list.isOwner)) &&
            list.name.toLowerCase().contains(_query.trim().toLowerCase()))
        .toList();
    if (lists.isEmpty) {
      return const SliverToBoxAdapter(
          child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text('조건에 맞는 리스트가 없어요.',
                  textAlign: TextAlign.center, style: TN.bodyMd)));
    }
    return SliverList.builder(
        itemCount: lists.length,
        itemBuilder: (context, index) {
          final list = lists[index];
          return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ScreenGuideTarget(
                  guide: list.isOwner ? FeatureGuide.collaboration : null,
                  priority: 1,
                  description:
                      '리스트를 열고 친구 초대를 누르면 함께 편집할 친구를 초대할 수 있어요. 게스트는 읽기만, 편집자는 장소 추가·삭제가 가능해요.',
                  onTry: () =>
                      _showCollaborationDialog(context, list.id, tab: 1),
                  child: TravelListCard(
                    list: list,
                    onTap: () => _showListOptions(context, list.id, viewModel),
                    onOpen: () => Navigator.push(
                        context,
                        AppPageRoute(
                            builder: (_) => MarkerInfoPage(
                                listId: list.id,
                                listName: list.name,
                                collaboratorCount: list.collaboratorCount,
                                onManage: () => _showListOptions(
                                    context, list.id, viewModel),
                                onCollaborate: () => _showCollaborationDialog(
                                    context, list.id,
                                    tab: 1)))),
                  )));
        });
  }

  void _showCreateListDialog(BuildContext context) async {
    final vm = context.read<ListViewModel>();
    final name = await showDialog<String>(
        context: context,
        builder: (_) => const AppTextInputDialog(
            title: '새 리스트 만들기',
            subtitle: '새로운 여행 계획을 시작해 보세요.',
            label: '리스트 이름',
            hint: '리스트 이름을 입력해 주세요',
            submitLabel: '만들기',
            icon: Icons.create_new_folder_outlined));
    if (name == null || !context.mounted) return;
    await vm.createList(name);
    if (context.mounted && vm.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(vm.errorMessage!));
    }
  }

  void _showCollaborationDialog(BuildContext context, String listId,
      {int tab = 0}) {
    Navigator.push(
        context,
        AppPageRoute(
            builder: (_) =>
                ListCollaborationView(listId: listId, initialTab: tab)));
  }

  void _showListOptions(
      BuildContext context, String listId, ListViewModel viewModel) async {
    final isOwner = await viewModel.isOwner(listId);
    if (!context.mounted) return;
    final pageContext = context;
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: '리스트 관리',
              subtitle: '함께하는 친구와 리스트를 관리해 보세요.',
              children: [
                AppSheetOption(
                    title: '함께하는 친구 관리',
                    subtitle: '친구를 초대하고 역할을 정해요.',
                    icon: Icons.group_outlined,
                    onTap: () {
                      Navigator.pop(sheet);
                      _showCollaborationDialog(pageContext, listId);
                    }),
                if (isOwner)
                  AppSheetOption(
                      title: '리스트 삭제',
                      subtitle: '삭제한 리스트는 되돌릴 수 없어요.',
                      icon: Icons.delete_outline,
                      destructive: true,
                      onTap: () async {
                        Navigator.pop(sheet);
                        final confirm =
                            await _showDeleteConfirmDialog(pageContext);
                        if (confirm == true) await viewModel.deleteList(listId);
                      }),
              ],
            ));
  }

  Future<bool?> _showDeleteConfirmDialog(BuildContext context) =>
      showDialog<bool>(
          context: context,
          builder: (_) => const AppConfirmDialog(
              title: '리스트를 삭제할까요?',
              message: '리스트에 담긴 장소 정보와 함께 편집하던 권한이 모두 사라져요. 삭제하면 되돌릴 수 없어요.',
              confirmLabel: '삭제',
              destructive: true,
              icon: Icons.delete_outline));
}

// ================================
// 프리미엄 리스트 카드 컴포넌트

/// 리스트 필터용 세그먼트 컨트롤(4px 트랙 · 흰 선택 칸)입니다.
class _Segmented extends StatelessWidget {
  const _Segmented(
      {required this.labels, required this.selected, required this.onChanged});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                selected: selected == i,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: TN.stateChange,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == i ? TN.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: selected == i
                          ? Border.all(color: TN.outlineVariant)
                          : null,
                    ),
                    child: Text(labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: selected == i
                                ? TN.onSurface
                                : TN.onSurfaceVariant)),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
}
