import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/shared_links/apify_service.dart';
import '../../services/shared_links/social_extraction_service.dart';

enum LinkImportState { waiting, working, failed, needsConsent }

/// 글을 AI로 보내는 데 동의하지 않아 아직 처리할 수 없다는 뜻입니다.
class AiConsentRequired implements Exception {}

/// 공유받았지만 아직 장소를 찾지 못한 링크 하나입니다.
class LinkImport {
  LinkImport(this.url, {this.sharedText}) : remoteId = null;

  /// 공유 창이 서버에 맡긴 링크입니다. 서버가 처리하므로 기기에 적지 않습니다.
  LinkImport.remote(Map<String, dynamic> row)
      : url = row['url'] as String,
        sharedText = null,
        remoteId = row['id'] as String {
    final started = DateTime.parse(row['created_at'] as String);
    if (row['status'] == 'failed') {
      state = LinkImportState.failed;
      message = row['message'] as String?;
    } else if (DateTime.now().difference(started) > remoteLimit) {
      state = LinkImportState.failed;
      message = '분석이 너무 오래 걸려 멈췄어요. 다시 시도해 주세요.';
    } else {
      state = LinkImportState.working;
    }
  }

  static const remoteLimit = Duration(minutes: 5);
  final String? remoteId;
  final String url;
  final String? sharedText;
  LinkImportState state = LinkImportState.waiting;

  /// 실패했거나 오래 기다려야 할 때 사용자에게 보여 줄 이유입니다.
  String? message;
  DateTime? _retryAt;
  int _attempts = 0;

  Map<String, dynamic> toJson() => {
        'url': url,
        if (sharedText != null) 'text': sharedText,
        if (state == LinkImportState.failed) 'failed': message,
      };

  factory LinkImport.fromJson(Map<String, dynamic> json) {
    final item =
        LinkImport(json['url'] as String, sharedText: json['text'] as String?);
    if (json['failed'] case final String reason) {
      item
        ..state = LinkImportState.failed
        ..message = reason;
    }
    return item;
  }
}

/// 공유받은 링크를 화면과 상관없이 하나씩 처리합니다.
///
/// 처리가 끝날 때까지 기기에 적어 두므로 앱을 껐다 켜도 이어서 처리합니다.
class SharedLinkQueue {
  SharedLinkQueue(
      {required this.process,
      required this.owner,
      required this.onChanged,
      this.retryDelay = const Duration(seconds: 5),
      this.limitDelay = const Duration(minutes: 10)});

  /// 장소를 찾아 저장합니다. 실패는 예외로 알립니다.
  final Future<void> Function(LinkImport item) process;
  final String? Function() owner;
  final VoidCallback onChanged;
  final Duration retryDelay, limitDelay;

  static const _prefix = 'shared_link_imports:', _maxAttempts = 3;

  /// 로그인 전에 공유한 링크입니다. 다음에 로그인한 계정이 이어받습니다.
  static const _signedOut = 'signed-out';

  final List<LinkImport> _items = [];
  List<LinkImport> get items => List.unmodifiable(_items);

  late final String _key = '$_prefix${owner() ?? _signedOut}';
  late final Future<void> _ready = _restore();
  Future<void> _saving = Future<void>.value();
  Timer? _timer;
  bool _running = false, _disposed = false;

  Future<void> add(String url, {String? sharedText}) {
    final existing = _find(url);
    if (existing == null) {
      _items.add(LinkImport(url, sharedText: sharedText));
    } else if (existing.state == LinkImportState.failed ||
        existing.state == LinkImportState.needsConsent) {
      _reset(existing);
    }
    return _changed();
  }

  Future<void> retry(String url) {
    final item = _find(url);
    if (item != null && item.state == LinkImportState.failed) _reset(item);
    return _changed();
  }

  /// 처리 중인 링크는 결과가 곧 저장되므로 지우지 않습니다.
  Future<void> remove(String url) {
    _items.removeWhere(
        (item) => item.url == url && item.state != LinkImportState.working);
    return _changed();
  }

  /// 앱을 켜거나 돌아왔을 때 남은 링크를 이어서 처리합니다.
  void resume() {
    for (final item in _items) {
      // 그사이 동의했을 수 있으므로 다시 확인합니다.
      if (item.state == LinkImportState.needsConsent) _reset(item);
      item._retryAt = null;
    }
    unawaited(_pump());
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }

  LinkImport? _find(String url) {
    for (final item in _items) {
      if (item.url == url) return item;
    }
    return null;
  }

  void _reset(LinkImport item) => item
    ..state = LinkImportState.waiting
    ..message = null
    .._retryAt = null
    .._attempts = 0;

  Future<void> _changed() {
    if (_disposed) return Future<void>.value();
    onChanged();
    final saved = _save();
    unawaited(_pump());
    return saved;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = <LinkImport>[];
      for (final key in {_key, if (owner() != null) '$_prefix$_signedOut'}) {
        final raw = prefs.getString(key);
        if (raw == null) continue;
        for (final row in jsonDecode(raw) as List) {
          stored.add(LinkImport.fromJson(Map<String, dynamic>.from(row)));
        }
      }
      final seen = {for (final item in _items) item.url};
      _items.insertAll(0, stored.where((item) => seen.add(item.url)));
      if (_key != '$_prefix$_signedOut' &&
          prefs.containsKey('$_prefix$_signedOut')) {
        await _write(prefs);
        await prefs.remove('$_prefix$_signedOut');
      }
    } catch (error) {
      debugPrint('공유 대기 목록을 읽지 못했습니다: ${error.runtimeType}');
    }
    if (!_disposed) onChanged();
  }

  Future<void> _write(SharedPreferences prefs) => _items.isEmpty
      ? prefs.remove(_key)
      : prefs.setString(
          _key, jsonEncode([for (final item in _items) item.toJson()]));

  Future<void> _save() => _saving = _saving.then((_) async {
        await _ready;
        if (_disposed) return;
        try {
          await _write(await SharedPreferences.getInstance());
        } catch (error) {
          debugPrint('공유 대기 목록을 적지 못했습니다: ${error.runtimeType}');
        }
      });

  LinkImport? _next() {
    final now = DateTime.now();
    for (final item in _items) {
      if (item.state == LinkImportState.waiting &&
          !(item._retryAt?.isAfter(now) ?? false)) {
        return item;
      }
    }
    return null;
  }

  Future<void> _pump() async {
    if (_running || _disposed) return;
    _running = true;
    try {
      await _ready;
      // 로그인 전에는 적어 두기만 합니다.
      if (owner() == null) return;
      while (!_disposed) {
        final item = _next();
        if (item == null) break;
        item
          ..state = LinkImportState.working
          ..message = null;
        onChanged();
        await _run(item);
        // 계정이 바뀌면 적어 둔 목록을 그대로 두어 다음에 이어서 처리합니다.
        if (_disposed) return;
        await _save();
        if (_disposed) return;
        onChanged();
      }
    } finally {
      _running = false;
    }
    _scheduleRetry();
  }

  Future<void> _run(LinkImport item) async {
    void fail(String message) => item
      ..state = LinkImportState.failed
      ..message = message;
    void wait(Duration delay, [String? message]) => item
      ..state = LinkImportState.waiting
      ..message = message
      .._retryAt = DateTime.now().add(delay);

    try {
      await process(item);
      if (!_disposed) _items.remove(item);
    } on AiConsentRequired {
      // 링크는 그대로 적어 두고 동의한 뒤 이어서 처리합니다.
      item.state = LinkImportState.needsConsent;
    } on ExtractionLimitException {
      wait(limitDelay, '지금 분석할 수 있는 횟수를 다 썼어요. 잠시 뒤 이어서 찾을게요.');
    } on FormatException catch (error) {
      fail(error.message);
    } on InstagramAccessException catch (error) {
      fail(error.message);
    } catch (error) {
      debugPrint('공유 링크 처리 실패: ${error.runtimeType}');
      if (++item._attempts < _maxAttempts) {
        wait(retryDelay * item._attempts);
      } else {
        fail('링크를 처리하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');
      }
    }
  }

  void _scheduleRetry() {
    _timer?.cancel();
    if (_disposed) return;
    DateTime? earliest;
    for (final item in _items) {
      final at = item._retryAt;
      if (item.state != LinkImportState.waiting || at == null) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    if (earliest == null) return;
    final delay = earliest.difference(DateTime.now());
    _timer = Timer(delay.isNegative ? Duration.zero : delay, _pump);
  }
}
