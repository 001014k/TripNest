import '../../services/auth/device_session_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../../viewmodels/auth/login_option_viewmodel.dart';
import '../../viewmodels/profile/profile_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../models/auth/legal_document.dart';
import '../../widgets/auth/auth_ui.dart';
import '../../widgets/auth/legal_document_sheet.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class CombinedLoginView extends StatelessWidget {
  const CombinedLoginView({super.key});

  // 화면이 ViewModel을 만들고, 화면이 사라지면 Provider가 정리합니다.
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => LoginViewModel(),
        child: const _CombinedLoginBody(),
      );
}

class _CombinedLoginBody extends StatefulWidget {
  const _CombinedLoginBody();

  @override
  State<_CombinedLoginBody> createState() => _CombinedLoginViewState();
}

class _CombinedLoginViewState extends State<_CombinedLoginBody> {
  late final StreamSubscription<String> _authSubscription;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  late final LoginViewModel _viewModel;
  bool _hidePassword = true;
  bool _socialLoading = false;
  bool _navigated = false; // 👈 클래스 상단에 선언 (StatefulWidget 내)

  @override
  void initState() {
    super.initState();
    DeviceSessionService.notice.addListener(_showSignOutNotice);
    _showSignOutNotice();
    _viewModel = context.read<LoginViewModel>();
    _loadPreferences();

    // 로그인 상태 감시와 가입 절차 확인은 ViewModel이 담당하고, 화면은 이동만 합니다.
    _authSubscription = _viewModel.signedInUserIds.listen((userId) async {
      if (!_navigated) {
        _navigated = true;

        try {
          final route = await _viewModel.entryRoute(userId);
          if (!mounted) return;

          if (route != '/home') {
            // 약관 동의나 닉네임이 남았으면 그 화면부터 이어 갑니다.
            Navigator.pushReplacementNamed(context, route, arguments: userId);
          } else {
            await Future.wait([
              context.read<ProfileViewModel>().fetchUserStats(userId),
              context.read<ListViewModel>().loadLists(),
            ]);
            if (!mounted) return;
            Navigator.pushReplacementNamed(context, '/home');
          }
        } catch (e) {
          debugPrint("Auth 이벤트 처리 실패: $e");
          // 오류나도 일단 홈으로
          if (!mounted) return;
          Navigator.pushReplacementNamed(context, '/home');
        }
      }
    });
  }

  /// 다른 기기 로그인 등으로 로그아웃된 이유를 한 번만 알려 줍니다.
  void _showSignOutNotice() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final notice = DeviceSessionService.notice.value;
        if (!mounted || notice == null) return;
        DeviceSessionService.notice.value = null;
        ScaffoldMessenger.of(context).showSnackBar(appSnackBar(notice));
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    DeviceSessionService.notice.removeListener(_showSignOutNotice);
    _authSubscription.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // 첫 진입이고 플래그 있으면 스낵바 띄우기
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args?['showDeletedMessage'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar(
              args?['deletionNotice'] as String? ??
                  '계정을 삭제했어요. 그동안 이용해 주셔서 고마워요.',
              kind: AppSnackKind.success),
        );
      });
    }
  }

  Future<void> _loadPreferences() async {
    await _viewModel.loadUserPreferences();
    if (!mounted) return;
    if (_emailController.text.isEmpty) _emailController.text = _viewModel.email;
    if (_passwordController.text.isEmpty) {
      _passwordController.text = _viewModel.password;
    }
  }

  Future<void> _login() async {
    if (_viewModel.isLoading || _socialLoading || _navigated) return;
    FocusScope.of(context).unfocus();
    _viewModel.setEmail(_emailController.text.trim());
    _viewModel.setPassword(_passwordController.text);
    final error = await _viewModel.login();
    // 공통 인증 리스너에서 이메일 및 소셜 로그인 후 화면 이동을 모두 처리합니다.
    if (error != null && mounted && !_navigated) {
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(error));
    }
  }

  @override
  Widget build(BuildContext context) => Consumer<LoginViewModel>(
        builder: (context, viewModel, child) {
          final busy = _viewModel.isLoading || _socialLoading;
          return Scaffold(
            backgroundColor: TN.canvas,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                        TN.pageMargin, 56, TN.pageMargin, 24),
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                              header: true,
                              child: Text('TripNest', style: TN.logo())),
                          const SizedBox(height: 24),
                          const AuthHeading(
                            title: '다시 돌아오신 걸 환영해요',
                            subtitle: '저장한 장소와 여행 리스트를 계속 관리해 보세요.',
                          ),
                          const SizedBox(height: TN.sectionGap),
                          TextField(
                            controller: _emailController,
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email
                            ],
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            enabled: !busy,
                            style: TN.bodyLg,
                            onSubmitted: (_) => _passwordFocus.requestFocus(),
                            decoration: authInputDecoration(
                                hint: '이메일',
                                prefixIcon: Icons.mail_outline_rounded),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            autofillHints: const [AutofillHints.password],
                            obscureText: _hidePassword,
                            autocorrect: false,
                            enableSuggestions: false,
                            enabled: !busy,
                            style: TN.bodyLg,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _login(),
                            decoration: authInputDecoration(
                              hint: '비밀번호',
                              prefixIcon: Icons.lock_outline_rounded,
                              suffixIcon: IconButton(
                                tooltip: _hidePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                                onPressed: () => setState(
                                    () => _hidePassword = !_hidePassword),
                                icon: Icon(
                                    _hidePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 20),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.pushNamed(
                                      context, '/forgot_password'),
                              style: TextButton.styleFrom(
                                  foregroundColor: TN.onSurfaceVariant,
                                  minimumSize: const Size(48, 40)),
                              child: const Text('비밀번호 찾기',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          AuthPrimaryButton(
                              label: '로그인', loading: busy, onPressed: _login),
                          const SizedBox(height: TN.sectionGap),
                          const Row(children: [
                            Expanded(child: Divider(color: TN.outlineVariant)),
                            Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child:
                                    Text('또는 다른 방법으로 시작하기', style: TN.bodySm)),
                            Expanded(child: Divider(color: TN.outlineVariant)),
                          ]),
                          const SizedBox(height: 20),
                          AuthSecondaryButton(
                            label: 'Google로 계속하기',
                            leading: Image.asset(
                                'assets/google_signin_button.png',
                                width: 20,
                                height: 20,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true),
                            onPressed: busy
                                ? null
                                : () =>
                                    _socialLogin(_viewModel.signInWithGoogle),
                          ),
                          const SizedBox(height: 8),
                          AuthSecondaryButton(
                            label: '카카오로 계속하기',
                            background: const Color(0xFFFEE500),
                            foreground: const Color(0xFF191600),
                            bordered: false,
                            leading: Image.asset('assets/kakao_icon.png',
                                width: 20,
                                height: 20,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true),
                            onPressed: busy
                                ? null
                                : () =>
                                    _socialLogin(_viewModel.signInWithKakao),
                          ),
                          const SizedBox(height: 32),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('아직 계정이 없으신가요?', style: TN.bodyMd),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () =>
                                        Navigator.pushNamed(context, '/signup'),
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.primary,
                                    minimumSize: const Size(48, 44)),
                                child: const Text('회원가입',
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              _legalLink(LegalDocument.terms.title,
                                  LegalDocument.terms.body!),
                              _legalLink(privacyPolicyTitle, privacyPolicyBody),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _legalLink(String title, String body) => TextButton(
      onPressed: () => showLegalDocument(context, title, body),
      style: TextButton.styleFrom(
          foregroundColor: TN.onSurfaceVariant,
          minimumSize: const Size(48, 44)),
      child: Text(title,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              decoration: TextDecoration.underline)));

  Future<void> _socialLogin(Future<void> Function() login) async {
    if (_navigated || _socialLoading || _viewModel.isLoading) return;
    setState(() => _socialLoading = true);
    try {
      await login();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnackBar('로그인을 시작하지 못했어요. 다시 시도해 주세요.'));
      }
    } finally {
      if (mounted) setState(() => _socialLoading = false);
    }
  }
}
