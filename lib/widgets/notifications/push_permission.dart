import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../design/tripnest_tokens.dart';
import '../../services/notifications/notification_service.dart';
import '../common/app_overlays.dart';
import '../common/app_snack.dart';
import '../common/tn_parts.dart';

/// 휴대폰의 알림 권한을 읽고 요청합니다.
class PushPermission {
  const PushPermission();

  /// 알림을 쓸 수 없는 환경이면 null입니다.
  Future<AuthorizationStatus?> status() =>
      NotificationService.permissionStatus();
  Future<bool> request() => NotificationService().requestPermissionAndConnect();

  /// 위치 플러그인의 기능이지만 여는 곳은 앱 전체 설정입니다.
  Future<bool> openSettings() => Geolocator.openAppSettings();
}

/// 알림이 왜 필요한지 알 수 있는 순간입니다.
enum PushMoment {
  link('장소를 찾으면 알려 드릴게요',
      '링크를 공유한 뒤 앱을 열지 않아도, 장소 찾기가 끝나면 알림을 보내요.\n다음 창에서 알림을 받을지 골라 주세요.'),
  friends('친구 소식을 알려 드릴게요',
      '친구가 요청을 보내거나 함께 쓰는 리스트에 장소를 추가하면 알림을 보내요.\n다음 창에서 알림을 받을지 골라 주세요.'),
  list('리스트가 바뀌면 알려 드릴게요',
      '함께 쓰는 리스트에 장소가 추가되거나 내용이 바뀌면 알림을 보내요.\n다음 창에서 알림을 받을지 골라 주세요.');

  const PushMoment(this.title, this.message);
  final String title, message;
}

bool _asking = false;

/// 아직 물은 적이 없을 때만 이유를 알리고 휴대폰의 권한 창을 엽니다.
/// 권한 창은 한 번만 나오므로 다른 순간에 또 묻지 않습니다.
Future<void> askPushPermission(BuildContext context, PushMoment moment,
    {PushPermission permission = const PushPermission()}) async {
  if (_asking) return;
  _asking = true;
  try {
    if (await permission.status() != AuthorizationStatus.notDetermined) return;
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
    FocusManager.instance.primaryFocus?.unfocus();
    // Apple 지침에 따라 안내에는 권한 창으로 가는 버튼 하나만 둡니다. 거절은 권한 창에서 합니다.
    final next = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
            canPop: false,
            child: AppConfirmDialog(
                title: moment.title,
                message: moment.message,
                confirmLabel: '계속',
                showCancel: false,
                icon: Icons.notifications_active_outlined)));
    if (next == true) await permission.request();
  } catch (error) {
    // 알림을 켜지 못해도 하던 일은 그대로 이어집니다.
    debugPrint('알림 권한 요청 실패: ${error.runtimeType}');
  } finally {
    _asking = false;
  }
}

/// 권한이 없어 알림이 오지 않을 때만 보입니다. 아래 스위치가 켜져 있어도 오지 않기 때문입니다.
class PushPermissionBanner extends StatefulWidget {
  const PushPermissionBanner(
      {super.key, this.permission = const PushPermission()});
  final PushPermission permission;

  @override
  State<PushPermissionBanner> createState() => _PushPermissionBannerState();
}

class _PushPermissionBannerState extends State<PushPermissionBanner> {
  late final AppLifecycleListener _lifecycle;
  AuthorizationStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // 권한 창이나 휴대폰 설정에서 돌아오면 바뀐 상태를 다시 읽습니다.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_refresh()));
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final status = await widget.permission.status();
      if (mounted) setState(() => _status = status);
    } catch (error) {
      debugPrint('알림 권한 확인 실패: ${error.runtimeType}');
    }
  }

  /// 권한 창을 다시 열 수 있는 상태인지입니다. Android는 한 번 거절한 뒤에도 열립니다.
  bool get _canAsk =>
      _status == AuthorizationStatus.notDetermined ||
      (_status == AuthorizationStatus.denied &&
          Theme.of(context).platform == TargetPlatform.android);

  Future<void> _turnOn() async {
    if (_busy) return;
    setState(() => _busy = true);
    var opened = true;
    try {
      _canAsk
          ? await widget.permission.request()
          : opened = await widget.permission.openSettings();
    } catch (error) {
      opened = false;
      debugPrint('알림 켜기 실패: ${error.runtimeType}');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!opened) {
      showAppSnack(context, '휴대폰의 설정 앱에서 TripNest 알림을 켜 주세요.');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final off = _status == AuthorizationStatus.notDetermined ||
        _status == AuthorizationStatus.denied ||
        _status == AuthorizationStatus.deniedPermanently;
    if (!off) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: TNInner(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('이 휴대폰에서 알림이 꺼져 있어요', style: TN.titleMd),
          const SizedBox(height: 4),
          Text(
              _canAsk
                  ? '아래에서 고른 소식을 받으려면 알림을 켜 주세요.'
                  : '휴대폰 설정에서 TripNest 알림을 켜면 아래에서 고른 소식을 받을 수 있어요.',
              style: TN.bodyMd),
          const SizedBox(height: 12),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  style: tnPrimaryButton(height: 48),
                  onPressed: _busy ? null : _turnOn,
                  child: Text(_canAsk ? '알림 켜기' : '휴대폰 설정 열기'))),
        ]),
      ),
    );
  }
}
