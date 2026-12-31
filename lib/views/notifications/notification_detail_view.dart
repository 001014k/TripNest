import '../../services/infrastructure/server_time.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../navigation/app_page_route.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../viewmodels/notifications/notification_detail_viewmodel.dart';
import '../../widgets/common/reference_design.dart';
import '../../widgets/common/tn_parts.dart';
import '../../design/tripnest_tokens.dart';
import '../friends/friend_profile_view.dart';
import '../lists/marker_info_view.dart';
import '../markers/markerdetail_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class NotificationDetailView extends StatelessWidget {
  const NotificationDetailView({super.key, required this.item});
  final Map<String, dynamic> item;

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => NotificationDetailViewModel(item)..load(),
        child: const _NotificationDetailBody(),
      );
}

class _NotificationDetailBody extends StatefulWidget {
  const _NotificationDetailBody();
  @override
  State<_NotificationDetailBody> createState() =>
      _NotificationDetailViewState();
}

class _NotificationDetailViewState extends State<_NotificationDetailBody> {
  NotificationDetailViewModel get _vm =>
      context.read<NotificationDetailViewModel>();
  bool busy = false;

  // 화면은 ViewModel이 불러온 값을 그리기만 합니다.
  Map<String, dynamic> get item => _vm.item;
  Map<String, dynamic>? get actor => _vm.actor;
  Map<String, dynamic>? get place => _vm.place;
  Map<String, dynamic>? get list => _vm.list;
  Map<String, dynamic>? get request => _vm.request;
  Map<String, dynamic>? get cover => _vm.cover;
  bool get loading => _vm.loading;
  String? get error => _vm.error;
  Map<String, dynamic> get data => _vm.data;
  String? id(String key) => _vm.id(key);
  String get type => _vm.type;
  bool get friend => _vm.isFriend;
  bool get newPlace => type == 'list_marker_added';
  String get name =>
      actor?['nickname']?.toString() ??
      data['actor_nickname']?.toString() ??
      '여행 친구';
  String get listName =>
      list?['name']?.toString() ?? data['list_name']?.toString() ?? '여행 리스트';

  Future<void> _load() => _vm.load();

  void _push(Widget page) =>
      Navigator.push(context, AppPageRoute(builder: (_) => page));
  void _openList() =>
      _push(MarkerInfoPage(listId: id('list_id')!, listName: listName));
  void _openPlace() {
    final lat = place?['lat'], lng = place?['lng'];
    if (lat is! num || lng is! num) return;
    _push(MarkerDetailView(
        marker: Marker(
            markerId: MarkerId(id('marker_id')!),
            position: LatLng(lat.toDouble(), lng.toDouble()),
            infoWindow: InfoWindow(title: place?['title']?.toString())),
        keyword: place?['keyword']?.toString() ?? '기타'));
  }

  Future<void> _respond(bool accept) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final current = await _vm.pendingRequest();
      if (!mounted) return;
      if (current == null) {
        await _load();
        return;
      }
      final vm = context.read<FriendManagementViewModel>();
      final result = accept
          ? await vm.acceptFriendRequest(current['requester_id'])
          : await vm.declineFriendRequest(current['requester_id']);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(result.message));
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('요청을 처리하지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _photo(Map<String, dynamic> value, double height) => ReferencePhoto(
      title: value['title']?.toString() ?? '',
      address: value['address']?.toString() ?? '',
      width: double.infinity,
      height: height);

  Widget _bottomButton(String label, VoidCallback? action) => FilledButton(
      style: tnPrimaryButton(height: 52).copyWith(
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52))),
      onPressed: action,
      child: Text(label, textAlign: TextAlign.center));

  Widget _missing(String text) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: TN.card(),
      child: Row(children: [
        const Icon(Icons.help_outline_rounded, color: TN.outline),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TN.bodyMd)),
      ]));

  List<Widget> _content() {
    if (friend) {
      final sub = [
        if (actor?['username'] != null) '@${actor!['username']}',
        if (actor?['bio'] != null && actor!['bio'].toString().trim().isNotEmpty)
          actor!['bio'].toString().trim(),
      ];
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          decoration: TN.card(),
          child: Column(children: [
            TNAvatar(
                name: name,
                imageUrl: actor?['avatar_url']?.toString(),
                size: 72),
            const SizedBox(height: 16),
            Text(name, textAlign: TextAlign.center, style: TN.headlineSm),
            const SizedBox(height: 4),
            Text(sub.isEmpty ? '함께 여행하는 친구' : sub.join(' · '),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TN.bodySm),
            const SizedBox(height: 16),
            OutlinedButton(
                style: tnSecondaryButton(height: 36).copyWith(
                    shape: const WidgetStatePropertyAll(StadiumBorder()),
                    textStyle: const WidgetStatePropertyAll(
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                onPressed: actor == null
                    ? null
                    : () => _push(FriendProfileView(friend: actor!)),
                child: const Text('프로필 보기')),
          ]),
        ),
        const SizedBox(height: 16),
        const TNInner(
          child: Row(children: [
            Icon(Icons.diversity_3_outlined, color: TN.primary),
            SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('함께 여행을 계획해 보세요', style: TN.labelLg),
                  SizedBox(height: 4),
                  Text('친구와 장소를 공유하고 리스트를 함께 편집할 수 있어요.',
                      style: TN.bodySm),
                ])),
          ]),
        ),
      ];
    }
    if (newPlace) {
      return [
        if (place != null)
          Container(
            decoration: TN.card(),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _photo(place!, 160),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('장소', style: TN.labelMd),
                      const SizedBox(height: 4),
                      Text(place!['title']?.toString() ?? '장소',
                          style: TN.headlineSm),
                      const SizedBox(height: 4),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 16, color: TN.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(
                            child: Text(
                                place!['address']?.toString() ?? '주소 정보가 없어요',
                                style: TN.bodyMd)),
                      ]),
                      if ((place!['keyword']?.toString() ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        TNTag(place!['keyword'].toString()),
                      ],
                      const SizedBox(height: 12),
                      _addedBy(),
                    ]),
              ),
            ]),
          )
        else ...[
          _missing('장소가 삭제되었거나 접근할 수 없어요.'),
          const SizedBox(height: 12),
          _addedBy(),
        ],
      ];
    }
    if (type == 'list_update') {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: TN.card(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('함께 계획하는 여행', style: TN.labelMd),
            const SizedBox(height: 12),
            if (list != null)
              InkWell(
                onTap: _openList,
                borderRadius: BorderRadius.circular(TN.radiusMd),
                child: Row(children: [
                  if (cover != null)
                    ClipRRect(
                        borderRadius: BorderRadius.circular(TN.radiusMd),
                        child: SizedBox(
                            width: 52, height: 52, child: _photo(cover!, 52)))
                  else
                    const TNThumb(
                        icon: Icons.map_outlined,
                        tone: TNTone.neutral,
                        size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(listName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TN.headlineSm)),
                  const Icon(Icons.chevron_right_rounded, color: TN.outline),
                ]),
              )
            else
              const Text('리스트가 삭제되었거나 접근할 수 없어요.', style: TN.bodyMd),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            ),
            const Text('변경 내용', style: TN.labelMd),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                  data['change'] == 'members'
                      ? Icons.group_outlined
                      : data['change'] == 'removed'
                          ? Icons.remove_rounded
                          : data['change'] == 'added'
                              ? Icons.add_rounded
                              : Icons.swap_vert_rounded,
                  size: 20,
                  color: data['change'] == 'removed' ? TN.error : TN.primary),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(item['body']?.toString() ?? '리스트가 변경되었어요.',
                      style: TN.bodyMd)),
            ]),
            const SizedBox(height: 12),
            const Text('최신 내용은 리스트에서 확인할 수 있어요.', style: TN.bodySm),
          ]),
        ),
      ];
    }
    final body = item['body']?.toString() ?? '';
    return [if (body.isNotEmpty) Text(body, style: TN.bodyLg)];
  }

  Widget _addedBy() => TNInner(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          TNAvatar(
              name: name, imageUrl: actor?['avatar_url']?.toString(), size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
                TextSpan(style: TN.bodySm, children: [
                  TextSpan(
                      text: name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: TN.onSurface)),
                  const TextSpan(text: '님이 '),
                  if (list != null) ...[
                    TextSpan(
                        text: listName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, color: TN.onSurface)),
                    const TextSpan(text: '에 추가했어요'),
                  ] else
                    const TextSpan(text: '함께 쓰는 리스트에 추가했어요'),
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          ),
          if (list != null)
            IconButton(
                tooltip: '리스트 보기',
                onPressed: _openList,
                icon: const Icon(Icons.chevron_right_rounded,
                    color: TN.outline)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    // 불러온 값이 바뀌면 다시 그립니다.
    context.watch<NotificationDetailViewModel>();
    final date = parseServerTime(item['created_at'])?.toLocal();
    final pending = request?['status'] == 'pending' &&
        request?['requester_id'] == id('actor_id');
    final (tagIcon, tagLabel) = friend
        ? (Icons.person_add_alt_1_outlined, '친구 요청')
        : newPlace
            ? (Icons.add_location_alt_outlined, '새 장소')
            : type == 'list_update'
                ? (Icons.checklist_rounded, '리스트 업데이트')
                : (Icons.notifications_none_rounded, '알림');
    return Scaffold(
        backgroundColor: TN.canvas,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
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
                          child: const Text('알림 상세',
                              textAlign: TextAlign.center,
                              style: TN.titleMd))),
                  IconButton(
                      tooltip: '알림 설정',
                      onPressed: () => Navigator.pushNamed(
                          context, '/notification_settings'),
                      icon: const Icon(Icons.settings_outlined)),
                ]),
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(
                      child: CircularProgressIndicator(color: TN.primary))
                  : RefreshIndicator(
                      color: TN.primary,
                      onRefresh: _load,
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                          children: [
                            Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TNTag(tagLabel, icon: tagIcon, primary: true),
                                  if (date != null)
                                    Text(
                                        DateFormat('M월 d일 a h:mm', 'ko')
                                            .format(date),
                                        style: TN.bodySm),
                                ]),
                            const SizedBox(height: 8),
                            Text(item['title']?.toString() ?? '알림',
                                style: TN.headlineMd),
                            const SizedBox(height: 20),
                            if (error != null) ...[
                              TNInner(
                                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                                child: Row(children: [
                                  Expanded(
                                      child: Text(error!, style: TN.bodyMd)),
                                  TextButton(
                                      style: TextButton.styleFrom(
                                          foregroundColor: TN.primary),
                                      onPressed: _load,
                                      child: const Text('다시 시도')),
                                ]),
                              ),
                              const SizedBox(height: 12)
                            ],
                            ..._content(),
                          ])),
            ),
          ]),
        ),
        bottomNavigationBar: loading
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: friend
                        ? (pending
                            ? Row(children: [
                                SizedBox(
                                  width: 120,
                                  child: OutlinedButton(
                                      style: tnSecondaryButton(height: 52),
                                      onPressed:
                                          busy ? null : () => _respond(false),
                                      child: const Text('거절')),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: _bottomButton(
                                        busy ? '처리 중…' : '수락하기',
                                        busy ? null : () => _respond(true)))
                              ])
                            : _bottomButton(
                                request?['status'] == 'accepted'
                                    ? '수락한 요청이에요'
                                    : request?['status'] == 'declined'
                                        ? '거절한 요청이에요'
                                        : '현재 처리할 수 없는 요청이에요',
                                null))
                        : newPlace
                            ? _bottomButton(
                                '장소 자세히 보기',
                                place?['lat'] is num && place?['lng'] is num
                                    ? _openPlace
                                    : null)
                            : type == 'list_update'
                                ? _bottomButton(
                                    '리스트 확인하기', list != null ? _openList : null)
                                : const SizedBox.shrink())));
  }
}
