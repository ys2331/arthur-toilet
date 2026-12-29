/// 需求 3：番号演员页原地展开作品表（分页/懒显示）+ 标题重复去重。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_inline_works.dart';

void main() {
  test('「全部作品」标题重复去重清洗', () {
    expect(cleanRepeatedTitle('全部作品 全部作品'), '全部作品');
    expect(cleanRepeatedTitle('全部作品全部作品'), '全部作品');
    expect(cleanRepeatedTitle('  全部作品   全部作品  '), '全部作品');
    expect(cleanRepeatedTitle('演员A 全部作品 全部作品'), '演员A 全部作品');
    expect(cleanRepeatedTitle('全部作品'), '全部作品');
    expect(cleanRepeatedTitle(''), isEmpty);
  });

  test('原地展开标志：不跳转同页', () {
    expect(kInlineWorksOpensInPlace, isTrue);
  });

  test('展开先露一页，懒显示逐页加载到底', () {
    final pager = InlineWorksPager<int>(
      List<int>.generate(45, (i) => i),
      pageSize: 20,
    );
    expect(pager.isExpanded, isFalse);
    expect(pager.visibleCount, 0);
    pager.expand();
    expect(pager.visibleCount, 20);
    expect(pager.visibleItems.first, 0);
    expect(pager.hasMore, isTrue);
    expect(pager.loadMore(), 20);
    expect(pager.visibleCount, 40);
    expect(pager.loadMore(), 5);
    expect(pager.visibleCount, 45);
    expect(pager.hasMore, isFalse);
    expect(pager.loadMore(), 0);
  });

  test('不足一页与收起', () {
    final pager = InlineWorksPager<String>(const <String>['a', 'b'], pageSize: 20);
    pager.expand();
    expect(pager.visibleCount, 2);
    expect(pager.hasMore, isFalse);
    pager.collapse();
    expect(pager.isExpanded, isFalse);
    expect(pager.visibleItems, isEmpty);
  });

  test('空列表不产生任何条目', () {
    final pager = InlineWorksPager<String>(const <String>[]);
    pager.expand();
    expect(pager.visibleItems, isEmpty);
    expect(pager.total, 0);
    expect(pager.hasMore, isFalse);
  });
}
