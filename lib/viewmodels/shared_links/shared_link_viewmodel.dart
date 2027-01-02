import 'dart:async';
import '../../services/shared_links/threads_place_extractor_service.dart';
import '../../services/shared_links/shared_link_platform.dart';
import '../../services/shared_links/portal_place_extractor_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel;
import '../../services/auth/consent_service.dart';
import '../../services/infrastructure/user_changes_service.dart';
import '../../models/shared_links/link_place_preview_model.dart';
import '../../models/shared_links/link_preview_data.dart';
import '../../models/shared_links/shared_link_model.dart';
import '../../services/shared_links/link_place_extractor_service.dart';
import '../../services/shared_links/link_preview_service.dart';
import '../../services/shared_links/shared_link_service.dart';
import 'shared_link_queue.dart';

export 'shared_link_queue.dart' show LinkImport, LinkImportState;

typedef PlaceExtractor = Future<List<LinkPlacePreview>> Function(String url,
    {String? sharedText});

class SharedLinkViewModel extends ChangeNotifier {
  List<String> extractUrls(String text) => RegExp(r'https?://[^\s]+')
      .allMatches(text)
      .map((match) => match.group(0)!)
      .toList();

  Future<LinkPreviewData> loadPreview(String url) =>
      const LinkPreviewService().load(url);
  SharedLinkViewModel(
      {SharedLinkService? service,
      PlaceExtractor? extractPlaces,
      String? Function()? owner,
      Future<bool> Function()? aiAgreed})
      : _service = service ?? SharedLinkService(),
        _injectedExtractor = extractPlaces,
        _owner = owner ?? (() => UserChangesService().currentUserId),
        _aiAgreed = aiAgreed;

  final SharedLinkService _service;
  final PlaceExtractor? _injectedExtractor;
  final String? Function() _owner;
  final Future<bool> Function()? _aiAgreed;
  int _loadRevision = 0;
  bool _disposed = false;
  bool _mutating = false;
  Future<void> _mutationTail = Future<void>.value();
  final Map<String, Future<void>> _pendingMutations = {};

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> _mutate(String key, Future<void> Function() action) {
    if (_disposed) return Future<void>.value();
    final pending = _pendingMutations[key];
    if (pending != null) return pending;
    final result = _mutationTail.then((_) async {
      if (_disposed) return;
      _mutating = true;
      _loadRevision++;
      isLoadingLinks = false;
      try {
        await action();
      } finally {
        _mutating = false;
        if (!_disposed) notifyListeners();
      }
    });
    _pendingMutations[key] = result;
    _mutationTail =
        result.then<void>((_) {}, onError: (Object error, StackTrace stack) {});
    unawaited(_mutationTail.then((_) => _pendingMutations.remove(key)));
    return result;
  }

  Future<void> deleteLink(String id) =>
      _mutate('delete:$id', () => _deleteLink(id));
  Future<void> deleteLinkGroup(String url) =>
      _mutate('group:$url', () => _deleteLinkGroup(url));

  final LinkPlaceExtractorService _placeExtractor =
      const LinkPlaceExtractorService();
  List<SharedLinkModel> sharedLinks = [];
  String? errorMessage;
  bool isLoadingLinks = false;
  bool hasMoreLinks = true;
  bool loadingMoreLinks = false;
  SharedLinkModel? _linkCursor;
  String search = '';
  String? platform;
  Future<void> filterLinks(String value, String? source) {
    search = value.trim();
    platform = source;
    return loadSharedLinks();
  }

  Future<void> loadMoreLinks() async {
    if (_disposed ||
        _mutating ||
        isLoadingLinks ||
        loadingMoreLinks ||
        !hasMoreLinks) {
      return;
    }
    final revision = _loadRevision;
    loadingMoreLinks = true;
    notifyListeners();
    try {
      final page = await _service.loadSharedLinksPage(
          before: _linkCursor, search: search, platform: platform);
      if (_disposed || revision != _loadRevision) return;
      if (page.isNotEmpty) _linkCursor = page.last;
      hasMoreLinks = page.length == 40;
      final ids = sharedLinks.map((link) => link.id).toSet();
      sharedLinks.addAll(page.where((link) => ids.add(link.id)));
      errorMessage = null;
    } catch (_) {
      if (!_disposed && revision == _loadRevision) {
        errorMessage = '이전 링크를 불러오지 못했어요. 다시 시도해 주세요.';
      }
    } finally {
      if (!_disposed && revision == _loadRevision) {
        loadingMoreLinks = false;
        notifyListeners();
      }
    }
  }

  RealtimeChannel? _realtimeChannel;
  String? _realtimeUserId;

  /// 공유받은 링크를 화면과 상관없이 차례로 처리합니다.
  late final SharedLinkQueue _queue = SharedLinkQueue(
      process: _importLink, owner: _owner, onChanged: notifyListeners);
  final _imported = StreamController<({String url, int places})>.broadcast();
  bool _hasUnseenImports = false;

  /// 아직 장소를 찾지 못했거나 실패한 링크입니다.
  List<LinkImport> get imports {
    final remote = {for (final item in _serverImports) item.url};
    return [
      ..._serverImports,
      ..._queue.items.where((item) => !remote.contains(item.url)),
    ];
  }

  List<LinkImport> _serverImports = const [];
  int _serverRevision = 0;

  /// 공유 창이 서버에 맡긴 링크의 상태를 읽습니다. 실패해도 저장된 링크는 그대로 보여 줍니다.
  Future<void> loadServerImports() async {
    final revision = ++_serverRevision;
    try {
      final rows = await _service.loadServerImports();
      if (_disposed || revision != _serverRevision) return;
      _serverImports = rows.map(LinkImport.remote).toList();
      notifyListeners();
    } catch (error) {
      debugPrint('서버 처리 목록 조회 실패: ${error.runtimeType}');
    }
  }

  Future<bool> _removeServerImport(String url) async {
    final matches = _serverImports.where(
        (item) => item.url == url && item.state == LinkImportState.failed);
    if (matches.isEmpty) return false;
    final item = matches.first;
    _serverRevision++;
    _serverImports = [
      for (final other in _serverImports)
        if (other != item) other
    ];
    notifyListeners();
    try {
      await _service.deleteServerImport(item.remoteId!);
    } catch (error) {
      debugPrint('서버 처리 기록 삭제 실패: ${error.runtimeType}');
    }
    return true;
  }

  /// 링크 하나에서 장소를 찾아 저장할 때마다 알립니다.
  Stream<({String url, int places})> get imported => _imported.stream;

  /// 다른 앱에서 공유받고 아직 공유 링크 화면에서 보지 않은 링크가 있는지입니다.
  bool get hasPendingSharedUrl => _hasUnseenImports;
  void markImportsSeen() => _hasUnseenImports = false;

  /// 다른 앱에서 공유한 링크를 받습니다. 기기에 적은 뒤 완료됩니다.
  Future<void> queueIncomingLink(String url, {String? sharedText}) {
    _hasUnseenImports = true;
    return _queue.add(url, sharedText: sharedText);
  }

  Future<void> importLink(String url) => _queue.add(url);
  Future<void> retryImport(String url) async =>
      await _removeServerImport(url) ? _queue.add(url) : _queue.retry(url);
  Future<void> removeImport(String url) async {
    if (!await _removeServerImport(url)) await _queue.remove(url);
  }

  /// 앱을 켜거나 돌아왔을 때 남은 링크를 이어서 처리하고 서버의 상태를 읽습니다.
  void resumeImports() {
    _queue.resume();
    unawaited(loadServerImports());
  }

  /// 알림을 눌러 들어왔을 때 홈에 도착하면 공유 링크 화면을 열게 합니다.
  void openImportsFromHome() => _hasUnseenImports = true;

  Future<void> _importLink(LinkImport item) async {
    final url = item.url;
    final platform = detectPlatformFromUrl(url);
    if (_readsPostWithAi(url) && !await _isAiAgreed()) {
      throw AiConsentRequired();
    }
    final places = await (_injectedExtractor ?? _extractPlaces)(url,
        sharedText: item.sharedText);
    if (places.isEmpty) {
      throw const FormatException('링크에서 여행 장소를 찾지 못했어요.');
    }
    if (_disposed) return;
    await _mutate('import:$url', () async {
      if (_hasManyPlaces(url)) {
        await _service.saveSharedLinkPlaces(url, platform, places);
      } else {
        await _service.saveSharedLink(url, platform,
            placePreview: places.first);
      }
      await _loadSharedLinks(afterMutation: true);
    });
    if (!_disposed) _imported.add((url: url, places: places.length));
  }

  Future<bool> _isAiAgreed() {
    if (_aiAgreed case final check?) return check();
    final user = _owner();
    return user == null
        ? Future.value(false)
        : ConsentService().isAiAgreed(user);
  }

  /// 여러 장소가 담긴 글은 AI로 읽습니다. 지도 같은 나머지 링크는 AI를 쓰지 않습니다.
  bool _readsPostWithAi(String url) => _hasManyPlaces(url);

  /// 글 하나에 여러 장소가 담길 수 있는 링크인지입니다.
  bool _hasManyPlaces(String url) =>
      const {'Instagram', 'Threads'}.contains(detectPlatformFromUrl(url)) ||
      SharedLinkPlatform.supportsPlaces(url);

  Future<List<LinkPlacePreview>> _extractPlaces(String url,
      {String? sharedText}) async {
    switch (detectPlatformFromUrl(url)) {
      case 'Instagram':
        return _placeExtractor.extractInstagramPlaces(url,
            sharedText: sharedText);
      case 'Threads':
        return ThreadsPlaceExtractorService().extract(url);
    }
    if (SharedLinkPlatform.supportsPlaces(url)) {
      return PortalPlaceExtractorService().extract(url, sharedText: sharedText);
    }
    if (SharedLinkPlatform.isExcludedPortal(url)) {
      throw const FormatException(
          '지도·검색 결과 대신 장소 후기가 담긴 블로그·카페 글의 링크를 공유해 주세요.');
    }
    return [await _placeExtractor.extract(url, sharedText: sharedText)];
  }

  void subscribeToChanges() {
    final changes = UserChangesService();
    final userId = changes.currentUserId;
    if (userId == null || _realtimeUserId == userId) return;

    _realtimeChannel?.unsubscribe();
    _realtimeUserId = userId;
    _realtimeChannel = changes.watch('shared-links-$userId', userId, {
      // 서버가 처리를 끝내면 기록을 지우고 장소를 넣으므로 둘 다 다시 읽습니다.
      'shared_links': () {
        loadSharedLinks();
        loadServerImports();
      },
      'shared_link_imports': loadServerImports,
    });
  }

  String detectPlatformFromUrl(String url) => SharedLinkPlatform.detect(url);

  // ✅ 공유 링크 불러오기
  Future<void> loadSharedLinks() => _loadSharedLinks();

  Future<void> _loadSharedLinks({bool afterMutation = false}) async {
    if (_disposed || (_mutating && !afterMutation)) return;
    final revision = ++_loadRevision;
    loadingMoreLinks = false;
    debugPrint('🔹 [loadSharedLinks] 호출됨');
    errorMessage = null;
    isLoadingLinks = true;
    notifyListeners();

    try {
      final loaded = search.isEmpty && platform == null
          ? await _service.loadSharedLinks()
          : await _service.loadSharedLinksPage(
              search: search, platform: platform);
      if (_disposed || revision != _loadRevision) return;
      sharedLinks = loaded;
      _linkCursor = loaded.isEmpty ? null : loaded.last;
      hasMoreLinks = loaded.length == 40;
      debugPrint('✅ [loadSharedLinks] 불러온 링크 개수: ${sharedLinks.length}');
    } catch (e) {
      if (_disposed || revision != _loadRevision) return;
      debugPrint('공유 링크 조회 실패: $e');
      errorMessage = '공유한 링크를 불러오지 못했어요. 다시 시도해 주세요.';
      debugPrint('❌ [loadSharedLinks] 오류 발생: $e');
    }

    isLoadingLinks = false;
    notifyListeners();
  }

  // ✅ 공유 링크 삭제
  Future<void> _deleteLink(String id) async {
    debugPrint('🔹 [deleteLink] 호출됨');
    errorMessage = null;
    final previousLinks = List<SharedLinkModel>.of(sharedLinks);
    sharedLinks.removeWhere((link) => link.id == id);
    notifyListeners();

    try {
      await _service.deleteSharedLink(id);
      if (_disposed) return;
      debugPrint('✅ [deleteLink] 링크 삭제 성공');
      if (_disposed) return;
      await _loadSharedLinks(afterMutation: true);
    } catch (e) {
      if (_disposed) return;
      sharedLinks = previousLinks;
      debugPrint('링크 삭제 실패: $e');
      errorMessage = '링크를 삭제하지 못했어요. 다시 시도해 주세요.';
      debugPrint('❌ [deleteLink] 오류 발생: $e');
    }

    notifyListeners();
  }

  /// 원본 링크와 해당 링크에서 추출된 모든 장소를 함께 삭제합니다.
  Future<void> _deleteLinkGroup(String url) async {
    errorMessage = null;
    final previousLinks = List<SharedLinkModel>.of(sharedLinks);
    sharedLinks.removeWhere((link) => link.url == url);
    notifyListeners();

    try {
      await _service.deleteSharedLinkGroup(url);
      if (_disposed) return;
      if (_disposed) return;
      await _loadSharedLinks(afterMutation: true);
    } catch (e) {
      if (_disposed) return;
      sharedLinks = previousLinks;
      debugPrint('링크 삭제 실패: $e');
      errorMessage = '링크를 삭제하지 못했어요. 다시 시도해 주세요.';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _loadRevision++;
    _queue.dispose();
    _imported.close();
    _pendingMutations.clear();
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }
}
