import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth/forgot_password_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/auth/auth_ui.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});
  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final TextEditingController _emailController = TextEditingController();
  final FocusNode _emailFocusNode = FocusNode();

  @override
  void dispose() {
    _emailController.dispose();
    _emailFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit(ForgotPasswordViewModel viewModel) async {
    if (viewModel.isLoading) return;
    FocusScope.of(context).unfocus();
    final errorMessage =
        await viewModel.sendPasswordResetEmail(_emailController.text.trim());
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (errorMessage == null) {
      messenger.showSnackBar(appSnackBar('비밀번호 재설정 메일을 보냈어요.'));
      Navigator.pop(context);
    } else {
      messenger.showSnackBar(appSnackBar(errorMessage));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ForgotPasswordViewModel(),
      child: Consumer<ForgotPasswordViewModel>(
        builder: (context, viewModel, child) => AuthScaffold(
          title: '비밀번호 찾기',
          children: [
            AuthHeading(
              leading: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                    color: TN.secondaryContainer,
                    borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.lock_reset_rounded,
                    size: 28, color: TN.primaryContainer),
              ),
              title: '비밀번호를 잊으셨나요?',
              subtitle: '등록하신 이메일 주소로\n비밀번호 재설정 링크를 보내드릴게요',
            ),
            const SizedBox(height: TN.sectionGap),
            const AuthFieldLabel('이메일 주소'),
            TextField(
              controller: _emailController,
              focusNode: _emailFocusNode,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.send,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              style: TN.bodyLg,
              onSubmitted: (_) => _submit(viewModel),
              decoration: authInputDecoration(
                  hint: 'example@email.com',
                  prefixIcon: Icons.mail_outline_rounded),
            ),
            const SizedBox(height: 16),
            AuthPrimaryButton(
              label: '재설정 이메일 보내기',
              loading: viewModel.isLoading,
              onPressed: () => _submit(viewModel),
            ),
            const SizedBox(height: TN.sectionGap),
            const AuthGuideBox(
              icon: Icons.help_outline_rounded,
              title: '도움이 필요하신가요?',
              items: [
                '이메일이 도착하지 않았다면 스팸함을 확인해 주세요',
                '입력하신 이메일이 가입 시 사용한 주소인지 확인해 주세요',
                '문제가 지속되면 고객지원팀에 문의해 주세요',
              ],
            ),
          ],
        ),
      ),
    );
  }
}
