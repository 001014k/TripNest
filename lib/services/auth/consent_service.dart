import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/auth/legal_document.dart';

/// 약관 동의를 서버에 기록하고, 다시 물어야 하는지 확인합니다.
class ConsentService {
  ConsentService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  static Iterable<LegalDocument> get _required =>
      LegalDocument.values.where((document) => document.required);

  /// 필수 항목의 버전이 하나라도 바뀌면 달라집니다.
  static String get _current => _required
      .map((document) => '${document.name}:${document.version}')
      .join();
  static String _key(String userId) => 'consent:$userId';

  /// 필수 항목 중 지금 버전에 동의하지 않은 것이 있으면 true입니다.
  /// 이 기기에서 확인한 적이 있으면 서버에 다시 묻지 않습니다.
  Future<bool> isNeeded(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_key(userId)) == _current) return false;
    final latest = await _latest(userId);
    final agreed = _required
        .every((document) => _agreed(latest[document.name], document.version));
    if (agreed) await prefs.setString(_key(userId), _current);
    return !agreed;
  }

  Future<Map<String, Map<String, dynamic>>> _latest(String userId) async {
    final rows = await _client
        .from('user_consents')
        .select('document, version, agreed')
        .eq('user_id', userId)
        .order('id', ascending: true);
    // 오래된 순서라 같은 문서는 마지막 기록이 남습니다.
    return {for (final row in rows) row['document'] as String: row};
  }

  static bool _agreed(Map<String, dynamic>? row, String version) =>
      row?['agreed'] == true && row?['version'] == version;

  /// AI로 보내는 정보나 받는 회사가 바뀌면 올려서 다시 동의받습니다.
  static const aiVersion = '1';

  /// 앱을 켠 동안 동의를 확인한 계정입니다.
  static final Set<String> _aiAgreed = {};

  Future<bool> isAiAgreed(String userId) async {
    if (_aiAgreed.contains(userId)) return true;
    final agreed = _agreed((await _latest(userId))['ai'], aiVersion);
    if (agreed) _aiAgreed.add(userId);
    return agreed;
  }

  Future<void> saveAi(String userId, {required bool agreed}) async {
    await _client
        .from('user_consents')
        .insert({'document': 'ai', 'version': aiVersion, 'agreed': agreed});
    agreed ? _aiAgreed.add(userId) : _aiAgreed.remove(userId);
  }

  /// 화면에 보여 준 모든 항목의 선택을 한 번에 기록합니다.
  Future<void> save(String userId, Set<LegalDocument> agreed) async {
    if (!agreed.containsAll(_required)) {
      throw ArgumentError('필수 항목에 모두 동의해야 합니다.');
    }
    await _client.from('user_consents').insert([
      for (final document in LegalDocument.values)
        {
          'document': document.name,
          'version': document.version,
          'agreed': agreed.contains(document),
        }
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), _current);
  }
}
