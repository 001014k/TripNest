import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/shared_links/app_group_handler_service.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';

Future<void> handleIncomingSharedAddress(
  BuildContext context, {
  bool navigateToSharedLink = true,
}) async {
  try {
    // 파일은 읽는 즉시 비워지므로, 기다리는 동안 화면이 닫혀도 링크를 잃지 않게
    // ViewModel을 먼저 잡아 둡니다.
    final viewModel = context.read<SharedLinkViewModel>();
    final addresses = await SharedAppGroupHandler.takeSharedAddresses();
    if (addresses.isEmpty) return;
    for (final address in addresses) {
      viewModel.queueIncomingLink(address.url, sharedText: address.text);
    }
    if (!context.mounted) return;
    final currentRoute = ModalRoute.of(context)?.settings.name;
    if (navigateToSharedLink &&
        currentRoute != '/shared_link' &&
        currentRoute != '/splash') {
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/shared_link',
        (route) => route.settings.name == '/home',
      );
    }
  } catch (error) {
    debugPrint('공유 주소 처리 오류: $error');
  }
}
