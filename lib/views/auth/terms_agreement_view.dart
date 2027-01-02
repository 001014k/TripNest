import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../design/tripnest_tokens.dart';
import '../../models/auth/legal_document.dart';
import '../../services/auth/auth_service.dart';
import '../../services/auth/consent_service.dart';
import '../../viewmodels/profile/profile_viewmodel.dart';
import '../../widgets/auth/auth_ui.dart';
import '../../widgets/auth/delete_account.dart';
import '../../widgets/auth/legal_document_sheet.dart';
import '../../widgets/common/app_snack.dart';

/// 처음 가입하거나 필수 약관이 바뀌었을 때 동의를 받고 기록합니다.
class TermsAgreementPage extends StatefulWidget {
  const TermsAgreementPage(
      {super.key, required this.userId, this.save, this.nextRoute, this.leave});
  final String userId;

  /// 테스트에서 서버 대신 넣는 동작입니다.
  final Future<void> Function(Set<LegalDocument> agreed)? save;
  final Future<String> Function()? nextRoute;
  final Future<bool> Function()? leave;

  @override
  State<TermsAgreementPage> createState() => _TermsAgreementPageState();
}

class _TermsAgreementPageState extends State<TermsAgreementPage> {
  final _agreed = <LegalDocument>{};
  bool _busy = false;

  bool get _allChecked => _agreed.length == LegalDocument.values.length;
  bool get _canContinue =>
      !_busy &&
      LegalDocument.values.every((d) => !d.required || _agreed.contains(d));

  void _setAll(bool value) => setState(() {
        _agreed.clear();
        if (value) _agreed.addAll(LegalDocument.values);
      });

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await (widget.save ??
          (agreed) =>
              ConsentService().save(widget.userId, agreed))({..._agreed});
      final route = await (widget.nextRoute ??
          () => AuthService().entryRoute(widget.userId))();
      if (!mounted) return;
      await Navigator.pushNamedAndRemoveUntil(context, route, (_) => false,
          arguments: route == '/home' ? null : widget.userId);
    } catch (error) {
      debugPrint('약관 동의 저장 실패: ${error.runtimeType}');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar('동의 내용을 저장하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.'));
    }
  }

  /// MY 화면과 같은 로그아웃입니다. 끝나면 AccountScope가 첫 화면부터 다시 시작합니다.
  Future<void> _leave() async {
    setState(() => _busy = true);
    final signedOut =
        await (widget.leave ?? context.read<ProfileViewModel>().signOut)();
    if (!mounted || signedOut) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnackBar('로그아웃하지 못했어요. 다시 시도해 주세요.'));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: '약관 동의',
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        AuthPrimaryButton(
            label: '동의하고 계속하기',
            loading: _busy,
            onPressed: _canContinue ? _submit : null),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          TextButton(
              onPressed: _busy ? null : _leave,
              style: TextButton.styleFrom(
                  foregroundColor: TN.onSurfaceVariant,
                  minimumSize: const Size(48, 44)),
              child: const Text('동의하지 않고 로그아웃')),
          // 동의하지 않는 사람도 로그인할 때 만들어진 계정을 바로 지울 수 있어야 합니다.
          TextButton(
              onPressed: _busy ? null : () => confirmAndDeleteAccount(context),
              style: TextButton.styleFrom(
                  foregroundColor: TN.error, minimumSize: const Size(48, 44)),
              child: const Text('계정 삭제')),
        ]),
      ]),
      children: [
        const AuthHeading(
            title: '서비스 이용을 위해\n약관을 확인해 주세요',
            subtitle: '선택 항목은 동의하지 않아도 이용할 수 있어요.'),
        const SizedBox(height: 32),
        Semantics(
          checked: _allChecked,
          button: true,
          child: Material(
            color: TN.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TN.radiusLg),
              side: BorderSide(
                  color: _allChecked ? TN.primary : TN.outlineVariant,
                  width: _allChecked ? 1.5 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _setAll(!_allChecked),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                child: Row(children: [
                  AuthCheckMark(checked: _allChecked),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('전체 동의하기', style: TN.headlineSm)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: TN.card(),
          child: Material(
            type: MaterialType.transparency,
            child: Column(children: [
              for (final document in LegalDocument.values) ...[
                if (document.index > 0)
                  const Divider(
                      height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
                _termRow(
                  required: document.required,
                  title: document.title,
                  value: _agreed.contains(document),
                  onChanged: (value) => setState(() =>
                      value ? _agreed.add(document) : _agreed.remove(document)),
                  onView: document.file == null
                      ? null
                      : () => showLegalDocument(
                          context, document.title, document.file!),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _termRow({
    required bool required,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    VoidCallback? onView,
  }) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(children: [
          Expanded(
            child: Semantics(
              checked: value,
              button: true,
              child: InkWell(
                onTap: () => onChanged(!value),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(children: [
                    AuthCheckMark(checked: value),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: required ? '[필수] ' : '[선택] ',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: required
                                        ? TN.primary
                                        : TN.onSurfaceVariant)),
                            TextSpan(text: title),
                          ]),
                          style: TN.bodyLg),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (onView != null)
            TextButton(
              onPressed: onView,
              style: TextButton.styleFrom(
                  foregroundColor: TN.onSurfaceVariant,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12)),
              child: Text('보기',
                  semanticsLabel: '$title 보기',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      decoration: TextDecoration.underline)),
            ),
        ]),
      );
}
