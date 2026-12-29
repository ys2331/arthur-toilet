/// arthur厕所 2.1 需求 3：番号演员页「查看全部作品」改原地展开作品表。
/// 不再跳转同页；分页/懒显示 + 标题重复「全部作品」去重清洗。
/// 只给状态与纯函数，路由/UI 由主工程接。
library;

const String kAllWorksTitle = '全部作品';

/// 原地展开标志：作品表在当前页内展开，不跳转到同页（杜绝无限嵌套）。
const bool kInlineWorksOpensInPlace = true;

/// 清洗连续重复的标题片段（如「全部作品 全部作品」→「全部作品」）。
String cleanRepeatedTitle(String title, {String repeated = kAllWorksTitle}) {
  final s = title.trim();
  if (s.isEmpty || repeated.isEmpty) return s;
  // 1) 折叠紧挨着的重复（「全部作品全部作品」）。
  var out = s;
  var previous = '';
  while (out != previous) {
    previous = out;
    out = out.replaceAll(repeated + repeated, repeated);
  }
  // 2) 折叠空白，再去掉以空白分隔的相邻重复词。
  final words = out.replaceAll(RegExp(r'\s+'), ' ').split(' ');
  final cleaned = <String>[];
  for (final w in words) {
    if (w.isEmpty) continue;
    if (w == repeated && cleaned.isNotEmpty && cleaned.last == repeated) continue;
    cleaned.add(w);
  }
  return cleaned.join(' ').trim();
}

/// 原地展开的作品表分页/懒显示状态（不产生任何导航）。
class InlineWorksPager<T> {
  InlineWorksPager(this.items, {this.pageSize = 20}) : assert(pageSize > 0);

  final List<T> items;
  final int pageSize;
  int _visible = 0;

  /// 首次展开先露一页；未展开前为 0。
  int get visibleCount => _visible;
  bool get isExpanded => _visible > 0;
  List<T> get visibleItems => items.take(_visible).toList(growable: false);
  bool get hasMore => _visible < items.length;
  int get total => items.length;

  void expand() {
    if (_visible != 0) return;
    _visible = pageSize > items.length ? items.length : pageSize;
  }

  void collapse() => _visible = 0;

  /// 懒显示下一页，返回本次新增条数。
  int loadMore() {
    if (!hasMore) return 0;
    final next =
        (_visible + pageSize) > items.length ? items.length : _visible + pageSize;
    final added = next - _visible;
    _visible = next;
    return added;
  }
}
