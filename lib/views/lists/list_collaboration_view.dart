import 'package:fluttertrip/widgets/places/photo_credit.dart';
import '../../widgets/onboarding/screen_guide_target.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/lists/collaborator_viewmodel.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/notifications/push_permission.dart';
import '../../widgets/common/reference_design.dart';
import '../../design/tripnest_tokens.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class ListCollaborationView extends StatelessWidget {
  const ListCollaborationView(
      {super.key,
      required this.listId,
      this.initialTab = 0,
      this.createViewModel});
  final String listId;

  /// 0: 멤버, 1: 친구 초대. '친구 초대' 버튼으로 들어오면 바로 초대 탭을 엽니다.
  final int initialTab;

  /// 테스트에서 가짜 ViewModel을 넣을 때 씁니다.
  final CollaboratorViewModel Function()? createViewModel;

  // 리스트마다 공동 편집자가 다르므로 화면을 열 때마다 새로 만들고,
  // 화면을 닫으면 Provider가 정리합니다. 이전 리스트의 목록이 남지 않아요.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => (createViewModel ?? CollaboratorViewModel.new)(),
        child: _ListCollaborationBody(listId: listId, initialTab: initialTab),
      );
}

class _ListCollaborationBody extends StatefulWidget {
  const _ListCollaborationBody({required this.listId, this.initialTab = 0});
  final String listId;
  final int initialTab;
  @override
  State<_ListCollaborationBody> createState() => _ListCollaborationViewState();
}

class _ListCollaborationViewState extends State<_ListCollaborationBody> {
  late CollaboratorViewModel vm;
  bool loading = true, busy = false;
  late int tab = widget.initialTab;
  @override
  void initState() {
    super.initState();
    vm = context.read<CollaboratorViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    await vm.loadListOwner(widget.listId);
    await vm.getCollaborators(widget.listId);
    await vm.getFriends(widget.listId);
    if (!mounted) return;
    setState(() => loading = false);
    // '친구 초대'로 들어왔다면 불러온 뒤 바로 초대 시트를 열어요(한 번만).
    if (tab == 1) {
      tab = 0;
      if (vm.isCurrentUserOwner) _openInviteSheet();
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(text));
    }
  }

  Future<void> _invite(Map<String, String> friend, String role) async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await vm.addCollaborator(widget.listId, friend['nickname']!,
        role: role);
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) {
      _message(vm.errorMessage ?? '초대하지 못했어요.');
      return;
    }
    // 초대는 되돌릴 수 있어서 확인 다이얼로그 대신 되돌리기 스낵바를 띄웁니다.
    final userId = friend['id'];
    final name = friend['nickname'] ?? '친구';
    final label = role == 'editor' ? '편집자' : '게스트';
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final shown = messenger.showSnackBar(appSnackBar(
        '$name님을 $label로 초대했어요',
        kind: AppSnackKind.success,
        icon: Icons.person_add_alt_1_rounded,
        actionLabel: userId == null ? null : '되돌리기',
        duration: const Duration(seconds: 4),
        onAction: userId == null
            ? null
            : () async {
                final undone =
                    await vm.removeCollaborator(widget.listId, userId);
                messenger.showSnackBar(
                    appSnackBar(undone ? '초대를 취소했어요.' : '초대를 취소하지 못했어요.'));
              },
      ));
    // 되돌리기를 가리지 않도록 안내가 사라진 뒤에 알림을 권합니다.
    final reason = await shown.closed;
    if (!mounted || reason == SnackBarClosedReason.action) return;
    await askPushPermission(context, PushMoment.list);
  }

  /// 친구 선택 · 역할 선택 · 초대를 한 시트에서 끝냅니다.
  Future<void> _openInviteSheet() async {
    if (loading || busy || !vm.isCurrentUserOwner) return;
    String? selectedId;
    var role = 'guest';
    var query = '';
    final result =
        await showAppSheet<({Map<String, String> friend, String role})>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(builder: (context, update) {
        final friends = vm.friends
            .where((f) => (f['nickname'] ?? '')
                .toLowerCase()
                .contains(query.trim().toLowerCase()))
            .toList();
        Map<String, String>? found;
        for (final f in vm.friends) {
          if (f['id'] == selectedId) found = f;
        }
        final selected = found;
        return AppSheet(
          title: '함께 여행할 친구 선택',
          subtitle: '이미 참여 중인 친구는 목록에 표시되지 않아요.',
          footer: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(sheet, (friend: selected, role: role)),
              style: FilledButton.styleFrom(
                  backgroundColor: TN.primary,
                  foregroundColor: TN.onPrimary,
                  disabledBackgroundColor: TN.primary.withValues(alpha: .38),
                  disabledForegroundColor: TN.onPrimary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd)),
                  textStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
              child: Text(selected == null
                  ? '초대할 친구를 골라 주세요'
                  : '${selected['nickname']}님 초대'),
            ),
          ),
          children: [
            if (vm.friends.isEmpty)
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Text('초대할 수 있는 친구가 없어요.',
                      textAlign: TextAlign.center, style: TN.bodyMd))
            else ...[
              TextField(
                onChanged: (value) => update(() => query = value),
                textInputAction: TextInputAction.search,
                style: TN.bodyMd.copyWith(color: TN.onSurface),
                decoration: InputDecoration(
                  hintText: '친구 이름 검색',
                  hintStyle:
                      const TextStyle(fontSize: 14, color: Color(0xFF6B7276)),
                  prefixIcon: const Icon(Icons.search_rounded,
                      size: 20, color: TN.onSurfaceVariant),
                  filled: true,
                  fillColor: TN.surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: TN.hairline),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide:
                          const BorderSide(color: TN.primary, width: 1.5)),
                ),
              ),
              const SizedBox(height: 12),
              if (friends.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('검색 결과가 없어요.',
                        textAlign: TextAlign.center, style: TN.bodyMd))
              else
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: TN.card(),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(children: [
                      for (var i = 0; i < friends.length; i++) ...[
                        if (i > 0)
                          const Divider(
                              height: 1,
                              thickness: 1,
                              color: Color(0xFFE8E8E9)),
                        _friendOption(friends[i],
                            selected: friends[i]['id'] == selectedId,
                            onTap: () =>
                                update(() => selectedId = friends[i]['id'])),
                      ],
                    ]),
                  ),
                ),
              const SizedBox(height: 16),
              const Text('역할',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: TN.onSurface)),
              const SizedBox(height: 8),
              _RoleSegment(
                  role: role, onChanged: (value) => update(() => role = value)),
            ],
          ],
        );
      }),
    );
    if (result != null && mounted) await _invite(result.friend, result.role);
  }

  Widget _friendOption(Map<String, String> friend,
          {required bool selected, required VoidCallback onTap}) =>
      Semantics(
        selected: selected,
        button: true,
        label: friend['nickname'],
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              _Avatar(name: friend['nickname'] ?? '', size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(friend['nickname'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.titleMd),
                      const Text('함께 여행하는 친구', style: TN.bodySm),
                    ]),
              ),
              AnimatedContainer(
                duration: TN.stateChange,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: selected ? TN.primary : TN.outline,
                      width: selected ? 6 : 1.5),
                ),
              ),
            ]),
          ),
        ),
      );

  Future<void> _changeRole(String userId, String role) async {
    if (busy || !vm.isCurrentUserOwner) return;
    setState(() => busy = true);
    final ok = await vm.changeRole(widget.listId, userId, role);
    if (!mounted) return;
    setState(() => busy = false);
    _message(ok ? '역할을 바꿨어요.' : '역할을 바꾸지 못했어요.');
  }

  Future<void> _remove(String id, String name) async {
    if (busy) return;
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
            title: '$name님을 내보낼까요?',
            message: '이 친구는 더 이상 이 리스트를 편집할 수 없어요.',
            confirmLabel: '내보내기',
            destructive: true,
            icon: Icons.person_remove_outlined));
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    final ok = await vm.removeCollaborator(widget.listId, id);
    if (!mounted) return;
    setState(() => busy = false);
    _message(ok ? '친구를 리스트에서 내보냈어요.' : '변경하지 못했어요. 다시 시도해 주세요.');
  }

  @override
  Widget build(BuildContext context) {
    context.watch<CollaboratorViewModel>();
    final lists = context
        .watch<ListViewModel>()
        .lists
        .where((l) => l.id == widget.listId);
    final list = lists.isEmpty ? null : lists.first;
    final members =
        vm.collaborators.where((m) => m.userId != vm.listOwnerId).toList();
    final memberCount = members.length + (vm.listOwnerId == null ? 0 : 1);
    final ownerIsMe =
        vm.listOwnerId != null && vm.listOwnerId == vm.currentUserId;
    return Scaffold(
      backgroundColor: TN.canvas,
      appBar: AppBar(
        backgroundColor: TN.canvas,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        toolbarHeight: 56,
        foregroundColor: TN.onSurface,
        leading: IconButton(
            tooltip: '뒤로 가기',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20)),
        title: const Text('함께하는 친구', style: TN.headlineSm),
      ),
      body: SafeArea(
          top: false,
          child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      TN.pageMargin, 12, TN.pageMargin, TN.sectionGap),
                  children: [
                    // ── 리스트 요약 ──
                    Container(
                      padding: const EdgeInsets.all(TN.cardPadding),
                      decoration: TN.card(),
                      child: PhotoCreditScope(
                          child: Row(children: [
                        ReferencePhoto(
                            title: list?.coverTitle ?? '',
                            width: 52,
                            height: 52),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              const Text('여행 리스트', style: TN.labelMd),
                              const SizedBox(height: 2),
                              Text(list?.name ?? '여행 리스트',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TN.headlineSm),
                              const SizedBox(height: 2),
                              Text(
                                  '${list?.markerCount ?? 0}개의 장소 · $memberCount명의 멤버',
                                  style: TN.bodySm),
                              const PhotoCredit(),
                            ])),
                      ])),
                    ),
                    if (vm.isCurrentUserOwner) ...[
                      const SizedBox(height: 16),
                      ScreenGuideTarget(
                        guide: FeatureGuide.collaboration,
                        showOnArrival: !loading,
                        onTry: _openInviteSheet,
                        child: SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed:
                                loading || busy ? null : _openInviteSheet,
                            style: FilledButton.styleFrom(
                                backgroundColor: TN.primary,
                                foregroundColor: TN.onPrimary,
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(TN.radiusMd)),
                                textStyle: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                            icon: const Icon(Icons.person_add_alt_1_outlined,
                                size: 20),
                            label: const Text('친구 초대하기'),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: TN.sectionGap),
                    Semantics(
                        header: true,
                        child: Text('멤버 $memberCount', style: TN.headlineMd)),
                    const SizedBox(height: 8),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                            child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.5, color: TN.primary))),
                      )
                    else
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: TN.card(),
                        child: Material(
                          type: MaterialType.transparency,
                          child: Column(children: [
                            _member(
                                vm.listOwnerNickname ?? '리스트 소유자', '리스트 소유자',
                                owner: true, me: ownerIsMe),
                            for (final m in members) ...[
                              const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Color(0xFFE8E8E9)),
                              _member(m.nickname,
                                  m.role == 'editor' ? '장소 추가·삭제 가능' : '읽기 전용',
                                  me: m.userId == vm.currentUserId,
                                  role: m.role == 'editor' ? 'editor' : 'guest',
                                  changeRole: vm.isCurrentUserOwner
                                      ? (role) => _changeRole(m.userId, role)
                                      : null,
                                  remove: vm.isCurrentUserOwner &&
                                          m.userId != vm.currentUserId
                                      ? () => _remove(m.userId, m.nickname)
                                      : null),
                            ],
                          ]),
                        ),
                      ),
                    const SizedBox(height: 20),
                    // ── 역할 안내 ──
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                          color: TN.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(TN.radiusMd)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 18, color: TN.primary),
                              SizedBox(width: 8),
                              Text('역할 안내', style: TN.labelLg),
                            ]),
                            const SizedBox(height: 8),
                            Text.rich(
                                const TextSpan(children: [
                                  TextSpan(
                                      text: '게스트',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: TN.onSurface)),
                                  TextSpan(text: ' · 리스트를 보기만 할 수 있어요.\n'),
                                  TextSpan(
                                      text: '편집자',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: TN.onSurface)),
                                  TextSpan(
                                      text: ' · 장소를 추가하고 삭제할 수 있어요.\n'
                                          '초대한 뒤에 언제든 역할을 바꿀 수 있어요.'),
                                ]),
                                style: TN.bodySm.copyWith(height: 1.6)),
                          ]),
                    ),
                    if (vm.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextButton(
                            onPressed: _load,
                            style: TextButton.styleFrom(
                                foregroundColor: TN.primary),
                            child: const Text('정보를 불러오지 못했어요. 다시 시도')),
                      ),
                  ]))),
    );
  }

  Widget _member(String name, String subtitle,
      {bool owner = false,
      bool me = false,
      String? role,
      VoidCallback? remove,
      ValueChanged<String>? changeRole}) {
    final roleLabel = role == 'editor' ? '편집자' : '게스트';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 10, remove == null ? 16 : 4, 10),
        child: Row(children: [
          _Avatar(name: name, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                  TextSpan(children: [
                    TextSpan(text: name),
                    if (me) const TextSpan(text: ' (나)', style: TN.bodySm),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TN.titleMd),
              const SizedBox(height: 2),
              Text(subtitle, style: TN.bodySm),
            ]),
          ),
          if (owner)
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: TN.secondaryContainer,
                  borderRadius: BorderRadius.circular(999)),
              child: Text('소유자',
                  style: TN.labelMd.copyWith(color: TN.primaryContainer)),
            )
          else if (role != null)
            changeRole == null
                ? _RoleChip(label: roleLabel)
                : PopupMenuButton<String>(
                    enabled: !busy,
                    tooltip: '$name님 역할 바꾸기',
                    position: PopupMenuPosition.under,
                    color: TN.surface,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(TN.radiusMd),
                        side: TN.hairline),
                    onSelected: (value) {
                      if (value != role) changeRole(value);
                    },
                    itemBuilder: (_) => [
                      for (final (value, label) in const [
                        ('guest', '게스트 · 읽기 전용'),
                        ('editor', '편집자 · 장소 추가·삭제'),
                      ])
                        PopupMenuItem(
                            value: value,
                            child: Row(children: [
                              Expanded(
                                  child: Text(label,
                                      style: TextStyle(
                                          color: value == role
                                              ? TN.primary
                                              : TN.onSurface,
                                          fontWeight: value == role
                                              ? FontWeight.w600
                                              : FontWeight.w400))),
                              if (value == role)
                                const Icon(Icons.check_rounded,
                                    size: 18, color: TN.primary),
                            ])),
                    ],
                    child: _RoleChip(label: roleLabel, dropdown: true),
                  ),
          if (remove != null)
            IconButton(
                tooltip: '$name님 내보내기',
                onPressed: busy ? null : remove,
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: TN.outline)),
        ]),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.label, this.dropdown = false});
  final String label;
  final bool dropdown;

  @override
  Widget build(BuildContext context) => Container(
        height: 32,
        padding: EdgeInsets.only(left: 10, right: dropdown ? 6 : 10),
        decoration: BoxDecoration(
            color: TN.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: TN.outlineVariant)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: TN.onSurfaceVariant)),
          if (dropdown)
            const Icon(Icons.expand_more_rounded,
                size: 18, color: TN.onSurfaceVariant),
        ]),
      );
}

class _RoleSegment extends StatelessWidget {
  const _RoleSegment({required this.role, required this.onChanged});
  final String role;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd)),
        child: Row(children: [
          for (final (i, (value, label)) in const [
            ('guest', '게스트 · 읽기 전용'),
            ('editor', '편집자 · 장소 추가·삭제'),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                selected: role == value,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(value),
                  child: AnimatedContainer(
                    duration: TN.stateChange,
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: role == value ? TN.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: role == value
                          ? Border.all(color: TN.outlineVariant)
                          : null,
                    ),
                    child: Text(label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: role == value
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

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.size = 40});
  final String name;
  final double size;

  static const _palette = [
    (TN.secondaryContainer, TN.primaryContainer),
    (Color(0xFFEFE4D6), Color(0xFF634119)),
    (Color(0xFFE8E8E9), TN.onSurfaceVariant),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = _palette[name.hashCode.abs() % _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors.$1, shape: BoxShape.circle),
      child: Text(name.isEmpty ? '?' : name.characters.first,
          style: TextStyle(
              fontSize: size * .36,
              fontWeight: FontWeight.w600,
              color: colors.$2)),
    );
  }
}
