import '../../services/location/location_access.dart';
import '../../widgets/location/ensure_location.dart';
import '../../widgets/planner/planner_session_navigator.dart';
import '../../widgets/planner/ai_answer_text.dart';
import '../../models/planner/place_answer_section.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../widgets/planner/planner_place_card.dart';
import '../../viewmodels/planner/chat_recommendation_viewmodel.dart';
import '../../design/app_design.dart';
import '../../design/tripnest_tokens.dart';
import '../../design/app_springs.dart';
import '../../widgets/planner/ai_consent_sheet.dart';
import '../../widgets/planner/theme_trip_sheet.dart';
import '../../widgets/planner/trip_options_sheet.dart';
import '../../widgets/planner/recent_trip_section.dart';
import '../../viewmodels/map/mapsample_viewmodel.dart';
import '../markers/markercreationscreen_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class ChatRecommendationScreen extends StatefulWidget {
  const ChatRecommendationScreen(
      {super.key, this.ensureConsent = ensureAiConsent});

  /// AI에 정보를 보내도 되는지 확인합니다.
  final Future<bool> Function(BuildContext context) ensureConsent;

  @override
  State<ChatRecommendationScreen> createState() =>
      _ChatRecommendationScreenState();
}

class _ChatRecommendationScreenState extends State<ChatRecommendationScreen>
    with TickerProviderStateMixin {
  final _plannerNavigatorKey = GlobalKey<NavigatorState>();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _checkingConsent = false;

  /// 확인하는 동안 다시 눌러도 동의 창이 두 번 열리지 않게 합니다.
  Future<bool> _ensureConsent() async {
    if (_checkingConsent) return false;
    _checkingConsent = true;
    try {
      return await widget.ensureConsent(context);
    } finally {
      _checkingConsent = false;
    }
  }

  // 새 질문과 AI 응답이 보이도록 대화의 마지막으로 이동합니다.
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _scheduleScrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scrollToBottom();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final vm = ChatRecommendationViewModel();
        // 생성 직후 바로 로드
        vm.loadRecentRecommendations();
        vm.loadPendingDrafts();
        return vm;
      },
      child: Consumer<ChatRecommendationViewModel>(
        builder: (context, vm, child) {
          return Scaffold(
            backgroundColor: TN.canvas,
            body: ColoredBox(
              color: TN.canvas,
              child: SafeArea(
                child: Column(
                  children: [
                    _buildAppBar(context, vm),
                    Expanded(
                      child: PlannerSessionNavigator(
                        navigatorKey: _plannerNavigatorKey,
                        home: _buildModeSelectionScreen(context, vm),
                        chat: vm.messages.isEmpty
                            ? null
                            // 답변을 기다리는 동안에는 시스템 뒤로가기·스와이프도
                            // 확인을 거치게 해 질문이 모르게 취소되지 않게 합니다.
                            : PopScope(
                                canPop: !vm.isLoading,
                                onPopInvokedWithResult: (didPop, _) async {
                                  if (didPop) return;
                                  if (await _confirmLeaveWhileLoading(
                                          context) &&
                                      mounted) {
                                    _plannerNavigatorKey.currentState?.pop();
                                  }
                                },
                                child: _buildChatScreen(context, vm)),
                        onLeaveChat: () => _leaveChat(context, vm),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 대화 화면 머리말에 보일 조건 요약(예: 강릉 · 맛집 · 1박 2일)입니다.
  String? _sessionSummary(ChatRecommendationViewModel vm) {
    final first = vm.messages
        .firstWhere((m) => m['role'] == 'user', orElse: () => const {})['text']
        ?.trim();
    if (first == null || first.isEmpty) return null;
    final details = first
        .split('\n')
        .where((line) =>
            RegExp(r'^(지역|테마|동행|숙소|분위기|기간)\s*:').hasMatch(line.trim()))
        .map((line) => line.substring(line.indexOf(':') + 1).trim())
        .where((value) => value.isNotEmpty)
        .map((value) => value == 'Seoul' ? '서울' : value)
        .toList();
    if (details.isNotEmpty) return details.take(3).join(' · ');
    final line = first.split('\n').first;
    return line.length > 24 ? '${line.substring(0, 24)}…' : line;
  }

  Widget _buildAppBar(BuildContext context, ChatRecommendationViewModel vm) {
    final inChat = vm.messages.isNotEmpty;
    final summary = inChat ? _sessionSummary(vm) : null;
    Future<void> back() async {
      // 대화 화면이면 플래너 첫 화면으로, 첫 화면이면 이전 화면으로 나갑니다.
      final navigator = _plannerNavigatorKey.currentState;
      if (navigator != null && navigator.canPop()) {
        if (vm.isLoading && !await _confirmLeaveWhileLoading(context)) {
          return;
        }
        navigator.pop();
        return;
      }
      if (context.mounted) Navigator.pop(context);
    }

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        border: inChat
            ? const Border(bottom: BorderSide(color: Color(0xFFE8E8E9)))
            : null,
      ),
      child: Row(children: [
        IconButton(
            tooltip: '뒤로 가기',
            onPressed: back,
            color: TN.onSurface,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
        Expanded(
          child: inChat
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('AI 여행 플래너',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    if (summary != null)
                      Text(summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.bodySm),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        if (inChat)
          IconButton(
            tooltip: '대화 초기화',
            onPressed: () => _showResetDialog(context, vm),
            color: TN.onSurface,
            icon: const Icon(Icons.restart_alt_rounded),
          )
        else
          const SizedBox(width: 48),
      ]),
    );
  }

  Future<bool> _confirmLeaveWhileLoading(BuildContext context) async =>
      await showDialog<bool>(
          context: context,
          builder: (_) => const AppConfirmDialog(
              title: '답변을 기다리는 중이에요',
              message: '지금 나가면 이 질문은 취소되고 기록에 남지 않아요.',
              confirmLabel: '나가기',
              icon: Icons.hourglass_top_rounded)) ==
      true;

  /// 대화 화면을 떠날 때 대화가 사라진 게 아니라 기록에 있다는 것을 알려 줍니다.
  void _leaveChat(BuildContext context, ChatRecommendationViewModel vm) {
    final saved = vm.messages.length > 1 &&
        !vm.isLoading &&
        !vm.saving &&
        vm.recoveryError == null;
    vm.resetChat();
    if (!saved || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnackBar('대화는 최근 추천 기록에 저장돼 있어요. 언제든 다시 열 수 있어요.'));
  }

  void _showResetDialog(
      BuildContext context, ChatRecommendationViewModel vm) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => const AppConfirmDialog(
            title: '대화를 초기화할까요?',
            message: '지금 대화를 끝내고 모드 선택 화면으로 돌아가요.',
            confirmLabel: '초기화',
            icon: Icons.refresh_rounded));
    if (confirmed == true && context.mounted) vm.reset();
  }

  // _buildModeSelectionScreen 메서드 수정
  Widget _buildModeSelectionScreen(
      BuildContext context, ChatRecommendationViewModel vm) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 4, TN.pageMargin, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.auto_awesome, size: 14, color: TN.primary),
                  SizedBox(width: 4),
                  Text('AI 여행 플래너',
                      style: TextStyle(
                          fontSize: 12,
                          height: 16 / 12,
                          fontWeight: FontWeight.w600,
                          color: TN.primary)),
                ]),
                const SizedBox(height: 4),
                const Text('어떤 여행을 계획할까요?', style: TN.headlineLg),
                const SizedBox(height: 4),
                const Text('취향에 맞는 여행을 계획해요.', style: TN.bodyMd),
                if (vm.recoveryError != null)
                  TextButton(
                      onPressed: vm.loadPendingDrafts,
                      child: Text('${vm.recoveryError} 다시 시도')),
                if (vm.recoveredDrafts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text('미저장 추천 복구', style: TN.headlineSm),
                  const SizedBox(height: 2),
                  const Text('이 기기에 보관된 답변이에요. 선택하면 복구하고 저장을 다시 시도해요.',
                      style: TN.bodySm),
                  for (final draft in vm.recoveredDrafts)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.restore_rounded),
                      title: Text(
                          (draft['payload'] as Map)['p_title']?.toString() ??
                              '미저장 추천',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: vm.saving ? null : () => vm.restoreDraft(draft),
                    ),
                ],
                const SizedBox(height: 24),
                _QuickStartGrid(
                  onThemeSelect: () async {
                    if (!await _ensureConsent() ||
                        !context.mounted) {
                      return;
                    }
                    final request = await showModalBottomSheet<String>(
                      context: context,
                      sheetAnimationStyle: AppSpring.sheetStyle(context),
                      isScrollControlled: true,
                      useSafeArea: true,
                      // 손잡이는 시트 안에서 시안 크기(36×4)로 직접 그려요.
                      showDragHandle: false,
                      builder: (_) => const ThemeTripSheet(),
                    );
                    if (!context.mounted || request == null || vm.isLoading) {
                      return;
                    }
                    vm.startNewSession('place',
                        menu: 'theme',
                        category: RegExp(r'^테마: 맛집$', multiLine: true)
                                .hasMatch(request)
                            ? '맛집'
                            : '여행');
                    vm.sendMessage(request);
                  },
                  onSelect: (title, {bool isNearby = false}) async {
                    if (!await _ensureConsent() ||
                        !context.mounted) {
                      return;
                    }
                    final mode = isNearby
                        ? TripOptionsMode.nearby
                        : title == '스테이 & 무드'
                            ? TripOptionsMode.stay
                            : TripOptionsMode.companion;
                    final request = await showModalBottomSheet<String>(
                      context: context,
                      sheetAnimationStyle: AppSpring.sheetStyle(context),
                      isScrollControlled: true,
                      useSafeArea: true,
                      // 손잡이는 시트 안에서 시안 크기(36×4)로 직접 그려요.
                      showDragHandle: false,
                      builder: (_) => TripOptionsSheet(
                        mode: mode,
                        // 못 쓰게 되면 시트가 지역을 직접 입력하게 안내합니다.
                        locate: () async =>
                            await ensureLocation(context, guide: false) ==
                                    LocationStatus.ready
                                ? vm.getPlannerLocation()
                                : null,
                      ),
                    );
                    if (!context.mounted || request == null || vm.isLoading) {
                      return;
                    }
                    vm.startNewSession('place', menu: mode.name);
                    vm.sendMessage(request);
                  },
                ),
                if (vm.recentRecommendations.isNotEmpty) ...[
                  const SizedBox(height: TN.sectionGap),
                  RecentTripSection(
                    latest: vm.recentRecommendations.first,
                    history: vm.tripHistory,
                    onNew: vm.resetChat,
                    loadRecord: vm.fetchTripRecord,
                    onSelect: vm.loadRecentRecommendation,
                  ),
                ],
              ],
            ),
          ),
        ),
        // 입력창을 Expanded 외부(Column 하단)에 배치하여 고정
        ..._saveStatus(vm),
        _PremiumInputArea(
          controller: _controller,
          hint: '여행하고 싶은 곳을 알려 주세요.',
          onSend: () => _sendMessage(context, vm),
        ),
      ],
    );
  }

  Widget _buildChatScreen(
      BuildContext context, ChatRecommendationViewModel vm) {
    final isPreparingResponse = vm.isLoading &&
        vm.messages.isNotEmpty &&
        vm.messages.last['role'] == 'bot' &&
        (vm.messages.last['text']?.trim().isEmpty ?? true);

    if (isPreparingResponse) {
      _scheduleScrollToBottom();
    }

    // 답변을 받을 빈 봇 메시지는 준비 중 말풍선으로 대체해 중복 표시를 막습니다.
    final visibleMessageCount =
        vm.messages.length - (isPreparingResponse ? 1 : 0);

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 20, TN.pageMargin, 20),
            physics: const BouncingScrollPhysics(),
            itemCount: visibleMessageCount + (isPreparingResponse ? 1 : 0),
            itemBuilder: (context, index) {
              if (isPreparingResponse && index == visibleMessageCount) {
                return const _LoadingIndicator();
              }

              final msg = vm.messages[index];
              final isUser = msg['role'] == 'user';
              return _ChatMessageBubble(
                message: msg['text']!,
                isUser: isUser,
                messageIndex: index,
                vm: vm,
              );
            },
          ),
        ),
        ..._saveStatus(vm),
        _PremiumInputArea(
          controller: _controller,
          hint: '조건을 더 알려 주세요',
          onSend: () => _sendMessage(context, vm),
        ),
      ],
    );
  }

  List<Widget> _saveStatus(ChatRecommendationViewModel vm) => [
        if (vm.recoveryError != null)
          TextButton(
            onPressed: vm.loadPendingDrafts,
            child: Text(vm.recoveryError!),
          ),
        if (vm.saveError != null)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(vm.saveError!, style: AppDesign.caption),
                  Wrap(spacing: 8, children: [
                    if (vm.saveConflict) ...[
                      TextButton(
                          onPressed: vm.saving ? null : vm.showLatestConflict,
                          child: const Text('최신 기록 보기')),
                      TextButton(
                          onPressed: vm.saving ? null : vm.saveConflictAsCopy,
                          child: const Text('내 답변 별도 저장')),
                    ] else
                      TextButton(
                          onPressed: vm.saving ? null : vm.retrySave,
                          child: const Text('다시 저장')),
                  ]),
                ],
              )),
        if (vm.saving) const LinearProgressIndicator(),
      ];

  void _sendMessage(
      BuildContext context, ChatRecommendationViewModel vm) async {
    if (vm.isLoading || vm.saving) return;
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      // 동의하지 않으면 쓰던 질문을 그대로 남겨 둡니다.
      if (!await _ensureConsent() || !context.mounted) return;
      if (!await vm.prepareNextMessage() || !context.mounted) return;
      if (_controller.text.trim() == text) _controller.clear();
      vm.sendMessage(text);
      FocusScope.of(context).unfocus();
      _scheduleScrollToBottom();

      // 입력창이 닫히는 애니메이션 뒤에도 마지막 메시지가 보이게 한 번 더 맞춥니다.
      Future<void>.delayed(const Duration(milliseconds: 260), () {
        if (mounted) {
          _scrollToBottom();
        }
      });
    }
  }
}

class _QuickStartGrid extends StatelessWidget {
  final Function(String preset, {bool isNearby}) onSelect;
  final VoidCallback onThemeSelect;
  const _QuickStartGrid({required this.onSelect, required this.onThemeSelect});

  // (화면 제목, 설명, 내부 메뉴 이름, 아이콘, 근처 여부)
  static const _items = [
    ('근처 명소', '내 주변 인기 장소', '근처 명소', Icons.near_me_outlined, true),
    ('테마 여행', '힐링 · 맛집 · 카페', '테마 여행', Icons.spa_outlined, false),
    ('감성 숙소와 공간', '독채 · 한옥 · 전망', '스테이 & 무드', Icons.cottage_outlined,
        false),
    ('함께하는 여행', '친구 · 가족과 함께', '함께하는 여행', Icons.diversity_3_outlined,
        false),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth < 300 || scale > 1.4 ? 1 : 2;
      const gap = 12.0;
      // 글자가 두 줄이 되거나 커져도 넘치지 않게 높이를 내용에 맞추고,
      // 같은 줄의 카드끼리는 높이를 같게 합니다.
      return Column(children: [
        for (var i = 0; i < _items.length; i += columns) ...[
          if (i > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + columns; j++) ...[
                    if (j > i) const SizedBox(width: gap),
                    Expanded(child: _card(_items[j])),
                  ],
                ]),
          ),
        ],
      ]);
    });
  }

  Widget _card((String, String, String, IconData, bool) item) => Container(
      constraints: const BoxConstraints(minHeight: 148),
      decoration: TN.card(),
      child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(TN.radiusLg),
            onTap: item.$3 == '테마 여행'
                ? onThemeSelect
                : () => onSelect(item.$3, isNearby: item.$5),
            child: Padding(
              padding: const EdgeInsets.all(TN.cardPadding),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                          color: TN.surfaceContainerLow,
                          borderRadius:
                              BorderRadius.circular(TN.radiusMd)),
                      child: Icon(item.$4,
                          size: 22, color: TN.primary),
                    ),
                    const SizedBox(height: 10),
                    Text(item.$1,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text(item.$2,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                  ]),
            ),
          )),
    );
}

/// AI 쪽 메시지 앞에 붙는 작은 아이콘입니다.
class _AiAvatar extends StatelessWidget {
  const _AiAvatar();
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
              color: TN.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.auto_awesome, size: 18, color: TN.primary),
        ),
      );
}

const _bubbleRadius = Radius.circular(16);
const _bubbleTail = Radius.circular(6);

// ================================
// 채팅 메시지 버블
// ================================
class _ChatMessageBubble extends StatelessWidget {
  final String message;
  final bool isUser;
  final int messageIndex;
  final ChatRecommendationViewModel vm;

  const _ChatMessageBubble({
    required this.message,
    required this.isUser,
    required this.messageIndex,
    required this.vm,
  });

  Future<void> _savePlaceToMap(
      BuildContext context, Map<String, dynamic> place) async {
    try {
      final position = await vm.positionOf(place);
      if (!context.mounted) return;
      if (position == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('장소 위치를 찾지 못했어요.'));
        return;
      }
      final (:lat, :lng) = position;
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        AppPageRoute(
          motion: AppMotion.editor,
          builder: (_) => MarkerCreationScreen(
            initialTitle: place['name'] ?? place['title'] ?? '',
            initialAddress: place['address'] ?? '',
            initialPlaceId: place['placeId']?.toString(),
            initialLatLng: LatLng(lat, lng),
          ),
        ),
      );
      if (!context.mounted || result == null) return;
      final mapViewModel = context.read<MapSampleViewModel>();
      final saved = await mapViewModel.addMarker(
        title: result['title'] as String?,
        snippet: result['snippet'] as String?,
        position: LatLng(lat, lng),
        keyword: result['keyword'] as String,
        address: result['address'] as String? ?? '',
        listId: result['listId'] as String?,
        onTapCallback: (markerId) => mapViewModel.onMarkerTapped(markerId),
      );
      if (!context.mounted) return;
      if (saved) vm.markPlaceSaved(place);
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(saved
            ? "${result['displayTitle']}을(를) 지도에 저장했어요."
            : '장소를 저장하지 못했어요. 다시 시도해 주세요.'),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar('장소를 저장하지 못했어요. 다시 시도해 주세요.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxBubble = MediaQuery.sizeOf(context).width * .78;
    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Align(
          alignment: Alignment.centerRight,
          child: Semantics(
            label: '내 메시지',
            child: Container(
              constraints: BoxConstraints(maxWidth: maxBubble),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: const BoxDecoration(
                color: TN.primary,
                borderRadius: BorderRadius.only(
                    topLeft: _bubbleRadius,
                    topRight: _bubbleRadius,
                    bottomLeft: _bubbleRadius,
                    bottomRight: _bubbleTail),
              ),
              child: Text(message,
                  style: const TextStyle(
                      fontSize: 14, height: 21 / 14, color: Colors.white)),
            ),
          ),
        ),
      );
    }
    final sections =
        splitPlaceAnswer(message, vm.placesForMessage(messageIndex));
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _AiAvatar(),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final section in sections) ...[
                if (section.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: TN.outlineVariant),
                        borderRadius: const BorderRadius.only(
                            topLeft: _bubbleRadius,
                            topRight: _bubbleRadius,
                            bottomLeft: _bubbleTail,
                            bottomRight: _bubbleRadius),
                      ),
                      child: AiAnswerText(
                        text: section.text,
                        hasPlaceCard: section.place != null,
                      ),
                    ),
                  ),
                if (section.place != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PlannerPlaceCard(
                      place: section.place!,
                      onAdd: () => _savePlaceToMap(context, section.place!),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ]),
    );
  }
}

// ================================
// 답변 준비 중 표시
// ================================
class _LoadingIndicator extends StatefulWidget {
  const _LoadingIndicator();
  @override
  State<_LoadingIndicator> createState() => _LoadingIndicatorState();
}

class _LoadingIndicatorState extends State<_LoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _dots.stop();
      _dots.value = 1;
    } else if (!_dots.isAnimating) {
      _dots.repeat();
    }
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  Widget _dot(int i) => AnimatedBuilder(
        animation: _dots,
        builder: (_, __) {
          final t = (_dots.value * 3 - i) % 3;
          final opacity = t < 1 ? .4 + .6 * (1 - (t - .5).abs() * 2) : .4;
          return Opacity(
            opacity: opacity.clamp(.4, 1.0),
            child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    color: TN.primary, shape: BoxShape.circle)),
          );
        },
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(children: [
          const _AiAvatar(),
          const SizedBox(width: 8),
          Flexible(
            child: Semantics(
              liveRegion: true,
              label: 'AI가 답변을 준비하고 있어요',
              child: ExcludeSemantics(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: TN.outlineVariant),
                    borderRadius: const BorderRadius.only(
                        topLeft: _bubbleRadius,
                        topRight: _bubbleRadius,
                        bottomLeft: _bubbleTail,
                        bottomRight: _bubbleRadius),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _dot(0),
                    const SizedBox(width: 6),
                    _dot(1),
                    const SizedBox(width: 6),
                    _dot(2),
                    const SizedBox(width: 10),
                    const Flexible(
                        child: Text('AI가 답변을 준비하고 있어요', style: TN.bodySm)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      );
}

// ================================
// 입력 영역
// ================================
class _PremiumInputArea extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final String hint;
  const _PremiumInputArea(
      {required this.controller,
      required this.onSend,
      this.hint = '여행하고 싶은 곳을 알려 주세요.'});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 12, TN.pageMargin, 12),
        decoration: const BoxDecoration(
            color: TN.canvas,
            border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: TN.outlineVariant),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
                child: TextField(
              controller: controller,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              minLines: 1,
              maxLines: 4,
              style: const TextStyle(fontSize: 15, color: TN.onSurface),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle:
                    const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
              ),
            )),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final ready = value.text.trim().isNotEmpty;
                  return IconButton.filled(
                    tooltip: '메시지 보내기',
                    onPressed: onSend,
                    style: IconButton.styleFrom(
                        backgroundColor:
                            ready ? TN.primary : const Color(0xFFE8E8E9),
                        foregroundColor:
                            ready ? Colors.white : TN.onSurfaceVariant,
                        fixedSize: const Size(40, 40),
                        minimumSize: const Size(40, 40)),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                  );
                },
              ),
            ),
          ]),
        ),
      );
}
