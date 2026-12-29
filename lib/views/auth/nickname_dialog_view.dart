import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../design/tripnest_tokens.dart';
import '../../viewmodels/auth/nickname_dialog_viewmodel.dart';
import '../../widgets/auth/auth_ui.dart';

class NicknameSetupPage extends StatefulWidget {
  final String userId;

  const NicknameSetupPage({super.key, required this.userId});

  @override
  State<NicknameSetupPage> createState() => _NicknameSetupPageState();
}

class _NicknameSetupPageState extends State<NicknameSetupPage> {
  static const _maxLength = 10;
  final _nicknameFocusNode = FocusNode();

  @override
  void dispose() {
    _nicknameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _save(NicknameDialogViewModel vm) async {
    FocusScope.of(context).unfocus();
    final success = await vm.saveNickname();
    if (!mounted || !success) return;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  Widget _suffix(NicknameDialogViewModel vm) {
    final length = vm.nickname.characters.length;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$length/$_maxLength',
            semanticsLabel: '$_maxLength자 중 $length자',
            style: TN
                .monoMd(color: TN.onSurfaceVariant)
                .copyWith(fontSize: 12, fontWeight: FontWeight.w500)),
        const SizedBox(width: 4),
        if (vm.isChecking)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: TN.primary)),
          )
        else
          TextButton(
            onPressed: vm.nickname.trim().isEmpty ||
                    vm.isSaving ||
                    vm.isNicknameAvailable
                ? null
                : vm.checkNicknameAvailability,
            style: TextButton.styleFrom(
              foregroundColor: TN.primary,
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            child: const Text('중복 확인'),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NicknameDialogViewModel(userId: widget.userId),
      child: Consumer<NicknameDialogViewModel>(
        builder: (context, vm, _) {
          final canSave = vm.nickname.trim().isNotEmpty &&
              !vm.isSaving &&
              vm.isNicknameAvailable;
          final hasError = vm.error != null ||
              (vm.nicknameStatusMessage != null && !vm.isNicknameAvailable);
          return PopScope(
            canPop: false,
            child: AuthScaffold(
              title: '닉네임 설정',
              bottom: AuthPrimaryButton(
                label: '저장하고 시작하기',
                loading: vm.isSaving,
                onPressed: canSave ? () => _save(vm) : null,
              ),
              children: [
                AuthHeading(
                  leading: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: TN.secondaryContainer,
                        borderRadius: BorderRadius.circular(999)),
                    child: Text('마지막 단계예요',
                        style: TN.labelMd.copyWith(color: TN.primaryContainer)),
                  ),
                  title: '다른 여행자들이 볼\n닉네임을 정해 주세요',
                ),
                const SizedBox(height: TN.sectionGap),
                const AuthFieldLabel('닉네임'),
                TextField(
                  focusNode: _nicknameFocusNode,
                  autofocus: true,
                  onChanged: (val) => vm.nickname = val,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(_maxLength),
                  ],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (canSave) {
                      _save(vm);
                    } else if (!vm.isChecking &&
                        vm.nickname.trim().isNotEmpty) {
                      vm.checkNicknameAvailability();
                    }
                  },
                  style: TN.bodyLg,
                  decoration: authInputDecoration(
                    hint: '2-10자로 입력해 주세요',
                    suffixIcon: _suffix(vm),
                  ).copyWith(
                    enabledBorder: hasError
                        ? OutlineInputBorder(
                            borderRadius: BorderRadius.circular(TN.radiusMd),
                            borderSide:
                                const BorderSide(color: TN.error, width: 1.5))
                        : null,
                  ),
                ),
                if (vm.error != null)
                  AuthStatusText(vm.error!, error: true)
                else if (vm.nicknameStatusMessage != null)
                  AuthStatusText(vm.nicknameStatusMessage!,
                      error: !vm.isNicknameAvailable),
                const SizedBox(height: 24),
                const AuthGuideBox(
                  title: '닉네임 가이드라인',
                  items: [
                    '2–10자 이내로 설정해 주세요',
                    '한글, 영문, 숫자를 쓸 수 있어요',
                    '다른 사람이 쓰는 닉네임은 쓸 수 없어요',
                    '나중에 설정에서 바꿀 수 있어요',
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
