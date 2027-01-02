import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../models/community/community_post_model.dart';
import '../../services/community/blocked_word.dart';
import '../../services/community/community_service.dart';

class CommunityPostDetailViewModel extends ChangeNotifier {
  CommunityPostDetailViewModel(
      {required this.postId, SupabaseClient? client, CommunityService? service})
      : _service = service ?? CommunityService(client: client);

  final String postId;
  final CommunityService _service;
  final List<CommunityComment> _comments = [];

  List<CommunityComment> get comments => List.unmodifiable(_comments);
  bool isLoading = false;
  bool isLiking = false;
  bool isLoadingMore = false;
  bool hasMoreComments = true;
  bool newestFirst = true;
  int commentCount = 0;
  int _revision = 0;
  Map<String, dynamic>? _cursor;
  Future<void> changeCommentOrder(bool newest) async {
    newestFirst = newest;
    await load();
  }

  bool isSubmittingComment = false;
  bool isLiked = false;
  int likeCount = 0;
  String? errorMessage;

  bool isSavingPlace = false;
  bool isPlaceSaved = false;

  Future<String> savePlace() async {
    if (isSavingPlace) return '';
    if (_service.currentUserId == null) return '로그인하면 장소를 저장할 수 있어요.';
    isSavingPlace = true;
    notifyListeners();
    try {
      final alreadySaved = await _service.savePlace(postId);
      isPlaceSaved = true;
      return alreadySaved ? '이미 내 지도에 저장한 장소예요.' : '내 지도에 장소를 저장했어요.';
    } catch (_) {
      return '장소를 저장하지 못했어요. 다시 시도해 주세요.';
    } finally {
      isSavingPlace = false;
      notifyListeners();
    }
  }

  bool isDeleting = false;
  bool _disposed = false;

  bool canDelete(String authorId) => _service.currentUserId == authorId;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    super.dispose();
  }

  Future<bool> deletePost(String authorId) async {
    if (isDeleting || !canDelete(authorId)) return false;
    isDeleting = true;
    errorMessage = null;
    notifyListeners();
    try {
      final deleted =
          await _service.deleteOwnPost(postId, _service.currentUserId!);
      if (!deleted) throw StateError('게시글이 삭제되지 않았어요.');
      return true;
    } catch (_) {
      errorMessage = '게시글을 삭제하지 못했어요. 다시 시도해 주세요.';
      return false;
    } finally {
      isDeleting = false;
      notifyListeners();
    }
  }

  /// 신고·차단을 보내는 중입니다.
  bool isModerating = false;

  /// 내가 쓴 글이 아니고 로그인한 상태일 때만 신고·차단할 수 있습니다.
  bool canReport(String authorId) =>
      _service.currentUserId != null && _service.currentUserId != authorId;

  /// 신고합니다. [commentId]가 없으면 이 게시물이 대상입니다.
  Future<bool> report(
          {String? commentId,
          required String reason,
          required String detail}) =>
      _moderate(() => _service.report(
          type: commentId == null ? 'post' : 'comment',
          id: commentId ?? postId,
          reason: reason,
          detail: detail));

  Future<bool> blockUser(String userId) =>
      _moderate(() => _service.blockUser(userId));

  Future<bool> _moderate(Future<void> Function() send) async {
    if (isModerating) return false;
    isModerating = true;
    notifyListeners();
    try {
      await send();
      return true;
    } catch (error) {
      debugPrint('신고·차단 실패: ${error.runtimeType}');
      return false;
    } finally {
      isModerating = false;
      notifyListeners();
    }
  }

  Future<void> load() => _loadComments(false);
  Future<void> loadMoreComments() => _loadComments(true);
  Future<void> _loadComments(bool append) async {
    if (append && (isLoading || isLoadingMore || !hasMoreComments)) return;
    final revision = ++_revision;
    if (append) {
      isLoadingMore = true;
    } else {
      isLoading = true;
    }
    errorMessage = null;
    notifyListeners();
    try {
      final rows = await _service.fetchComments(postId,
          newestFirst: newestFirst, after: append ? _cursor : null);
      final stats = append ? null : await _service.fetchPostStats(postId);
      if (_disposed || revision != _revision) return;
      if (!append) {
        _comments.clear();
        likeCount = (stats!['likes'] as num).toInt();
        commentCount = (stats['comments'] as num).toInt();
        if (!isLiking) isLiked = stats['liked'] == true;
      }
      final ids = _comments.map((c) => c.id).toSet();
      _comments.addAll(
          rows.map(CommunityComment.fromMap).where((c) => ids.add(c.id)));
      _cursor = rows.isEmpty ? null : rows.last;
      hasMoreComments = rows.length == CommunityService.commentPageSize;
    } catch (_) {
      if (!_disposed && revision == _revision) {
        errorMessage = '댓글을 불러오지 못했어요. 다시 시도해 주세요.';
      }
    } finally {
      if (!_disposed && revision == _revision) {
        isLoading = false;
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> toggleLike() async {
    if (isLiking || isLoading || _disposed) return;
    final userId = _service.currentUserId;
    if (userId == null) {
      errorMessage = '로그인하면 좋아요를 누를 수 있어요.';
      notifyListeners();
      return;
    }

    isLiking = true;
    errorMessage = null;
    String? failure;
    final wasLiked = isLiked;
    isLiked = !wasLiked;
    likeCount += wasLiked ? -1 : 1;
    notifyListeners();

    try {
      await _service.setLiked(postId, userId, liked: !wasLiked);
    } catch (_) {
      isLiked = wasLiked;
      likeCount += wasLiked ? 1 : -1;
      failure = '좋아요를 반영하지 못했어요. 다시 시도해 주세요.';
    } finally {
      isLiking = false;
      // 좋아요는 숫자만 맞추면 돼요. 댓글까지 다시 받으면 읽던 위치가 사라집니다.
      if (!_disposed) await _refreshStats();
      if (failure != null) errorMessage = failure;
      notifyListeners();
    }
  }

  /// 좋아요 수, 댓글 수, 내가 좋아요했는지만 다시 받습니다. 실패하면 지금 값을 그대로 둡니다.
  Future<void> _refreshStats() async {
    try {
      final stats = await _service.fetchPostStats(postId);
      if (_disposed) return;
      likeCount = (stats['likes'] as num).toInt();
      commentCount = (stats['comments'] as num).toInt();
      if (!isLiking) isLiked = stats['liked'] == true;
    } catch (e) {
      debugPrint('게시물 통계 갱신 실패: $e');
    }
  }

  /// 댓글을 단 뒤, 이미 불러온 댓글은 두고 새 댓글만 목록에 더합니다.
  /// 최신순이면 맨 위에, 오래된순이면 끝까지 불러온 경우에만 맨 아래에 붙여요.
  Future<void> _showNewComments() async {
    final revision = _revision;
    try {
      final rows = newestFirst
          ? await _service.fetchComments(postId, newestFirst: true)
          : hasMoreComments
              ? const <Map<String, dynamic>>[]
              : await _service.fetchComments(postId,
                  newestFirst: false, after: _cursor);
      await _refreshStats();
      if (_disposed || revision != _revision) return;
      final ids = _comments.map((c) => c.id).toSet();
      final fresh = rows
          .map(CommunityComment.fromMap)
          .where((c) => ids.add(c.id))
          .toList();
      if (newestFirst) {
        _comments.insertAll(0, fresh);
      } else {
        _comments.addAll(fresh);
        if (rows.isNotEmpty) _cursor = rows.last;
      }
    } catch (e) {
      debugPrint('새 댓글 반영 실패: $e');
    }
  }

  final Map<String, String> _pendingComments = {};
  Future<bool> addComment(String content) async {
    final userId = _service.currentUserId;
    if (isSubmittingComment || _disposed) return false;
    final trimmed = content.trim();
    if (userId == null || trimmed.isEmpty) return false;

    final operationKey = '$userId:$trimmed';
    final commentId =
        _pendingComments.putIfAbsent(operationKey, () => const Uuid().v4());
    isSubmittingComment = true;
    notifyListeners();
    try {
      await _service.addComment(
          id: commentId, postId: postId, authorId: userId, content: trimmed);
      _pendingComments.remove(operationKey);
      await _showNewComments();
      return true;
    } catch (error) {
      errorMessage = blockedWordMessage(error) ?? '댓글을 등록하지 못했어요.';
      return false;
    } finally {
      isSubmittingComment = false;
      notifyListeners();
    }
  }
}
