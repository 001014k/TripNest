import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../places/place_text_resolver.dart';
import '../../models/schedule/schedule_model.dart';
import '../infrastructure/paged_rows.dart';

class ScheduleConflict implements Exception {
  const ScheduleConflict();
  @override
  String toString() => '일정이 변경되었거나 삭제됐어요. 목록에서 최신 내용을 다시 확인해 주세요.';
}

/// 친구가 아닌 사람을 참석자로 넣으면 DB 트리거가 거부합니다. (23514)
class ScheduleCollaboratorRejected implements Exception {
  const ScheduleCollaboratorRejected();
  @override
  String toString() => '친구만 참석자로 추가할 수 있어요. 참석자를 다시 선택해 주세요.';
}

class ScheduleService {
  ScheduleService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;
  final SupabaseClient _supabase;

  String? get currentUserId => _supabase.auth.currentUser?.id;
  static final ValueNotifier<int> _changes = ValueNotifier(0);
  static Listenable get changes => _changes;

  Future<List<ScheduleModel>> fetchByDate(DateTime date) => fetchByDateRange(
      DateTime(date.year, date.month, date.day),
      DateTime(date.year, date.month, date.day + 1)
          .subtract(const Duration(microseconds: 1)));

  Future<List<ScheduleModel>> fetchByDateRange(
      DateTime start, DateTime end) async {
    final owner = _supabase.auth.currentUser?.id;
    final rows = await loadRowsById(
        () => _supabase
            .from('schedules')
            .select()
            .gt('end_time', start.toUtc().toIso8601String())
            .lte('start_time', end.toUtc().toIso8601String()),
        isCancelled: () => owner != _supabase.auth.currentUser?.id);
    return rows.map(ScheduleModel.fromJson).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  Future<void> addOrUpdate(ScheduleModel schedule,
      {int? expectedRevision}) async {
    if (expectedRevision == null) {
      await _create([schedule]);
    } else {
      final List<dynamic> updated;
      try {
        updated = await _supabase
            .from('schedules')
            .update(schedule.toJson())
            .eq('id', schedule.id)
            .eq('user_id', schedule.userId)
            .eq('revision', expectedRevision)
            .select('id');
      } on PostgrestException catch (error) {
        if (_collaboratorRejected(error)) {
          throw const ScheduleCollaboratorRejected();
        }
        rethrow;
      }
      if (updated.isEmpty) throw const ScheduleConflict();
    }
    _changes.value++;
  }

  // 최초 생성 재시도는 기존 행을 덮어쓰지 않습니다.
  Future<void> _create(List<ScheduleModel> schedules) async {
    try {
      await _supabase.rpc('create_schedules_once', params: {
        'p_schedules': schedules.map((s) => s.toJson()).toList(),
      });
    } on PostgrestException catch (error) {
      if (error.code == '40001') throw const ScheduleConflict();
      if (_collaboratorRejected(error)) {
        throw const ScheduleCollaboratorRejected();
      }
      rethrow;
    }
  }

  // 23514는 다른 CHECK 제약(시간 순서 등)에서도 쓰이므로 메시지까지 확인합니다.
  static bool _collaboratorRejected(PostgrestException error) =>
      error.code == '23514' &&
      error.message.contains('collaborators must be friends');

  Future<void> addAll(List<ScheduleModel> schedules) async {
    if (schedules.isEmpty) return;
    await _create(schedules);
    _changes.value++;
  }

  /// 일정에 연결된 장소 이름을 한 번에 조회합니다. (장소 ID → 이름)
  Future<Map<String, String>> loadPlaceTitles(Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    if (unique.isEmpty) return const {};
    final rows = await PlaceTextResolver.shared.fill(await _supabase
        .from('user_markers')
        .select('id, title')
        .inFilter('id', unique)
        .isFilter('deleted_at', null));
    return {
      for (final row in rows)
        if ((row['title']?.toString().trim() ?? '').isNotEmpty)
          row['id'].toString(): row['title'].toString().trim()
    };
  }

  /// 참석자 ID를 닉네임으로 바꿉니다. 조회할 수 없는 사람은 결과에서 빠집니다.
  Future<List<String>> loadNicknames(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _supabase
        .from('profiles')
        .select('id, nickname')
        .inFilter('id', ids);
    final names = {
      for (final row in rows)
        row['id'].toString(): row['nickname']?.toString().trim() ?? ''
    };
    return [
      for (final id in ids)
        if (names[id]?.isNotEmpty == true) names[id]!
    ];
  }

  Future<void> delete(String id) async {
    final deleted =
        await _supabase.from('schedules').delete().eq('id', id).select('id');
    if (deleted.isEmpty) throw const ScheduleConflict();
    _changes.value++;
  }
}
