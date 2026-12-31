import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../design/tripnest_tokens.dart';
import '../../navigation/app_page_route.dart';
import '../../views/markers/markerdetail_view.dart';
import '../common/tn_parts.dart';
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

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  static String _date(DateTime day) =>
      '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]})';

  /// 시간은 앞에, 날짜는 뒤에 적습니다. 날을 넘기면 두 줄로 나눠요.
  Widget _when() {
    final start = item.startTime.toLocal(), end = item.endTime.toLocal();
    const time = TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: TN.primary,
        fontFeatures: [FontFeature.tabularFigures()]);
    if (DateUtils.isSameDay(start, end)) {
      return Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('${scheduleTime(start)} – ${scheduleTime(end)}', style: time),
            Text(_date(start), style: TN.bodySm),
          ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (label, value) in [('시작', start), ('종료', end)])
        Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label, style: TN.bodySm),
              Text(scheduleTime(value), style: time),
              Text(_date(value), style: TN.bodySm),
            ]),
    ]);
  }

  Widget _row(
          {required IconData icon,
          required String title,
          String? subtitle,
          Widget? trailing,
          VoidCallback? onTap}) =>
      MergeSemantics(
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                Icon(icon, size: 24, color: TN.outline),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: TN.titleMd),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(subtitle, style: TN.bodySm),
                        ],
                      ]),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 12),
                  trailing,
                ],
              ]),
            ),
          ),
        ),
      );

  void _openPlace(
      LatLng position, String title, String address, String keyword) {
    Navigator.push(
        context,
        AppPageRoute(
            builder: (_) => MarkerDetailView(
                marker: Marker(
                    markerId: MarkerId(item.placeId!),
                    position: position,
                    infoWindow: InfoWindow(title: title, snippet: address)),
                keyword: keyword)));
  }

  Widget _placeRow() {
    if (_place == null) {
      return _row(
          icon: Icons.location_on_outlined,
          title: item.latitude != null ? '지도에서 선택한 위치' : '장소 미지정');
    }
    return FutureBuilder<Map<String, dynamic>?>(
        future: _place,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState != ConnectionState.done;
          final title = snapshot.data?['title']?.toString().trim() ?? '';
          final address = snapshot.data?['address']?.toString().trim() ?? '';
          // 저장한 장소를 고른 일정에는 좌표가 없어 장소 쪽 좌표를 씁니다.
          final lat = (snapshot.data?['lat'] as num?)?.toDouble();
          final lng = (snapshot.data?['lng'] as num?)?.toDouble();
          final position =
              lat == null || lng == null ? null : LatLng(lat, lng);
          final openable = title.isNotEmpty && position != null;
          return _row(
              icon: Icons.location_on_outlined,
              title: loading
                  ? '장소를 불러오는 중…'
                  : title.isEmpty
                      ? '연결된 장소 정보 없음'
                      : title,
              subtitle: address.isEmpty ? null : address,
              trailing: openable
                  ? const Icon(Icons.chevron_right_rounded,
                      size: 20, color: TN.outline)
                  : null,
              onTap: openable
                  ? () => _openPlace(position, title, address,
                      snapshot.data?['keyword']?.toString() ?? '')
                  : null);
        });
  }

  Widget _peopleRow() {
    final count = item.collaboratorIds?.length ?? 0;
    if (count == 0) {
      return _row(icon: Icons.people_outline_rounded, title: '함께하는 사람 없음');
    }
    return FutureBuilder<List<String>>(
        future: _people,
        builder: (context, snapshot) {
          final names = snapshot.data ?? const <String>[];
          final shown = names.take(3).toList();
          return _row(
              icon: Icons.people_outline_rounded,
              title: '함께하는 사람 $count명',
              subtitle: names.isEmpty
                  ? null
                  : names.length < count
                      ? '${names.join(', ')} 외 ${count - names.length}명'
                      : names.join(', '),
              trailing: shown.isEmpty
                  ? null
                  : SizedBox(
                      width: 30.0 + 24 * (shown.length - 1),
                      height: 30,
                      child: Stack(children: [
                        for (var i = 0; i < shown.length; i++)
                          Positioned(
                            left: 24.0 * i,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                  color: TN.surface, shape: BoxShape.circle),
                              child: TNAvatar(name: shown[i], size: 26),
                            ),
                          ),
                      ]),
                    ));
        });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: widget.editable
                                    ? TN.primary
                                    : TN.outline,
                                shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text(widget.editable ? '내 일정' : '공유받은 일정',
                            style: TN.labelMd),
                      ]),
                      const SizedBox(height: 6),
                      Semantics(
                          header: true,
                          child: Text(item.title, style: TN.headlineMd)),
                      const SizedBox(height: 6),
                      _when(),
                    ]),
              ),
              const SizedBox(width: 12),
              IconButton(
                  tooltip: '닫기',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                      backgroundColor: TN.surfaceContainerLow,
                      foregroundColor: TN.onSurface),
                  icon: const Icon(Icons.close_rounded, size: 24)),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TNCard(
                  dividerIndent: 0, children: [_placeRow(), _peopleRow()]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: widget.editable
                ? Row(children: [
                    OutlinedButton.icon(
                      onPressed: _deleting ? null : _delete,
                      style: tnSecondaryButton(height: 52).copyWith(
                          foregroundColor: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.disabled)
                                  ? TN.outline
                                  : TN.error)),
                      icon: const Icon(Icons.delete_outline_rounded, size: 22),
                      label: const Text('삭제'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _deleting
                            ? null
                            : () => Navigator.pop(
                                context, ScheduleDetailAction.edit),
                        style: tnPrimaryButton(height: 52),
                        icon: const Icon(Icons.edit_outlined, size: 22),
                        label: Text(_deleting ? '삭제 중…' : '일정 편집'),
                      ),
                    ),
                  ])
                : const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Icon(Icons.info_outline_rounded,
                            size: 16, color: TN.onSurfaceVariant),
                        SizedBox(width: 4),
                        Expanded(
                            child: Text(
                                '공유받은 일정은 읽기 전용이에요. 소유자만 수정하거나 삭제할 수 있어요.',
                                style: TN.bodySm)),
                      ]),
          ),
        ]),
      );
}
