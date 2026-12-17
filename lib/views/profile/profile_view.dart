import '../../widgets/profile/profile_skeleton.dart';
import '../../widgets/common/soft_glass_surface.dart';
import '../../navigation/app_tab_shell.dart';
import '../../navigation/app_page_route.dart';
import '../../widgets/common/app_overlays.dart';
import '../lists/list_view.dart';
import '../../widgets/common/reference_design.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/navigation/tripnest_navigation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/profile/profile_viewmodel.dart';
import '../../design/app_design.dart';
import 'security_settings_view.dart';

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
          backgroundColor: AppDesign.primaryBg,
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
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            color: AppDesign.secondaryBg,
            borderRadius: BorderRadius.circular(AppDesign.radiusSmall),
            border: Border.all(color: AppDesign.borderColor),
          ),
          child: Row(children: [
            const Icon(Icons.error_outline,
                size: 20, color: AppDesign.travelStamp),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: AppDesign.bodySmall)),
            TextButton(onPressed: _refreshPlaces, child: const Text('다시 불러오기')),
          ]),
        ),
      );

  // ================================
  // 메인 콘텐츠
  // ================================
  Widget _buildContent(BuildContext context, ProfileViewModel viewModel) =>
      SafeArea(
        child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              const TripNestHeader(trailing: TripNestSocialActions()),
              const SizedBox(height: 18),
              if (viewModel.errorMessage != null)
                _buildLoadError(viewModel.errorMessage!),
              _ProfileHero(
                  viewModel: viewModel,
                  onInfo: _showMyInfo,
                  onPlaces: _openSavedPlaces),
              const SizedBox(height: 24),
              ReferenceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(children: [
                    _profileMenu(Icons.person_outline, '내 정보', _showMyInfo),
                    _profileMenu(Icons.help_outline_rounded, '앱 사용 가이드',
                        () => Navigator.pushNamed(context, '/app_guide')),
                    _profileMenu(
                        Icons.people_outline,
                        '협업 리스트',
                        () => Navigator.push(
                            context,
                            AppPageRoute(
                                builder: (_) =>
                                    const ListPage(initialFilter: 2)))),
                    _profileMenu(
                        Icons.notifications_none_outlined,
                        '알림 설정',
                        () => Navigator.pushNamed(
                            context, '/notification_settings')),
                    _profileMenu(
                        Icons.settings_outlined,
                        '앱 설정',
                        () => Navigator.push(
                            context,
                            AppPageRoute(
                                builder: (_) => const SecuritySettingsView()))),
                    _profileMenu(
                        Icons.logout, '로그아웃', () => _handleLogout(context),
                        last: true),
                  ])),
              const SizedBox(height: 16),
              TextButton(
                  onPressed: () => _handleAccountDeletion(context),
                  child: Text('계정 탈퇴',
                      style:
                          TextStyle(color: Colors.red.shade400, fontSize: 12))),
            ]),
      );
  void _showMyInfo() {
    final user = Supabase.instance.client.auth.currentUser;
    showAppSheet<void>(
        context: context,
        builder: (sheet) => AppSheet(
              title: '내 정보',
              subtitle: 'TripNest에서 사용 중인 프로필이에요.',
              children: [
                ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: const Text('닉네임', style: AppDesign.caption),
                    subtitle: Text(
                        context.read<ProfileViewModel>().nickname ?? '여행자',
                        style: AppDesign.bodyMedium)),
                const Divider(color: AppDesign.separator),
                ListTile(
                    leading: const Icon(Icons.mail_outline),
                    title: const Text('이메일', style: AppDesign.caption),
                    subtitle: Text(user?.email ?? '등록된 이메일이 없어요',
                        style: AppDesign.bodyMedium)),
              ],
            ));
  }

  Widget _profileMenu(IconData icon, String title, VoidCallback onTap,
          {bool last = false}) =>
      Container(
        decoration: BoxDecoration(
            border: last
                ? null
                : const Border(
                    bottom: BorderSide(color: AppDesign.borderColor))),
        child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            leading: Icon(icon, size: 24, color: AppDesign.primaryText),
            title: Text(title, style: const TextStyle(fontSize: 16)),
            trailing:
                const Icon(Icons.chevron_right, color: AppDesign.secondaryText),
            onTap: onTap),
      );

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
      SnackBar(
        content: const Text('로그아웃하지 못했어요. 다시 시도해 주세요.'),
        backgroundColor: Colors.red.shade400,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(AppDesign.spacing16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesign.spacing8),
        ),
      ),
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
      SnackBar(
        content: Text(viewModel.deleteError ?? '계정을 삭제하지 못했어요. 다시 시도해 주세요.'),
        backgroundColor: Colors.red.shade400,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(AppDesign.spacing16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDesign.spacing8),
        ),
      ),
    );
  }
}

// ================================
// 프로필 히어로 (AppBar + 아바타 + 통계)
// ================================
class _ProfileHero extends StatelessWidget {
  final ProfileViewModel viewModel;
  final VoidCallback onInfo;
  final VoidCallback onPlaces;
  const _ProfileHero(
      {required this.viewModel, required this.onInfo, required this.onPlaces});
  @override
  Widget build(BuildContext context) {
    final raw =
        Supabase.instance.client.auth.currentUser?.userMetadata?['avatar_url'];
    final avatar = raw is String && Uri.tryParse(raw)?.hasAbsolutePath == true
        ? raw
        : null;
    return SoftGlassSurface(
        child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Row(children: [
                CircleAvatar(
                    radius: 40,
                    backgroundColor: AppDesign.lightGray,
                    foregroundImage:
                        avatar == null ? null : NetworkImage(avatar),
                    child: const Icon(Icons.person_outline,
                        size: 42, color: AppDesign.secondaryText)),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(viewModel.nickname ?? '여행자',
                          style: const TextStyle(
                              fontSize: 23, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const Text('나만의 여행 지도를 만드는 중',
                          style: AppDesign.bodySmall),
                    ])),
                IconButton(
                    onPressed: onInfo,
                    tooltip: '내 정보',
                    icon: const Icon(Icons.chevron_right,
                        color: AppDesign.secondaryText)),
              ]),
              const SizedBox(height: 18),
              const Divider(height: 1, color: AppDesign.borderColor),
              const SizedBox(height: 14),
              IntrinsicHeight(
                  child: Row(children: [
                _stat('저장한 장소', viewModel.stats?['markers'] ?? 0,
                    onTap: onPlaces),
                const VerticalDivider(width: 1, color: AppDesign.borderColor),
                _stat('리스트', viewModel.stats?['lists'] ?? 0,
                    onTap: () => Navigator.pushNamed(context, '/list')),
                const VerticalDivider(width: 1, color: AppDesign.borderColor),
                _stat('공유 링크', viewModel.stats?['shared_links'] ?? 0,
                    onTap: () => Navigator.pushNamed(context, '/shared_link')),
              ])),
            ])));
  }

  Widget _stat(String label, int count, {VoidCallback? onTap}) => Expanded(
      child: InkWell(
          onTap: onTap,
          child: Column(children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 13, color: AppDesign.secondaryText)),
            const SizedBox(height: 5),
            Text('$count',
                style:
                    const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          ])));
}
