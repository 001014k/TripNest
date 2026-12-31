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
  static List<String> parse(String input) => input
      .split(RegExp(r'[\s,#]+'))
      .where((tag) => tag.isNotEmpty)
      .toList();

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
