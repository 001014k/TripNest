import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../common/app_overlays.dart';

/// 지도 레이어 한 줄: 리스트 하나(또는 리스트 없이 저장한 장소)입니다.
class MapLayerItem {
  const MapLayerItem(
      {required this.id,
      required this.name,
      required this.count,
      this.icon = Icons.bookmark_outline_rounded});
  final String id;
  final String name;
  final int count;
  final IconData icon;
}

/// 리스트별로 지도에 보일지 켜고 끄는 시트입니다. 스위치를 바꾸면 바로 지도에 반영돼요.
class MapLayerSheet extends StatefulWidget {
  const MapLayerSheet(
      {super.key,
      required this.layers,
      required this.hidden,
      required this.onChanged});
  final List<MapLayerItem> layers;
  final Set<String> hidden;
  final ValueChanged<Set<String>> onChanged;

  @override
  State<MapLayerSheet> createState() => _MapLayerSheetState();
}

class _MapLayerSheetState extends State<MapLayerSheet> {
  late final Set<String> _hidden = {...widget.hidden};

  static const _tones = [
    (TN.secondaryContainer, TN.primaryContainer),
    (Color(0xFFEFE4D6), Color(0xFF634119)),
    (Color(0xFFE8E8E9), TN.onSurfaceVariant),
  ];

  void _set(String id, bool visible) {
    setState(() => visible ? _hidden.remove(id) : _hidden.add(id));
    widget.onChanged({..._hidden});
  }

  void _showAll() {
    setState(_hidden.clear);
    widget.onChanged(<String>{});
  }

  Widget _row(MapLayerItem item, int index) {
    final visible = !_hidden.contains(item.id);
    final tone = _tones[index % _tones.length];
    return MergeSemantics(
      child: InkWell(
        onTap: () => _set(item.id, !visible),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: tone.$1, borderRadius: BorderRadius.circular(12)),
              child: Icon(item.icon, size: 20, color: tone.$2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 2),
                    Text('장소 ${item.count}곳 · ${visible ? '지도에 보이는 중' : '숨김'}',
                        style: TN.bodySm),
                  ]),
            ),
            Switch(
              value: visible,
              thumbColor: const WidgetStatePropertyAll(Colors.white),
              trackColor: WidgetStateProperty.resolveWith((states) =>
                  states.contains(WidgetState.selected)
                      ? TN.primary
                      : TN.outlineVariant),
              trackOutlineColor:
                  const WidgetStatePropertyAll(Colors.transparent),
              onChanged: (value) => _set(item.id, value),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.layers.where((l) => !_hidden.contains(l.id)).length;
    return AppSheet(
      title: '지도에 보일 장소',
      subtitle: '보고 싶은 리스트만 켜 두세요.',
      footer: _hidden.isEmpty
          ? null
          : OutlinedButton(
              onPressed: _showAll,
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: TN.onSurface,
                  side: TN.hairline,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd))),
              child: Text('모두 보이기 · 지금 ${widget.layers.length}개 중 $shown개'),
            ),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: TN.card(),
          child: Material(
            type: MaterialType.transparency,
            child: Column(children: [
              for (var i = 0; i < widget.layers.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                _row(widget.layers[i], i),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('켠 리스트의 장소만 지도에 보여요. 여러 리스트에 담긴 장소는 하나라도 켜져 있으면 보여요.',
              style: TN.bodySm),
        ),
      ],
    );
  }
}
