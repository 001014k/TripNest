import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/profile/profile_viewmodel.dart';
import '../common/app_overlays.dart';
import '../common/app_snack.dart';

/// 한 번 더 확인한 뒤 계정을 삭제합니다. MY와 약관 동의 화면이 함께 씁니다.
///
/// 삭제하면 로그아웃되면서 AccountScope가 첫 화면부터 다시 시작하고,
/// 결과 안내는 로그인 화면이 보여 줍니다.
Future<void> confirmAndDeleteAccount(BuildContext context) async {
  final viewModel = context.read<ProfileViewModel>();
  final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const AppConfirmDialog(
          title: '계정을 영구 삭제할까요?',
          message: '저장한 장소, 리스트, 알림, 친구 관계가 모두 사라져요.\n삭제하면 되돌릴 수 없어요.',
          confirmLabel: '영구 삭제',
          destructive: true,
          icon: Icons.person_off_outlined));
  if (confirmed != true || !context.mounted) return;
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
          canPop: false, child: AppLoadingDialog(message: '계정을 삭제하고 있어요.')));
  final deleted = await viewModel.deleteAccount();
  if (!context.mounted) return;
  navigator.pop();
  if (deleted) {
    await navigator.pushNamedAndRemoveUntil('/login_option', (_) => false);
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar(viewModel.deleteError ?? '계정을 삭제하지 못했어요. 다시 시도해 주세요.'));
}
