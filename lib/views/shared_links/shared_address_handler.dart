import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../navigation/app_tab_shell.dart';
import '../../services/shared_links/app_group_handler_service.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';
import '../../widgets/common/app_snack.dart';

/// 로그인과 가입 중에는 화면을 바꾸지 않습니다. 링크는 로그인한 뒤 홈에서 보여 줍니다.
const _quietRoutes = {
  '/splash',
  '/login_option',
  '/signup',
  '/forgot_password',
  '/terms_agreement',
  '/nickname_setup',
};

/// 다른 앱에서 공유한 링크를 꺼내 처리 목록에 넣습니다.
/// 처리는 화면과 상관없이 이어지므로 보던 화면을 닫지 않습니다.
Future<void> handleIncomingSharedAddress(
  BuildContext context, {
  bool navigateToSharedLink = true,
}) async {
  // 파일은 읽는 즉시 비워지므로, 기다리는 동안 화면이 닫혀도 링크를 잃지 않게
  // ViewModel을 먼저 잡아 둡니다.
  final viewModel = context.read<SharedLinkViewModel>();
  try {
    final addresses = await SharedAppGroupHandler.takeSharedAddresses();
    await Future.wait([
      for (final address in addresses)
        viewModel.queueIncomingLink(address.url, sharedText: address.text),
    ]);
    if (addresses.isEmpty || !navigateToSharedLink || !context.mounted) return;
    _showIncoming(context, viewModel, addresses.length);
  } catch (error) {
    debugPrint('공유 주소 처리 오류: ${error.runtimeType}');
  } finally {
    // 지난번에 끝내지 못한 링크도 이어서 처리합니다.
    viewModel.resumeImports();
  }
}

void _showIncoming(
    BuildContext context, SharedLinkViewModel viewModel, int count) {
  final navigator = Navigator.of(context);
  final current = _currentRoute(navigator);
  if (_quietRoutes.contains(current)) return;
  viewModel.markImportsSeen();
  if (current == '/shared_link') return;
  if (AppTabController.routes.contains(current)) {
    navigator.pushNamed('/shared_link');
    return;
  }
  // 글을 쓰거나 고치던 중일 수 있어 화면을 옮기지 않고 알려만 줍니다.
  showAppSnack(context, '공유한 링크 $count개에서 장소를 찾고 있어요.',
      kind: AppSnackKind.info,
      actionLabel: '보기',
      onAction: () => navigator.pushNamed('/shared_link'));
}

String? _currentRoute(NavigatorState navigator) {
  String? current;
  navigator.popUntil((route) {
    current = route.settings.name;
    return true;
  });
  return current;
}

/// 장소를 찾았다는 알림을 누르면 공유 링크 화면을 엽니다.
void openSharedLinksFromPush(BuildContext context) {
  final navigator = Navigator.of(context);
  final current = _currentRoute(navigator);
  if (current == '/shared_link') return;
  if (_quietRoutes.contains(current)) {
    context.read<SharedLinkViewModel>().openImportsFromHome();
  } else {
    navigator.pushNamed('/shared_link');
  }
}
