import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../services/places/place_tags.dart';

/// 장소 추가·수정 화면이 함께 쓰는 입력칸 모양입니다.
InputDecoration placeInputDecoration(String hint) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(TN.radiusMd),
      borderSide: BorderSide(color: color, width: width));
  return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
      contentPadding: const EdgeInsets.all(14),
      enabledBorder: border(TN.outlineVariant, 1),
      focusedBorder: border(TN.primary, 1.5),
      disabledBorder: border(const Color(0xFFE8E8E9), 1),
      border: border(TN.outlineVariant, 1));
}

/// 태그를 입력해 칩으로 추가하고 지우는 칸입니다.
class PlaceTagField extends StatelessWidget {
  const PlaceTagField(
      {required this.controller,
      required this.tags,
      required this.decoration,
      required this.onAdd,
      required this.onRemove,
      this.enabled = true,
      super.key});

  final TextEditingController controller;
  final List<String> tags;
  final InputDecoration decoration;
  final bool enabled;

  /// 입력칸의 글자를 태그로 추가합니다.
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final full = tags.length >= PlaceTags.maxCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // 칩을 입력칸 위에 두면 입력하는 동안 키보드나 아래 버튼에 가리지 않아요.
      if (tags.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final tag in tags)
            InputChip(
              label: Text('#$tag'),
              labelStyle: TN.labelMd.copyWith(color: TN.primaryContainer),
              backgroundColor: TN.secondaryContainer,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              deleteIcon: const Icon(Icons.close_rounded, size: 16),
              deleteIconColor: TN.primaryContainer,
              deleteButtonTooltipMessage: '$tag 태그 삭제',
              onDeleted: enabled ? () => onRemove(tag) : null,
            ),
        ]),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: controller,
        enabled: enabled && !full,
        textInputAction: TextInputAction.done,
        style: const TextStyle(fontSize: 15, color: TN.onSurface),
        // 띄어쓰기나 쉼표를 누르면 바로 태그로 바꿉니다.
        onChanged: (text) {
          if (text.contains(RegExp(r'[\s,]'))) onAdd();
        },
        // 완료를 눌러도 키보드를 유지해 이어서 입력할 수 있게 합니다.
        onEditingComplete: () => controller.text.trim().isEmpty
            ? FocusScope.of(context).unfocus()
            : onAdd(),
        decoration: decoration.copyWith(
          suffixIcon: IconButton(
              tooltip: '태그 추가',
              color: TN.primary,
              onPressed: full || !enabled ? null : onAdd,
              icon: const Icon(Icons.add_rounded, size: 22)),
        ),
      ),
      const SizedBox(height: 6),
      Text(
          full
              ? '태그를 모두 추가했어요. (${tags.length}/${PlaceTags.maxCount})'
              : '띄어쓰기나 완료를 누르면 추가돼요. (${tags.length}/${PlaceTags.maxCount})',
          style: TN.bodySm),
    ]);
  }
}
