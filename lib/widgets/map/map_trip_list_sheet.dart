import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_parts.dart';

/// 지도에서 볼 여행 리스트를 고르는 시트입니다. 고르면 바로 지도로 돌아가요.
class MapTripListSheet extends StatelessWidget {
  const MapTripListSheet(
      {super.key,
      required this.lists,
      required this.selectedListId,
      required this.onSelect,
      required this.onReset});
  final List<Map<String, dynamic>> lists;
  final String? selectedListId;
  final ValueChanged<String> onSelect;
  final VoidCallback onReset;

  static const _tones = [TNTone.primary, TNTone.warm, TNTone.neutral];

  Widget _row(int index) {
    final list = lists[index];
    final id = list['id'] as String;
    final places = (list['list_bookmarks'] as List?)?.length ?? 0;
    final people = 1 +
        ((list['list_members'] as List?) ?? [])
            .whereType<Map>()
            .map((member) => member['user_id'])
            .where((id) => id != null && id != list['user_id'])
            .toSet()
            .length;
    final name = list['name']?.toString().trim() ?? '';
    final selected = id == selectedListId;
    final enabled = places > 0;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFFF5F9FB) : Colors.transparent,
        child: InkWell(
          onTap: enabled ? () => onSelect(id) : null,
          child: Opacity(
            opacity: enabled ? 1 : .55,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  TNThumb(
                      icon: Icons.map_outlined,
                      size: 44,
                      tone: _tones[index % _tones.length]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name.isEmpty ? '이름 없는 리스트' : name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TN.titleMd),
                          const SizedBox(height: 2),
                          Text(
                              enabled
                                  ? [
                                      '장소 $places곳',
                                      if (people > 1) '함께 $people명'
                                    ].join(' · ')
                                  : '아직 담은 장소가 없어요',
                              style: TN.bodySm),
                        ]),
                  ),
                  const SizedBox(width: 12),
                  if (selected)
                    const TNTag('보는 중', primary: true)
                  else if (enabled)
                    const Icon(Icons.chevron_right_rounded,
                        size: 20, color: TN.outline),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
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
                      Semantics(
                          header: true,
                          child: const Text('여행 리스트 선택',
                              style: TN.headlineMd)),
                      const SizedBox(height: 4),
                      const Text('고르면 지도가 그 장소들로 바로 이동해요.',
                          style: TN.bodyMd),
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
              child: TNCard(dividerIndent: 0, children: [
                for (var i = 0; i < lists.length; i++) _row(i),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                  style: tnSecondaryButton(height: 52),
                  onPressed: onReset,
                  icon: const Icon(Icons.public_rounded, size: 18),
                  label: const Text('전체 장소 보기')),
            ),
          ),
        ]),
      );
}
