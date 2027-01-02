import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, SupabaseClient;

import '../../models/community/community_post_model.dart';
import '../../services/community/blocked_word.dart';
import '../../services/community/community_service.dart';
import '../../services/places/place_reference.dart';

class CommunityBoardViewModel extends ChangeNotifier {
  CommunityBoardViewModel({SupabaseClient? client, CommunityService? service})
      : _service = service ?? CommunityService(client: client);

  final CommunityService _service;
  final List<CommunityPost> _posts = [];
  final List<CommunityMarker> _myMarkers = [];

  List<CommunityPost> get posts => List.unmodifiable(_posts);
  List<CommunityMarker> get myMarkers => List.unmodifiable(_myMarkers);
  bool _disposed = false;
  final Map<String, int> likeCounts = {};
  final Map<String, int> commentCounts = {};
  final Set<String> likedPosts = {};
  final Set<String> pendingLikes = {};

  /// 저장 중인 좋아요의 목표 상태입니다.
  final Map<String, bool> _likeTargets = {};

  /// 저장이 끝난 좋아요와, 끝난 시점의 피드 요청 번호입니다.
  /// 그 요청이 아직 진행 중이었다면 저장 전의 값을 받아 올 수 있어요.
  final Map<String, ({bool liked, int request})> _savedLikes = {};

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// 하트와 숫자를 먼저 바꾸고 저장합니다. 실패하면 원래대로 되돌려요.
  /// 피드를 다시 불러오지 않아, 읽던 위치와 더 불러온 게시물이 그대로 남습니다.
  Future<String?> toggleLike(String postId) async {
    final userId = _service.currentUserId;
    if (userId == null) return '로그인하면 좋아요를 누를 수 있어요.';
    if (!pendingLikes.add(postId)) return null;
    final wasLiked = likedPosts.contains(postId);
    void apply(bool liked) {
      final count = likeCounts[postId] ?? 0;
      if (liked) {
        likedPosts.add(postId);
        likeCounts[postId] = count + 1;
      } else {
        likedPosts.remove(postId);
        likeCounts[postId] = count > 0 ? count - 1 : 0;
      }
    }

    _likeTargets[postId] = !wasLiked;
    apply(!wasLiked);
    notifyListeners();
    try {
      await _service.setLiked(postId, userId, liked: !wasLiked);
      _savedLikes[postId] = (liked: !wasLiked, request: _postsRequest);
      return null;
    } catch (e) {
      debugPrint('좋아요 저장 실패: $e');
      apply(wasLiked);
      return '좋아요를 반영하지 못했어요. 다시 시도해 주세요.';
    } finally {
      pendingLikes.remove(postId);
      _likeTargets.remove(postId);
      notifyListeners();
    }
  }

  /// 피드를 처음부터 불러오는 중입니다. 이때만 화면에 스켈레톤을 보여 줘요.
  bool isLoading = false;

  /// '이전 이야기 더 보기'로 다음 페이지를 불러오는 중입니다.
  bool isLoadingMore = false;
  bool isLoadingMarkers = false;

  /// 피드를 불러오지 못했을 때의 안내입니다. 피드 자리에 오류 화면을 보여 줘요.
  String? errorMessage;

  /// 글 등록이 실패했을 때의 안내입니다. 피드는 그대로 두고 스낵바로만 알려요.
  String? actionError;

  /// 공유할 내 장소를 불러오지 못했을 때의 안내입니다.
  String? markersError;

  String sort = 'recent', topic = '전체';
  double? latitude, longitude;
  String? _feedSnapshot;
  int _feedAfter = 0;
  int _postsRequest = 0;
  Future<void> filterPosts(
      {String? order, String? category, double? lat, double? lng}) {
    sort = order ?? sort;
    topic = category ?? topic;
    if (lat != null) latitude = lat;
    if (lng != null) longitude = lng;
    return loadPosts();
  }

  Map<String, dynamic>? _postCursor;
  bool hasMorePosts = true;
  Future<void> loadMorePosts() => loadPosts(append: true);

  Future<void> loadPosts({bool append = false}) async {
    if (append && (isLoading || isLoadingMore || !hasMorePosts)) return;
    final request = ++_postsRequest;
    if (append) {
      isLoadingMore = true;
    } else {
      isLoading = true;
      errorMessage = null;
    }
    notifyListeners();

    try {
      final usesSnapshot = sort != 'recent' || topic != '전체';
      Map<String, dynamic>? feedPage;
      final List<Map<String, dynamic>> response;
      if (usesSnapshot) {
        feedPage = await _service.fetchFeedPage(
            sort: sort,
            topic: topic,
            latitude: latitude,
            longitude: longitude,
            snapshot: append ? _feedSnapshot : null,
            after: append ? _feedAfter : 0);
        response = List<Map<String, dynamic>>.from(feedPage['items']);
      } else {
        response =
            await _service.fetchRecentPosts(after: append ? _postCursor : null);
      }

      int count(dynamic value) => value is List && value.isNotEmpty
          ? ((value.first as Map)['count'] as num?)?.toInt() ?? 0
          : 0;
      final nextLikes = <String>{};
      final userId = _service.currentUserId;
      if (userId != null && response.isNotEmpty) {
        nextLikes.addAll(await _service.fetchLikedPostIds(
            userId, response.map((row) => row['id']).toList()));
      }
      if (_disposed || request != _postsRequest) return;
      if (!append) {
        likeCounts.clear();
        commentCounts.clear();
        likedPosts.clear();
        _posts.clear();
      }
      _feedSnapshot = feedPage?['snapshot'] as String?;
      _feedAfter = (feedPage?['next'] as num?)?.toInt() ?? 0;
      if (response.isNotEmpty) _postCursor = response.last;
      hasMorePosts = feedPage?['has_more'] as bool? ??
          response.length == CommunityService.postPageSize;
      for (final row in response) {
        likeCounts[row['id'].toString()] = count(row['travel_post_likes']);
        commentCounts[row['id'].toString()] =
            count(row['travel_post_comments']);
      }
      likedPosts.addAll(nextLikes);
      // 불러오는 사이에 누른 좋아요는 서버 응답에 없을 수 있어 다시 맞춥니다.
      for (final row in response) {
        final id = row['id'].toString();
        final saved = _savedLikes[id];
        final liked = _likeTargets[id] ??
            (saved != null && saved.request == request ? saved.liked : null);
        if (liked == null || liked == nextLikes.contains(id)) continue;
        final serverCount = likeCounts[id] ?? 0;
        if (liked) {
          likedPosts.add(id);
          likeCounts[id] = serverCount + 1;
        } else {
          likedPosts.remove(id);
          likeCounts[id] = serverCount > 0 ? serverCount - 1 : 0;
        }
      }
      final ids = _posts.map((post) => post.id).toSet();
      _posts.addAll(response
          .map(CommunityPost.fromMap)
          .where((post) => ids.add(post.id)));
    } catch (e) {
      if (_disposed || request != _postsRequest) return;
      debugPrint('❌ loadPosts 에러: $e');
      final message =
          e is PostgrestException && e.message.contains('FEED_SNAPSHOT_EXPIRED')
              ? '조회 시간이 만료됐어요. 새로고침하면 최신 게시물을 볼 수 있어요.'
              : '게시물을 불러오지 못했어요.';
      // 다음 페이지만 실패했다면 이미 보던 피드는 그대로 두고 스낵바로 알려요.
      if (append && _posts.isNotEmpty) {
        actionError = message;
      } else {
        errorMessage = message;
      }
    } finally {
      if (!_disposed && request == _postsRequest) {
        isLoading = false;
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// 스낵바로 보여 준 작업 실패 안내를 지웁니다.
  void clearActionError() => actionError = null;

  Future<void> loadMyMarkers() async {
    final userId = _service.currentUserId;
    if (userId == null) return;

    isLoadingMarkers = true;
    markersError = null;
    notifyListeners();
    try {
      final response = await _service.fetchMyMarkers(userId);
      _myMarkers
        ..clear()
        ..addAll(response.map(CommunityMarker.fromMap));
    } catch (e) {
      debugPrint('공유할 내 장소 조회 실패: $e');
      markersError = '저장한 장소를 불러오지 못했어요. 다시 시도해 주세요.';
    } finally {
      isLoadingMarkers = false;
      notifyListeners();
    }
  }

  Future<bool> createPost({
    required String title,
    required String content,
    String? destination,
  }) async {
    final userId = _service.currentUserId;
    if (userId == null) {
      actionError = '로그인하면 여행 이야기를 쓸 수 있어요.';
      notifyListeners();
      return false;
    }

    try {
      await _service.createPost({
        'author_id': userId,
        'title': title.trim(),
        'content': content.trim(),
        'destination':
            destination?.trim().isEmpty ?? true ? null : destination!.trim(),
      });
      await loadPosts();
      return true;
    } catch (e) {
      debugPrint('게시물 등록 실패: $e');
      actionError = blockedWordMessage(e) ?? '게시물을 등록하지 못했어요.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> createMarkerPost({
    required CommunityMarker marker,
    String? content,
  }) async {
    final userId = _service.currentUserId;
    if (userId == null) {
      actionError = '로그인하면 장소를 공유할 수 있어요.';
      notifyListeners();
      return false;
    }

    try {
      final message = content?.trim();
      await _service.createPost({
        'author_id': userId,
        // 화면은 place_title을 먼저 보여 주고, 이 제목은 그 값이 없을 때만 씁니다.
        'title': PlaceReference.visible(marker.storedTitle, fallback: '공유된 장소'),
        'content': message == null || message.isEmpty
            ? '${PlaceReference.visible(marker.storedTitle, fallback: '이 장소')}을(를) 추천해요.'
            : message,
        'destination': marker.storedAddress,
        'marker_id': marker.id,
        'place_title': marker.storedTitle,
        'place_address': marker.storedAddress,
        'place_category': marker.category,
        'place_lat': marker.latitude,
        'place_lng': marker.longitude,
        'place_image_path': marker.imagePath,
      });
      await loadPosts();
      return true;
    } catch (e) {
      debugPrint('장소 공유 글 등록 실패: $e');
      actionError = blockedWordMessage(e) ?? '장소를 이야기에 올리지 못했어요.';
      notifyListeners();
      return false;
    }
  }
}
