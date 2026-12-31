import 'package:fluttertrip/widgets/places/photo_credit.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../navigation/app_page_route.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../viewmodels/friends/friend_profile_viewmodel.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/common/reference_design.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/common/tn_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lists/marker_info_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class FriendProfileView extends StatelessWidget {
  const FriendProfileView({super.key, required this.friend});
  final Map<String, dynamic> friend;

  // 함께한 리스트 조회는 ViewModel이 맡고, 화면은 결과만 그립니다.
  // 화면이 사라지면 Provider가 ViewModel을 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => FriendProfileViewModel(friend['id'].toString())..load(),
        child: _FriendProfileBody(friend: friend),
      );
}

class _FriendProfileBody extends StatefulWidget {
  const _FriendProfileBody({required this.friend});
  final Map<String, dynamic> friend;
  @override
  State<_FriendProfileBody> createState() => _FriendProfileViewState();
}

class _FriendProfileViewState extends State<_FriendProfileBody> {
  void _open(Map<String, dynamic> list) => Navigator.push(
      context,
      AppPageRoute(
          builder: (_) =>
              MarkerInfoPage(listId: list['id'], listName: list['name'])));
  Future<void> _remove() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
            title: '친구를 삭제할까요?',
            message: '친구에서 삭제하고, 함께 편집하던 내 리스트 권한도 해제해요.',
            confirmLabel: '삭제',
            destructive: true,
            icon: Icons.person_remove_outlined));
    if (yes != true || !mounted) return;
    final result = await context
        .read<FriendManagementViewModel>()
        .removeFriend(widget.friend['id']);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(appSnackBar(result.message));
    // 문구가 아니라 성공 여부로 판단합니다.
    if (result.ok) Navigator.pop(context);
  }

  Future<void> _favorite() async {
    final vm = context.read<FriendManagementViewModel>();
    final key = 'favorite_friends_${vm.currentUserId}';
    final prefs = await SharedPreferences.getInstance();
    final next = (prefs.getStringList(key) ?? []).toSet();
    final id = widget.friend['id'].toString();
    final added = next.add(id);
    if (!added) next.remove(id);
    await prefs.setStringList(key, next.toList());
    if (!mounted) return;
    setState(() => _starred = added);
    ScaffoldMessenger.of(context).showSnackBar(
        appSnackBar(added ? '즐겨찾는 친구에 추가했어요.' : '즐겨찾기에서 뺐어요.'));
  }

  bool? _starred;

  Future<void> _loadStar() async {
    final vm = context.read<FriendManagementViewModel>();
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('favorite_friends_${vm.currentUserId}');
    if (mounted) {
      setState(() =>
          _starred = list?.contains(widget.friend['id'].toString()) ?? false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadStar();
  }

  /// 친구 관리 시트: 즐겨찾기 · 프로필 · 친구 삭제.
  Future<void> _menu(String name, bool online) async {
    final starred = _starred ?? false;
    final choice = await showAppSheet<String>(
      context: context,
      builder: (sheet) => AppSheet(
        title: '친구 관리',
        children: [
          TNInner(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(children: [
              TNAvatar(
                  name: name,
                  imageUrl: widget.friend['avatar_url']?.toString(),
                  online: online,
                  ringColor: TN.surfaceContainerLow),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(name, style: TN.titleMd),
                    Text(online ? '지금 온라인' : '함께 여행하는 친구',
                        style: TN.bodySm),
                  ])),
            ]),
          ),
          const SizedBox(height: 12),
          AppSheetOption(
              title: starred ? '즐겨찾기 해제' : '즐겨찾기 추가',
              subtitle: '자주 함께하는 친구를 위에 모아 보여요',
              icon: starred ? Icons.star_rounded : Icons.star_outline_rounded,
              selected: false,
              onTap: () => Navigator.pop(sheet, 'favorite')),
          AppSheetOption(
              title: '친구 삭제',
              subtitle: '함께 편집하던 내 리스트 권한도 해제돼요.',
              icon: Icons.person_remove_outlined,
              destructive: true,
              onTap: () => Navigator.pop(sheet, 'remove')),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'favorite') await _favorite();
    if (choice == 'remove') await _remove();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.friend['nickname']?.toString() ?? '친구';
    final online = context
        .watch<FriendManagementViewModel>()
        .onlineUserIds
        .contains(widget.friend['id']);
    return Scaffold(
        backgroundColor: TN.canvas,
        body: SafeArea(
          child: Consumer<FriendProfileViewModel>(builder: (context, vm, _) {
            final lists = vm.lists;
            final places = vm.places;
            return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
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
                            child: const Text('친구',
                                textAlign: TextAlign.center,
                                style: TN.titleMd))),
                    IconButton(
                        tooltip: '친구 관리',
                        onPressed: () => _menu(name, online),
                        icon: const Icon(Icons.more_horiz_rounded)),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(children: [
                  TNAvatar(
                      name: name,
                      imageUrl: widget.friend['avatar_url']?.toString(),
                      size: 88,
                      online: online),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                        child: Text(name,
                            textAlign: TextAlign.center,
                            style: TN.headlineMd)),
                    if (_starred == true) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.star_rounded,
                          size: 20, color: TN.starGold, semanticLabel: '즐겨찾기됨'),
                    ],
                  ]),
                  const SizedBox(height: 4),
                  Text(online ? '지금 온라인 · 함께 여행하는 친구' : '함께 여행하는 친구',
                      textAlign: TextAlign.center, style: TN.bodySm),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: TN.card(),
                  child: IntrinsicHeight(
                    child: Row(children: [
                      _stat('${lists.length}', '함께한 리스트'),
                      const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          indent: 4,
                          endIndent: 4,
                          color: TN.outlineVariant),
                      _stat('${places.length}', '공유된 장소'),
                    ]),
                  ),
                ),
              ),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
                  child: Semantics(
                      header: true,
                      child: Text('함께한 리스트 ${lists.length}',
                          style: TN.headlineMd))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: lists.isEmpty
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: TN.card(),
                        child: const Text('함께하는 리스트가 아직 없어요.',
                            textAlign: TextAlign.center, style: TN.bodyMd))
                    : TNCard(children: [
                        for (final l in lists)
                          InkWell(
                            onTap: () => _open(l),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(children: [
                                ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(TN.radiusMd),
                                  child: ReferencePhoto(
                                      title: ((l['list_bookmarks'] as List?) ??
                                                  const [])
                                              .isEmpty
                                          ? ''
                                          : (l['list_bookmarks'] as List)
                                                  .first['title'] ??
                                              '',
                                      width: 48,
                                      height: 48),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(l['name']?.toString() ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TN.titleMd),
                                      Text(
                                          '저장한 장소 ${((l['list_bookmarks'] as List?) ?? const []).length}개',
                                          style: TN.bodySm),
                                    ])),
                                const Icon(Icons.chevron_right_rounded,
                                    color: TN.outline),
                              ]),
                            ),
                          ),
                      ]),
              ),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
                  child: Semantics(
                      header: true,
                      child: Text('함께 저장한 장소 ${places.length}',
                          style: TN.headlineMd))),
              SizedBox(
                  height: _sharedPlaceExtent(context),
                  child: places.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Container(
                              alignment: Alignment.center,
                              decoration: TN.card(),
                              child: const Text('리스트에 장소를 추가해 보세요.',
                                  style: TN.bodyMd)),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          scrollDirection: Axis.horizontal,
                          itemCount: places.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) => Container(
                                width: 140,
                                decoration: TN.card(),
                                clipBehavior: Clip.antiAlias,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    onTap: () => _open(places[i]['list']),
                                    child: PhotoCreditScope(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          ReferencePhoto(
                                              title: places[i]['title'] ?? '',
                                              width: 140,
                                              height: 88),
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                12, 10, 12, 0),
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                      places[i]['title'] ?? '',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TN.labelLg.copyWith(
                                                          height: 20 / 14)),
                                                  Text(
                                                      (places[i]['list']
                                                                  as Map?)?['name']
                                                              ?.toString() ??
                                                          '',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TN.bodySm),
                                                  const PhotoCredit(),
                                                ]),
                                          ),
                                        ])),
                                  ),
                                ),
                              ))),
              if (vm.loading)
                const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                        child: CircularProgressIndicator(color: TN.primary))),
              if (vm.hasError)
                Center(
                  child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: TN.primary),
                      onPressed: vm.load,
                      child: const Text('공유 정보를 불러오지 못했어요. 다시 시도')),
                ),
            ]);
          }),
        ));
  }

  /// 사진 88, 위아래 여백 18, 테두리 2, 출처 글자 여백 4에 글자 세 줄을 더합니다.
  double _sharedPlaceExtent(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return 112 + scaler.scale(14) * 20 / 14 + scaler.scale(12) * 35 / 12;
  }

  Widget _stat(String value, String label) => Expanded(
      child: Semantics(
          label: '$label $value',
          excludeSemantics: true,
          child: Column(children: [
            Text(value, style: TN.monoMd().copyWith(fontSize: 18)),
            const SizedBox(height: 2),
            Text(label, style: TN.labelMd),
          ])));
}
