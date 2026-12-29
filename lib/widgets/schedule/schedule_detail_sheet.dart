import 'package:flutter/material.dart';
import '../../design/app_design.dart';
import '../../models/schedule/schedule_model.dart';
import '../../services/markers/marker_service.dart';
import '../../services/schedule/schedule_service.dart';
import '../common/app_overlays.dart';
import 'schedule_browser.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

enum ScheduleDetailAction { edit, deleted }

/// 홈과 일정 탭이 함께 쓰는 일정 상세 시트입니다.
/// 편집을 누르면 [ScheduleDetailAction.edit], 삭제를 마치면
/// [ScheduleDetailAction.deleted]를 돌려줍니다.
class ScheduleDetailSheet extends StatefulWidget {
  const ScheduleDetailSheet(
      {super.key,
      required this.item,
      required this.editable,
      this.service,
      this.markerService});
  final ScheduleModel item;
  final bool editable;
  final ScheduleService? service;
  final MarkerService? markerService;

  @override
  State<ScheduleDetailSheet> createState() => _ScheduleDetailSheetState();
}

class _ScheduleDetailSheetState extends State<ScheduleDetailSheet> {
  late final ScheduleService _service = widget.service ?? ScheduleService();
  Future<Map<String, dynamic>?>? _place;
  late final Future<List<String>> _people;
  bool _deleting = false;

  ScheduleModel get item => widget.item;

  @override
  void initState() {
    super.initState();
    final placeId = item.placeId;
    if (placeId != null) {
      _place = (widget.markerService ?? MarkerService())
          .loadMarkerDetail(placeId)
          .catchError((_) => null);
    }
    _people = _service.loadNicknames([...?item.collaboratorIds]).catchError(
        (_) => <String>[]);
  }

  Future<void> _delete() async {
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
    setState(() => _deleting = true);
    try {
      await _service.delete(item.id);
      if (mounted) Navigator.pop(context, ScheduleDetailAction.deleted);
    } catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(
          error is ScheduleConflict
              ? error.toString()
              : '삭제하지 못했어요. 다시 시도해 주세요.'));
    }
  }

  Widget _placeTile() {
    if (_place == null) {
      return ListTile(
          leading: const Icon(Icons.place_outlined),
          title: Text(item.latitude != null ? '지도에서 선택한 위치' : '장소 미지정'));
    }
    return FutureBuilder<Map<String, dynamic>?>(
        future: _place,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState != ConnectionState.done;
          final title = snapshot.data?['title']?.toString().trim() ?? '';
          final address = snapshot.data?['address']?.toString().trim() ?? '';
          return ListTile(
              leading: const Icon(Icons.place_outlined),
              title: Text(loading
                  ? '장소를 불러오는 중…'
                  : title.isEmpty
                      ? '연결된 장소 정보 없음'
                      : title),
              subtitle: address.isEmpty ? null : Text(address));
        });
  }

  Widget _peopleTile() {
    final count = item.collaboratorIds?.length ?? 0;
    return FutureBuilder<List<String>>(
        future: _people,
        builder: (context, snapshot) {
          final names = snapshot.data ?? const <String>[];
          return ListTile(
              leading: const Icon(Icons.people_outline),
              title: Text(count == 0 ? '함께하는 사람 없음' : '함께하는 사람 $count명'),
              subtitle: names.isEmpty
                  ? null
                  : Text(names.length < count
                      ? '${names.join(', ')} 외 ${count - names.length}명'
                      : names.join(', ')));
        });
  }

  @override
  Widget build(BuildContext context) => AppSheet(
        title: item.title,
        subtitle: widget.editable ? '내 일정' : '공유받은 일정 · 읽기 전용',
        footer: widget.editable
            ? Row(children: [
                OutlinedButton.icon(
                  onPressed: _deleting ? null : _delete,
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppDesign.travelStamp,
                      minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('삭제'),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: FilledButton.icon(
                  onPressed: _deleting
                      ? null
                      : () => Navigator.pop(context, ScheduleDetailAction.edit),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(_deleting ? '삭제 중…' : '일정 편집'),
                )),
              ])
            : null,
        children: [
          ListTile(
              leading: const Icon(Icons.schedule),
              title: Text(scheduleRange(
                  item.startTime.toLocal(), item.endTime.toLocal()))),
          _placeTile(),
          _peopleTile(),
          if (!widget.editable)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text('일정 소유자만 수정하거나 삭제할 수 있어요.',
                    style: AppDesign.bodySmall)),
        ],
      );
}
