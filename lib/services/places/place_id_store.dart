import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 검색어에 대응하는 Place ID만 저장합니다. 사진·장소 응답은 저장하지 않습니다.
/// 검색어에는 Google에서 받은 이름·주소가 들어갈 수 있어 해시로 바꿔 저장합니다.
class PlaceIdStore {
  PlaceIdStore(
      {Future<SharedPreferences> Function()? preferences,
      DateTime Function()? clock})
      : _preferences = preferences ?? SharedPreferences.getInstance,
        _clock = clock ?? DateTime.now;
  static const storageKey = 'google-place-identifiers-v1';
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;
  final _entries = <String, Map<String, Object>>{};
  Future<void>? _ready;

  static final _hashed = RegExp(r'^[0-9a-f]{64}$');
  static String _key(String query) =>
      sha256.convert(utf8.encode(query)).toString();

  SharedPreferences? _prefs;
  Future<void> _writes = Future.value();
  Future<void> _load() => _ready ??= () async {
        try {
          _prefs = await _preferences();
          final raw = jsonDecode(_prefs!.getString(storageKey) ?? '{}');
          if (raw is Map) {
            var hasPlainText = false;
            for (final entry in raw.entries) {
              final value = entry.value;
              if (entry.key is String &&
                  value is Map &&
                  value['id'] is String &&
                  value['savedAt'] is int) {
                // 예전 버전이 글자 그대로 남긴 검색어를 해시로 바꿉니다.
                final plain = !_hashed.hasMatch(entry.key);
                hasPlainText |= plain;
                _entries[plain ? _key(entry.key) : entry.key] = {
                  'id': value['id'],
                  'savedAt': value['savedAt']
                };
              }
            }
            if (hasPlainText) await _persist();
          }
        } catch (_) {/* 로컬 저장소 오류가 장소 조회를 막지 않게 합니다. */}
      }();
  Future<String?> read(String query) async {
    await _load();
    final entry = _entries[_key(query)];
    if (entry == null) return null;
    final saved = DateTime.fromMillisecondsSinceEpoch(entry['savedAt'] as int);
    if (_clock().difference(saved) >= const Duration(days: 365)) {
      await remove(query);
      return null;
    }
    return entry['id'] as String;
  }

  Future<void> put(String query, String id) async {
    await _load();
    final key = _key(query);
    _entries.remove(key);
    if (_entries.length >= 256) _entries.remove(_entries.keys.first);
    _entries[key] = {'id': id, 'savedAt': _clock().millisecondsSinceEpoch};
    await _persist();
  }

  Future<void> remove(String query) async {
    await _load();
    _entries.remove(_key(query));
    await _persist();
  }

  Future<void> _persist() {
    final data = jsonEncode(_entries);
    return _writes = _writes.then((_) async {
      try {
        await _prefs?.setString(storageKey, data);
      } catch (_) {}
    });
  }
}
