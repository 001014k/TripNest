import 'package:flutter/cupertino.dart'
    show CupertinoDatePicker, CupertinoDatePickerMode;
import '../../widgets/schedule/schedule_browser.dart';
import '../../widgets/schedule/schedule_detail_sheet.dart';
import '../../widgets/places/address_photo_preview.dart';
import '../../models/lists/list_schedule_draft.dart';
import '../../models/markers/marker_model.dart';
import '../../navigation/app_tab_shell.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../../viewmodels/schedule/schedule_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:uuid/uuid.dart';
import '../../design/app_design.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/schedule/schedule_model.dart';
// 저장 실패 종류(충돌·참석자 거부)를 구분해 안내하려고 예외 타입만 가져옵니다.
import '../../services/schedule/schedule_service.dart'
    show ScheduleConflict, ScheduleCollaboratorRejected;
import '../../widgets/navigation/tripnest_navigation.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';
import 'package:provider/provider.dart';

/// 홈과 일정 탭이 같은 흐름으로 일정을 엽니다.
/// 상세 시트 → (내 일정이면) 편집 또는 삭제.
Future<void> openScheduleDetail(
    BuildContext context, ScheduleModel item) async {
  final editable = item.userId == ScheduleEditViewModel().currentUserId;
  final action = await showAppSheet<ScheduleDetailAction>(
      context: context,
      showDragHandle: true,
      builder: (_) => ScheduleDetailSheet(item: item, editable: editable));
  if (!context.mounted) return;
  switch (action) {
    case ScheduleDetailAction.edit:
      await Navigator.push<bool>(
          context,
          AppPageRoute(
            motion: AppMotion.editor,
            builder: (_) => ScheduleEditView(
                date: item.startTime.toLocal(), schedule: item),
          ));
    case ScheduleDetailAction.deleted:
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar('일정을 삭제했어요.'));
    case null:
      break;
  }
}

class ScheduleView extends StatelessWidget {
  const ScheduleView({super.key});

  // 달력 상태와 일정 조회·시간 변경은 ViewModel이 맡습니다.
  // 화면이 사라지면 Provider가 ViewModel을 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => ScheduleViewModel(),
        child: const _ScheduleBody(),
      );
}

class _ScheduleBody extends StatefulWidget {
  const _ScheduleBody();
  @override
  State<_ScheduleBody> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<_ScheduleBody> {
  ScheduleViewModel get _vm => context.read<ScheduleViewModel>();

  @override
  void initState() {
    super.initState();
    _reload();
    ScheduleViewModel.changes.addListener(_reload);
  }

  @override
  void dispose() {
    ScheduleViewModel.changes.removeListener(_reload);
    super.dispose();
  }

  bool _tabWasActive = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = AppTabVisibility.maybeOf(context)?.active ?? true;
    if (active && !_tabWasActive) _reload();
    _tabWasActive = active;
  }

  void _reload() {
    if (mounted) _vm.loadMonth();
  }

  Future<void> _create([DateTime? initialStart]) async {
    await Navigator.push<bool>(
        context,
        AppPageRoute(
          motion: AppMotion.editor,
          builder: (_) =>
              ScheduleEditView(date: _vm.date, initialStart: initialStart),
        ));
  }

  Future<void> _open(ScheduleModel item) async {
    await openScheduleDetail(context, item);
    // 충돌하거나 다른 기기에서 수정된 일정도 다시 열기 전에 최신 상태로 갱신합니다.
    _reload();
  }

  Future<bool> _changeTime(
      ScheduleModel item, DateTime start, DateTime end) async {
    if (!_vm.canChangeTime(item, start, end)) return false;
    final message = await _vm.changeTime(item, start, end);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar(message ?? '일정 시간을 변경했어요.'));
    }
    return message == null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TN.canvas,
        bottomNavigationBar:
            const TripNestNavigation(currentRoute: '/schedule'),
        body: SafeArea(
            child: Consumer<ScheduleViewModel>(
          builder: (context, vm, _) => ScheduleBrowser(
            date: vm.date,
            month: vm.month,
            // 다시 불러오는 동안에도 이전 목록을 그대로 보여 줍니다.
            items: vm.items,
            placeTitles: vm.placeTitles,
            loading: vm.loading,
            hasError: vm.hasError,
            onRetry: _reload,
            onDate: vm.selectDate,
            onOpen: _open,
            canEdit: (item) => !vm.savingTime && vm.owns(item),
            onTimeChange: _changeTime,
            onCreate: _create,
          ),
        )),
      );
}

class ScheduleEditView extends StatefulWidget {
  final DateTime date;
  final ScheduleModel? schedule;
  final DateTime? initialStart;
  final List<MarkerModel> initialPlaces;
  final String? initialTitle;
  const ScheduleEditView(
      {super.key,
      required this.date,
      this.schedule,
      this.initialStart,
      this.initialPlaces = const [],
      this.initialTitle});
  @override
  State<ScheduleEditView> createState() => _ScheduleEditViewState();
}

class _ScheduleEditViewState extends State<ScheduleEditView> {
  final _form = GlobalKey<FormState>();
  // 입력 중인 값은 화면이 들고, 저장·삭제·장소 조회는 ViewModel에 맡깁니다.
  final _vm = ScheduleEditViewModel();
  late final TextEditingController _title;
  late DateTime _start;
  late DateTime _end;
  bool _saving = false;

  /// 열려 있는 선택기: 'date' · 'start' · 'end'
  String? _picker;
  final Map<String, String> _friendNames = {};
  late final String _saveId = widget.schedule?.id ?? const Uuid().v4();
  late final List<String> _scheduleIds =
      List.generate(widget.initialPlaces.length, (_) => const Uuid().v4());
  String? _placeId;
  String _placeLabel = '장소를 선택해 주세요';
  String _placeAddress = '';
  String _placeKeyword = '';
  double? _latitude;
  double? _longitude;
  late List<String> _participants;
  late int _color = widget.schedule?.colorValue ?? scheduleColors.first.$1;

  @override
  void initState() {
    super.initState();
    _placeId = widget.schedule?.placeId;
    _latitude = widget.schedule?.latitude;
    _longitude = widget.schedule?.longitude;
    if (_placeId == null && _latitude != null && _longitude != null) {
      _placeLabel = '지도에서 선택한 위치';
    }
    _participants = [...?widget.schedule?.collaboratorIds];
    if (_participants.isNotEmpty) _loadFriendNames();
    if (_placeId != null) {
      _placeLabel = '장소명을 불러오는 중…';
      _loadPlaceLabel(_placeId!);
    }
    _title = TextEditingController(
        text: widget.schedule?.title ?? widget.initialTitle ?? '');
    _start = widget.schedule?.startTime.toLocal() ??
        widget.initialStart ??
        DateTime(widget.date.year, widget.date.month, widget.date.day, 11);
    _end = widget.schedule?.endTime.toLocal() ??
        _start.add(Duration(
            hours: widget.initialPlaces.isEmpty
                ? 1
                : widget.initialPlaces.length));
    _initial = (
      title: _title.text,
      start: _start,
      end: _end,
      placeId: _placeId,
      participants: {..._participants},
      color: _color,
    );
  }

  late final ({
    String title,
    DateTime start,
    DateTime end,
    String? placeId,
    Set<String> participants,
    int color
  }) _initial;

  /// 처음 열었을 때와 달라진 입력이 있는지 확인합니다.
  bool get _dirty =>
      _title.text != _initial.title ||
      _start != _initial.start ||
      _end != _initial.end ||
      _placeId != _initial.placeId ||
      _color != _initial.color ||
      _participants.length != _initial.participants.length ||
      !_initial.participants.containsAll(_participants);

  Future<void> _confirmLeave() async {
    if (_saving) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (_) => const AppConfirmDialog(
          title: '변경 내용을 버릴까요?',
          message: '저장하지 않은 내용은 사라져요.',
          confirmLabel: '버리기',
          destructive: true,
          icon: Icons.edit_off_outlined),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  Future<void> _loadPlaceLabel(String placeId) async {
    try {
      final place = await _vm.loadPlace(placeId);
      if (!mounted || _placeId != placeId) return;
      final title = place?['title']?.toString().trim();
      setState(() {
        _placeLabel = title == null || title.isEmpty ? '연결된 장소 정보 없음' : title;
        _placeAddress = place?['address']?.toString().trim() ?? '';
        _latitude = (place?['lat'] as num?)?.toDouble() ?? _latitude;
        _longitude = (place?['lng'] as num?)?.toDouble() ?? _longitude;
        _placeKeyword = place?['keyword']?.toString() ?? '';
      });
    } catch (_) {
      if (!mounted || _placeId != placeId) return;
      setState(() => _placeLabel = '장소명을 불러오지 못했어요');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _changeDateTime(bool start, DateTime value) {
    setState(() {
      if (start) {
        final duration = _end.difference(_start);
        _start = value;
        _end = value.add(duration);
      } else {
        _end = value;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (!_end.isAfter(_start)) {
      _error('종료 시간은 시작 시간보다 늦어야 해요.');
      return;
    }
    if (widget.initialPlaces.isNotEmpty &&
        _end.difference(_start).inMinutes < widget.initialPlaces.length) {
      _error('장소마다 최소 1분 이상의 시간을 지정해 주세요.');
      return;
    }
    final userId = _vm.currentUserId;
    if (userId == null) {
      _error('로그인 후 일정을 저장해 주세요.');
      return;
    }
    final old = widget.schedule;
    if (old != null && old.userId != userId) {
      _error('일정 소유자만 수정할 수 있어요.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (widget.initialPlaces.isNotEmpty) {
        await _vm.saveAll(buildListSchedules(
            places: widget.initialPlaces,
            scheduleIds: _scheduleIds,
            userId: userId,
            title: _title.text,
            start: _start,
            end: _end,
            participants: _participants,
            colorValue: _color));
      } else {
        await _vm.save(
            ScheduleModel(
                id: _saveId,
                userId: old?.userId ?? userId,
                title: _title.text.trim(),
                startTime: _start,
                endTime: _end,
                colorValue: _color,
                placeId: _placeId,
                latitude: _latitude,
                longitude: _longitude,
                collaboratorIds: _participants),
            expectedRevision: old?.revision);
      }
      // 저장이 끝난 순간에만 완료 햄틱을 줍니다.
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context, true);
    } on ScheduleConflict catch (error) {
      _error(error.toString());
    } on ScheduleCollaboratorRejected catch (error) {
      _error(error.toString());
    } catch (_) {
      _error('저장하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _error(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(text));
    }
  }

  Future<void> _delete() async {
    if (widget.schedule?.userId != _vm.currentUserId) {
      _error('일정 소유자만 삭제할 수 있어요.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const AppConfirmDialog(
          title: '일정을 삭제할까요?',
          message: '삭제하면 되돌릴 수 없어요.',
          confirmLabel: '삭제',
          destructive: true,
          icon: Icons.event_busy_outlined),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _vm.delete(widget.schedule!.id);
      if (mounted) Navigator.pop(context, true);
    } on ScheduleConflict catch (error) {
      // 다른 기기에서 이미 지웠거나 바뀐 일정이면 재시도 대신 최신 내용을 확인하도록 안내해요.
      _error(error.toString());
    } catch (_) {
      _error('삭제하지 못했어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPlace() async {
    try {
      final places = await _vm.recentPlaces();
      if (!mounted) return;
      final selected = await showAppSheet<Map<String, dynamic>>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => AppSheet(
          title: '저장한 장소 선택',
          subtitle: '이 일정에 연결할 장소를 선택해 주세요.',
          children: [
            if (places.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(20),
                  child:
                      Text('먼저 지도에 장소를 저장해 주세요.', style: AppDesign.bodyMedium)),
            for (final place in places)
              AppSheetOption(
                title: place['title']?.toString() ?? '장소',
                subtitle: place['address']?.toString(),
                icon: Icons.place_outlined,
                selected: place['id']?.toString() == _placeId,
                onTap: () => Navigator.pop(sheet, place),
              ),
          ],
        ),
      );
      if (selected != null && mounted) {
        setState(() {
          _placeId = selected['id']?.toString();
          _placeLabel = selected['title']?.toString() ?? '장소';
          _placeAddress = selected['address']?.toString().trim() ?? '';
          _latitude = (selected['lat'] as num?)?.toDouble();
          _longitude = (selected['lng'] as num?)?.toDouble();
          _placeKeyword = selected['keyword']?.toString() ?? '';
        });
      }
    } catch (_) {
      _error('장소를 불러오지 못했어요. 다시 시도해 주세요.');
    }
  }

  Future<void> _pickParticipants() async {
    try {
      final friends = await _vm.loadFriends();
      if (!mounted) return;
      final selected = {..._participants};
      final result = await showAppSheet<List<String>>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => StatefulBuilder(
            builder: (context, update) => AppSheet(
                  title: '참석자 선택',
                  subtitle: '함께 여행할 친구를 선택해 주세요.',
                  footer: FilledButton(
                      onPressed: () => Navigator.pop(sheet, selected.toList()),
                      child: Text('선택 완료 · ${selected.length}명')),
                  children: [
                    if (friends.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('등록된 친구가 없어요.',
                              style: AppDesign.bodyMedium)),
                    for (final friend in friends)
                      AppSheetOption(
                        title: friend.nickname,
                        icon: Icons.person_outline,
                        selected: selected.contains(friend.id),
                        onTap: () => update(() {
                          final id = friend.id;
                          selected.contains(id)
                              ? selected.remove(id)
                              : selected.add(id);
                        }),
                      ),
                  ],
                )),
      );
      if (result != null && mounted) {
        setState(() {
          for (final friend in friends) {
            _friendNames[friend.id] = friend.nickname;
          }
          _participants = result;
        });
      }
    } catch (_) {
      _error('친구 목록을 불러오지 못했어요.');
    }
  }

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  String _dateLabel(DateTime value) =>
      '${value.month}월 ${value.day}일 (${_weekdays[value.weekday - 1]})';

  void _togglePicker(String picker) {
    FocusScope.of(context).unfocus();
    setState(() => _picker = _picker == picker ? null : picker);
  }

  /// 시작 날짜를 바꾸면 일정 길이를 유지한 채 종료도 함께 옮깁니다.
  void _changeDate(DateTime day) => _changeDateTime(
      true, DateTime(day.year, day.month, day.day, _start.hour, _start.minute));

  Future<void> _loadFriendNames() async {
    try {
      final friends = await _vm.loadFriends();
      if (!mounted) return;
      setState(() {
        for (final friend in friends) {
          _friendNames[friend.id] = friend.nickname;
        }
      });
    } catch (_) {
      // 이름을 못 불러와도 참석자 수와 편집은 그대로 쓸 수 있어요.
    }
  }

  Widget _label(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(
              child: Semantics(
                  header: true, child: Text(text, style: TN.labelMd))),
          if (trailing != null) trailing,
        ]),
      );

  BoxDecoration _box({bool focused = false}) => BoxDecoration(
        color: TN.surface,
        borderRadius: BorderRadius.circular(TN.radiusMd),
        border: Border.all(
            color: focused ? TN.primary : TN.outlineVariant,
            width: focused ? 1.5 : 1),
      );

  Widget _dateField() {
    final open = _picker == 'date';
    return Semantics(
      button: true,
      label: '날짜 ${_dateLabel(_start)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: _saving ? null : () => _togglePicker('date'),
        borderRadius: BorderRadius.circular(TN.radiusMd),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: _box(focused: open),
          child: Row(children: [
            const Icon(Icons.calendar_today_outlined,
                size: 18, color: TN.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(_dateLabel(_start), style: TN.bodyLg)),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: TN.outline),
          ]),
        ),
      ),
    );
  }

  Widget _timeBox(bool start) {
    final value = start ? _start : _end;
    final key = start ? 'start' : 'end';
    final open = _picker == key;
    final otherDay = !start && !DateUtils.isSameDay(_start, _end);
    final text = otherDay
        ? '${value.month}/${value.day} ${scheduleTime(value)}'
        : scheduleTime(value);
    return Expanded(
      child: Semantics(
        button: true,
        label: '${start ? '시작' : '종료'} $text',
        excludeSemantics: true,
        child: InkWell(
          onTap: _saving ? null : () => _togglePicker(key),
          borderRadius: BorderRadius.circular(TN.radiusMd),
          child: Container(
            // 고정 높이는 글꼴·글자 크기에 따라 넘칠 수 있어 최소 높이만 지정합니다.
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: _box(focused: open),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(start ? '시작' : '종료', style: TN.labelMd),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(text,
                      style: TN
                          .monoMd(
                              color: _end.isAfter(_start) || start
                                  ? TN.onSurface
                                  : TN.error)
                          .copyWith(fontSize: 17)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pickerPanel() {
    final picker = _picker;
    if (picker == null) return const SizedBox.shrink();
    final Widget child;
    if (picker == 'date') {
      child = CalendarDatePicker(
        key: ValueKey('date-${_start.year}-${_start.month}-${_start.day}'),
        initialDate: _start,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200),
        onDateChanged: _changeDate,
      );
    } else {
      final start = picker == 'start';
      final value = start ? _start : _end;
      child = SizedBox(
        height: 180,
        child: CupertinoDatePicker(
          key: ValueKey(
              'time-$picker-${_start.year}-${_start.month}-${_start.day}'),
          // 종료는 다음 날로 넘어갈 수 있도록 날짜도 함께 고릅니다.
          mode: start
              ? CupertinoDatePickerMode.time
              : CupertinoDatePickerMode.dateAndTime,
          initialDateTime: value,
          use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          onDateTimeChanged: (value) => _changeDateTime(start, value),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        child: IgnorePointer(ignoring: _saving, child: child),
      ),
    );
  }

  Widget _placeCard() {
    final hasPlace = _placeId != null || _latitude != null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TN.card(),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _saving ? null : _pickPlace,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(TN.radiusMd),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: hasPlace && _placeId != null
                      ? AddressPhotoPreview(
                          key: ValueKey('schedule-place-$_placeId'),
                          address: _placeAddress,
                          title: _placeLabel,
                          keyword: _placeKeyword.isEmpty ? null : _placeKeyword,
                          size: 44)
                      : const ColoredBox(
                          color: TN.surfaceContainerLow,
                          child: Icon(Icons.place_outlined, color: TN.primary)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_placeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: hasPlace
                            ? TN.titleMd
                            : TN.bodyLg.copyWith(color: TN.onSurfaceVariant)),
                    if (_placeAddress.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(_placeAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.bodySm),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(hasPlace ? '변경' : '선택',
                  style: TN.labelMd.copyWith(
                      color: TN.primary, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _participantsCard() => Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: [
            for (final id in _participants) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                child: Row(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: TN.secondaryContainer,
                    child: Text((_friendNames[id] ?? '친구').characters.first,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: TN.primaryContainer)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(_friendNames[id] ?? '친구',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.titleMd)),
                  IconButton(
                    tooltip: '${_friendNames[id] ?? '친구'} 빼기',
                    onPressed: _saving
                        ? null
                        : () => setState(() => _participants =
                            _participants.where((p) => p != id).toList()),
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: TN.outline),
                  ),
                ]),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            ],
            InkWell(
              onTap: _saving ? null : _pickParticipants,
              child: const SizedBox(
                height: 56,
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.person_add_alt_1_outlined,
                      size: 22, color: TN.primary),
                  SizedBox(width: 8),
                  Text('참석자 추가하기',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: TN.primary)),
                ]),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      // 제목 입력마다 화면 전체를 다시 그리지 않고 뒤로 가기 가능 여부만 갱신합니다.
      listenable: _title,
      builder: (context, child) => PopScope(
          canPop: !_saving && !_dirty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmLeave();
          },
          child: child!),
      child: Scaffold(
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
              tooltip: '닫기',
              onPressed: _saving ? null : () => Navigator.maybePop(context),
              icon: const Icon(Icons.close_rounded)),
          title: Text(widget.schedule == null ? '일정 추가' : '일정 수정',
              style: TN.headlineSm),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
              color: TN.canvas,
              border: Border(top: BorderSide(color: Color(0xFFE8E8E9)))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  TN.pageMargin, 12, TN.pageMargin, 12),
              child: Row(children: [
                if (widget.schedule != null) ...[
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _saving ? null : _delete,
                      style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: TN.error,
                          backgroundColor: TN.surface,
                          side: TN.hairline,
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(TN.radiusMd))),
                      child: const Icon(Icons.delete_outline_rounded,
                          semanticLabel: '일정 삭제'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                          backgroundColor: TN.primary,
                          foregroundColor: TN.onPrimary,
                          disabledBackgroundColor:
                              TN.primary.withValues(alpha: .38),
                          disabledForegroundColor: TN.onPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(TN.radiusMd)),
                          textStyle: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      child: Text(_saving
                          ? '처리 중…'
                          : widget.initialPlaces.isEmpty
                              ? '저장하기'
                              : '${widget.initialPlaces.length}개 일정 추가'),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        body: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 4, TN.pageMargin, TN.sectionGap),
            children: [
              Text(
                  widget.schedule == null
                      ? '새로운 여행 일정을 계획해 보세요.'
                      : '여행 일정을 자유롭게 수정해 보세요.',
                  style: TN.bodyMd),
              const SizedBox(height: 20),
              _label('기본 정보'),
              TextFormField(
                controller: _title,
                enabled: !_saving,
                style: TN.bodyLg,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: '일정 제목을 입력해 주세요',
                  hintStyle:
                      const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
                  filled: true,
                  fillColor: TN.surface,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      borderSide: TN.hairline),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      borderSide:
                          const BorderSide(color: TN.primary, width: 1.5)),
                  errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      borderSide:
                          const BorderSide(color: TN.error, width: 1.5)),
                  focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      borderSide:
                          const BorderSide(color: TN.error, width: 1.5)),
                  disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd),
                      borderSide: TN.hairline),
                  errorStyle: TN.bodySm.copyWith(color: TN.error),
                  suffixIcon: ListenableBuilder(
                    listenable: _title,
                    builder: (context, _) => _title.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: '제목 지우기',
                            onPressed: _saving ? null : _title.clear,
                            icon: const Icon(Icons.cancel_rounded,
                                size: 20, color: TN.outline)),
                  ),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? '일정 제목을 입력해 주세요.'
                    : null,
              ),
              const SizedBox(height: 24),
              _label('날짜와 시간'),
              _dateField(),
              const SizedBox(height: 8),
              Row(children: [
                _timeBox(true),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward_rounded,
                      size: 20, color: TN.outline),
                ),
                _timeBox(false),
              ]),
              _pickerPanel(),
              if (!_end.isAfter(_start))
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('종료 시간은 시작 시간보다 늦어야 해요.',
                        style: TN.bodySm.copyWith(color: TN.error))),
              const SizedBox(height: 24),
              _label('장소'),
              if (widget.initialPlaces.isNotEmpty)
                _listPlacesPreview()
              else
                _placeCard(),
              const SizedBox(height: 24),
              _label('색상'),
              _colorPicker(),
              const SizedBox(height: 24),
              _label('함께하는 사람',
                  trailing: _participants.isEmpty
                      ? null
                      : Text('${_participants.length}명 참여', style: TN.labelMd)),
              _participantsCard(),
            ],
          ),
        ),
      ));

  Widget _listPlacesPreview() {
    final count = widget.initialPlaces.length;
    final minutes = _end.difference(_start).inMinutes;
    return Container(
      padding: const EdgeInsets.all(TN.cardPadding),
      decoration: TN.card(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('리스트 장소 $count개', style: TN.headlineSm),
        const SizedBox(height: 4),
        const Text('리스트 순서대로 방문할 장소예요.', style: TN.bodySm),
        const SizedBox(height: 16),
        for (var i = 0; i < count; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
            ),
          _listPlacePreview(i, count, minutes),
        ],
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: TN.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TN.radiusMd)),
          child: const Text('시간은 균등 배정돼요. 이동 시간은 별도이며, 저장 후 각 일정을 수정할 수 있어요.',
              style: TN.bodySm),
        ),
      ]),
    );
  }

  Widget _listPlacePreview(int index, int count, int minutes) {
    final place = widget.initialPlaces[index];
    final start = _start.add(Duration(minutes: minutes * index ~/ count));
    final end = index == count - 1
        ? _end
        : _start.add(Duration(minutes: minutes * (index + 1) ~/ count));
    String label(DateTime value) => DateUtils.isSameDay(value, _start)
        ? scheduleTime(value)
        : '${value.month}/${value.day} ${scheduleTime(value)}';
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration:
            const BoxDecoration(color: TN.primary, shape: BoxShape.circle),
        child: Text('${index + 1}',
            semanticsLabel: '${index + 1}번째 장소',
            style: TN.monoMd(color: TN.onPrimary).copyWith(fontSize: 13)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(place.title, style: TN.titleMd),
          const SizedBox(height: 2),
          Text(place.address.isEmpty ? '주소 정보 없음' : place.address,
              style: TN.bodySm),
          const SizedBox(height: 6),
          Text(
              minutes < count
                  ? '시간을 더 확보해 주세요'
                  : '${label(start)} – ${label(end)}',
              style: minutes < count
                  ? TN.bodySm.copyWith(color: TN.error)
                  : TN.monoMd(color: TN.primary).copyWith(fontSize: 13)),
        ]),
      ),
      const SizedBox(width: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        child: SizedBox(
          width: 48,
          height: 48,
          child: AddressPhotoPreview(
              key: ValueKey('schedule-preview-${place.id}'),
              keyword: place.keyword,
              address: place.address,
              title: place.title,
              size: 48),
        ),
      ),
    ]);
  }

  /// 달력·타임라인에서 일정을 구분하는 색을 고릅니다. (터치 영역 48pt)
  Widget _colorPicker() => Wrap(
        spacing: 4,
        children: [
          for (final (value, name) in scheduleColors)
            Semantics(
              label: '$name 색상',
              selected: _color == value,
              button: true,
              child: InkResponse(
                onTap: _saving ? null : () => setState(() => _color = value),
                radius: 24,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : TN.stateChange,
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(value),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: _color == value
                                ? TN.onSurface
                                : Colors.transparent,
                            width: 2,
                            strokeAlign: BorderSide.strokeAlignOutside),
                      ),
                      child: _color == value
                          ? const Icon(Icons.check_rounded,
                              size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}
