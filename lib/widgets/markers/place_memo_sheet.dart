import 'package:flutter/material.dart';
import '../../design/tripnest_tokens.dart';
import '../../services/places/place_tags.dart';
import '../common/app_overlays.dart';
import '../places/place_tag_field.dart';

/// 저장한 장소의 설명과 태그를 고치는 시트입니다. 저장하면 true로 닫힙니다.
class PlaceMemoSheet extends StatefulWidget {
  const PlaceMemoSheet(
      {required this.placeTitle,
      required this.memo,
      required this.tags,
      required this.onSave,
      super.key});

  final String placeTitle;
  final String memo;
  final List<String> tags;

  /// 저장하지 못하면 예외를 던집니다.
  final Future<void> Function(String memo, List<String> tags) onSave;

  @override
  State<PlaceMemoSheet> createState() => _PlaceMemoSheetState();
}

class _PlaceMemoSheetState extends State<PlaceMemoSheet> {
  late final _memo = TextEditingController(text: widget.memo);
  final _tagInput = TextEditingController();
  late List<String> _tags = List.of(widget.tags);
  bool _saving = false;

  // 시트 뒤에 뜨는 스낵바는 가려지므로 안내를 시트 안에 보여 줍니다.
  String? _error;

  @override
  void dispose() {
    _memo.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  bool _addTags() {
    final result = PlaceTags.add(_tags, _tagInput.text);
    setState(() {
      _tags = result.tags;
      _error = result.message;
      _tagInput.value = TextEditingValue(
          text: result.rest,
          selection: TextSelection.collapsed(offset: result.rest.length));
    });
    return result.rest.isEmpty;
  }

  Future<void> _save() async {
    if (_saving || !_addTags()) return;
    final memo = _memo.text.trim();
    // 바뀐 내용이 없으면 요청하지 않고 닫습니다.
    if (PlaceTags.join(memo, _tags) ==
        PlaceTags.join(widget.memo, widget.tags)) {
      Navigator.pop(context, false);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(memo, _tags);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '저장하지 못했어요. 다시 시도해 주세요.';
      });
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: TN.onSurface)),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        // 저장하는 동안에는 닫히지 않게 해 결과를 꼭 알려 줍니다.
        canPop: !_saving,
        child: AppSheet(
          title: '설명·태그 수정',
          subtitle: widget.placeTitle,
          footer: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error!,
                      textAlign: TextAlign.center,
                      style: TN.bodySm.copyWith(color: TN.error)),
                ),
              ),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                  backgroundColor: TN.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFE8E8E9),
                  disabledForegroundColor: TN.outline,
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(TN.radiusMd))),
              child: Text(_saving ? '저장하는 중…' : '저장하기'),
            ),
          ]),
          children: [
            const SizedBox(height: 8),
            _label('설명'),
            TextField(
                controller: _memo,
                enabled: !_saving,
                minLines: 3,
                maxLines: 5,
                style: const TextStyle(
                    fontSize: 15, height: 22 / 15, color: TN.onSurface),
                decoration: placeInputDecoration('이 장소에 대한 소개나 메모를 남겨주세요.')),
            const SizedBox(height: 20),
            _label('태그'),
            PlaceTagField(
                controller: _tagInput,
                tags: _tags,
                enabled: !_saving,
                decoration: placeInputDecoration('예: 데이트, 야경'),
                onAdd: _addTags,
                onRemove: (tag) => setState(
                    () => _tags = _tags.where((t) => t != tag).toList())),
          ],
        ),
      );
}
