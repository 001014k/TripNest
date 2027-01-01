import 'package:flutter/material.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/lists/list_viewmodel.dart';
import '../common/app_overlays.dart';

/// 이름을 입력받아 새 여행 리스트를 만듭니다. 리스트 화면과 홈이 함께 씁니다.
Future<void> showCreateListDialog(BuildContext context) async {
  final vm = context.read<ListViewModel>();
  final name = await showDialog<String>(
      context: context,
      builder: (_) => const AppTextInputDialog(
          title: '새 리스트 만들기',
          subtitle: '새로운 여행 계획을 시작해 보세요.',
          label: '리스트 이름',
          hint: '리스트 이름을 입력해 주세요',
          submitLabel: '만들기',
          icon: Icons.create_new_folder_outlined));
  if (name == null || !context.mounted) return;
  await vm.createList(name);
  if (context.mounted && vm.errorMessage != null) {
    ScaffoldMessenger.of(context).showSnackBar(appSnackBar(vm.errorMessage!));
  }
}
