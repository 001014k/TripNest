import '../../services/community/community_service.dart';
import '../../services/community/story_saved_places.dart';
import '../../widgets/community/story_marker_flow.dart';
import '../../widgets/community/story_place_preview.dart';
import '../../widgets/community/post_delete_dialog.dart';
import '../../widgets/community/report_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../design/tripnest_tokens.dart';
import '../../widgets/common/tn_parts.dart';
import '../../models/community/community_post_model.dart';
import '../../viewmodels/community/community_post_detail_viewmodel.dart';
import '../../widgets/community/community_post_gallery.dart';
import '../../widgets/community/story_actions.dart';
import 'package:fluttertrip/widgets/common/app_snack.dart';

class CommunityPostDetailView extends StatelessWidget {
  const CommunityPostDetailView({required this.post, this.service, super.key});

  final CommunityPost post;

  /// 테스트에서 서버 대신 넣는 서비스입니다.
  final CommunityService? service;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CommunityPostDetailViewModel(postId: post.id, service: service)
            ..load(),
      child: _CommunityPostDetailBody(post: post),
    );
  }
}

class _CommunityPostDetailBody extends StatefulWidget {
  const _CommunityPostDetailBody({required this.post});

  final CommunityPost post;

  @override
  State<_CommunityPostDetailBody> createState() =>
      _CommunityPostDetailBodyState();
}

class _CommunityPostDetailBodyState extends State<_CommunityPostDetailBody> {
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  final _composerKey = GlobalKey();

  bool _savingMarker = false;
  bool _markerSaved = false;
  @override
  void initState() {
    super.initState();
    StorySavedPlaces.revision.addListener(_savedPlacesChanged);
    StorySavedPlaces.refresh();
  }

  void _savedPlacesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _save(CommunityPostDetailViewModel vm) async {
    if (_savingMarker || _markerSaved || vm.isPlaceSaved) return;
    setState(() => _savingMarker = true);
    try {
      final saved = await createMarkerFromStory(context, widget.post);
      if (saved) HapticFeedback.lightImpact();
      if (mounted) setState(() => _markerSaved = saved);
    } finally {
      if (mounted) setState(() => _savingMarker = false);
    }
  }

  @override
  void dispose() {
    StorySavedPlaces.revision.removeListener(_savedPlacesChanged);
    _commentFocus.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _deletePost(CommunityPostDetailViewModel viewModel) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const PostDeleteDialog(),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await viewModel.deletePost(widget.post.authorId);
    if (!mounted) return;
    if (deleted) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          appSnackBar(viewModel.errorMessage ?? '내가 쓴 글만 삭제할 수 있어요.'));
    }
  }

  void _say(String message, {bool success = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(appSnackBar(message,
          kind: success ? AppSnackKind.success : AppSnackKind.info));

  /// 글을 신고하거나 작성자를 차단하면 이 글을 더 볼 수 없어 목록으로 돌아갑니다.
  /// 댓글이면 댓글만 다시 불러옵니다.
  void _afterModeration(CommunityPostDetailViewModel viewModel,
      {required bool leave}) {
    if (leave) {
      Navigator.pop(context, true);
    } else {
      viewModel.load();
    }
  }

  Future<void> _report(CommunityPostDetailViewModel viewModel,
      {CommunityComment? comment}) async {
    final authorId = comment?.authorId ?? widget.post.authorId;
    final input = await showReportSheet(context,
        target: comment == null ? '글' : '댓글',
        nickname: comment?.authorNickname ?? widget.post.authorNickname);
    if (input == null || !mounted) return;
    final reported = await viewModel.report(
        commentId: comment?.id, reason: input.reason.name, detail: input.detail);
    if (!mounted) return;
    if (!reported) return _say('신고를 보내지 못했어요. 다시 시도해 주세요.');
    final blocked = input.block && await viewModel.blockUser(authorId);
    if (!mounted) return;
    if (input.block && !blocked) {
      _say('신고는 보냈지만 차단하지 못했어요. 다시 시도해 주세요.');
    } else {
      _say(blocked ? '신고를 보내고 차단했어요.' : '신고를 보냈어요. 확인한 뒤 조치할게요.',
          success: true);
    }
    _afterModeration(viewModel,
        leave: comment == null || blocked && authorId == widget.post.authorId);
  }

  Future<void> _block(CommunityPostDetailViewModel viewModel, String authorId,
      String nickname) async {
    if (!await confirmBlockUser(context, nickname) || !mounted) return;
    final blocked = await viewModel.blockUser(authorId);
    if (!mounted) return;
    if (!blocked) return _say('차단하지 못했어요. 다시 시도해 주세요.');
    _say('$nickname님을 차단했어요. MY에서 풀 수 있어요.', success: true);
    _afterModeration(viewModel, leave: authorId == widget.post.authorId);
  }

  Future<void> _submitComment(CommunityPostDetailViewModel viewModel) async {
    final created = await viewModel.addComment(_commentController.text);
    if (!mounted) return;

    if (created) {
      _commentController.clear();
      FocusScope.of(context).unfocus();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      appSnackBar(viewModel.errorMessage ?? '댓글을 입력해 주세요'),
    );
  }

  bool _placeSaved(CommunityPostDetailViewModel vm) =>
      _markerSaved || StorySavedPlaces.contains(widget.post) || vm.isPlaceSaved;

  Future<void> _toggleLike(CommunityPostDetailViewModel viewModel) async {
    // 누른 순간 바로 손끝으로 알려 줍니다.
    HapticFeedback.lightImpact();
    await viewModel.toggleLike();
    if (mounted && viewModel.errorMessage != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnackBar(viewModel.errorMessage!));
    }
  }

  Future<void> _openPostMenu(CommunityPostDetailViewModel viewModel) async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    final top = MediaQuery.paddingOf(context).top + 48;
    final width = box?.size.width ?? overlay.size.width;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(width - 12, top, 12, 0),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: tnMenuTheme.shape,
      items: [
        if (viewModel.canDelete(widget.post.authorId))
          tnMenuItem('delete', Icons.delete_outline_rounded, '게시글 삭제',
              destructive: true)
        else ...[
          tnMenuItem('report', Icons.flag_outlined, '글 신고하기'),
          tnMenuItem('block', Icons.block_rounded, '작성자 차단하기',
              destructive: true),
        ],
      ],
    );
    if (!mounted) return;
    if (choice == 'delete') await _deletePost(viewModel);
    if (choice == 'report') await _report(viewModel);
    if (choice == 'block') {
      await _block(
          viewModel, widget.post.authorId, widget.post.authorNickname);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<CommunityPostDetailViewModel>();
    final post = widget.post;
    final saved = _placeSaved(viewModel);
    final saving = _savingMarker || viewModel.isSavingPlace;

    return Scaffold(
      backgroundColor: TN.canvas,
      bottomNavigationBar: _CommentComposer(
          key: _composerKey,
          controller: _commentController,
          focusNode: _commentFocus,
          isSubmitting: viewModel.isSubmittingComment,
          onSubmit: () => _submitComment(viewModel)),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: TN.primary,
          onRefresh: viewModel.load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: 56,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    IconButton(
                        tooltip: '뒤로 가기',
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            size: 20)),
                    const Spacer(),
                    if (viewModel.canDelete(post.authorId) ||
                        viewModel.canReport(post.authorId))
                      IconButton(
                          tooltip: '게시글 관리',
                          onPressed: viewModel.isDeleting ||
                                  viewModel.isModerating
                              ? null
                              : () => _openPostMenu(viewModel),
                          icon: const Icon(Icons.more_horiz_rounded)),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Row(children: [
                  TNAvatar(name: post.authorNickname),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(post.authorNickname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TN.labelLg),
                        Text(DateFormat('M월 d일').format(post.createdAt.toLocal()),
                            style: TN.bodySm),
                      ])),
                  const SizedBox(width: 8),
                  TNTag(post.isMarkerShare ? '장소 공유' : '여행 이야기',
                      primary: true),
                ]),
              ),
              if (post.isMarkerShare)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(TN.radiusLg),
                    child: SizedBox(
                        height: 300,
                        width: double.infinity,
                        child: CommunityPostGallery(
                            key: ValueKey(post.id), post: post)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (post.sourceCaption != null) ...[
                        Text('출처 · ${post.sourceCaption}', style: TN.bodySm),
                        const SizedBox(height: 4),
                      ],
                      Semantics(
                          header: true,
                          child: Text(post.displayTitle, style: TN.headlineMd)),
                      if (!post.isMarkerShare &&
                          (post.destination ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(children: [
                          const Icon(Icons.location_on_outlined,
                              size: 16, color: TN.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Expanded(
                              child: Text(post.destination!,
                                  style: TN.bodySm)),
                        ]),
                      ],
                      if (post.content.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(post.content, style: TN.bodyLg),
                      ],
                      const SizedBox(height: 12),
                      StoryTags(post: post, showIcons: true),
                      if (post.isMarkerShare) ...[
                        const SizedBox(height: 16),
                        StoryPlacePreview(key: ValueKey(post.id), post: post),
                      ],
                    ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _PillAction(
                    icon: viewModel.isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    iconColor: viewModel.isLiked ? TN.error : null,
                    label: '${viewModel.likeCount}',
                    semanticLabel: viewModel.isLiked
                        ? '좋아요 취소, ${viewModel.likeCount}개'
                        : '좋아요, ${viewModel.likeCount}개',
                    onPressed: viewModel.isLiking || viewModel.isLoading
                        ? null
                        : () => _toggleLike(viewModel),
                  ),
                  if (post.isMarkerShare) ...[
                    _PillAction(
                      tonal: true,
                      icon: saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      label: saving
                          ? '저장 중'
                          : saved
                              ? '저장됨'
                              : '저장하기',
                      onPressed:
                          saving || saved ? null : () => _save(viewModel),
                    ),
                  ],
                  _PillAction(
                    icon: Icons.ios_share_rounded,
                    label: '공유하기',
                    onPressed: () => shareStory(context, post),
                  ),
                ]),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Divider(height: 1, thickness: 1, color: Color(0xFFE8E8E9)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
                child: Row(children: [
                  Expanded(
                      child: Semantics(
                          header: true,
                          child: Text('댓글 ${viewModel.commentCount}',
                              style: TN.headlineSm))),
                  PopupMenuButton<bool>(
                    tooltip: '댓글 정렬',
                    color: Colors.white,
                    surfaceTintColor: Colors.transparent,
                    shape: tnMenuTheme.shape,
                    position: PopupMenuPosition.under,
                    onSelected: viewModel.changeCommentOrder,
                    itemBuilder: (_) => [
                      for (final newest in [true, false])
                        PopupMenuItem(
                          value: newest,
                          height: 48,
                          child: SizedBox(
                            width: 120,
                            child: Row(children: [
                              Text(newest ? '최신순' : '등록순',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: viewModel.newestFirst == newest
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: TN.onSurface)),
                              const Spacer(),
                              if (viewModel.newestFirst == newest)
                                const Icon(Icons.check_rounded,
                                    size: 20, color: TN.primary),
                            ]),
                          ),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 12),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(viewModel.newestFirst ? '최신순' : '등록순',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: TN.onSurfaceVariant)),
                        const Icon(Icons.expand_more_rounded,
                            size: 18, color: TN.onSurfaceVariant),
                      ]),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (viewModel.isLoading)
                        const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                                child: CircularProgressIndicator(
                                    color: TN.primary)))
                      else if (viewModel.comments.isEmpty)
                        const _EmptyComments()
                      else
                        ...viewModel.comments.map((comment) => _CommentCard(
                            comment: comment,
                            isAuthor: comment.authorId == post.authorId,
                            onReport: viewModel.canReport(comment.authorId)
                                ? () => _report(viewModel, comment: comment)
                                : null,
                            onBlock: () => _block(viewModel, comment.authorId,
                                comment.authorNickname))),
                      if (viewModel.errorMessage != null)
                        TextButton(
                            style:
                                TextButton.styleFrom(foregroundColor: TN.error),
                            onPressed: viewModel.load,
                            child: Text(viewModel.errorMessage!)),
                      if (viewModel.hasMoreComments && !viewModel.isLoading)
                        TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor: TN.onSurfaceVariant,
                              minimumSize: const Size.fromHeight(44),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600)),
                          onPressed: viewModel.isLoadingMore
                              ? null
                              : viewModel.loadMoreComments,
                          child: Text(
                              viewModel.isLoadingMore ? '불러오는 중…' : '댓글 더 보기'),
                        ),
                    ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 좋아요·저장·공유처럼 본문 아래 놓는 높이 40 알약 버튼.
class _PillAction extends StatelessWidget {
  const _PillAction(
      {required this.icon,
      required this.label,
      required this.onPressed,
      this.iconColor,
      this.semanticLabel,
      this.tonal = false});
  final IconData icon;
  final String label;
  final String? semanticLabel;
  final VoidCallback? onPressed;
  final Color? iconColor;
  final bool tonal;
  @override
  Widget build(BuildContext context) {
    final fg = tonal ? TN.primary : TN.onSurface;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Material(
        color: tonal ? TN.surfaceContainerLow : Colors.white,
        shape: StadiumBorder(
            side: tonal
                ? BorderSide.none
                : const BorderSide(color: TN.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onPressed,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: iconColor ?? fg),
                const SizedBox(width: 6),
                Text(label,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard(
      {required this.comment,
      this.isAuthor = false,
      this.onReport,
      required this.onBlock});

  /// 내 댓글이면 null이며 메뉴를 보여 주지 않습니다.
  final VoidCallback? onReport;
  final VoidCallback onBlock;

  final CommunityComment comment;
  final bool isAuthor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TNAvatar(name: comment.authorNickname, size: 32),
        const SizedBox(width: 12),
        Expanded(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(comment.authorNickname, style: TN.labelLg),
                if (isAuthor)
                  Container(
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: TN.secondaryContainer,
                        borderRadius: BorderRadius.circular(999)),
                    child: const Text('작성자',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: TN.primaryContainer)),
                  ),
                Text(tnRelative(comment.createdAt), style: TN.bodySm),
              ],
            ),
            const SizedBox(height: 2),
            Text(comment.content, style: TN.bodyMd.copyWith(color: TN.onSurface)),
          ],
        )),
        if (onReport != null)
          PopupMenuButton<String>(
            tooltip: '${comment.authorNickname}님 댓글 메뉴',
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: tnMenuTheme.shape,
            icon: const Icon(Icons.more_horiz_rounded,
                size: 20, color: TN.onSurfaceVariant),
            onSelected: (choice) =>
                choice == 'report' ? onReport!() : onBlock(),
            itemBuilder: (_) => [
              tnMenuItem('report', Icons.flag_outlined, '댓글 신고하기'),
              tnMenuItem('block', Icons.block_rounded, '작성자 차단하기',
                  destructive: true),
            ],
          ),
      ]),
    );
  }
}

class _EmptyComments extends StatelessWidget {
  const _EmptyComments();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Text('첫 댓글을 남겨보세요',
            textAlign: TextAlign.center, style: TN.bodyMd),
      );
}

/// 화면 아래에 붙는 댓글 입력줄(회색 알약 + 등록 버튼).
class _CommentComposer extends StatelessWidget {
  const _CommentComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isSubmitting,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSubmitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: TN.outlineVariant))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.fromLTRB(18, 0, 6, 0),
              decoration: BoxDecoration(
                  color: TN.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(24)),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: !isSubmitting,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(fontSize: 15, color: TN.onSurface),
                    decoration: const InputDecoration(
                      hintText: '댓글을 남겨보세요',
                      hintStyle:
                          TextStyle(fontSize: 15, color: Color(0xFF6B7276)),
                      // 바깥 회색 칸이 배경이라 공통 테마의 흰 바탕과 테두리는 끕니다.
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: '댓글 등록',
                  child: FilledButton(
                    style: tnPillButton(),
                    onPressed: isSubmitting ? null : onSubmit,
                    child: isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('등록'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
