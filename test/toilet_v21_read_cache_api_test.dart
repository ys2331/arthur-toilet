/// 需求 8：Eh 缓存阅读接口层预留 —— 预取后续页、上限可调、计入清理缓存。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_read_cache_api.dart';

void main() {
  test('缓存键稳定', () {
    expect(readCacheKey('book-1', 3), 'book-1/3');
    expect(readCacheKey('book-1', 3), readCacheKey('book-1', 3));
    expect(readCacheBookKey('book-1'), 'book/book-1');
  });

  test('阅读时预取后续页，边界不越界', () {
    const policy = ReadCachePolicy(ReadCacheConfig(prefetchPages: 3));
    expect(policy.prefetchRange(0, 10), <int>[1, 2, 3]);
    expect(policy.prefetchRange(8, 10), <int>[9]);
    expect(policy.prefetchRange(9, 10), isEmpty);
    expect(policy.prefetchRange(-1, 10), isEmpty);
    expect(policy.prefetchRange(0, 0), isEmpty);
  });

  test('上限可调且严格判定', () {
    const config = ReadCacheConfig(maxBytes: 100, prefetchPages: 0);
    const policy = ReadCachePolicy(config);
    expect(policy.isWithinLimit(90, 10), isTrue);
    expect(policy.isWithinLimit(90, 11), isFalse);
    expect(policy.isWithinLimit(-1, 10), isFalse);
    expect(policy.prefetchRange(0, 10), isEmpty);
    expect(config.copyWith(maxBytes: 200).maxBytes, 200);
    expect(config.copyWith(prefetchPages: 5).prefetchPages, 5);
    expect(ReadCachePolicy(config.copyWith(maxBytes: 200)).isWithinLimit(90, 11),
        isTrue);
  });

  test('清理缓存归口：整本缓存与已读页缓存都计入', () {
    const policy = ReadCachePolicy(ReadCacheConfig());
    final keys = policy.cleanupKeys('book-1', const <int>[0, 1, 2]).toList();
    expect(keys.first, readCacheBookKey('book-1'));
    expect(keys, contains(readCacheKey('book-1', 0)));
    expect(keys, contains(readCacheKey('book-1', 1)));
    expect(keys, contains(readCacheKey('book-1', 2)));
    expect(keys.length, 4);
  });
}
