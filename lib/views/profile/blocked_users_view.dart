import 'package:flutter/material.dart';

import '../../design/tripnest_tokens.dart';
import '../../viewmodels/profile/blocked_users_viewmodel.dart';
import '../../widgets/common/app_snack.dart';
import '../../widgets/common/tn_parts.dart';

class BlockedUsersView extends StatefulWidget {
  const BlockedUsersView({super.key, this.viewModel});

  /// 테스트에서 넣는 ViewModel입니다.
  final BlockedUsersViewModel? viewModel;

  @override
  State<BlockedUsersView> createState() => _BlockedUsersViewState();
}

class _BlockedUsersViewState extends State<BlockedUsersView> {
  late final _vm = widget.viewModel ?? BlockedUsersViewModel();

  @override
  void initState() {
    super.initState();
    _vm.load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _unblock(({String id, String nickname}) user) async {
    final done = await _vm.unblock(user.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(done
        ? appSnackBar('${user.nickname}님의 차단을 풀었어요.',
            kind: AppSnackKind.success)
        : appSnackBar('차단을 풀지 못했어요. 다시 시도해 주세요.'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: TN.canvas,
        body: SafeArea(
          child: Column(children: [
            TNSubAppBar(onBack: () => Navigator.maybePop(context)),
            Expanded(
              child: ListenableBuilder(
                listenable: _vm,
                builder: (context, _) => ListView(
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      const TNPageTitle('차단한 사용자',
                          subtitle:
                              '차단을 풀면 서로의 글과 댓글이 다시 보여요. 끊긴 친구 관계는 돌아오지 않아요.'),
                      const SizedBox(height: 20),
                      if (_vm.isLoading)
                        const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                                child: CircularProgressIndicator(
                                    color: TN.primary)))
                      else if (_vm.failed)
                        Center(
                            child: TextButton(
                                onPressed: _vm.load,
                                child: const Text('목록을 불러오지 못했어요. 다시 시도하기')))
                      else if (_vm.users.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(32),
                            child: Text('차단한 사용자가 없어요.',
                                textAlign: TextAlign.center, style: TN.bodyMd))
                      else
                        for (final user in _vm.users)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: TN.pageMargin, vertical: 8),
                            child: Row(children: [
                              TNAvatar(name: user.nickname),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Text(user.nickname,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TN.titleMd)),
                              OutlinedButton(
                                  onPressed: _vm.pending.contains(user.id)
                                      ? null
                                      : () => _unblock(user),
                                  child: const Text('차단 풀기')),
                            ]),
                          ),
                    ]),
              ),
            ),
          ]),
        ),
      );
}
