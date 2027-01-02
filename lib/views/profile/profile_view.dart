import 'blocked_users_view.dart';
import '../../widgets/planner/ai_consent_sheet.dart';
import '../../models/auth/legal_document.dart';
import '../../widgets/auth/legal_document_sheet.dart';
import '../../widgets/profile/profile_skeleton.dart';
import '../../navigation/app_tab_shell.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../lists/list_view.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/profile/profile_viewmodel.dart';
import '../../design/tripnest_tokens.dart';
import '../../viewmodels/friends/friend_management_viewmodel.dart';
import 'security_settings_view.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class ProfilePage extends StatefulWidget {
  final String userId;

  const ProfilePage({required this.userId, super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ProfileViewModel>().fetchUserStats(widget.userId);
      }
    });
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      context.read<ProfileViewModel>().fetchUserStats(widget.userId);
    }
  }

  bool _wasActive = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = AppTabVisibility.maybeOf(context)?.active ?? true;
    if (active && !_wasActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshPlaces();
      });
    }
    _wasActive = active;
  }

  void _refreshPlaces() {
    if (!mounted) return;
    context.read<ProfileViewModel>().fetchUserStats(widget.userId);
  }

  /// 목록에서 링크를 지우거나 더했을 수 있어, 돌아오면 개수를 다시 셉니다.
  Future<void> _openSharedLinks() async {
    await Navigator.pushNamed(context, '/shared_link');
    _refreshPlaces();
  }

  Future<void> _openSavedPlaces() async {
    await Navigator.pushNamed(context, '/marker_list');
    _refreshPlaces();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProfileViewModel>(
      builder: (context, viewModel, _) {
        return Scaffold(
          // 탭 셸에서는 메뉴를 직접 만들지 않아야 Scaffold가 셸에서
          // 전달한 하단 padding을 보존하고 콘텐츠의 SafeArea가 반영합니다.
          bottomNavigationBar: AppTabVisibility.maybeOf(context) == null
              ? const TripNestNavigation(currentRoute: '/profile')
              : null,
          backgroundColor: TN.canvas,
          // 조회가 실패해도 메뉴·로그아웃·탈퇴는 항상 쓸 수 있어야 합니다.
          body: viewModel.isLoading
              ? _buildLoadingState()
              : _buildContent(context, viewModel),
        );
      },
    );
  }

  // ================================
  // 로딩 상태
  // ================================
  Widget _buildLoadingState() => const ProfileSkeleton();

  // ================================
  // 조회 오류 (프로필 영역에만 표시)
  // ================================
  Widget _buildLoadError(String message) => Semantics(
        liveRegion: true,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          decoration: BoxDecoration(
            color: TN.surfaceContainerLow,
            borderRadius: BorderRadius.circular(TN.radiusMd),
          ),
          child: Row(children: [
            const Icon(Icons.error_outline_rounded, size: 20, color: TN.error),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: TN.bodySm)),
            TextButton(
                onPressed: _refreshPlaces,
                style: TextButton.styleFrom(foregroundColor: TN.primary),
                child: const Text('다시 불러오기')),
          ]),
        ),
      );

  // ================================
  // 메인 콘텐츠
  // ================================
  Widget _buildContent(BuildContext context, ProfileViewModel viewModel) =>
      SafeArea(
        child: ListView(
            padding: const EdgeInsets.fromLTRB(
                TN.pageMargin, 0, TN.pageMargin, TN.sectionGap),
            children: [
              // ── MY + 알림 ──
              SizedBox(
                height: 60,
                child: Row(children: [
                  Expanded(
                      child: Semantics(
                          header: true,
                          child: const Text('MY', style: TN.headlineLg))),
                  IconButton(
                      tooltip: '알림',
                      onPressed: () =>
                          Navigator.pushNamed(context, '/notifications'),
                      icon: const Icon(Icons.notifications_none_rounded,
                          color: TN.onSurface)),
                ]),
              ),
              const SizedBox(height: 12),
              if (viewModel.errorMessage != null)
                _buildLoadError(viewModel.errorMessage!),
              _ProfileHero(
                  viewModel: viewModel,
                  onPlaces: _openSavedPlaces,
                  onLinks: _openSharedLinks),
              const SizedBox(height: TN.sectionGap),
              _sectionLabel('내 정보'),
              _menuCard([
                _profileMenu(Icons.badge_outlined, '닉네임', _showMyInfo,
                    subtitle: viewModel.nickname ?? '여행자'),
                _profileMenu(
                    Icons.group_outlined,
                    '함께하는 리스트',
                    () => Navigator.push(
                        context,
                        AppPageRoute(
                            builder: (_) => const ListPage(initialFilter: 2)))),
                Consumer<FriendManagementViewModel>(
                  builder: (context, friends, _) => _profileMenu(
                      Icons.person_add_alt_1_outlined, '친구 관리', () async {
                    await Navigator.pushNamed(context, '/friend_management');
                    await friends.refreshPendingRequestCount();
                  },
                      badge: friends.pendingRequestCount > 0
                          ? '요청 ${friends.pendingRequestCount}'
                          : null),
                ),
              ]),
              const SizedBox(height: TN.sectionGap),
              _sectionLabel('앱 설정'),
              _menuCard([
                _profileMenu(
                    Icons.notifications_none_rounded,
                    '알림 설정',
                    () =>
                        Navigator.pushNamed(context, '/notification_settings')),
                _profileMenu(
                    Icons.shield_outlined,
                    '로그인 및 보안',
                    () => Navigator.push(
                        context,
                        AppPageRoute(
                            builder: (_) => const SecuritySettingsView()))),
                _profileMenu(
                    Icons.block_rounded,
                    '차단한 사용자',
                    () => Navigator.push(
                        context,
                        AppPageRoute(builder: (_) => const BlockedUsersView()))),
                _profileMenu(Icons.menu_book_outlined, '앱 사용 가이드',
                    () => Navigator.pushNamed(context, '/app_guide')),
              ]),
              const SizedBox(height: TN.sectionGap),
              _sectionLabel('약관 및 정책'),
              _menuCard([
                for (final (title, file) in [
                  (LegalDocument.terms.title, LegalDocument.terms.file!),
                  (privacyPolicyTitle, privacyPolicyFile),
                  (LegalDocument.location.title, LegalDocument.location.file!),
                ])
                  _profileMenu(Icons.description_outlined, title,
                      () => showLegalDocument(context, title, file)),
                _profileMenu(Icons.auto_awesome_outlined, 'AI 정보 전달 동의',
                    () => manageAiConsent(context)),
              ]),
              // 계정을 끝내는 동작은 일반 메뉴와 떼어 두고 주의 색으로 구분합니다.
              const SizedBox(height: 20),
              _menuCard([
                _accountRow(
                    Icons.logout_rounded, '로그아웃', () => _handleLogout(context)),
                _accountRow(Icons.person_remove_outlined, '계정 탈퇴',
                    () => _handleAccountDeletion(context),
                    destructive: true),
              ]),
            ]),
      );

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Semantics(header: true, child: Text(text, style: TN.labelMd)),
      );

  Widget _menuCard(List<Widget> rows) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: TN.card(),
        child: Material(
          type: MaterialType.transparency,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(
                    height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
              rows[i],
            ],
          ]),
        ),
      );

  void _showMyInfo() {
    final email = context.read<ProfileViewModel>().email;
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: '내 정보',
              subtitle: 'TripNest에서 사용 중인 프로필이에요.',
              children: [
                ListTile(
                    leading: const Icon(Icons.badge_outlined,
                        color: TN.onSurfaceVariant),
                    title: const Text('닉네임', style: TN.labelMd),
                    subtitle: Text(
                        context.read<ProfileViewModel>().nickname ?? '여행자',
                        style: TN.bodyLg)),
                const Divider(color: Color(0xFFE8E8E9)),
                ListTile(
                    leading: const Icon(Icons.mail_outline_rounded,
                        color: TN.onSurfaceVariant),
                    title: const Text('이메일', style: TN.labelMd),
                    subtitle: Text(email ?? '등록된 이메일이 없어요', style: TN.bodyLg)),
              ],
            ));
  }

  Widget _profileMenu(IconData icon, String title, VoidCallback onTap,
          {String? subtitle, String? badge}) =>
      InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: TN.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(TN.radiusMd)),
                child: Icon(icon, size: 22, color: TN.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TN.titleMd),
                    if (subtitle != null)
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TN.bodySm),
                  ],
                ),
              ),
              if (badge != null)
                Container(
                  height: 24,
                  margin: const EdgeInsets.only(right: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: TN.secondaryContainer,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text(badge,
                      style: TN.labelMd.copyWith(color: TN.primaryContainer)),
                ),
              const Icon(Icons.chevron_right_rounded, color: TN.outline),
            ]),
          ),
        ),
      );

  Widget _accountRow(IconData icon, String title, VoidCallback onTap,
      {bool destructive = false}) {
    final color = destructive ? TN.error : TN.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 12),
            Expanded(
                child: Text(title,
                    style: TN.titleMd.copyWith(
                        color: destructive ? TN.error : TN.onSurface))),
          ]),
        ),
      ),
    );
  }

  // ================================
  // 로그아웃 처리
  // ================================
  Future<void> _handleLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => const AppConfirmDialog(
            title: '로그아웃할까요?',
            message: '저장한 장소와 리스트는 다시 로그인하면 그대로 볼 수 있어요.',
            confirmLabel: '로그아웃',
            icon: Icons.logout));
    if (confirm != true || !context.mounted) return;
    final signedOut = await context.read<ProfileViewModel>().signOut();
    if (!context.mounted) return;
    if (signedOut) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login_option',
        (route) => false,
      );
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar('로그아웃하지 못했어요. 다시 시도해 주세요.'),
    );
  }

  // ================================
  // 계정 탈퇴 처리
  // ================================
  Future<void> _handleAccountDeletion(BuildContext context) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => const AppConfirmDialog(
            title: '계정을 영구 삭제할까요?',
            message: '저장한 장소, 리스트, 알림, 친구 관계가 모두 사라져요.\n삭제하면 되돌릴 수 없어요.',
            confirmLabel: '영구 삭제',
            destructive: true,
            icon: Icons.person_off_outlined));

    if (confirm != true) return;

    if (!context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AppLoadingDialog(message: '계정을 삭제하고 있어요.'),
    );

    final viewModel = context.read<ProfileViewModel>();
    final success = await viewModel.deleteAccount();

    if (!context.mounted) return;
    Navigator.of(context).pop(); // 로딩 닫기

    if (success) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login_option',
        (route) => false,
        arguments: {
          'showDeletedMessage': true,
          'deletionNotice': viewModel.deletionNotice
        },
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar(viewModel.deleteError ?? '계정을 삭제하지 못했어요. 다시 시도해 주세요.'),
    );
  }
}

// ================================
// 프로필 카드 (아바타 + 이름 + 통계)
// ================================
class _ProfileHero extends StatelessWidget {
  final ProfileViewModel viewModel;
  final VoidCallback onPlaces, onLinks;
  const _ProfileHero(
      {required this.viewModel,
      required this.onPlaces,
      required this.onLinks});
  @override
  Widget build(BuildContext context) {
    final avatar = viewModel.avatarUrl;
    final email = viewModel.email;
    final name = viewModel.nickname ?? '여행자';
    return Container(
      padding: const EdgeInsets.all(TN.cardPadding),
      decoration: TN.card(),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
              radius: 32,
              backgroundColor: TN.secondaryContainer,
              foregroundImage: avatar == null ? null : NetworkImage(avatar),
              child: Text(name.isEmpty ? '?' : name.characters.first,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: TN.primaryContainer))),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TN.headlineMd),
                if (email != null && email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TN.bodySm),
                ],
                const SizedBox(height: 8),
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: TN.secondaryContainer,
                      borderRadius: BorderRadius.circular(999)),
                  child: Text('나만의 여행 지도를 만드는 중',
                      style: TN.labelMd.copyWith(color: TN.primaryContainer)),
                ),
              ])),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
              color: TN.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TN.radiusMd)),
          child: IntrinsicHeight(
              child: Row(children: [
            _stat('저장한 장소', viewModel.stats?['markers'] ?? 0, onTap: onPlaces),
            const VerticalDivider(
                width: 1, indent: 10, endIndent: 10, color: TN.outlineVariant),
            _stat('리스트', viewModel.stats?['lists'] ?? 0,
                onTap: () => Navigator.pushNamed(context, '/list')),
            const VerticalDivider(
                width: 1, indent: 10, endIndent: 10, color: TN.outlineVariant),
            _stat('공유 링크', viewModel.stats?['shared_links'] ?? 0,
                onTap: onLinks),
          ])),
        ),
      ]),
    );
  }

  Widget _stat(String label, int count, {VoidCallback? onTap}) => Expanded(
      child: Semantics(
          button: true,
          label: '$label $count개',
          excludeSemantics: true,
          child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(TN.radiusMd),
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(children: [
                    Text('$count', style: TN.monoMd().copyWith(fontSize: 18)),
                    const SizedBox(height: 2),
                    Text(label, style: TN.labelMd),
                  ])))));
}
