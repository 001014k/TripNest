import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;
import '../../services/infrastructure/user_changes_service.dart';
import '../../models/markers/marker_model.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart'; // SharedLinkModel 임포트
import '../../services/markers/marker_service.dart';
import '../../services/shared_links/link_preview_service.dart';
import '../../services/shared_links/shared_link_service.dart';

class HomeDashboardViewModel extends ChangeNotifier {
  HomeDashboardViewModel(
      {Future<List<Map<String, dynamic>>> Function()? markerLoader,
      String? Function()? owner})
      : _markerLoader =
            markerLoader ?? (() => MarkerService().getRecentMarkers(limit: 5)),
        _owner = owner ?? (() => UserChangesService().currentUserId);
  final Future<List<Map<String, dynamic>>> Function() _markerLoader;
  final String? Function() _owner;
  int _markerRevision = 0, _linkRevision = 0;
  String? recentMarkersError, sharedLinksError;
  bool _disposed = false;
  bool loadingRecentMarkers = true;
  bool loadingSharedLinks = true;
  final Map<String, LinkPreviewData?> _previewCache = {};
  final Map<String, Future<LinkPreviewData?>> _previewRequests = {};

  // 데스크톱 네이버 외부 페이지와 모바일 본문이 오래된 외부 페이지 메타데이터를 공유하지 않도록 합니다.
  String _previewKey(String url) {
    final uri = Uri.tryParse(url);
    return uri?.host.toLowerCase() == 'blog.naver.com'
        ? uri!.replace(host: 'm.blog.naver.com').toString()
        : url;
  }

  bool hasPreview(String url) => _previewCache.containsKey(_previewKey(url));
  LinkPreviewData? previewFor(String url) => _previewCache[_previewKey(url)];

  Future<LinkPreviewData?> loadPreview(String url) {
    url = _previewKey(url);
    if (_previewCache.containsKey(url)) {
      return Future.value(_previewCache[url]);
    }
    return _previewRequests.putIfAbsent(url, () async {
      try {
        final preview = await const LinkPreviewService().load(url);
        _previewCache[url] = preview;
        if (!_disposed) notifyListeners();
        return preview;
      } catch (_) {
        _previewCache[url] = null;
        if (!_disposed) notifyListeners();
        return null;
      } finally {
        _previewRequests.remove(url);
      }
    });
  }

  final List<MarkerModel> _recentMarkers = [];
  final List<SharedLinkModel> _sharedLinks = [];

  List<MarkerModel> get recentMarkers => _recentMarkers;
  List<SharedLinkModel> get sharedLinks => _sharedLinks;
  RealtimeChannel? _realtimeChannel;
  String? _realtimeUserId;

  void subscribeToChanges() {
    final changes = UserChangesService();
    final userId = changes.currentUserId;
    if (userId == null || _realtimeUserId == userId) return;

    _realtimeChannel?.unsubscribe();
    _realtimeUserId = userId;
    // 내 공유 링크나 저장 장소가 바뀌면 홈 섹션을 다시 불러옵니다.
    _realtimeChannel = changes.watch('home-dashboard-$userId', userId, {
      'shared_links': loadSharedLinks,
      'user_markers': loadRecentMarkers,
    });
  }

  Future<void>? _recentRequest;
  String? _recentRequestOwner, _recentLoadedOwner;
  bool _hasRecentData = false;

  /// 시작 화면과 홈이 같은 조회를 공유합니다. 실패한 결과는 재사용하지 않습니다.
  Future<void> ensureRecentMarkers() async {
    final owner = _owner();
    if (_disposed) return;
    if (_recentRequest != null && _recentRequestOwner == owner) {
      await _recentRequest;
    } else if (!_hasRecentData || _recentLoadedOwner != owner) {
      await loadRecentMarkers();
    }
  }

  Future<void> loadRecentMarkers() {
    _recentRequestOwner = _owner();
    late final Future<void> request;
    request = _fetchRecentMarkers().whenComplete(() {
      if (identical(_recentRequest, request)) _recentRequest = null;
    });
    _recentRequest = request;
    return request;
  }

  Future<void> _fetchRecentMarkers() async {
    if (_disposed) return;
    final revision = ++_markerRevision;
    final owner = _owner();
    loadingRecentMarkers = true;
    notifyListeners();
    try {
      final raw = await _markerLoader().timeout(const Duration(seconds: 8));
      if (_disposed || revision != _markerRevision || owner != _owner()) return;
      _recentMarkers
        ..clear()
        ..addAll(raw.map(MarkerModel.fromMap));
      recentMarkersError = null;
      _hasRecentData = true;
      _recentLoadedOwner = owner;
    } catch (_) {
      if (!_disposed && revision == _markerRevision && owner == _owner()) {
        recentMarkersError = '저장한 장소를 불러오지 못했어요.';
      }
    } finally {
      if (!_disposed && revision == _markerRevision && owner == _owner()) {
        loadingRecentMarkers = false;
        notifyListeners();
      }
    }
  }

  // 공유 링크 불러오는 함수 추가
  Future<void> loadSharedLinks() async {
    if (_disposed) return;
    final revision = ++_linkRevision;
    final owner = _owner();
    try {
      final rawLinks = await SharedLinkService().loadSharedLinks();
      if (_disposed || revision != _linkRevision || owner != _owner()) return;
      sharedLinksError = null;
      _sharedLinks.clear();
      _sharedLinks.addAll(rawLinks);
    } catch (error) {
      if (!_disposed && revision == _linkRevision && owner == _owner()) {
        sharedLinksError = '공유 링크를 불러오지 못했어요.';
      }
    } finally {
      if (!_disposed && revision == _linkRevision && owner == _owner()) {
        loadingSharedLinks = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }
}
