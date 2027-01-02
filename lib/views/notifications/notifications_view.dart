import '../../widgets/common/tn_skeleton.dart';
import '../../services/infrastructure/server_time.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/common/tn_parts.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import '../../services/notifications/notification_inbox_service.dart';
import '../../viewmodels/notifications/notifications_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../navigation/app_page_route.dart';
import 'notification_detail_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key, this.client, this.service});

  /// 테스트에서 서버 대신 쓸 알림함입니다.
  final NotificationInboxService? service;
  final SupabaseClient? client;

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => NotificationsViewModel(client: client, service: service)..load(),
        child: const _NotificationsBody(),
      );
}

class _NotificationsBody extends StatefulWidget {
  const _NotificationsBody();
  @override
  State<_NotificationsBody> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<_NotificationsBody> {
  NotificationsViewModel get _vm => context.read<NotificationsViewModel>();

  // 화면에서는 목록 상태를 읽기만 하고, 조회·저장은 ViewModel에 맡깁니다.
  List<Map<String, dynamic>> get _items => _vm.items;
  bool get _loading => _vm.loading;
  bool get _loadingMore => _vm.loadingMore;
  bool get _marking => _vm.marking;
  bool get _hasMore => _vm.hasMore;
  String? get _error => _vm.error;
  int get _filter => _vm.filter.index;

  Future<void> _load({bool more = false}) => _vm.load(more: more);

  Future<void> _read(List<Map<String, dynamic>> items,
      {bool all = false}) async {
    final saved = await _vm.markRead(items, all: all);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('읽음 상태를 저장하지 못했어요.'));
    }
  }

  int _kind(Map<String, dynamic> n) => n['type'] == 'list_marker_added'
      ? 1
      : n['type'] == 'list_update'
          ? 2
          : n['type'].toString().startsWith('friend')
              ? 3
              : 0;
  DateTime _date(Map<String, dynamic> n) =>
      parseServerTime(n['created_at'])?.toLocal() ??
      DateTime(2000);
  String _group(Map<String, dynamic> n) {
    final date = DateUtils.dateOnly(_date(n));
    final today = DateUtils.dateOnly(DateTime.now());
    return date == today
        ? '오늘'
        : date == today.subtract(const Duration(days: 1))
            ? '어제'
            : '이전 알림';
  }

  String _time(Map<String, dynamic> n) {
    final date = _date(n);
    final delta = DateTime.now().difference(date);
    if (delta.inSeconds >= 0 && delta.inMinutes < 1) return '방금 전';
    if (delta.inMinutes >= 0 && delta.inMinutes < 60) {
      return '${delta.inMinutes}분 전';
    }
    if (_group(n) == '오늘') return '${delta.inHours}시간 전';
    return DateFormat('M월 d일 HH:mm').format(date);
  }

  Future<void> _open(Map<String, dynamic> item) async {
    await _read([item]);
    if (!mounted) return;
    if (item['type'].toString().startsWith('shared_link')) {
      await Navigator.pushNamed(context, '/shared_link');
      return;
    }
    await Navigator.push(context,
        AppPageRoute(builder: (_) => NotificationDetailView(item: item)));
  }

  final Set<String> _responding = {};
  final Set<String> _responded = {};

  String? _actorId(Map<String, dynamic> n) {
    final data = n['data'];
    final id = data is Map ? data['actor_id'] : null;
    return id?.toString();
  }

  /// 목록에서 바로 친구 요청을 수락·거절합니다.
  Future<void> _respond(Map<String, dynamic> item, bool accept) async {
    final key = item['id'].toString();
    final requester = _actorId(item);
    if (requester == null || _responding.contains(key)) return;
    setState(() => _responding.add(key));
    try {
      final friends = context.read<FriendManagementViewModel>();
      final result = accept
          ? await friends.acceptFriendRequest(requester)
          : await friends.declineFriendRequest(requester);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(result.message));
      if (result.ok) {
        _responded.add(key);
        await _read([item]);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('요청을 처리하지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _responding.remove(key));
    }
  }

  static const _kindLabels = ['알림', '새 장소', '리스트 업데이트', '친구'];

  IconData _rowIcon(Map<String, dynamic> n) {
    final type = n['type'].toString();
    if (type == 'friend_request') return Icons.person_add_alt_1_outlined;
    if (type.startsWith('friend')) return Icons.group_add_outlined;
    if (type == 'list_marker_added') return Icons.add_location_alt_outlined;
    if (type == 'list_update') return Icons.checklist_rounded;
    if (type.startsWith('shared_link')) return Icons.link_rounded;
    if (type == 'content_report') return Icons.flag_outlined;
    return Icons.notifications_none_rounded;
  }

  Widget _row(Map<String, dynamic> item) {
    final unread = item['is_read'] != true;
    final title = item['title']?.toString() ?? '알림';
    final body = item['body']?.toString().trim() ?? '';
    final sentence = body.isNotEmpty ? body : title;
    final key = item['id'].toString();
    final canRespond = item['type'] == 'friend_request' &&
        unread &&
        !_responded.contains(key) &&
        _actorId(item) != null;
    final responding = _responding.contains(key);
    return Semantics(
      label: unread ? '읽지 않은 알림' : null,
      child: InkWell(
        onTap: () => _open(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TNLead(_rowIcon(item)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sentence,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodyLg.copyWith(
                            fontWeight:
                                unread ? FontWeight.w600 : FontWeight.w400)),
                    const SizedBox(height: 4),
                    Text('${_time(item)} · ${_kindLabels[_kind(item)]}',
                        style: TN.bodySm),
                    if (canRespond) ...[
                      const SizedBox(height: 10),
                      Row(children: [
                        FilledButton(
                            style: tnPillButton().copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                    Size(0, 32))),
                            onPressed:
                                responding ? null : () => _respond(item, true),
                            child: const Text('수락')),
                        const SizedBox(width: 8),
                        OutlinedButton(
                            style: OutlinedButton.styleFrom(
                                foregroundColor: TN.onSurface,
                                minimumSize: const Size(0, 32),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                side: const BorderSide(
                                    color: TN.outlineVariant),
                                textStyle: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                                shape: const StadiumBorder()),
                            onPressed:
                                responding ? null : () => _respond(item, false),
                            child: const Text('거절')),
                      ]),
                    ],
                  ]),
            ),
            if (unread)
              const Padding(
                padding: EdgeInsets.only(left: 8, top: 8),
                child: SizedBox(
                    width: 8,
                    height: 8,
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: TN.primary, shape: BoxShape.circle))),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 목록 상태가 바뀌면 다시 그립니다.
    context.watch<NotificationsViewModel>();
    final visible =
        _items.where((n) => _filter == 0 || _kind(n) == _filter).toList();
    final hasUnread = _items.any((n) => n['is_read'] != true);
    return Scaffold(
      backgroundColor: TN.canvas,
      body: SafeArea(
        child: RefreshIndicator(
          color: TN.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              TNSubAppBar(
                onBack: () => Navigator.maybePop(context),
                actions: [
                  IconButton(
                      tooltip: '알림 설정',
                      onPressed: () => Navigator.pushNamed(
                          context, '/notification_settings'),
                      icon: const Icon(Icons.settings_outlined)),
                ],
              ),
              TNPageTitle('알림',
                  subtitle: '함께하는 여행 소식을 확인해 보세요.',
                  trailing: _items.isEmpty
                      ? null
                      : TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor: TN.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          onPressed: _marking || !hasUnread
                              ? null
                              : () => _read(_items, all: true),
                          child: Text(_marking ? '처리 중' : '모두 읽음'))),
              const SizedBox(height: 20),
              TNChipRow(children: [
                for (var i = 0; i < 4; i++)
                  TNChip(
                      label: const ['전체', '장소', '리스트', '친구'][i],
                      selected: _filter == i,
                      onTap: () =>
                          _vm.setFilter(NotificationFilter.values[i])),
              ]),
              // 당겨서 새로 고치는 동안에는 보고 있던 알림을 그대로 둡니다.
              if (_loading && _items.isEmpty)
                const Padding(
                    padding: EdgeInsets.fromLTRB(
                        TN.pageMargin, 24, TN.pageMargin, 0),
                    child: TNRowsSkeleton(label: '알림을 불러오는 중', count: 5))
              else if (_error != null && !_loading)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 72, 32, 0),
                  child: Column(children: [
                    const TNLead(Icons.error_outline_rounded,
                        size: 56,
                        circle: true,
                        background: tnErrorContainer,
                        foreground: tnOnErrorContainer),
                    const SizedBox(height: 12),
                    Text(_error!,
                        textAlign: TextAlign.center, style: TN.bodyMd),
                    const SizedBox(height: 12),
                    OutlinedButton(
                        style: tnSecondaryButton(height: 40),
                        onPressed: _load,
                        child: const Text('다시 시도')),
                  ]),
                )
              else if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 96, 32, 0),
                  child: Column(children: [
                    const TNLead(Icons.notifications_none_rounded,
                        size: 56, circle: true),
                    const SizedBox(height: 12),
                    const Text('아직 받은 알림이 없어요.',
                        textAlign: TextAlign.center, style: TN.headlineSm),
                    const SizedBox(height: 6),
                    const Text('친구가 장소를 공유하거나 리스트가 바뀌면 알려드려요.',
                        textAlign: TextAlign.center, style: TN.bodyMd),
                    const SizedBox(height: 16),
                    OutlinedButton(
                        style: tnSecondaryButton(height: 36).copyWith(
                            shape: const WidgetStatePropertyAll(
                                StadiumBorder())),
                        onPressed: () => Navigator.pushNamed(
                            context, '/notification_settings'),
                        child: const Text('알림 설정')),
                  ]),
                )
              else ...[
                for (final group in ['오늘', '어제', '이전 알림'])
                  if (visible.any((n) => _group(n) == group))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 24, TN.pageMargin, 0),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TNSectionLabel(group),
                            const SizedBox(height: 8),
                            TNCard(dividerIndent: 16, children: [
                              for (final item
                                  in visible.where((n) => _group(n) == group))
                                _row(item),
                            ]),
                          ]),
                    ),
                if (_hasMore)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor: TN.onSurfaceVariant,
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          onPressed:
                              _loadingMore ? null : () => _load(more: true),
                          child: Text(
                              _loadingMore ? '불러오는 중…' : '이전 알림 더 보기')),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
