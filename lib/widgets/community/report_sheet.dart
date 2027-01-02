import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../common/app_overlays.dart';

/// 신고 이유입니다. 이름은 서버의 content_reports.reason 값과 같아야 합니다.
enum ReportReason {
  spam('광고나 도배예요'),
  abuse('욕설, 혐오, 괴롭힘이 있어요'),
  sexual('음란하거나 불쾌한 내용이에요'),
  illegal('불법이거나 위험한 내용이에요'),
  privacy('개인정보나 저작물을 허락 없이 올렸어요'),
  other('다른 이유예요');

  const ReportReason(this.label);
  final String label;
}

typedef ReportInput = ({ReportReason reason, String detail, bool block});

Future<ReportInput?> showReportSheet(BuildContext context,
        {required String target, required String nickname}) =>
    showAppSheet<ReportInput>(
        context: context,
        builder: (_) => ReportSheet(target: target, nickname: nickname));

/// 신고 이유와 설명을 받습니다. 보내는 일은 상세 화면이 맡습니다.
class ReportSheet extends StatefulWidget {
  const ReportSheet({super.key, required this.target, required this.nickname});

  /// '글' 또는 '댓글'입니다.
  final String target;
  final String nickname;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _detail = TextEditingController();
  ReportReason? _reason;
  bool _block = false;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: AppSheet(
          title: '${widget.target} 신고',
          subtitle:
              '신고한 ${widget.target}은 나에게 더 이상 보이지 않아요. 신고한 사실은 상대에게 알리지 않아요.',
          footer: FilledButton(
              onPressed: _reason == null
                  ? null
                  : () => Navigator.pop(context, (
                        reason: _reason!,
                        detail: _detail.text.trim(),
                        block: _block
                      )),
              child: const Text('신고하기')),
          children: [
            for (final reason in ReportReason.values)
              AppSheetOption(
                  title: reason.label,
                  selected: _reason == reason,
                  onTap: () => setState(() => _reason = reason)),
            const SizedBox(height: 12),
            TextField(
                controller: _detail,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                style: TN.bodyLg,
                decoration:
                    const InputDecoration(hintText: '자세한 내용을 적어 주세요 (선택)')),
            CheckboxListTile(
                value: _block,
                onChanged: (value) => setState(() => _block = value ?? false),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: TN.primary,
                title: Text('${widget.nickname}님도 차단하기', style: TN.bodyLg)),
          ],
        ),
      );
}

/// 차단하면 달라지는 점을 알리고 확인받습니다.
Future<bool> confirmBlockUser(BuildContext context, String nickname) async =>
    await showDialog<bool>(
        context: context,
        builder: (_) => AppConfirmDialog(
            title: '$nickname님을 차단할까요?',
            message: '서로의 글과 댓글이 보이지 않고 친구 요청도 할 수 없어요.\n'
                '친구라면 친구 관계가 끊기고 함께 쓰던 리스트에서도 빠져요.',
            confirmLabel: '차단하기',
            destructive: true,
            icon: Icons.block_rounded)) ==
    true;
