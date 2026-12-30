import 'dart:math';
import 'package:flutter/foundation.dart';
import '../infrastructure/async_ttl_cache.dart';
import 'place_lookup_repository.dart';
import 'place_reference.dart';

typedef PlaceText = ({String name, String address});

/// DB에서 읽은 행의 장소 ID 표기를 Google에서 받은 이름·주소로 바꿉니다.
///
/// 받은 내용은 기기나 서버에 저장하지 않습니다. 화면을 오갈 때 같은 요금이
/// 반복되지 않도록 앱이 켜져 있는 동안 잠시 메모리에만 둡니다.
class PlaceTextResolver {
  PlaceTextResolver({PlaceLookupRepository? repository})
      : _repository = repository ?? PlaceLookupRepository.shared;

  static PlaceTextResolver shared = PlaceTextResolver();

  static const unavailableName = '이름을 불러오지 못한 장소';

  /// 원래 값(장소 ID 표기)을 남겨 두는 키의 꼬리말입니다.
  static const referenceSuffix = '_ref';

  /// 서버가 한 사용자에게 허용하는 동시 요청 수보다 적게 둡니다.
  static const _concurrency = 5;

  final PlaceLookupRepository _repository;
  final _texts = AsyncTtlCache<String, PlaceText>(
      ttl: const Duration(minutes: 30), maxEntries: 500);
  final _addresses = AsyncTtlCache<String, PlaceText>(
      ttl: const Duration(minutes: 30), maxEntries: 500);

  Future<PlaceText> _load(String id, {required bool needName}) =>
      needName ? _texts.get(id, () => _fetch(id, true)) : _addressOf(id);

  /// 주소만 필요하면 이름보다 싼 항목만 요청합니다.
  Future<PlaceText> _addressOf(String id) =>
      _addresses.get(id, () => _fetch(id, false));

  Future<PlaceText> _fetch(String id, bool needName) async {
    final place = await _repository.texts(id, includeName: needName);
    final displayName = place?['displayName'];
    final name =
        displayName is Map ? displayName['text']?.toString().trim() ?? '' : '';
    final address = place?['formattedAddress']?.toString().trim() ?? '';
    if (needName && name.isEmpty) throw StateError('장소 이름 없음');
    if (name.isNotEmpty) {
      // 이어지는 사진·상세 조회가 다시 검색하지 않고 같은 장소를 쓰게 합니다.
      await _repository.rememberId('$name $address', id);
    }
    return (name: name, address: address);
  }

  /// [titles]와 [addresses] 칸의 장소 ID 표기를 바꾼 새 행을 돌려줍니다.
  /// 원래 표기는 `칸이름_ref`에 남아 있어 다시 저장할 때 씁니다.
  /// 조회에 실패한 장소도 행은 남기고 안내 문구를 넣습니다.
  Future<List<Map<String, dynamic>>> fill(Iterable<Map<String, dynamic>> rows,
      {List<String> titles = const ['title'],
      List<String> addresses = const ['address']}) async {
    final result = [for (final row in rows) Map<String, dynamic>.of(row)];
    final needName = <String, bool>{};
    for (final row in result) {
      for (final key in titles) {
        final id = PlaceReference.idOf(row[key]);
        if (id != null) needName[id] = true;
      }
      for (final key in addresses) {
        final id = PlaceReference.idOf(row[key]);
        if (id != null) needName.putIfAbsent(id, () => false);
      }
    }
    if (needName.isEmpty) return result;

    final texts = <String, PlaceText>{};
    final queue = needName.entries.toList();
    var next = 0;
    Future<void> work() async {
      while (next < queue.length) {
        final entry = queue[next++];
        try {
          texts[entry.key] = await _load(entry.key, needName: entry.value);
        } catch (_) {
          debugPrint('장소 이름 조회 실패');
        }
      }
    }

    await Future.wait(
        List.generate(min(_concurrency, queue.length), (_) => work()));

    for (final row in result) {
      void replace(String key, String Function(PlaceText?) text) {
        final id = PlaceReference.idOf(row[key]);
        if (id == null) return;
        row['$key$referenceSuffix'] = row[key];
        row[key] = text(texts[id]);
      }

      for (final key in titles) {
        replace(key, (text) => text?.name ?? unavailableName);
      }
      for (final key in addresses) {
        replace(key, (text) => text?.address ?? '');
      }
    }
    return result;
  }

  Future<Map<String, dynamic>?> fillOne(Map<String, dynamic>? row,
          {List<String> titles = const ['title'],
          List<String> addresses = const ['address']}) async =>
      row == null
          ? null
          : (await fill([row], titles: titles, addresses: addresses)).single;

  /// [fill]한 행에서 DB에 저장할 원래 값을 꺼냅니다.
  static String? stored(Map<String, dynamic> row, String key) =>
      (row['$key$referenceSuffix'] ?? row[key])?.toString();
}
