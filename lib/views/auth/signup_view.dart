import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth/signup_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/auth/auth_ui.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();
  bool _hidePassword = true;
  bool _hideConfirm = true;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  /// 0: 비어 있음, 1: 10자 미만, 2: 보통, 3: 강함
  int _strength(String value) {
    if (value.isEmpty) return 0;
    if (value.length < 10) return 1;
    final kinds = [
      RegExp(r'[A-Za-z]'),
      RegExp(r'[0-9]'),
      RegExp(r'[^A-Za-z0-9]'),
    ].where((pattern) => pattern.hasMatch(value)).length;
    return kinds >= 3 || value.length >= 14 ? 3 : 2;
  }

  Future<void> _submit(SignupViewModel viewModel) async {
    if (viewModel.isLoading) return;
    FocusScope.of(context).unfocus();
    final errorMessage = await viewModel.signUp(_emailController.text.trim(),
        _passwordController.text, _confirmPasswordController.text);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (errorMessage == null) {
      // 바로 로그인됐으면 첫 화면이 약관 동의로 이어 주고, 아니면 로그인부터 합니다.
      if (viewModel.signedIn) {
        Navigator.pushNamedAndRemoveUntil(context, '/splash', (_) => false);
        return;
      }
      messenger.showSnackBar(
          appSnackBar('가입을 마쳤어요. 로그인해 주세요.', kind: AppSnackKind.success));
      Navigator.pop(context);
    } else {
      messenger.showSnackBar(appSnackBar(errorMessage));
    }
  }

  Widget _visibilityToggle(bool hidden, VoidCallback onPressed) => IconButton(
        tooltip: hidden ? '비밀번호 표시' : '비밀번호 숨기기',
        onPressed: onPressed,
        icon: Icon(
            hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 20),
      );

  Widget _strengthMeter() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: _passwordController,
        builder: (context, value, _) {
          final level = _strength(value.text);
          const labels = ['', '조금 더 길게', '보통', '강함'];
          return Semantics(
            label: level == 0 ? null : '비밀번호 안전도 ${labels[level]}',
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Row(
                      children: List.generate(
                        3,
                        (index) => Expanded(
                          child: AnimatedContainer(
                            duration: TN.stateChange,
                            height: 4,
                            margin: EdgeInsets.only(right: index < 2 ? 4 : 0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                              color: index < level
                                  ? (level == 1 ? TN.error : TN.primary)
                                  : const Color(0xFFE8E8E9),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: Text(
                      level == 0
                          ? '10자 이상 입력해 주세요'
                          : '10자 이상 입력해 주세요 · ${labels[level]}',
                      style: TN.bodySm.copyWith(
                          color: level == 1 ? TN.error : TN.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SignupViewModel(),
      child: Consumer<SignupViewModel>(
        builder: (context, viewModel, child) => AuthScaffold(
          title: '회원가입',
          bottom: AuthPrimaryButton(
            label: '회원가입',
            loading: viewModel.isLoading,
            onPressed: () => _submit(viewModel),
          ),
          children: [
            const AuthHeading(
              title: '만나서 반가워요',
              subtitle: '새로운 여행을 시작하기 위해\n계정을 만들어주세요',
            ),
            const SizedBox(height: TN.sectionGap),
            AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthFieldLabel('이메일 주소'),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _emailController,
                    builder: (context, value, _) => TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      style: TN.bodyLg,
                      onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                      decoration: authInputDecoration(
                        hint: 'example@email.com',
                        suffixIcon: _emailPattern.hasMatch(value.text.trim())
                            ? const Icon(Icons.check_circle_outline_rounded,
                                size: 20,
                                color: TN.primary,
                                semanticLabel: '올바른 이메일 형식')
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AuthFieldLabel('비밀번호'),
                  TextField(
                    controller: _passwordController,
                    focusNode: _passwordFocusNode,
                    obscureText: _hidePassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    style: TN.bodyLg,
                    onSubmitted: (_) =>
                        _confirmPasswordFocusNode.requestFocus(),
                    decoration: authInputDecoration(
                      hint: '10자 이상 입력해 주세요',
                      suffixIcon: _visibilityToggle(_hidePassword,
                          () => setState(() => _hidePassword = !_hidePassword)),
                    ),
                  ),
                  _strengthMeter(),
                  const SizedBox(height: 20),
                  const AuthFieldLabel('비밀번호 확인'),
                  TextField(
                    controller: _confirmPasswordController,
                    focusNode: _confirmPasswordFocusNode,
                    obscureText: _hideConfirm,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    style: TN.bodyLg,
                    onSubmitted: (_) => _submit(viewModel),
                    decoration: authInputDecoration(
                      hint: '비밀번호를 다시 입력해 주세요',
                      suffixIcon: _visibilityToggle(_hideConfirm,
                          () => setState(() => _hideConfirm = !_hideConfirm)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
