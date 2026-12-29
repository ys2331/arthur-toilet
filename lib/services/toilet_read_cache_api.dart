/// arthur厕所 2.1 需求 8：Eh 缓存阅读接口层预留（Eh 代码不在仓库）。
/// 阅读预取后续页、已读整本缓存离线重看、缓存上限可调、计入清理缓存。
/// 只定义接口/策略/数据结构，不碰 Eh 模块任何代码。
library;

/// 可调缓存上限配置。
class ReadCacheConfig {
  const ReadCacheConfig({
    this.maxBytes = 512 * 1024 * 1024,
    this.prefetchPages = 3,
  });

  final int maxBytes;
  final int prefetchPages;

  ReadCacheConfig copyWith({int? maxBytes, int? prefetchPages}) =>
      ReadCacheConfig(
        maxBytes: maxBytes ?? this.maxBytes,
        prefetchPages: prefetchPages ?? this.prefetchPages,
      );
}

/// 缓存键：稳定、不含可变状态。
String readCacheKey(String bookId, int pageIndex) => '$bookId/$pageIndex';

/// 整本缓存键（离线重看）。
String readCacheBookKey(String bookId) => 'book/$bookId';

/// 阅读缓存存储接口；主工程/Eh 模块注入实现。
abstract class ReadCacheStore {
  Future<void> putPage(String bookId, int pageIndex, List<int> bytes);
  Future<List<int>?> page(String bookId, int pageIndex);
  Future<void> putWholeBook(String bookId, List<int> bytes);
  Future<List<int>?> wholeBook(String bookId);
  Future<int> totalBytes();
  Future<void> removeKeys(Iterable<String> keys);
  Iterable<String> cachedKeys();
}

/// 纯策略：预取区间、上限判定、清理归口。
class ReadCachePolicy {
  const ReadCachePolicy(this.config);

  final ReadCacheConfig config;

  /// 阅读到第 currentPage 页时，预取后续页区间（不含当前页）。
  List<int> prefetchRange(int currentPage, int totalPages) {
    if (config.prefetchPages <= 0 || currentPage < 0 || totalPages <= 0) {
      return <int>[];
    }
    final start = currentPage + 1;
    if (start >= totalPages) return <int>[];
    final end = (start + config.prefetchPages) > totalPages
        ? totalPages
        : start + config.prefetchPages;
    return <int>[for (var i = start; i < end; i++) i];
  }

  bool isWithinLimit(int usedBytes, int incomingBytes) =>
      usedBytes >= 0 &&
      incomingBytes >= 0 &&
      usedBytes + incomingBytes <= config.maxBytes;

  /// 计入清理缓存：本层缓存键统一由清理归口枚举，不散落各处。
  Iterable<String> cleanupKeys(String bookId, Iterable<int> pageIndexes) sync* {
    yield readCacheBookKey(bookId);
    for (final p in pageIndexes) {
      yield readCacheKey(bookId, p);
    }
  }
}
