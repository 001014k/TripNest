import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluttertrip/services/infrastructure/async_ttl_cache.dart';

void main() {
  test('Coalesces reads and expires successful and empty results separately',
      () async {
    var now = DateTime(2026);
    final cache = AsyncTtlCache<String, List<int>>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
        isEmpty: (v) => v.isEmpty);
    var calls = 0;
    final pending = Completer<List<int>>();
    final first = cache.get('a', () {
      calls++;
      return pending.future;
    });
    final second = cache.get('a', () async {
      calls++;
      return [2];
    });
    pending.complete([1]);
    expect(await first, [1]);
    expect(await second, [1]);
    expect(calls, 1);
    now = now.add(const Duration(minutes: 5));
    expect(await cache.get('a', () async => []), isEmpty);
    now = now.add(const Duration(seconds: 29));
    expect(await cache.get('a', () async => [3]), isEmpty);
    now = now.add(const Duration(seconds: 1));
    expect(await cache.get('a', () async => [3]), [3]);
  });
  test('Failure is retryable and invalidated pending read cannot refill cache',
      () async {
    final cache = AsyncTtlCache<String, int>(ttl: const Duration(minutes: 1));
    await expectLater(cache.get('a', () async => throw StateError('offline')),
        throwsStateError);
    expect(await cache.get('a', () async => 1), 1);
    final pending = Completer<int>();
    final old = cache.get('b', () => pending.future);
    cache.invalidate('b');
    expect(await cache.get('b', () async => 2), 2);
    pending.complete(0);
    await old;
    expect(await cache.get('b', () async => 3), 2);
  });
  test('Capacity bounds memory', () async {
    final cache = AsyncTtlCache<String, int>(
        ttl: const Duration(minutes: 1), maxEntries: 1);
    await cache.get('a', () async => 1);
    await cache.get('b', () async => 2);
    expect(await cache.get('a', () async => 3), 3);
  });
}
