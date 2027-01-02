import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/app_overlays.dart';

/// 약관과 처리방침 내용을 보여 주는 공통 창입니다.
Future<void> showLegalDocument(
        BuildContext context, String title, String body) =>
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: title,
              footer: FilledButton(
                  onPressed: () => Navigator.pop(sheet),
                  child: const Text('확인')),
              children: [
                Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(body, style: TN.bodyLg.copyWith(height: 1.7)))
              ],
            ));
