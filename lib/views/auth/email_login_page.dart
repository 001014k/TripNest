import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth/login_option_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../widgets/auth/auth_ui.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class EmailLoginPage extends StatelessWidget {
  const EmailLoginPage({super.key});

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => LoginViewModel(),
        child: const _EmailLoginBody(),
      );
}

class _EmailLoginBody extends StatefulWidget {
  const _EmailLoginBody();

  @override
  State<_EmailLoginBody> createState() => _EmailLoginPageState();
}

class _EmailLoginPageState extends State<_EmailLoginBody> {
  late final LoginViewModel _viewModel;
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  bool _emailEdited = false;
  bool _passwordEdited = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _viewModel = context.read<LoginViewModel>();
    _emailController.addListener(() {
      _emailEdited = true;
      _viewModel.setEmail(_emailController.text);
    });
    _passwordController.addListener(
      () {
        _passwordEdited = true;
        _viewModel.setPassword(_passwordController.text);
      },
    );
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    await _viewModel.loadUserPreferences();
    if (!mounted) return;
    if (_emailEdited) {
      _viewModel.setEmail(_emailController.text);
    } else {
      _emailController.text = _viewModel.email;
    }
    if (_passwordEdited) {
      _viewModel.setPassword(_passwordController.text);
    } else {
      _passwordController.text = _viewModel.password;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  bool _hidePassword = true;

  Future<void> _submit(LoginViewModel viewModel) async {
    if (viewModel.isLoading) return;
    FocusScope.of(context).unfocus();
    final error = await viewModel.login();
    if (!mounted) return;
    if (error == null) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LoginViewModel>(
      builder: (context, viewModel, child) => AuthScaffold(
        title: '이메일 로그인',
        bottom: AuthPrimaryButton(
          label: '로그인',
          loading: viewModel.isLoading,
          onPressed: () => _submit(viewModel),
        ),
        children: [
          const AuthHeading(
            title: '다시 만나서 반가워요',
            subtitle: '이메일과 비밀번호로 로그인해 주세요',
          ),
          const SizedBox(height: 32),
          AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthFieldLabel('이메일'),
                TextField(
                  controller: _emailController,
                  focusNode: _emailFocusNode,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email
                  ],
                  style: TN.bodyLg,
                  onSubmitted: (_) => _passwordFocusNode.requestFocus(),
                  decoration: authInputDecoration(hint: 'example@email.com'),
                ),
                const SizedBox(height: 20),
                const AuthFieldLabel('비밀번호'),
                TextField(
                  controller: _passwordController,
                  focusNode: _passwordFocusNode,
                  obscureText: _hidePassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  style: TN.bodyLg,
                  onSubmitted: (_) => _submit(viewModel),
                  decoration: authInputDecoration(
                    hint: '비밀번호를 입력해 주세요',
                    suffixIcon: IconButton(
                      tooltip: _hidePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                      onPressed: () =>
                          setState(() => _hidePassword = !_hidePassword),
                      icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            checked: viewModel.rememberMe,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(TN.radiusMd),
              onTap: () => viewModel.setRememberMe(!viewModel.rememberMe),
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  AuthCheckMark(checked: viewModel.rememberMe),
                  const SizedBox(width: 8),
                  Text('이메일 기억하기',
                      style: TN.bodyMd.copyWith(color: TN.onSurface)),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
