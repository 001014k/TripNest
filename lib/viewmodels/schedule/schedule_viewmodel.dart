import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import '../../models/schedule/schedule_model.dart';
import '../../services/friends/friend_service.dart';
import '../../services/markers/marker_service.dart';
import '../../services/schedule/schedule_service.dart';

/// 선택한 날짜의 일정과 연결된 장소 이름입니다. (장소 ID → 이름)
typedef DaySchedule = ({List<ScheduleModel> items, Map<String, String> places});

/// 홈의 일정 카드와 일정 탭이 함께 쓰는 일정 조회·상태 관리입니다.
class ScheduleViewModel extends ChangeNotifier {
  ScheduleViewModel({SupabaseClient? client, ScheduleService? service})
      : _service = service ?? ScheduleService(client: client);
  final ScheduleService _service;

  /// 어느 화면에서든 일정이 저장·삭제되면 알려 줍니다.
  static Listenable get changes => ScheduleService.changes;

  String? get currentUserId => _service.currentUserId;
  bool owns(ScheduleModel item) => item.userId == currentUserId;

  // ── 일정 탭 달력 상태 ──
  DateTime date = DateUtils.dateOnly(DateTime.now());
  DateTime month = DateTime.now();

  /// 다시 불러오는 동안에도 이전 목록을 그대로 보여 줍니다.
  List<ScheduleModel> items = const [];
  Map<String, String> placeTitles = const {};
  bool loading = true, hasError = false, savingTime = false;
  int _revision = 0;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    super.dispose();
  }

  /// 월 경계에 걸친 주도 일정 유무를 표시할 수 있도록 달력에 보이는 6주를 모두 조회합니다.
  Future<void> loadMonth() async {
    final revision = ++_revision;
    loading = true;
    hasError = false;
    notifyListeners();
    final first = DateTime(month.year, month.month);
    // 화면 달력(ScheduleBrowser)과 같이 월요일에 시작하는 6주입니다.
    final start = DateTime(first.year, first.month, 2 - first.weekday);
    try {
      final result = await _service.fetchByDateRange(
          start,
          DateTime(start.year, start.month, start.day + 42)
              .subtract(const Duration(microseconds: 1)));
      if (revision != _revision) return;
      items = result;
      // 장소 이름은 한 번에 조회하고, 실패해도 일정 목록은 그대로 보여 줍니다.
      try {
        final titles = await _service
            .loadPlaceTitles(result.map((e) => e.placeId).whereType<String>());
        if (revision == _revision) placeTitles = {...placeTitles, ...titles};
      } catch (_) {}
    } catch (_) {
      if (revision == _revision) hasError = true;
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// 다른 달을 고르면 그 달을 새로 불러옵니다.
  void selectDate(DateTime value) {
    date = DateUtils.dateOnly(value);
    if (value.year != month.year || value.month != month.month) {
      month = value;
      loadMonth();
    } else {
      notifyListeners();
    }
  }

  /// 내 일정이고, 다른 저장이 없고, 종료가 시작보다 늦을 때만 시간을 바꿀 수 있어요.
  bool canChangeTime(ScheduleModel item, DateTime start, DateTime end) =>
      !savingTime && owns(item) && end.isAfter(start);

  /// 타임라인에서 끌어 바꾼 시간을 저장합니다. 먼저 [canChangeTime]으로 확인하세요.
  /// 성공하면 null, 실패하면 사용자에게 보여 줄 문구를 돌려줍니다.
  Future<String?> changeTime(
      ScheduleModel item, DateTime start, DateTime end) async {
    savingTime = true;
    notifyListeners();
    try {
      await _service.addOrUpdate(scheduleWithTimes(item, start, end),
          expectedRevision: item.revision);
      return null;
    } catch (error) {
      // 원래 시간으로 되돌리기 위해 다시 불러옵니다.
      loadMonth();
      return error is ScheduleConflict
          ? error.toString()
          : '시간 변경을 저장하지 못해 원래 시간으로 되돌렸어요.';
    } finally {
      savingTime = false;
      notifyListeners();
    }
  }

  // ── 홈 일정 카드 ──

  /// 하루치 일정과 연결된 장소 이름을 불러옵니다. 장소 이름은 실패해도 비워 둡니다.
  Future<DaySchedule> loadDay(DateTime day) async {
    final result = await _service.fetchByDate(day);
    var places = const <String, String>{};
    final ids = result
        .map((item) => item.placeId)
        .whereType<String>()
        .where((id) => id.isNotEmpty);
    if (ids.isNotEmpty) {
      try {
        places = await _service.loadPlaceTitles(ids);
      } catch (_) {}
    }
    return (items: result, places: places);
  }

  /// [start]부터 [days]일 동안 일정이 걸쳐 있는 모든 날짜를 돌려줍니다.
  Future<Set<DateTime>> loadEventDates(DateTime start, {int days = 31}) async {
    final rangeEnd = DateTime(start.year, start.month, start.day + days);
    final result = await _service.fetchByDateRange(
        start, rangeEnd.subtract(const Duration(microseconds: 1)));
    final dates = <DateTime>{};
    for (final item in result) {
      var day = DateUtils.dateOnly(item.startTime.toLocal());
      if (day.isBefore(start)) day = start;
      final last = item.endTime.toLocal();
      while (day.isBefore(last) && day.isBefore(rangeEnd)) {
        dates.add(day);
        day = DateTime(day.year, day.month, day.day + 1);
      }
    }
    return dates;
  }
}

/// 홈 화면의 날짜 줄과 일정 카드 상태입니다.
/// 일정 조회는 일정 탭과 같은 [ScheduleViewModel]을 씁니다.
class HomeScheduleViewModel extends ChangeNotifier {
  HomeScheduleViewModel({ScheduleViewModel? schedules})
      : _schedules = schedules ?? ScheduleViewModel() {
    // 어느 화면에서든 일정이 바뀌면 카드를 다시 불러옵니다.
    ScheduleViewModel.changes.addListener(load);
  }
  final ScheduleViewModel _schedules;

  /// 카드에 보여 줄 날짜와 날짜 줄(31일)의 시작일입니다.
  DateTime date = DateUtils.dateOnly(DateTime.now());
  DateTime stripStart = DateUtils.dateOnly(DateTime.now());

  /// 날짜 줄에 점으로 표시할, 일정이 있는 날입니다.
  Set<DateTime> eventDates = const {};

  /// 불러오는 중이면 카드 자리에 스켈레톤을 보여 줍니다.
  bool loading = true;

  /// 마지막 조회가 실패했는지입니다. 홈 상단 실패 배너가 씁니다.
  bool failed = false;

  DaySchedule? _last;
  DateTime? _lastDate;
  int _revision = 0;
  bool _disposed = false;

  /// 선택한 날짜에 마지막으로 불러온 일정입니다.
  /// 조회가 실패해도 같은 날짜라면 이전 내용을 그대로 돌려줍니다.
  DaySchedule? get day =>
      _lastDate != null && DateUtils.isSameDay(_lastDate, date) ? _last : null;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    ScheduleViewModel.changes.removeListener(load);
    _schedules.dispose();
    super.dispose();
  }

  /// 선택한 날짜의 일정을 불러옵니다.
  /// [refreshDates]가 true면 날짜 줄(31일)의 점도 다시 받아요. 같은 날짜 줄 안에서
  /// 날짜만 바꿀 때는 점이 그대로이므로 다시 조회하지 않습니다.
  void load({bool refreshDates = true}) {
    if (_disposed) return;
    final revision = ++_revision;
    final target = DateUtils.dateOnly(date);
    loading = true;
    notifyListeners();
    _schedules.loadDay(target).then((result) {
      if (_disposed || revision != _revision) return;
      _last = result;
      _lastDate = target;
      failed = false;
      // 날짜 줄 조회가 늦거나 실패해도, 지금 보고 있는 날의 점은 바로 보여 줘요.
      if (result.items.isNotEmpty && !eventDates.contains(target)) {
        eventDates = {...eventDates, target};
      }
    }, onError: (Object error) {
      if (_disposed || revision != _revision) return;
      failed = true;
    }).whenComplete(() {
      if (_disposed || revision != _revision) return;
      loading = false;
      notifyListeners();
    });
    if (refreshDates) _loadEventDates();
  }

  void selectDate(DateTime value) {
    date = DateUtils.dateOnly(value);
    load(refreshDates: false);
  }

  /// 월 칩에서 고른 달로 날짜 줄을 옮깁니다. 이번 달이면 오늘부터 보여요.
  void jumpToMonth(int month) {
    final now = DateUtils.dateOnly(DateTime.now());
    final year = month < now.month ? now.year + 1 : now.year;
    final target = month == now.month ? now : DateTime(year, month, 1);
    if (DateUtils.isSameDay(target, date)) return;
    date = target;
    stripStart = target;
    load();
  }

  /// 날짜 줄(31일)에 일정이 있는 날을 점으로 보여 주기 위해 불러와요.
  Future<void> _loadEventDates() async {
    final start = stripStart;
    try {
      final dates = await _schedules.loadEventDates(start);
      if (_disposed || start != stripStart) return;
      eventDates = dates;
      notifyListeners();
    } catch (error) {
      // 점은 보조 정보라 실패해도 날짜 줄은 그대로 쓸 수 있어요.
      debugPrint('다가오는 일정 점을 불러오지 못했어요: $error');
    }
  }
}

/// 일정 추가·편집 화면의 저장·삭제·장소 조회를 맡습니다.
/// 입력 중인 값(제목, 시간 등)은 화면이 들고 있고, DB 작업만 여기서 합니다.
class ScheduleEditViewModel {
  ScheduleEditViewModel(
      {SupabaseClient? client,
      ScheduleService? service,
      MarkerService? markerService,
      FriendService? friendService})
      : _client = client,
        _service = service ?? ScheduleService(client: client),
        _markerService = markerService,
        _friendService = friendService;
  final SupabaseClient? _client;
  final ScheduleService _service;
  final MarkerService? _markerService;
  final FriendService? _friendService;
  MarkerService get _markers =>
      _markerService ?? MarkerService(client: _client);

  String? get currentUserId => _service.currentUserId;

  Future<Map<String, dynamic>?> loadPlace(String placeId) =>
      _markers.loadMarkerDetail(placeId);

  /// 장소 선택 시트에 보여 줄 최근 저장 장소입니다.
  Future<List<Map<String, dynamic>>> recentPlaces({int limit = 100}) =>
      _markers.getRecentMarkers(limit: limit);

  Future<void> save(ScheduleModel schedule, {int? expectedRevision}) =>
      _service.addOrUpdate(schedule, expectedRevision: expectedRevision);

  Future<void> saveAll(List<ScheduleModel> schedules) =>
      _service.addAll(schedules);

  Future<void> delete(String id) => _service.delete(id);

  /// 참석자로 고를 수 있는 내 친구 목록입니다. (친구 ID → 닉네임)
  /// 실시간 구독이 필요 없어 친구 관리 ViewModel 대신 서비스에서 바로 받아요.
  Future<List<({String id, String nickname})>> loadFriends() async {
    final userId = currentUserId;
    if (userId == null) return const [];
    return (_friendService ?? FriendService(client: _client))
        .fetchFriends(userId);
  }
}
