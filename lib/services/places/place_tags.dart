import 'package:flutter/widgets.dart' show StringCharacters;

/// 장소 태그를 메모의 마지막 줄에 `#태그` 형태로 저장하고 다시 읽습니다.
abstract final class PlaceTags {
  static const maxCount = 10;
  static const maxLength = 20;

  static final _tag = RegExp(r'#([^\s#]+)');
  static final _tagLine = RegExp(r'^\s*#[^\s#]+(\s*#[^\s#]+)*\s*$');

  /// 메모에 들어 있는 태그를 겹치지 않게 꺼냅니다.
  static List<String> of(String? memo) => _tag
      .allMatches(memo ?? '')
      .map((match) => match.group(1)!)
      .toSet()
      .toList();

  /// 입력한 글자를 띄어쓰기·쉼표·`#` 기준으로 나눕니다.
  static List<String> parse(String input) =>
      input.split(RegExp(r'[\s,#]+')).where((tag) => tag.isNotEmpty).toList();

  /// 입력한 글자를 태그 목록에 더합니다. 너무 긴 태그는 고칠 수 있게 [rest]로 돌려줍니다.
  static ({List<String> tags, String rest, String? message}) add(
      List<String> current, String input) {
    final tags = List.of(current);
    final rejected = <String>[];
    String? message;
    for (final tag in parse(input)) {
      if (tags.contains(tag)) continue;
      if (tag.characters.length > maxLength) {
        message = '태그는 $maxLength자까지 입력할 수 있어요.';
        rejected.add(tag);
      } else if (tags.length >= maxCount) {
        message = '태그는 $maxCount개까지 추가할 수 있어요.';
      } else {
        tags.add(tag);
      }
    }
    return (tags: tags, rest: rejected.join(' '), message: message);
  }

  /// 마지막 태그 줄의 태그만 꺼냅니다. 문장 속 태그는 설명에서 고칩니다.
  static List<String> ofTagLine(String memo) {
    final last = memo.trimRight().split('\n').last;
    return _tagLine.hasMatch(last) ? of(last) : [];
  }

  /// 메모 아래에 태그 줄을 붙입니다.
  static String join(String memo, List<String> tags) => [
        if (memo.trim().isNotEmpty) memo.trim(),
        if (tags.isNotEmpty) tags.map((tag) => '#$tag').join(' '),
      ].join('\n');

  /// 태그만 적힌 마지막 줄을 뺀 메모입니다. 문장 속 태그는 그대로 둡니다.
  static String withoutTagLine(String memo) {
    final lines = memo.trimRight().split('\n');
    if (_tagLine.hasMatch(lines.last)) lines.removeLast();
    return lines.join('\n').trim();
  }
}
