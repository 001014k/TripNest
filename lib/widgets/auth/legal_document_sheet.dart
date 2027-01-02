import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/tripnest_tokens.dart';
import '../common/app_overlays.dart';

/// assets/legal의 약관과 처리방침을 보여 주는 공통 창입니다.
Future<void> showLegalDocument(
    BuildContext context, String title, String file) async {
  final text = await rootBundle.loadString('assets/legal/$file.md');
  if (!context.mounted) return;
  await showAppSheet<void>(
      context: context,
      builder: (sheet) => AppSheet(
            title: title,
            footer: FilledButton(
                onPressed: () => Navigator.pop(sheet), child: const Text('확인')),
            children: legalDocumentBlocks(text),
          ));
}

/// 문서에서 쓰는 제목(##), 목록(-), 표(|), 문단만 화면으로 바꿉니다.
/// 좁은 화면에서도 읽히도록 표는 한 줄을 한 묶음으로 보여 줍니다.
@visibleForTesting
List<Widget> legalDocumentBlocks(String text) {
  final body = TN.bodyLg.copyWith(height: 1.6);
  final blocks = <Widget>[];
  List<String>? columns;
  for (final line in text.split('\n').map((line) => line.trim())) {
    if (!line.startsWith('|')) columns = null;
    // 첫 제목은 창 제목으로 이미 보입니다.
    if (line.isEmpty || line.startsWith('# ')) continue;
    if (line.startsWith('## ')) {
      blocks.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
          child: Semantics(
              header: true,
              child: Text(line.substring(3), style: TN.headlineSm))));
    } else if (line.startsWith('|')) {
      final cells = line
          .substring(1, line.length - 1)
          .split('|')
          .map((cell) => cell.trim())
          .toList();
      if (columns == null) {
        columns = cells;
        continue;
      }
      if (cells.every((cell) => RegExp(r'^-+$').hasMatch(cell))) continue;
      blocks.add(Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: TN.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TN.radiusMd)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cells.first, style: TN.titleMd),
            for (var i = 1; i < cells.length; i++)
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${columns[i]}: ${cells[i]}', style: body)),
          ])));
    } else {
      final item = line.startsWith('- ');
      blocks.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: item
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('•  ', style: body),
                  Expanded(child: Text(line.substring(2), style: body)),
                ])
              : Text(line, style: body)));
    }
  }
  return blocks;
}
