import '../../widgets/onboarding/shared_link_guide_button.dart';
import '../../widgets/notifications/push_permission.dart';
import '../../widgets/planner/ai_consent_sheet.dart';
import '../../services/shared_links/shared_link_platform.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/common/tn_parts.dart';
import '../../design/tripnest_tokens.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:provider/provider.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class SharedLinkView extends StatefulWidget {
  const SharedLinkView(
      {super.key,
      this.openAddLink = false,
      this.showGuide = false,
      this.ensureConsent = ensureAiConsent,
      this.pushPermission = const PushPermission()});
  final bool openAddLink;
  final bool showGuide;

  /// 게시물의 글을 AI로 보내도 되는지 확인합니다.
  final Future<bool> Function(BuildContext context) ensureConsent;
  final PushPermission pushPermission;

  @override
  State<SharedLinkView> createState() => _SharedLinkViewState();
}

class _SharedLinkViewState extends State<SharedLinkView>
    with TickerProviderStateMixin {
  late SharedLinkViewModel _viewModel;
  StreamSubscription<({String url, int places})>? _importedSub;
  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;
  final _linkInput = TextEditingController();
  String? _platform;
  bool _consentAsked = false, _askingConsent = false, _pushAsked = false;

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<SharedLinkViewModel>();
    _initializeAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _viewModel
        ..markImportsSeen()
        ..subscribeToChanges()
        ..resumeImports();
      _importedSub = _viewModel.imported.listen(_announceImported);
      unawaited(_viewModel.loadSharedLinks());
      if (widget.openAddLink) unawaited(_addLink());
      _viewModel
        ..addListener(_onImportsChanged)
        ..addListener(_askPushWhenUseful);
      _onImportsChanged();
      _askPushWhenUseful();
    });
  }

  bool get _needsConsent => _viewModel.imports
      .any((item) => item.state == LinkImportState.needsConsent);

  /// 동의가 필요한 링크가 생기면 안내 창을 한 번 엽니다.
  /// 거절하면 목록의 버튼으로 다시 열 수 있습니다.
  void _onImportsChanged() {
    if (_consentAsked || !_needsConsent) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted ||
            _consentAsked ||
            !_needsConsent ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        unawaited(_askConsent());
      })
      ..ensureVisualUpdate();
  }

  Future<void> _askConsent() async {
    if (_askingConsent) return;
    _askingConsent = _consentAsked = true;
    try {
      if (await widget.ensureConsent(context)) _viewModel.resumeImports();
    } finally {
      _askingConsent = false;
    }
  }

  /// 링크에서 찾은 장소가 생긴 뒤에 알림을 권합니다. 동의 창과 겹치지 않게 합니다.
  void _askPushWhenUseful() {
    bool ready() =>
        !_pushAsked &&
        !widget.showGuide &&
        !_askingConsent &&
        !_needsConsent &&
        _viewModel.sharedLinks.isNotEmpty;
    if (!ready()) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !ready() || ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        _pushAsked = true;
        unawaited(askPushPermission(context, PushMoment.link,
            permission: widget.pushPermission));
      })
      ..ensureVisualUpdate();
  }

  Future<void> _import(String url) {
    // 직접 넣은 링크는 앞서 거절했더라도 이유를 다시 알려 줍니다.
    _consentAsked = false;
    return _viewModel.importLink(url);
  }

  /// 이 화면을 보고 있을 때만 결과를 알립니다. 다른 화면에서는 방해하지 않습니다.
  void _announceImported(({String url, int places}) result) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    SharedLinkModel? link;
    for (final item in _viewModel.sharedLinks) {
      if (item.url == result.url) {
        link = item;
        break;
      }
    }
    showAppSnack(context, '장소 ${result.places}곳을 찾았어요.',
        kind: AppSnackKind.success,
        actionLabel: link == null ? null : '보기',
        onAction: link == null
            ? null
            : () => Navigator.pushNamed(context, '/shared_link_detail',
                arguments: link));
  }

  void _initializeAnimations() {
    // 화면 전환이 이미 움직임을 맡으므로 내용은 바로 보여 줍니다.
    // (0.8초 페이드는 누른 뒤 내용이 늦게 보이는 지연이었습니다.)
    _fadeAnimationController = AnimationController(vsync: this, value: 1);
    _fadeAnimation = _fadeAnimationController;
  }

  @override
  void dispose() {
    _viewModel
      ..removeListener(_onImportsChanged)
      ..removeListener(_askPushWhenUseful);
    _linkInput.dispose();
    _importedSub?.cancel();
    _fadeAnimationController.dispose();
    super.dispose();
  }

  Future<void> _submitInlineLink() async {
    final url = _linkInput.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('게시물 링크를 붙여넣어 주세요.'));
      return;
    }
    if (!_isValidLink(url)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('올바른 링크를 입력해 주세요.'));
      return;
    }
    FocusScope.of(context).unfocus();
    _linkInput.clear();
    await _import(url);
  }

  bool _isValidLink(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty;
  }

  Future<void> _selectPlatform(String? platform) async {
    if (_platform == platform) return;
    setState(() => _platform = platform);
    await _viewModel.filterLinks('', _platform);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TN.canvas,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Consumer<SharedLinkViewModel>(
        builder: (context, vm, child) => SharedLinkGuideButton(
          floating: true,
          forceGuide: widget.showGuide,
          enabled: !vm.isLoadingLinks,
          // 공유한 링크를 처리하는 동안에는 안내로 화면을 가리지 않습니다.
          deferGuide: vm.imports.isNotEmpty,
          onPressed: _addLink,
        ),
      ),
      body: SafeArea(
        child: Consumer<SharedLinkViewModel>(
          builder: (context, vm, child) {
            // 원본 링크 하나에 여러 장소가 추출될 수 있습니다.
            // 목록에서는 URL당 한 줄만 표시하고 장소는 상세 화면에서 보여줍니다.
            final linksByUrl = <String, SharedLinkModel>{};
            for (final link in vm.sharedLinks) {
              linksByUrl.putIfAbsent(link.url, () => link);
            }
            final sourceLinks = linksByUrl.values.toList();
            final platforms = <String>{
              'Instagram',
              'Threads',
              'Naver',
              ...vm.sharedLinks.map((e) => e.platform),
              if (_platform != null) _platform!,
            }.where((p) => p != 'unknown').toList();
            final imports = vm.imports;

            return FadeTransition(
              opacity: _fadeAnimation,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(child: TNSubAppBar()),
                  const SliverToBoxAdapter(
                      child: TNPageTitle('공유 링크',
                          subtitle: '블로그·SNS 글 속 장소를 찾아 정리해 드려요.')),
                  SliverToBoxAdapter(child: _buildLinkInput()),
                  if (imports.isNotEmpty)
                    SliverToBoxAdapter(child: _buildImports(vm, imports)),
                  if (sourceLinks.isNotEmpty || _platform != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: TNChipRow(children: [
                          TNChip(
                              label: _platform == null
                                  ? '전체 ${sourceLinks.length}${vm.hasMoreLinks ? '+' : ''}'
                                  : '전체',
                              selected: _platform == null,
                              onTap: () => _selectPlatform(null)),
                          for (final p in platforms)
                            TNChip(
                                label: _platformLabel(p),
                                selected: _platform == p,
                                onTap: () => _selectPlatform(p)),
                        ]),
                      ),
                    ),
                  if (vm.isLoadingLinks && sourceLinks.isEmpty)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                            child:
                                CircularProgressIndicator(color: TN.primary)),
                      ),
                    )
                  else if (vm.errorMessage != null && sourceLinks.isEmpty)
                    SliverToBoxAdapter(
                        child: _buildErrorState(vm.errorMessage!))
                  else if (sourceLinks.isEmpty && imports.isNotEmpty)
                    const SliverToBoxAdapter(child: SizedBox.shrink())
                  else if (sourceLinks.isEmpty)
                    SliverToBoxAdapter(child: _buildEmptyState())
                  else ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                          TN.pageMargin, 16, TN.pageMargin, 0),
                      sliver: SliverToBoxAdapter(
                        child: TNCard(children: [
                          for (var i = 0; i < sourceLinks.length; i++)
                            _LinkRow(
                              key: ValueKey(sourceLinks[i].url),
                              link: sourceLinks[i],
                              onDelete: () =>
                                  _confirmDelete(vm, sourceLinks[i]),
                            ),
                        ]),
                      ),
                    ),
                    if (vm.hasMoreLinks)
                      SliverToBoxAdapter(
                          child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Center(
                            child: TextButton(
                                style: TextButton.styleFrom(
                                    foregroundColor: TN.primary),
                                onPressed: vm.loadingMoreLinks
                                    ? null
                                    : vm.loadMoreLinks,
                                child: Text(vm.loadingMoreLinks
                                    ? '불러오는 중…'
                                    : '이전 링크 더 보기'))),
                      )),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                            TN.pageMargin, 20, TN.pageMargin, 0),
                        child: TNInner(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text('다른 앱에서 공유하면 자동으로 저장돼요',
                                    style: TN.labelLg),
                                SizedBox(height: 12),
                                TNHintRow(
                                    icon: Icons.public_rounded,
                                    leadBackground: Colors.white,
                                    text: '브라우저에서 웹페이지 공유 버튼을 눌러 보세요'),
                                SizedBox(height: 12),
                                TNHintRow(
                                    icon: Icons.share_outlined,
                                    leadBackground: Colors.white,
                                    text:
                                        '인스타그램·Threads 또는 공개 블로그·카페 글을 공유하세요'),
                              ]),
                        ),
                      ),
                    ),
                  ],
                  // FAB에 가리지 않도록 하단 여백을 둡니다.
                  const SliverToBoxAdapter(child: SizedBox(height: 112)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildImports(SharedLinkViewModel vm, List<LinkImport> imports) {
    final searching = imports.any((item) =>
        item.state == LinkImportState.waiting ||
        item.state == LinkImportState.working);
    final needsConsent =
        imports.any((item) => item.state == LinkImportState.needsConsent);
    return Padding(
      padding: const EdgeInsets.fromLTRB(TN.pageMargin, 20, TN.pageMargin, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNFieldLabel(searching ? '장소 찾는 중' : '확인이 필요한 링크'),
        const SizedBox(height: 8),
        TNCard(children: [
          for (final item in imports)
            _ImportRow(
              key: ValueKey('import:${item.url}'),
              item: item,
              onRetry: () => vm.retryImport(item.url),
              onRemove: () => vm.removeImport(item.url),
            ),
        ]),
        if (needsConsent) ...[
          const SizedBox(height: 12),
          const Text(
              '장소를 찾으려면 게시물의 글을 Google AI로 보내야 해요. 동의하면 보관한 링크에서 이어서 찾아요.',
              style: TN.bodySm),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
                style: tnPrimaryButton(height: 48),
                onPressed: _askConsent,
                child: const Text('안내 보고 동의하기')),
          ),
        ],
        if (searching) ...[
          const SizedBox(height: 8),
          const Text('기다리지 않아도 돼요. 다른 화면을 봐도 계속 찾아요.', style: TN.bodySm),
        ],
      ]),
    );
  }

  Widget _buildLinkInput() => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 20, TN.pageMargin, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const TNFieldLabel('새 링크 가져오기'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _linkInput,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                style: const TextStyle(fontSize: 15, color: TN.onSurface),
                onSubmitted: (_) => _submitInlineLink(),
                decoration: tnInputDecoration(
                    hint: '링크 붙여넣기', icon: Icons.link_rounded),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: tnPrimaryButton(height: 52),
              onPressed: _submitInlineLink,
              child: const Text('가져오기'),
            ),
          ]),
        ]),
      );

  Future<void> _confirmDelete(
      SharedLinkViewModel vm, SharedLinkModel link) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AppConfirmDialog(
        title: '링크를 삭제할까요?',
        message: '이 링크에서 찾은 장소 정보도 함께 지워져요.',
        confirmLabel: '삭제',
        destructive: true,
        icon: Icons.delete_outline_rounded,
        detail: AppDialogDetail(
            title: link.placeTitle ?? link.url,
            subtitle: _platformLabel(link.platform)),
      ),
    );
    if (ok == true) await vm.deleteLinkGroup(link.url);
  }

  Future<void> _addLink() async {
    final url = await showDialog<String>(
        context: context,
        builder: (_) => const AppTextInputDialog(
            title: '새 링크 가져오기',
            subtitle: '저장할 게시물이나 장소의 링크를 붙여넣어주세요.',
            hint: 'https://…',
            submitLabel: '가져오기',
            keyboardType: TextInputType.url,
            showPaste: true,
            icon: Icons.link_rounded));
    if (url == null || url.isEmpty || !mounted) return;
    if (!_isValidLink(url)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar('올바른 링크를 입력해 주세요.'));
      return;
    }
    await _import(url);
  }

  Widget _buildEmptyState() => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 28, TN.pageMargin, 0),
        child: TNEmptyCard(
          icon: Icons.link_rounded,
          title: _platform == null ? '아직 공유된 링크가 없어요' : '이 플랫폼의 링크가 없어요',
          message: '다른 앱에서 링크를 공유하면\n여기에 자동으로 저장돼요',
          children: const [
            TNHintRow(
                icon: Icons.public_rounded,
                title: '브라우저에서',
                text: '웹페이지 공유 버튼을 눌러 보세요'),
            TNHintRow(
                icon: Icons.share_outlined,
                title: 'SNS에서',
                text: '인스타그램·Threads 또는 공개 블로그·카페 글을 공유하세요'),
            TNHintRow(
                icon: Icons.bolt_rounded,
                title: '자동 저장',
                text: '공유한 링크를 자동으로 정리해 드려요'),
          ],
        ),
      );

  Widget _buildErrorState(String error) => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 28, TN.pageMargin, 0),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          decoration: TN.card(),
          child: Column(children: [
            const TNLead(Icons.error_outline_rounded,
                size: 56,
                circle: true,
                background: tnErrorContainer,
                foreground: tnOnErrorContainer),
            const SizedBox(height: 16),
            const Text('링크를 불러오지 못했어요', style: TN.headlineSm),
            const SizedBox(height: 6),
            Text(error, textAlign: TextAlign.center, style: TN.bodyMd),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: tnPrimaryButton(),
              onPressed: () =>
                  context.read<SharedLinkViewModel>().loadSharedLinks(),
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('다시 시도'),
            ),
          ]),
        ),
      );
}

String _platformLabel(String platform) => switch (platform) {
      'Naver' => '네이버 블로그',
      'Daum' => '티스토리·다음',
      'Blogger' => '블로그',
      'Google Maps' => '구글 지도',
      'Kakao' => '카카오',
      'unknown' => '기타',
      _ => platform,
    };

(IconData, TNTone) _platformThumb(String platform) => switch (platform) {
      'Instagram' => (Icons.photo_camera_outlined, TNTone.warm),
      'Threads' => (Icons.alternate_email_rounded, TNTone.neutral),
      'Naver' || 'Daum' || 'Blogger' => (
          Icons.article_outlined,
          TNTone.primary
        ),
      'YouTube' || 'TikTok' => (Icons.play_circle_outline_rounded, TNTone.warm),
      _ => (Icons.link_rounded, TNTone.neutral),
    };

/// 공유 링크 한 줄: 썸네일 64 · 제목 · "플랫폼 · 장소 N개" · 날짜 · ›
/// 길게 누르면 원본 보기/삭제 메뉴가 열려요.
class _LinkRow extends StatefulWidget {
  const _LinkRow({super.key, required this.link, required this.onDelete});
  final SharedLinkModel link;
  final VoidCallback onDelete;

  @override
  State<_LinkRow> createState() => _LinkRowState();
}

class _LinkRowState extends State<_LinkRow> {
  LinkPreviewData? _previewData;
  Offset _pressAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _fetchPreview();
  }

  Future<void> _fetchPreview() async {
    try {
      final data = await context
          .read<SharedLinkViewModel>()
          .loadPreview(widget.link.url);
      if (mounted) setState(() => _previewData = data);
    } catch (e) {
      debugPrint('링크 미리보기 로드 실패: ${e.runtimeType}');
    }
  }

  Future<void> _openMenu() async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          _pressAt & const Size(1, 1), Offset.zero & overlay.size),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: tnMenuTheme.shape,
      items: [
        tnMenuItem('open', Icons.open_in_new_rounded, '원본 링크 보기'),
        const PopupMenuDivider(height: 1),
        tnMenuItem('delete', Icons.delete_outline_rounded, '링크 삭제',
            destructive: true),
      ],
    );
    if (!mounted) return;
    if (choice == 'open') {
      final uri = Uri.tryParse(widget.link.url);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(appSnackBar('원본 링크를 열지 못했어요.'));
        }
      }
    } else if (choice == 'delete') {
      widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    final (icon, tone) = _platformThumb(link.platform);
    final places = context
        .watch<SharedLinkViewModel>()
        .sharedLinks
        .where((item) =>
            item.url == link.url && (item.placeAddress?.isNotEmpty ?? false))
        .length;
    final title = _previewData?.title ?? link.placeTitle ?? link.url;
    final meta = places > 0
        ? '${_platformLabel(link.platform)} · 장소 $places개'
        : _platformLabel(link.platform);
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: '링크 메뉴 열기'): _openMenu,
      },
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/shared_link_detail',
            arguments: link),
        onTapDown: (d) => _pressAt = d.globalPosition,
        onLongPress: _openMenu,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            TNThumb(icon: icon, tone: tone, imageUrl: _previewData?.image),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.titleMd),
                    const SizedBox(height: 4),
                    Text(meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TN.bodySm),
                    const SizedBox(height: 4),
                    Text(tnMonthDay(link.createdAt), style: TN.bodySm),
                  ]),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: TN.outline),
          ]),
        ),
      ),
    );
  }
}

/// 장소를 찾고 있거나 실패한 링크 한 줄: 플랫폼 · 주소 · 지금 상태.
class _ImportRow extends StatelessWidget {
  const _ImportRow(
      {super.key,
      required this.item,
      required this.onRetry,
      required this.onRemove});
  final LinkImport item;
  final VoidCallback onRetry, onRemove;

  @override
  Widget build(BuildContext context) {
    final platform = SharedLinkPlatform.detect(item.url);
    final (icon, tone) = _platformThumb(platform);
    final failed = item.state == LinkImportState.failed;
    final working = item.state == LinkImportState.working;
    final status = item.message ??
        switch (item.state) {
          LinkImportState.working => '링크 속 장소를 찾고 있어요',
          LinkImportState.needsConsent => '링크를 보관해 뒀어요. 동의가 필요해요',
          _ => '앞 링크가 끝나면 이어서 찾을게요',
        };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(children: [
        TNThumb(icon: icon, tone: tone, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_platformLabel(platform), style: TN.titleMd),
            const SizedBox(height: 2),
            Text(item.url.replaceFirst(RegExp(r'^https?://(www\.)?'), ''),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TN.bodySm),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Text(status,
                  style: TN.bodySm.copyWith(
                      color: failed ? tnOnErrorContainer : TN.primary)),
            ),
          ]),
        ),
        if (working)
          const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.4, color: TN.primary)),
          )
        else ...[
          if (failed)
            IconButton(
                tooltip: '다시 시도',
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, color: TN.primary)),
          IconButton(
              tooltip: '목록에서 지우기',
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, color: TN.outline)),
        ],
      ]),
    );
  }
}
