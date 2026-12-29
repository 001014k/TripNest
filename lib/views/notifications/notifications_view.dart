import '../../design/app_design.dart';
import '../../services/notifications/notification_inbox_service.dart';
import '../../viewmodels/notifications/notifications_viewmodel.dart';
import '../../widgets/places/address_photo_preview.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import '../../navigation/app_page_route.dart';
import 'notification_detail_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key, this.client});
  final SupabaseClient? client;

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => NotificationsViewModel(client: client)..load(),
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
  IconData _icon(Map<String, dynamic> n) => [
        Icons.notifications_none,
        Icons.location_on_outlined,
        Icons.format_list_bulleted,
        Icons.person_add_alt
      ][_kind(n)];
  DateTime _date(Map<String, dynamic> n) =>
      DateTime.tryParse(n['created_at'].toString())?.toLocal() ??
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
    await Navigator.push(context,
        AppPageRoute(builder: (_) => NotificationDetailView(item: item)));
  }

  @override
  Widget build(BuildContext context) {
    // 목록 상태가 바뀌면 다시 그립니다.
    context.watch<NotificationsViewModel>();
    final visible =
        _items.where((n) => _filter == 0 || _kind(n) == _filter).toList();
    return Scaffold(
        backgroundColor: AppDesign.primaryBg,
        appBar: AppBar(
            automaticallyImplyLeading: false,
            backgroundColor: AppDesign.primaryBg,
            surfaceTintColor: Colors.transparent,
            // 뒤로가기 위치를 다른 하위 화면과 같은 왼쪽 8에 둡니다.
            titleSpacing: 8,
            title: TripNestHeader(
                onBack: () => Navigator.pop(context),
                trailing: IconButton(
                    tooltip: '알림 설정',
                    onPressed: () =>
                        Navigator.pushNamed(context, '/notification_settings'),
                    icon: const Icon(Icons.settings_outlined)))),
        bottomNavigationBar: _hasMore && !_loading
            ? SafeArea(
                child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: OutlinedButton(
                        onPressed:
                            _loadingMore ? null : () => _load(more: true),
                        child: Text(_loadingMore ? '불러오는 중…' : '이전 알림 더 보기'))))
            : null,
        body: SafeArea(
            top: false,
            child: Column(children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Expanded(
                              child: Text('알림',
                                  style: TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800))),
                          TextButton(
                              onPressed: _marking
                                  ? null
                                  : () => _read(_items, all: true),
                              child: Text(_marking ? '처리 중' : '모두 읽음',
                                  style: const TextStyle(
                                      decoration: TextDecoration.underline,
                                      color: Color(0xff55555d))))
                        ]),
                        const SizedBox(height: 6),
                        const Text('함께하는 여행 소식을 확인해 보세요.',
                            style: TextStyle(
                                fontSize: 14, color: Color(0xff77777d))),
                        const SizedBox(height: 20),
                        Row(
                            children: List.generate(
                                4,
                                (i) => Expanded(
                                    child: Padding(
                                        padding: EdgeInsets.only(
                                            right: i == 3 ? 0 : 7),
                                        child: ChoiceChip(
                                            label: SizedBox(
                                                width: double.infinity,
                                                child: Text(['전체', '장소', '리스트', '친구'][i],
                                                    textAlign:
                                                        TextAlign.center)),
                                            selected: _filter == i,
                                            onSelected: (_) => _vm.setFilter(
                                                NotificationFilter.values[i]),
                                            showCheckmark: false,
                                            selectedColor:
                                                const Color(0xff222222),
                                            backgroundColor:
                                                const Color(0xfff0f0f2),
                                            side: BorderSide.none,
                                            shape: const StadiumBorder(),
                                            labelStyle: TextStyle(
                                                fontSize: 13,
                                                color: _filter == i
                                                    ? Colors.white
                                                    : const Color(0xff77777d)))))))
                      ])),
              Expanded(
                  child: RefreshIndicator(
                      onRefresh: _load,
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                  if (_error != null)
                                    Padding(
                                        padding: const EdgeInsets.all(30),
                                        child: Column(children: [
                                          Text(_error!,
                                              textAlign: TextAlign.center),
                                          TextButton(
                                              onPressed: _load,
                                              child: const Text('다시 시도'))
                                        ]))
                                  else if (visible.isEmpty)
                                    const Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 70),
                                        child: Column(children: [
                                          Icon(Icons.notifications_none,
                                              size: 42, color: Colors.grey),
                                          SizedBox(height: 14),
                                          Text('아직 받은 알림이 없어요.',
                                              style:
                                                  TextStyle(color: Colors.grey))
                                        ]))
                                  else
                                    for (final group in [
                                      '오늘',
                                      '어제',
                                      '이전 알림'
                                    ]) ...[
                                      if (visible
                                          .any((n) => _group(n) == group))
                                        Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                4, 12, 4, 12),
                                            child: Text(
                                                '$group  ${visible.where((n) => _group(n) == group).length}',
                                                style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.w700))),
                                      for (final item in visible
                                          .where((n) => _group(n) == group))
                                        Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 8),
                                            child: Material(
                                                color: item['is_read'] == true
                                                    ? Colors.white
                                                    : const Color(0xfff5f5f7),
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            18),
                                                    side: const BorderSide(
                                                        color:
                                                            Color(0xffe8e8eb))),
                                                clipBehavior: Clip.antiAlias,
                                                child: InkWell(
                                                    onTap: () => _open(item),
                                                    child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .all(13),
                                                        child: Row(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Container(
                                                                  width: 40,
                                                                  height: 44,
                                                                  decoration: BoxDecoration(
                                                                      color: const Color(
                                                                          0xffededf0),
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              12)),
                                                                  child: Icon(
                                                                      _icon(
                                                                          item),
                                                                      size:
                                                                          24)),
                                                              const SizedBox(
                                                                  width: 11),
                                                              Expanded(
                                                                  child: Column(
                                                                      crossAxisAlignment:
                                                                          CrossAxisAlignment
                                                                              .start,
                                                                      children: [
                                                                    Row(
                                                                        crossAxisAlignment:
                                                                            CrossAxisAlignment.start,
                                                                        children: [
                                                                          if (item['is_read'] !=
                                                                              true)
                                                                            const Padding(
                                                                                padding: EdgeInsets.only(top: 6, right: 6),
                                                                                child: Icon(Icons.circle, size: 6)),
                                                                          Expanded(
                                                                              child: Text(item['title']?.toString() ?? '알림', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis))
                                                                        ]),
                                                                    const SizedBox(
                                                                        height:
                                                                            5),
                                                                    Text(
                                                                        item['body']?.toString() ??
                                                                            '',
                                                                        maxLines:
                                                                            2,
                                                                        overflow:
                                                                            TextOverflow
                                                                                .ellipsis,
                                                                        style: const TextStyle(
                                                                            fontSize:
                                                                                12,
                                                                            height:
                                                                                1.5,
                                                                            color:
                                                                                Color(0xff77777d))),
                                                                    const SizedBox(
                                                                        height:
                                                                            8),
                                                                    Text(
                                                                        '${[
                                                                          '알림',
                                                                          '새 장소',
                                                                          '리스트 업데이트',
                                                                          '친구'
                                                                        ][_kind(item)]} · ${_time(item)}',
                                                                        style: const TextStyle(
                                                                            fontSize:
                                                                                11,
                                                                            color:
                                                                                AppDesign.subtleText))
                                                                  ])),
                                                              const SizedBox(
                                                                  width: 5),
                                                              _NotificationThumbnail(
                                                                  place: _vm
                                                                          .places[
                                                                      NotificationsViewModel
                                                                          .markerIdOf(
                                                                              item)]),
                                                              const Icon(
                                                                  Icons
                                                                      .chevron_right,
                                                                  size: 20,
                                                                  color: Color(
                                                                      0xff9999a0))
                                                            ])))))
                                    ],
                                ]))),
            ])));
  }
}

/// ViewModel이 미리 불러온 장소로 썸네일을 그립니다. 장소가 없으면 자리를 비웁니다.
class _NotificationThumbnail extends StatelessWidget {
  const _NotificationThumbnail({required this.place});
  final Map<String, dynamic>? place;

  @override
  Widget build(BuildContext context) {
    final place = this.place;
    if (place == null) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.only(left: 8, right: 5),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
                width: 44,
                height: 48,
                child: AddressPhotoPreview(
                    address: place['address']?.toString() ?? '',
                    title: place['title']?.toString(),
                    size: 48))));
  }
}
