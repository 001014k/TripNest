import '../../widgets/onboarding/shared_link_guide_button.dart';
import '../../services/shared_links/shared_link_platform.dart';
import '../../widgets/common/app_overlays.dart';
import '../../widgets/common/tn_parts.dart';
import '../../design/tripnest_tokens.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../../models/shared_links/link_place_preview_model.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../viewmodels/shared_links/shared_link_viewmodel.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class SharedLinkView extends StatefulWidget {
  const SharedLinkView(
      {super.key, this.openAddLink = false, this.showGuide = false});
  final bool openAddLink;
  final bool showGuide;

  @override
  State<SharedLinkView> createState() => _SharedLinkViewState();
}

class _SharedLinkViewState extends State<SharedLinkView>
    with TickerProviderStateMixin {
  late SharedLinkViewModel _viewModel;
  StreamSubscription<List<SharedMediaFile>>? _intentStreamSub;
  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;
  bool _isProcessingSharedLink = false;
  String _query = '';
  Timer? _searchDebounce;
  final _linkInput = TextEditingController();
  String? _platform;
  bool _incomingShare = false;

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<SharedLinkViewModel>();
    _incomingShare = _viewModel.hasPendingSharedUrl;
    _initializeAnimations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initializeSharing();
      _viewModel.subscribeToChanges();
      unawaited(_viewModel.loadSharedLinks());
      if (_viewModel.hasPendingSharedUrl) {
        unawaited(_processPendingLinks());
      } else if (widget.openAddLink) {
        unawaited(_addLink());
      }
    });
  }

  /// 대기 중인 공유 링크를 차례로 처리합니다. 상세 화면은 마지막 링크만 엽니다.
  Future<void> _processPendingLinks() async {
    while (mounted && !_isProcessingSharedLink) {
      final link = _viewModel.consumePendingSharedLink();
      if (link == null) return;
      await _processSharedUrl(
        link.url,
        sharedText: link.sharedText,
        openDetail: !_viewModel.hasPendingSharedUrl,
      );
    }
  }

  void _initializeAnimations() {
    // 화면 전환이 이미 움직임을 맡으므로 내용은 바로 보여 줍니다.
    // (0.8초 페이드는 누른 뒤 내용이 늦게 보이는 지연이었습니다.)
    _fadeAnimationController = AnimationController(vsync: this, value: 1);
    _fadeAnimation = _fadeAnimationController;
  }

  void _initializeSharing() {
    _intentStreamSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (List<SharedMediaFile> sharedFiles) {
        debugPrint('========== SHARE STREAM ==========');
        debugPrint('공유 파일 개수: ${sharedFiles.length}');

        for (final file in sharedFiles) {
          debugPrint('------------------------------');
          debugPrint('type: ${file.type}');
          debugPrint('path: ${file.path}');
          debugPrint('mimeType: ${file.mimeType}');
          debugPrint('thumbnail: ${file.thumbnail}');
        }

        for (final file in sharedFiles) {
          if (file.type == SharedMediaType.text ||
              file.type == SharedMediaType.url) {
            _handleSharedFile(file);
          }
        }
      },
      onError: (err) {
        debugPrint('공유 데이터 수신 오류: $err');
      },
    );

    ReceiveSharingIntent.instance.getInitialMedia().then(
      (List<SharedMediaFile> sharedFiles) {
        debugPrint('========== INITIAL SHARE ==========');
        debugPrint('공유 파일 개수: ${sharedFiles.length}');

        for (final file in sharedFiles) {
          debugPrint('------------------------------');
          debugPrint('type: ${file.type}');
          debugPrint('path: ${file.path}');
          debugPrint('mimeType: ${file.mimeType}');
          debugPrint('thumbnail: ${file.thumbnail}');
        }

        for (final file in sharedFiles) {
          if (file.type == SharedMediaType.text ||
              file.type == SharedMediaType.url) {
            _handleSharedFile(file);
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _linkInput.dispose();
    _intentStreamSub?.cancel();
    _fadeAnimationController.dispose();
    super.dispose();
  }

  void _handleSharedFile(SharedMediaFile file) {
    final sharedText = [file.path, file.message]
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty)
        .join('\n');
    final urls = _viewModel.extractUrls(sharedText);
    for (final url in urls) {
      unawaited(_processSharedUrl(url, sharedText: sharedText));
    }
  }

  Future<void> _processSharedUrl(
    String url, {
    String? sharedText,
    bool openDetail = true,
  }) async {
    if (!mounted || _isProcessingSharedLink) return;

    setState(() => _isProcessingSharedLink = true);

    final progress = ValueNotifier<int>(0);
    final navigator = Navigator.of(context, rootNavigator: true);
    final dialog = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LinkProgressDialog(
          progress: progress, platform: _viewModel.detectPlatformFromUrl(url)),
    );
    unawaited(navigator.push(dialog));
    String? failure;
    SharedLinkModel? savedLink;
    var savedUrl = url;
    try {
      final platform = _viewModel.detectPlatformFromUrl(url);
      final multiPlace = platform == 'Instagram' ||
          platform == 'Threads' ||
          SharedLinkPlatform.supportsPlaces(url);
      if (!multiPlace && SharedLinkPlatform.isExcludedPortal(url)) {
        throw const FormatException(
            '지도·검색 결과 대신 장소 후기가 담긴 블로그·카페 글의 링크를 공유해 주세요.');
      }
      progress.value = 1;
      if (multiPlace) {
        final List<LinkPlacePreview> places;
        if (platform == 'Instagram') {
          places = await _viewModel.extractInstagramPlaces(url,
              sharedText: sharedText);
        } else if (platform == 'Threads') {
          places = await _viewModel.extractThreadsPlaces(url);
        } else {
          places =
              await _viewModel.extractPortalPlaces(url, sharedText: sharedText);
        }
        if (!mounted) return;
        if (places.isEmpty) {
          throw FormatException(
              _viewModel.errorMessage ?? '링크에서 여행 장소를 찾지 못했어요.');
        }
        progress.value = 2;
        await _viewModel.saveMultiplePlaces(url, places);
      } else {
        final preview =
            await _viewModel.extractPlacePreview(url, sharedText: sharedText);
        if (!mounted) return;
        progress.value = 2;
        savedUrl = preview.url;
        await _viewModel.saveLink(preview.url, placePreview: preview);
      }
      if (!mounted) return;
      failure = _viewModel.errorMessage;
      if (failure == null) {
        // 중복 링크는 추가가 생략될 수 있으므로 저장된 링크가
        // 아직 로컬 목록에 반영되지 않았으면 목록을 갱신합니다.
        if (!_viewModel.sharedLinks.any((link) => link.url == savedUrl)) {
          await _viewModel.loadSharedLinks();
          if (!mounted) return;
        }
        for (final link in _viewModel.sharedLinks) {
          if (link.url == savedUrl) {
            savedLink = link;
            break;
          }
        }
        if (multiPlace) {
          setState(() {
            _query = '';
            _platform = null;
          });
          await _viewModel.filterLinks('', null);
        }
        progress.value = 3;
        await Future<void>.delayed(const Duration(milliseconds: 480));
      }
    } catch (error, stackTrace) {
      debugPrint('링크 처리 실패: $error\n$stackTrace');
      failure = error is FormatException ? error.message : '링크를 처리하지 못했어요.';
    } finally {
      if (dialog.isActive) navigator.removeRoute(dialog);
      await dialog.completed;
      progress.dispose();
      if (mounted) {
        try {
          if (failure != null) await _showExtractionFailedDialog(failure);
        } finally {
          if (mounted) {
            setState(() {
              _isProcessingSharedLink = false;
              _incomingShare = false;
            });
          }
        }
      }
    }
    if (!openDetail) return;
    if (mounted && failure == null && savedLink != null) {
      unawaited(Navigator.pushNamed(
        context,
        '/shared_link_detail',
        arguments: savedLink,
      ));
    } else if (mounted && failure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar('링크 저장 처리는 완료했지만 상세 정보를 불러오지 못했어요. 목록을 새로고침해 주세요.'));
    }
  }

  Future<void> _showExtractionFailedDialog(String message) {
    return showDialog<void>(
      context: context,
      builder: (_) => TNInfoDialog(
        icon: Icons.link_off_rounded,
        destructive: true,
        title: '장소를 찾지 못했어요',
        message: message,
      ),
    );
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
    await _processSharedUrl(url);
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
    await _viewModel.filterLinks(_query, _platform);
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
          enabled:
              !_incomingShare && !_isProcessingSharedLink && !vm.isLoadingLinks,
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
            final busy = _incomingShare || _isProcessingSharedLink;

            return FadeTransition(
              opacity: _fadeAnimation,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(child: TNSubAppBar()),
                  const SliverToBoxAdapter(
                      child: TNPageTitle('공유 링크',
                          subtitle: '블로그·SNS 글 속 장소를 찾아 정리해 드려요.')),
                  SliverToBoxAdapter(child: _buildLinkInput(busy)),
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
                            child: CircularProgressIndicator(
                                color: TN.primary)),
                      ),
                    )
                  else if (vm.errorMessage != null && sourceLinks.isEmpty)
                    SliverToBoxAdapter(
                        child: _buildErrorState(vm.errorMessage!))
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
                                    text: '인스타그램·Threads 또는 공개 블로그·카페 글을 공유하세요'),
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

  Widget _buildLinkInput(bool busy) => Padding(
        padding: const EdgeInsets.fromLTRB(TN.pageMargin, 20, TN.pageMargin, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const TNFieldLabel('새 링크 가져오기'),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _linkInput,
                enabled: !busy,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                style: const TextStyle(fontSize: 15, color: TN.onSurface),
                onSubmitted: (_) => _submitInlineLink(),
                decoration: tnInputDecoration(
                    hint: '게시물 링크를 붙여넣어 주세요', icon: Icons.link_rounded),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: tnPrimaryButton(height: 52),
              onPressed: busy ? null : _submitInlineLink,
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
    await _processSharedUrl(url);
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
      'Naver' || 'Daum' || 'Blogger' => (Icons.article_outlined, TNTone.primary),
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
      debugPrint('링크 미리보기 로드 실패: $e');
    }
  }

  Future<void> _openMenu() async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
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

/// 링크 처리 진행: 플랫폼 태그 · 현재 단계 문구 · 얇은 진행 막대 · 3단계 목록.
class _LinkProgressDialog extends StatelessWidget {
  const _LinkProgressDialog({required this.progress, required this.platform});
  final ValueNotifier<int> progress;
  final String platform;

  static const labels = ['링크 확인', '장소 추출', '저장'];
  static const messages = [
    '공유된 링크를 확인하고 있어요',
    '링크 속 장소를 찾고 있어요',
    '링크 정보를 저장하고 있어요',
    '공유 링크를 저장했어요',
  ];

  @override
  Widget build(BuildContext context) {
    final (icon, _) = _platformThumb(platform);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: ValueListenableBuilder<int>(
              valueListenable: progress,
              builder: (context, count, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TNTag(_platformLabel(platform), icon: icon),
                  const SizedBox(height: 12),
                  Semantics(
                      liveRegion: true,
                      child: Text(messages[count], style: TN.headlineSm)),
                  const SizedBox(height: 12),
                  TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                          begin: 0,
                          end: count >= labels.length
                              ? 1
                              : (count + .5) / labels.length),
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      builder: (_, value, __) => LinearProgressIndicator(
                          value: value,
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(2),
                          color: TN.primary,
                          backgroundColor: const Color(0xFFE8E8E9),
                          semanticsLabel: '공유 링크 저장 진행 상황',
                          semanticsValue: '$count/3단계 완료')),
                  const SizedBox(height: 8),
                  for (var i = 0; i < labels.length; i++)
                    SizedBox(
                      height: 40,
                      child: Row(children: [
                        if (i < count)
                          const Icon(Icons.check_circle_rounded,
                              size: 22, color: TN.primary)
                        else if (i == count)
                          const SizedBox(
                              width: 22,
                              height: 22,
                              child: Padding(
                                padding: EdgeInsets.all(2),
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.4, color: TN.primary),
                              ))
                        else
                          const Icon(Icons.radio_button_unchecked_rounded,
                              size: 22, color: TN.outlineVariant),
                        const SizedBox(width: 12),
                        Text(labels[i],
                            style: i == count
                                ? TN.labelLg
                                : TN.bodyMd.copyWith(
                                    color: i < count
                                        ? TN.onSurface
                                        : TN.onSurfaceVariant)),
                        if (i == count) ...[
                          const Spacer(),
                          const Text('진행 중', style: TN.bodySm),
                        ],
                      ]),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
