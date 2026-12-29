import '../../widgets/common/app_overlays.dart';
import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../widgets/auth/auth_ui.dart';

class TermsAgreementPage extends StatefulWidget {
  final String userId;
  const TermsAgreementPage({super.key, required this.userId});

  @override
  State<TermsAgreementPage> createState() => _TermsAgreementPageState();
}

class _TermsAgreementPageState extends State<TermsAgreementPage> {
  bool _allChecked = false;
  bool _essentialChecked = false;
  bool _optionalChecked = false;

  void _updateAllChecked() {
    _allChecked = _essentialChecked && _optionalChecked;
  }

  void _setAll(bool value) => setState(() {
        _allChecked = value;
        _essentialChecked = value;
        _optionalChecked = value;
      });

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: '약관 동의',
      bottom: AuthPrimaryButton(
        label: '다음',
        onPressed: _essentialChecked
            ? () => Navigator.pushReplacementNamed(context, '/nickname_setup',
                arguments: widget.userId)
            : null,
      ),
      children: [
        const AuthHeading(title: '서비스 이용을 위해\n필수 약관에 동의해 주세요.'),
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
              _termRow(
                required: true,
                title: '개인정보 수집 및 이용',
                value: _essentialChecked,
                onChanged: (value) => setState(() {
                  _essentialChecked = value;
                  _updateAllChecked();
                }),
                onView: () => _showTermsDialog(
                    context, '개인정보 수집 및 이용', '여기에 개인정보 처리방침 내용을 입력하세요.'),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
              _termRow(
                required: false,
                title: '위치기반서비스 이용약관',
                value: _optionalChecked,
                onChanged: (value) => setState(() {
                  _optionalChecked = value;
                  _updateAllChecked();
                }),
                onView: () => _showTermsDialog(
                    context, '위치기반서비스 이용약관', '여기에 위치기반서비스 약관 내용을 입력하세요.'),
              ),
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
    required VoidCallback onView,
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

  void _showTermsDialog(BuildContext context, String title, String content) {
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
                    child:
                        Text(content, style: TN.bodyLg.copyWith(height: 1.7)))
              ],
            ));
  }
}
