/// 需求 5/7：有 explore 规则的源在厕所版直露发现页、不进冷却隐藏；
/// 漫画页默认进书城并自动加载第一个推荐分类；小屋侧维持原样。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_explore_visibility.dart';

void main() {
  test('厕所版 + 有 explore 规则 → 直露发现页', () {
    expect(shouldShowExplore(hasExploreRule: true, toiletBuild: true), isTrue);
    expect(exploreEntryVisible(hasExploreRule: true, toiletBuild: true), isTrue);
  });

  test('无规则或不是厕所版 → 不直露', () {
    expect(shouldShowExplore(hasExploreRule: false, toiletBuild: true), isFalse);
    expect(shouldShowExplore(hasExploreRule: true, toiletBuild: false), isFalse);
  });

  test('厕所版有规则不进冷却隐藏；小屋侧沿用原冷却判定', () {
    expect(
      shouldHideByCooldown(
        hasExploreRule: true,
        toiletBuild: true,
        inCooldown: true,
      ),
      isFalse,
    );
    expect(
      shouldHideByCooldown(
        hasExploreRule: false,
        toiletBuild: true,
        inCooldown: true,
      ),
      isTrue,
    );
    expect(
      shouldHideByCooldown(
        hasExploreRule: true,
        toiletBuild: false,
        inCooldown: true,
      ),
      isTrue,
    );
  });

  test('漫画页默认进书城', () {
    expect(kMangaDefaultPageIsBookstore, isTrue);
  });

  test('第一个非空推荐分类与自动加载', () {
    expect(firstRecommendCategory(const <String>['', '  ', ' 推荐 ', '分类B']),
        '推荐');
    expect(firstRecommendCategory(const <String>['', '  ']), isNull);
    expect(
      shouldAutoLoadFirstCategory(const <String>['分类A'], toiletBuild: true),
      isTrue,
    );
    expect(
      shouldAutoLoadFirstCategory(const <String>['', ' '], toiletBuild: true),
      isFalse,
    );
    expect(
      shouldAutoLoadFirstCategory(const <String>['分类A'], toiletBuild: false),
      isFalse,
    );
  });
}
