import '../../widgets/common/tn_skeleton.dart';
import '../../services/infrastructure/server_time.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../navigation/app_page_route.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/notifications/push_permission.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/common/tn_parts.dart';
import 'friend_profile_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class FriendManagementView extends StatefulWidget {
  const FriendManagementView({super.key});
  @override
  State<FriendManagementView> createState() => _FriendManagementViewState();
}

class _FriendManagementViewState extends State<FriendManagementView> {
  late FriendManagementViewModel vm;
  List<Map<String, dynamic>> friends = [], requests = [];
  Set<String> favorites = {};
  bool loading = true, alphabetical = false;
  String query = '';
  String? error;
  int tab = 0;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    vm = context.read<FriendManagementViewModel>();
    _load();
  }

  Future<void> _load() async {
    final current = ++revision;
    try {
      final result = await Future.wait(
          [vm.getFriendsList(), vm.getReceivedFriendRequests()]);
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || current != revision) return;
      setState(() {
        friends = result[0];
        requests = result[1];
        favorites =
            (prefs.getStringList('favorite_friends_${vm.currentUserId}') ?? [])
                .toSet();
        loading = false;
        error = null;
      });
    } catch (_) {
      if (mounted && current == revision) {
        setState(() {
          loading = false;
          error = '친구 목록을 불러오지 못했어요.';
        });
      }
    }
  }

  Future<void> _favorite(String id) async {
    final next = {...favorites};
    if (!next.add(id)) next.remove(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'favorite_friends_${vm.currentUserId}', next.toList());
    if (mounted) setState(() => favorites = next);
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(message));
    }
  }

  Future<void> _add() async {
    await Navigator.push(
        context, AppPageRoute(builder: (_) => const FriendAddView()));
    if (mounted) await _load();
  }

  Future<void> _profile(Map<String, dynamic> friend) async {
    await Navigator.push(context,
        AppPageRoute(builder: (_) => FriendProfileView(friend: friend)));
    if (mounted) await _load();
  }

  Future<void> _remove(Map<String, dynamic> friend) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
            title: '친구를 삭제할까요?',
            message:
                '${friend['nickname']} 님을 친구에서 삭제하고, 함께 편집하던 내 리스트 권한도 해제해요.',
            confirmLabel: '삭제',
            destructive: true,
            icon: Icons.person_remove_outlined));
    if (yes != true || !mounted) return;
    _message((await vm.removeFriend(friend['id'])).message);
    if (mounted) await _load();
  }

  Future<void> _friendMenu(Map<String, dynamic> f, String choice) async {
    if (choice == 'favorite') {
      await _favorite(f['id']);
    } else if (choice == 'profile') {
      await _profile(f);
    } else if (choice == 'remove') {
      await _remove(f);
    }
  }

  Widget _friendRow(Map<String, dynamic> f) {
    final online = vm.onlineUserIds.contains(f['id']);
    final starred = favorites.contains(f['id']);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      minVerticalPadding: 12,
      onTap: () => _profile(f),
      leading: TNAvatar(
          name: f['nickname']?.toString() ?? '',
          imageUrl: f['avatar_url']?.toString(),
          online: online,
          ringColor: Colors.white),
      title: Text(f['nickname']?.toString() ?? '', style: TN.titleMd),
      subtitle: Text(online ? '온라인' : '함께 여행하는 친구', style: TN.bodySm),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (starred)
          const Icon(Icons.star_rounded,
              color: TN.starGold, size: 20, semanticLabel: '즐겨찾기됨'),
        PopupMenuButton<String>(
            tooltip: '친구 메뉴',
            icon: const Icon(Icons.more_vert_rounded, color: TN.outline),
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: tnMenuTheme.shape,
            onSelected: (v) => _friendMenu(f, v),
            itemBuilder: (_) => [
                  tnMenuItem(
                      'favorite',
                      starred ? Icons.star_outline_rounded : Icons.star_rounded,
                      starred ? '즐겨찾기 해제' : '즐겨찾기 추가'),
                  tnMenuItem('profile', Icons.person_outline_rounded, '프로필 보기'),
                  const PopupMenuDivider(height: 1),
                  tnMenuItem('remove', Icons.person_remove_outlined, '친구 삭제',
                      destructive: true),
                ]),
      ]),
    );
  }

  Widget _requestRow(Map<String, dynamic> r) {
    final p = r['requester'] as Map? ?? {};
    final name = p['nickname']?.toString() ?? '친구';
    final id = r['requester_id']?.toString() ?? '';
    final created = parseServerTime(r['created_at']);
    final busy = pending.contains(id);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNAvatar(name: name, imageUrl: p['avatar_url']?.toString()),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: TN.titleMd),
            const SizedBox(height: 2),
            const Text('함께 여행하고 싶어요', style: TN.bodySm),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                  style: tnPillButton(),
                  onPressed: busy ? null : () => _request(r, true),
                  child: const Text('수락')),
              OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: TN.onSurface,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      side: const BorderSide(color: TN.outlineVariant),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                      shape: const StadiumBorder()),
                  onPressed: busy ? null : () => _request(r, false),
                  child: const Text('거절')),
            ]),
          ]),
        ),
        if (created != null) ...[
          const SizedBox(width: 8),
          Text(tnRelative(created), style: TN.bodySm),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FriendManagementViewModel>();
    final visible = friends
        .where((f) => (f['nickname'] ?? '')
            .toString()
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    if (alphabetical) {
      visible.sort((a, b) =>
          a['nickname'].toString().compareTo(b['nickname'].toString()));
    }
    final starred = visible.where((f) => favorites.contains(f['id'])).toList();
    return Scaffold(
      backgroundColor: TN.canvas,
      body: SafeArea(
          child: RefreshIndicator(
              color: TN.primary,
              onRefresh: _load,
              child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    TNSubAppBar(
                      onBack: () => Navigator.maybePop(context),
                      actions: [
                        IconButton(
                            tooltip: '친구 추가',
                            onPressed: _add,
                            icon: const Icon(Icons.person_add_alt_outlined)),
                      ],
                    ),
                    const TNPageTitle('친구 관리'),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: _UnderlineTabs(
                        selected: tab,
                        onChanged: (v) => setState(() => tab = v),
                        labels: [
                          const Text('친구 목록'),
                          Text.rich(TextSpan(text: '받은 요청', children: [
                            if (requests.isNotEmpty)
                              TextSpan(
                                  text: '  ${requests.length}',
                                  style: const TextStyle(color: TN.primary)),
                          ])),
                        ],
                      ),
                    ),
                    if (tab == 0) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: TextField(
                          onChanged: (v) => setState(() => query = v),
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(
                              fontSize: 15, color: TN.onSurface),
                          decoration: tnInputDecoration(
                              hint: '친구 이름을 검색하세요',
                              icon: Icons.search_rounded),
                        ),
                      ),
                      if (starred.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                          child: TNSectionLabel('즐겨찾는 친구 ${starred.length}'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: TNCard(dividerIndent: 16, children: [
                            for (final f in starred) _friendRow(f),
                          ]),
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                        child: TNSectionLabel(
                            loading ? '전체 친구' : '전체 친구  ${friends.length}',
                            trailing: PopupMenuButton<bool>(
                                tooltip: '정렬',
                                color: Colors.white,
                                surfaceTintColor: Colors.transparent,
                                shape: tnMenuTheme.shape,
                                position: PopupMenuPosition.under,
                                initialValue: alphabetical,
                                onSelected: (v) =>
                                    setState(() => alphabetical = v),
                                itemBuilder: (_) => [
                                      for (final byName in [false, true])
                                        PopupMenuItem(
                                            value: byName,
                                            height: 48,
                                            child: SizedBox(
                                              width: 120,
                                              child: Row(children: [
                                                Text(byName ? '이름순' : '기본순',
                                                    style: const TextStyle(
                                                        fontSize: 15,
                                                        color: TN.onSurface)),
                                                const Spacer(),
                                                if (alphabetical == byName)
                                                  const Icon(Icons.check_rounded,
                                                      size: 20,
                                                      color: TN.primary),
                                              ]),
                                            )),
                                    ],
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                    child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(alphabetical ? '이름순' : '기본순',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: TN.onSurfaceVariant)),
                                          const Icon(Icons.expand_more_rounded,
                                              size: 16,
                                              color: TN.onSurfaceVariant)
                                        ])))),
                      ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: !loading && error == null && visible.isEmpty
                            ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(20),
                                decoration: TN.card(),
                                child: Text(
                                    query.isEmpty
                                        ? '아직 친구가 없어요. 닉네임으로 친구를 추가해 보세요.'
                                        : '검색 결과가 없어요.',
                                    textAlign: TextAlign.center,
                                    style: TN.bodyMd))
                            : visible.isEmpty
                                ? (loading
                                    ? const TNRowsSkeleton(
                                        label: '친구 목록을 불러오는 중', circle: true)
                                    : const SizedBox.shrink())
                                : TNCard(dividerIndent: 16, children: [
                                    for (final f in visible) _friendRow(f),
                                  ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Material(
                          color: TN.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(TN.radiusMd),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(TN.radiusMd),
                            onTap: _add,
                            child: const Padding(
                              padding: EdgeInsets.fromLTRB(16, 14, 12, 14),
                              child: Row(children: [
                                Icon(Icons.alternate_email_rounded,
                                    color: TN.primary),
                                SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text('닉네임으로 추가', style: TN.labelLg),
                                      Text('친구의 정확한 닉네임으로 요청을 보내요.',
                                          style: TN.bodySm),
                                    ])),
                                Icon(Icons.chevron_right_rounded,
                                    color: TN.outline),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: !loading && requests.isEmpty
                            ? const TNEmptyCard(
                                icon: Icons.mail_outline_rounded,
                                title: '받은 친구 요청이 없어요',
                                message: '새로운 요청이 오면 이곳에서 확인할 수 있어요.')
                            : requests.isEmpty
                                ? (loading
                                    ? const TNRowsSkeleton(
                                        label: '받은 친구 요청을 불러오는 중',
                                        count: 2,
                                        circle: true)
                                    : const SizedBox.shrink())
                                : TNCard(dividerIndent: 16, children: [
                                    for (final r in requests) _requestRow(r),
                                  ]),
                      ),
                      if (requests.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                          child: Text('새로운 요청이 오면 이곳에서 확인할 수 있어요.',
                              textAlign: TextAlign.center, style: TN.bodySm),
                        ),
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Center(
                          child: TextButton(
                              style: TextButton.styleFrom(
                                  foregroundColor: TN.primary),
                              onPressed: _load,
                              child: Text('$error 다시 시도')),
                        ),
                      ),
                  ]))),
    );
  }

  final Set<String> pending = {};
  Future<void> _request(Map<String, dynamic> r, bool accept) async {
    final id = r['requester_id'] as String;
    if (!pending.add(id)) return;
    setState(() {});
    try {
      _message((await (accept
              ? vm.acceptFriendRequest(id)
              : vm.declineFriendRequest(id)))
          .message);
      if (mounted) await _load();
    } finally {
      pending.remove(id);
      if (mounted) setState(() {});
    }
  }
}

/// 밑줄 탭(높이 44, 선택된 탭은 primary 밑줄).
class _UnderlineTabs extends StatelessWidget {
  const _UnderlineTabs(
      {required this.labels, required this.selected, required this.onChanged});
  final List<Widget> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFE8E8E9)))),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 20),
            Semantics(
              selected: i == selected,
              button: true,
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      border: Border(
                          bottom: BorderSide(
                              color: i == selected
                                  ? TN.primary
                                  : Colors.transparent,
                              width: 2))),
                  child: DefaultTextStyle.merge(
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: i == selected
                              ? TN.onSurface
                              : TN.onSurfaceVariant),
                      child: labels[i]),
                ),
              ),
            ),
          ]
        ]),
      );
}

class FriendAddView extends StatefulWidget {
  const FriendAddView({super.key});
  @override
  State<FriendAddView> createState() => _FriendAddViewState();
}

class _FriendAddViewState extends State<FriendAddView> {
  final input = TextEditingController();
  bool sending = false;
  String? result;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (sending || input.text.trim().isEmpty) return;
    setState(() {
      sending = true;
      result = null;
    });
    final message = await context
        .read<FriendManagementViewModel>()
        .sendFriendRequest(input.text.trim());
    if (mounted) {
      setState(() {
        result = message.message;
        sending = false;
      });
      if (message.ok) {
        await askPushPermission(context, PushMoment.friends);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = result != null && result!.contains('보냈');
    return Scaffold(
      backgroundColor: TN.canvas,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
            color: TN.canvas,
            border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                20, 12, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
            child: FilledButton(
                onPressed: sending || input.text.trim().isEmpty ? null : _send,
                style: tnPrimaryButton(height: 52).copyWith(
                    minimumSize:
                        const WidgetStatePropertyAll(Size.fromHeight(52))),
                child: Text(sending ? '요청 보내는 중…' : '친구 요청 보내기')),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                IconButton(
                    tooltip: '뒤로 가기',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 20)),
                Expanded(
                    child: Semantics(
                        header: true,
                        child: const Text('친구 추가하기',
                            textAlign: TextAlign.center, style: TN.titleMd))),
                const SizedBox(width: 48),
              ]),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TNLead(Icons.person_add_alt_outlined,
                  size: 64,
                  radius: 20,
                  background: TN.secondaryContainer,
                  foreground: TN.primaryContainer),
              SizedBox(height: 12),
              Text('친구와 여행을 시작해 보세요', style: TN.headlineLg),
              SizedBox(height: 12),
              Text('닉네임으로 친구 요청을 보내고\n함께 여행 리스트를 공유할 수 있어요.',
                  style: TN.bodyMd),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const TNFieldLabel('닉네임으로 추가'),
              const SizedBox(height: 8),
              TextField(
                controller: input,
                autofocus: false,
                textInputAction: TextInputAction.send,
                style: const TextStyle(fontSize: 15, color: TN.onSurface),
                onChanged: (_) => setState(() => result = null),
                onSubmitted: (_) => _send(),
                decoration: tnInputDecoration(
                    hint: '친구 닉네임', icon: Icons.alternate_email_rounded),
              ),
              const SizedBox(height: 8),
              const Text('친구의 정확한 닉네임을 입력하세요', style: TN.bodySm),
              if (result != null)
                Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: TNInner(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Row(children: [
                        Icon(
                            ok
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            size: 20,
                            color: ok ? TN.primary : TN.onSurfaceVariant),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Semantics(
                                liveRegion: true,
                                child: Text(result!, style: TN.bodyMd))),
                      ]),
                    )),
            ]),
          ),
        ]),
      ),
    );
  }

}
