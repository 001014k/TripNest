import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../design/tripnest_tokens.dart';
import '../../viewmodels/notifications/notification_settings_viewmodel.dart';
import '../../widgets/common/tn_parts.dart';
import '../../widgets/notifications/push_permission.dart';

class NotificationSettingsView extends StatelessWidget {
  const NotificationSettingsView({super.key});

  static const _pushKeys = [
    'new_marker',
    'list_update',
    'friend_request',
    'shared_link'
  ];

  /// 푸시 알림 전체 스위치: 모든 여행 소식을 한 번에 켜고 꺼요.
  Future<void> _setAll(NotificationSettingsViewModel vm, bool value) async {
    final current = {
      'new_marker': vm.pushNewMarker,
      'list_update': vm.pushListUpdate,
      'friend_request': vm.pushFriendRequest,
      'shared_link': vm.pushSharedLink,
    };
    for (final key in _pushKeys) {
      if (current[key] != value) await vm.updatePushSetting(key, value);
    }
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => NotificationSettingsViewModel()..loadSettings(),
        child: Consumer<NotificationSettingsViewModel>(
          builder: (context, vm, _) {
            final anyOn = vm.pushNewMarker ||
                vm.pushListUpdate ||
                vm.pushFriendRequest ||
                vm.pushSharedLink;
            final pushBusy = _pushKeys.any(vm.pending.contains);
            return Scaffold(
              backgroundColor: TN.canvas,
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    TNSubAppBar(onBack: () => Navigator.maybePop(context)),
                    const TNPageTitle('알림 설정', subtitle: '필요한 여행 소식만 받아보세요.'),
                    const PushPermissionBanner(),
                    if (vm.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: TNInner(
                          padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                          child: Row(children: [
                            Expanded(
                                child:
                                    Text(vm.errorMessage!, style: TN.bodyMd)),
                            TextButton(
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.primary),
                                onPressed: vm.loadSettings,
                                child: const Text('다시 시도')),
                          ]),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: vm.isLoading
                          ? const TNCard(children: [_NotificationSkeletonRow()])
                          : TNCard(children: [
                              _NotificationTile(
                                  leading: Icons.notifications_active_outlined,
                                  title: '푸시 알림',
                                  subtitle: '모든 알림을 한 번에 켜고 꺼요',
                                  value: anyOn,
                                  onChanged: pushBusy
                                      ? null
                                      : (value) => _setAll(vm, value)),
                            ]),
                    ),
                    if (vm.pushConnectionMessage != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child:
                            Text(vm.pushConnectionMessage!, style: TN.bodySm),
                      ),
                    const Padding(
                        padding: EdgeInsets.fromLTRB(20, 28, 20, 8),
                        child: TNSectionLabel('여행 소식')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: vm.isLoading
                          ? const TNCard(children: [
                              _NotificationSkeletonRow(),
                              _NotificationSkeletonRow(),
                              _NotificationSkeletonRow(),
                              _NotificationSkeletonRow(),
                            ])
                          : TNCard(children: [
                              _NotificationTile(
                                  title: '새 장소 알림',
                                  subtitle: '친구가 장소를 공유했을 때',
                                  value: vm.pushNewMarker,
                                  onChanged: vm.pending.contains('new_marker')
                                      ? null
                                      : (value) => vm.updatePushSetting(
                                          'new_marker', value)),
                              _NotificationTile(
                                  title: '리스트 업데이트',
                                  subtitle: '함께 쓰는 리스트가 변경됐을 때',
                                  value: vm.pushListUpdate,
                                  onChanged: vm.pending.contains('list_update')
                                      ? null
                                      : (value) => vm.updatePushSetting(
                                          'list_update', value)),
                              _NotificationTile(
                                  title: '친구 요청',
                                  subtitle: '새로운 친구 요청이 왔을 때',
                                  value: vm.pushFriendRequest,
                                  onChanged:
                                      vm.pending.contains('friend_request')
                                          ? null
                                          : (value) => vm.updatePushSetting(
                                              'friend_request', value)),
                              _NotificationTile(
                                  title: '공유 링크',
                                  subtitle: '공유한 글에서 장소 찾기가 끝났을 때',
                                  value: vm.pushSharedLink,
                                  onChanged: vm.pending.contains('shared_link')
                                      ? null
                                      : (value) => vm.updatePushSetting(
                                          'shared_link', value)),
                            ]),
                    ),
                    const Padding(
                        padding: EdgeInsets.fromLTRB(20, 28, 20, 8),
                        child: TNSectionLabel('계정')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: vm.isLoading
                          ? const TNCard(children: [_NotificationSkeletonRow()])
                          : TNCard(children: [
                              _NotificationTile(
                                  title: '보안 알림',
                                  subtitle: vm.securityEmailDescription,
                                  value: vm.emailSecurity,
                                  onChanged: vm.pending.contains('security')
                                      ? null
                                      : (value) => vm.updateEmailSetting(
                                          'security', value)),
                            ]),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Row(children: [
                        Icon(Icons.info_outline_rounded,
                            size: 16, color: TN.onSurfaceVariant),
                        SizedBox(width: 4),
                        Expanded(
                            child:
                                Text('알림 설정은 변경 즉시 적용돼요.', style: TN.bodySm)),
                      ]),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _NotificationTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const _NotificationTile(
      {required this.title,
      required this.subtitle,
      required this.value,
      required this.onChanged,
      this.leading});
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: leading == null ? 64 : 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                if (leading != null) ...[
                  TNLead(leading!),
                  const SizedBox(width: 12),
                ],
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title, style: TN.titleMd),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TN.bodySm),
                    ])),
                const SizedBox(width: 12),
                TNSwitch(value: value, onChanged: onChanged),
              ]),
            ),
          ),
        ),
      );
}

class _NotificationSkeletonRow extends StatefulWidget {
  const _NotificationSkeletonRow();
  @override
  State<_NotificationSkeletonRow> createState() =>
      _NotificationSkeletonRowState();
}

class _NotificationSkeletonRowState extends State<_NotificationSkeletonRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _opacity =
      Tween<double>(begin: .4, end: 1).animate(_controller);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _block(double width, double height, {double radius = 6}) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
            color: const Color(0xFFE8E8E9),
            borderRadius: BorderRadius.circular(radius)),
      );

  @override
  Widget build(BuildContext context) => Semantics(
        label: '알림 설정 불러오는 중',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: FadeTransition(
              opacity: _opacity,
              child: Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      FractionallySizedBox(
                          widthFactor: .6, child: _block(double.infinity, 18)),
                      const SizedBox(height: 8),
                      _block(double.infinity, 12),
                    ])),
                const SizedBox(width: 10),
                _block(48, 28, radius: 14),
              ])),
        ),
      );
}
