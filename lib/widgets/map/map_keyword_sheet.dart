import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/tn_parts.dart';
import 'map_place_sheets.dart';

/// 키워드를 두 줄 격자로 고르는 시트입니다. 완료를 눌러야 선택이 적용돼요.
class MapKeywordSheet extends StatefulWidget {
  const MapKeywordSheet(
      {super.key,
      required this.keywords,
      required this.selected,
      this.allowMultiple = true});
  final Map<String, IconData> keywords;
  final Set<String> selected;
  final bool allowMultiple;
  @override
  State<MapKeywordSheet> createState() => _MapKeywordSheetState();
}

class _MapKeywordSheetState extends State<MapKeywordSheet> {
  late final Set<String> _selected = Set.of(widget.selected);

  // 자주 찾는 키워드를 지도 위 버튼과 같은 순서로 먼저 보여 줍니다.
  static const _first = ['카페', '음식점', '호텔'];
  late final List<String> _keywords = [
    for (final keyword in _first)
      if (widget.keywords.containsKey(keyword)) keyword,
    for (final keyword in widget.keywords.keys)
      if (!_first.contains(keyword)) keyword,
  ];

  void _toggle(String keyword) => setState(() {
        if (_selected.remove(keyword)) return;
        if (!widget.allowMultiple) _selected.clear();
        _selected.add(keyword);
      });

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
                          child:
                              const Text('키워드 선택', style: TN.headlineMd)),
                      const SizedBox(height: 4),
                      Text(
                          widget.allowMultiple
                              ? '하나 또는 여러 개를 선택할 수 있어요.'
                              : '원하는 키워드를 선택하고 완료를 눌러 주세요.',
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
              child: LayoutBuilder(builder: (context, box) {
                // 글자가 커서 두 칸에 들어가지 않으면 한 줄에 하나씩 놓습니다.
                final half = (box.maxWidth - 8) / 2;
                final needed =
                    28 + 20 + 8 + 22 + MediaQuery.textScalerOf(context).scale(62);
                final width = half >= needed ? half : box.maxWidth;
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final keyword in _keywords)
                    SizedBox(
                      width: width,
                      child: _KeywordTile(
                          icon: widget.keywords[keyword]!,
                          label: mapKeywordLabel(keyword),
                          selected: _selected.contains(keyword),
                          onTap: () => _toggle(keyword)),
                    ),
                ]);
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(children: [
              OutlinedButton(
                  style: tnSecondaryButton(height: 52),
                  onPressed: _selected.isEmpty
                      ? null
                      : () => setState(_selected.clear),
                  child: const Text('초기화')),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                    style: tnPrimaryButton(height: 52),
                    onPressed: () =>
                        Navigator.pop(context, Set<String>.of(_selected)),
                    child: Text(
                        _selected.isEmpty
                            ? '전체 보기 · 완료'
                            : '${_selected.length}개 선택 · 완료',
                        textAlign: TextAlign.center)),
              ),
            ]),
          ),
        ]),
      );
}

class _KeywordTile extends StatelessWidget {
  const _KeywordTile(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TN.radiusMd),
        side: BorderSide(
            color: selected ? TN.primary : TN.outlineVariant,
            width: selected ? 1.5 : 1));
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? TN.secondaryContainer : TN.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(children: [
                Icon(icon, size: 20, color: TN.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: TN.onSurface)),
                ),
                if (selected)
                  const Icon(Icons.check_rounded,
                      size: 18, color: TN.primary),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
