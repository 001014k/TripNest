import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../notifications/notification_service.dart';
import '../places/place_text_resolver.dart';

/// 이야기 게시판(게시물·좋아요·댓글·장소 공유)을 Supabase에서 다룹니다.
class CommunityService {
  CommunityService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  /// 한 번에 불러오는 게시물·댓글 수입니다.
  static const postPageSize = 40;
  static const commentPageSize = 30;

  String? get currentUserId => _client.auth.currentUser?.id;

  // ── 게시물 목록 ──

  static Future<List<Map<String, dynamic>>> _withPlaceText(
          Iterable<Map<String, dynamic>> posts) =>
      PlaceTextResolver.shared.fill(posts,
          titles: const ['place_title'],
          addresses: const ['place_address', 'destination']);

  /// 최신순 게시물입니다. [after]를 넘기면 그 게시물 다음부터 이어서 가져옵니다.
  Future<List<Map<String, dynamic>>> fetchRecentPosts(
      {Map<String, dynamic>? after}) async {
    var query = _client.from('travel_posts').select('''
          id, 
          title, 
          content, 
          destination, 
          author_id, 
          created_at, 
          marker_id, 
          place_title, 
          place_address, 
          place_category, 
          place_lat, 
          place_lng, 
          place_image_path,
          profiles!travel_posts_author_id_fkey(nickname),
          travel_post_likes(count),
          travel_post_comments(count)
          ''');
    if (after != null) {
      final date = after['created_at'];
      query = query.or(
          'created_at.lt.$date,and(created_at.eq.$date,id.lt.${after['id']})');
    }
    return _withPlaceText(await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(postPageSize));
  }

  /// 인기순·주제·거리 정렬은 서버의 스냅샷 피드로 가져옵니다.
  /// 결과에는 items, snapshot, next, has_more가 들어 있어요.
  Future<Map<String, dynamic>> fetchFeedPage({
    required String sort,
    required String topic,
    double? latitude,
    double? longitude,
    String? snapshot,
    int after = 0,
  }) async {
    final page = Map<String, dynamic>.from(
        await _client.rpc('community_feed_page', params: {
      'p_sort': sort,
      'p_topic': topic,
      'p_lat': latitude,
      'p_lng': longitude,
      'p_snapshot': snapshot,
      'p_after': after,
    }));
    return {
      ...page,
      'items': await _withPlaceText((page['items'] as List? ?? [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from))
    };
  }

  /// [postIds] 가운데 내가 좋아요한 게시물 ID입니다.
  Future<Set<String>> fetchLikedPostIds(
      String userId, List<Object?> postIds) async {
    final rows = await _client
        .from('travel_post_likes')
        .select('post_id')
        .eq('user_id', userId)
        .inFilter('post_id', postIds);
    return rows.map((row) => row['post_id'].toString()).toSet();
  }

  Future<void> setLiked(String postId, String userId,
      {required bool liked}) async {
    if (liked) {
      await _client
          .from('travel_post_likes')
          .insert({'post_id': postId, 'user_id': userId});
    } else {
      await _client
          .from('travel_post_likes')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', userId);
    }
  }

  // ── 글쓰기 ──

  /// 내 장소를 한 번에 요청하는 수입니다.
  static const myMarkerPageSize = 500;

  /// 이야기에 공유할 수 있는 내 저장 장소 전체를 최근 순으로 나눠 가져옵니다.
  /// 선택 화면이 받은 목록 안에서 검색하므로 오래된 장소까지 모두 필요해요.
  Future<List<Map<String, dynamic>>> fetchMyMarkers(String userId) async {
    final rows = <String, Map<String, dynamic>>{};
    for (var offset = 0;; offset += myMarkerPageSize) {
      final page = await _client
          .from('user_markers')
          .select('id, title, address, keyword, lat, lng, marker_image_path')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, offset + myMarkerPageSize - 1);
      // 불러오는 중에 새 장소가 저장되면 페이지가 밀려 겹칠 수 있어요.
      for (final row in page) {
        rows[row['id'].toString()] = row;
      }
      if (page.length < myMarkerPageSize) {
        return PlaceTextResolver.shared.fill(rows.values);
      }
    }
  }

  Future<void> createPost(Map<String, dynamic> row) =>
      _client.from('travel_posts').insert(row);

  // ── 게시물 상세 ──

  /// 게시물 장소를 내 지도에 저장합니다. 이미 저장했으면 true를 돌려줍니다.
  Future<bool> savePlace(String postId) async {
    final result = await _client
        .rpc('save_community_place', params: {'p_post_id': postId});
    return result['already_saved'] == true;
  }

  /// 내가 쓴 게시물만 지웁니다. 지운 게시물이 없으면 false입니다.
  Future<bool> deleteOwnPost(String postId, String authorId) async {
    final deleted = await _client
        .from('travel_posts')
        .delete()
        .eq('id', postId)
        .eq('author_id', authorId)
        .select('id');
    return deleted.isNotEmpty;
  }

  // ── 신고와 차단 ──

  /// [type]은 'post' 또는 'comment'입니다. 신고한 글은 서버가 나에게 숨깁니다.
  Future<void> report(
      {required String type,
      required String id,
      required String reason,
      required String detail}) async {
    final result = await _client.rpc('report_content', params: {
      'p_type': type,
      'p_id': id,
      'p_reason': reason,
      'p_detail': detail
    });
    // 신고는 이미 저장됐으므로 운영자 알림을 기다리거나 실패로 보지 않습니다.
    unawaited(NotificationService(supabase: _client).sendCreated(result));
  }

  Future<void> blockUser(String userId) =>
      _client.rpc('block_user', params: {'p_user': userId});

  Future<void> unblockUser(String userId) =>
      _client.from('user_blocks').delete().eq('blocked_id', userId);

  Future<List<({String id, String nickname})>> fetchBlockedUsers() async {
    final rows = await _client
        .from('user_blocks')
        .select('blocked_id, profiles!user_blocks_blocked_id_fkey(nickname)')
        .order('created_at', ascending: false);
    return [
      for (final row in rows)
        (
          id: row['blocked_id'] as String,
          nickname: (row['profiles'] as Map?)?['nickname'] as String? ?? '여행자'
        ),
    ];
  }

  /// 댓글 한 페이지입니다. [after]를 넘기면 정렬 방향에 맞춰 이어서 가져옵니다.
  Future<List<Map<String, dynamic>>> fetchComments(String postId,
      {required bool newestFirst, Map<String, dynamic>? after}) async {
    var query = _client
        .from('travel_post_comments')
        .select('id, content, author_id, created_at, profiles(nickname)')
        .eq('post_id', postId);
    if (after != null) {
      final op = newestFirst ? 'lt' : 'gt';
      query = query.or(
          'created_at.$op.${after['created_at']},and(created_at.eq.${after['created_at']},id.$op.${after['id']})');
    }
    return await query
        .order('created_at', ascending: !newestFirst)
        .order('id', ascending: !newestFirst)
        .limit(commentPageSize);
  }

  /// 좋아요 수, 댓글 수, 내가 좋아요했는지입니다.
  Future<Map<String, dynamic>> fetchPostStats(String postId) async =>
      Map<String, dynamic>.from(await _client
          .rpc('community_post_stats', params: {'p_post_id': postId}));

  /// 같은 ID로 다시 보내도 댓글이 두 번 생기지 않습니다.
  Future<void> addComment(
          {required String id,
          required String postId,
          required String authorId,
          required String content}) =>
      _client.from('travel_post_comments').upsert({
        'id': id,
        'post_id': postId,
        'author_id': authorId,
        'content': content,
      }, onConflict: 'id', ignoreDuplicates: true);
}
