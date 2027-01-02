import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../env.dart';

/// 공유 창이 앱을 열지 않고 서버에 링크를 등록할 때 쓰는 전용 열쇠를 관리합니다.
///
/// 로그인 정보는 공유 창에 넘기지 않습니다. 열쇠로는 링크 등록만 할 수 있고,
/// 열쇠가 없으면 공유 창은 링크를 적어 두고 앱이 열렸을 때 처리합니다.
class LinkShareKeyService {
  LinkShareKeyService(
      {String? Function()? owner,
      Future<String> Function()? issue,
      http.Client? client,
      String? endpoint})
      : _owner = owner ?? (() => Supabase.instance.client.auth.currentUser?.id),
        _issue = issue ?? _requestKey,
        _client = client,
        _endpoint = endpoint ?? '${Env.supabaseUrl}/functions/v1/share-link';

  static const _channel = MethodChannel('com.fluttertrip.appgroup');
  final String? Function() _owner;
  final Future<String> Function() _issue;
  final http.Client? _client;
  final String _endpoint;

  static Future<String> _requestKey() async {
    final response = await Supabase.instance.client.functions
        .invoke('share-link', body: {'action': 'issue'});
    return (response.data as Map)['key'] as String;
  }

  static Future<void> _tail = Future.value();

  /// 지금 로그인한 사용자의 열쇠를 준비합니다. 로그아웃 상태면 열쇠를 버립니다.
  ///
  /// 앱 시작과 로그인 알림이 겹쳐도 열쇠를 두 번 받지 않도록 차례로 실행합니다.
  Future<void> sync() {
    final result = _tail.then((_) => _sync());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> _sync() async {
    final owner = _owner();
    final saved = await _channel.invokeMethod<String>('getShareKeyOwner');
    if (saved != null && saved != owner) await clear();
    if (owner == null || saved == owner) return;
    final key = await _issue();
    if (_owner() != owner) return _revoke(key);
    await _channel.invokeMethod<void>(
        'saveShareKey', {'key': key, 'owner': owner, 'url': _endpoint});
  }

  /// 기기에서 먼저 지우므로 서버에 닿지 않아도 이전 계정으로 등록되지 않습니다.
  Future<void> clear() async {
    final key = await _channel.invokeMethod<String>('clearShareKey');
    if (key != null) await _revoke(key);
  }

  Future<void> _revoke(String key) async {
    final client = _client ?? http.Client();
    try {
      await client
          .post(Uri.parse(_endpoint),
              headers: {
                'Authorization': 'Bearer $key',
                'Content-Type': 'application/json'
              },
              body: jsonEncode({'action': 'revoke'}))
          .timeout(const Duration(seconds: 10));
    } finally {
      if (_client == null) client.close();
    }
  }
}
