import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// 한 시간에 분석할 수 있는 횟수를 넘었습니다. 시간이 지나면 다시 할 수 있습니다.
class ExtractionLimitException extends FormatException {
  const ExtractionLimitException(super.message);
}

/// 시작한 분석의 요청 번호를 잠시 적어 둡니다.
/// 앱이 중간에 멈췄다가 다시 시도하면 같은 번호로 물어 유료 분석을 또 하지 않습니다.
class ExtractionRequests {
  const ExtractionRequests();
  static const _prefix = 'social_extraction:', _keep = Duration(minutes: 30);

  Future<String?> find(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('$_prefix$key');
    if (saved == null || saved.length != 2) return null;
    final at = DateTime.tryParse(saved[1]);
    if (at == null || DateTime.now().difference(at) > _keep) {
      await prefs.remove('$_prefix$key');
      return null;
    }
    return saved[0];
  }

  Future<void> save(String key, String requestId) async =>
      (await SharedPreferences.getInstance()).setStringList(
          '$_prefix$key', [requestId, DateTime.now().toIso8601String()]);

  Future<void> forget(String key) async =>
      (await SharedPreferences.getInstance()).remove('$_prefix$key');
}

class SocialExtractionService {
  SocialExtractionService(
      {Future<Map<String, dynamic>> Function(Map<String, dynamic>)? invoke,
      ExtractionRequests? requests,
      this.pollInterval = const Duration(seconds: 2)})
      : _invoke = invoke,
        _requests =
            requests ?? (invoke == null ? const ExtractionRequests() : null);
  final ExtractionRequests? _requests;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>)? _invoke;
  final Duration pollInterval;
  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    if (_invoke != null) return _invoke(body);
    final response = await Supabase.instance.client.functions
        .invoke('social-extraction', body: body);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<dynamic>> fetch(String platform, String url) async {
    final userId =
        _invoke == null ? Supabase.instance.client.auth.currentUser?.id : null;
    if (_invoke == null && userId == null) {
      throw const FormatException('로그인이 필요해요.');
    }
    void checkAccount() {
      if (_invoke == null &&
          Supabase.instance.client.auth.currentUser?.id != userId) {
        throw const FormatException('계정이 바뀌어서 분석을 멈췄어요.');
      }
    }

    final key = '$userId:$platform:$url';
    final previous = await _requests?.find(key);
    final requestId = previous ?? const Uuid().v4();
    if (previous == null) await _requests?.save(key, requestId);

    try {
      final started = await _call({
        'action': 'start',
        'platform': platform,
        'url': url,
        'requestId': requestId
      }).timeout(const Duration(seconds: 20));
      final job = started['jobId'];
      if (job is! String) throw const FormatException('분석을 시작하지 못했어요.');
      // 앱이 뒤로 가 멈춰 있던 시간은 세지 않도록 시각 대신 물어본 횟수로 셉니다.
      const limit = Duration(minutes: 2);
      for (var waited = Duration.zero; waited < limit; waited += pollInterval) {
        checkAccount();
        final result = await _call({'action': 'poll', 'jobId': job})
            .timeout(const Duration(seconds: 20));
        checkAccount();
        if (result['status'] == 'SUCCEEDED' && result['rows'] is List) {
          final rows = result['rows'] as List;
          if (rows.isEmpty) await _requests?.forget(key);
          return rows;
        }
        await Future<void>.delayed(pollInterval);
      }
      throw TimeoutException('분석이 너무 오래 걸려 멈췄어요. 다시 시도해 주세요.');
    } on FunctionException catch (e) {
      // 실패로 끝난 번호는 버립니다. 이어받으려던 것이었다면 새로 한 번 더 합니다.
      if (e.status == 422 || e.status == 429) await _requests?.forget(key);
      if (e.status == 422 && previous != null) return fetch(platform, url);
      final details = e.details;
      if (e.status == 429) {
        throw ExtractionLimitException(
            (details is Map ? details['error']?.toString() : null) ??
                '잠시 후 다시 시도해 주세요.');
      }
      throw FormatException(details is Map
          ? (details['error']?.toString() ?? '게시물을 분석하지 못했어요.')
          : '게시물을 분석하지 못했어요.');
    }
  }
}
