/// arthur厕所 2.1 需求 5/7：漫画/小说推荐与发现页可见性。
/// 有 explore 规则的源在厕所版直接露发现页、不进冷却隐藏；
/// 漫画页默认进书城并自动加载第一个推荐分类。小屋侧维持原样。
library;

import 'toilet_display_name.dart';

/// 是否直接露出发现页入口（厕所版 + 有 explore 规则）。
bool shouldShowExplore({
  required bool hasExploreRule,
  required bool toiletBuild,
}) =>
    toiletBuild && hasExploreRule;

/// 是否因冷却隐藏，供主工程原有冷却逻辑对接。
/// 厕所版有规则的源不进冷却隐藏；小屋侧完全沿用原判定。
bool shouldHideByCooldown({
  required bool hasExploreRule,
  required bool toiletBuild,
  required bool inCooldown,
}) {
  if (!toiletBuild) return inCooldown;
  if (hasExploreRule) return false;
  return inCooldown;
}

/// 漫画页默认进书城（不是书架/历史）。
const bool kMangaDefaultPageIsBookstore = true;

/// 第一个非空推荐分类。
String? firstRecommendCategory(Iterable<String> categories) {
  for (final c in categories) {
    final t = c.trim();
    if (t.isNotEmpty) return t;
  }
  return null;
}

/// 是否自动加载首个推荐分类（仅厕所版且有分类时）。
bool shouldAutoLoadFirstCategory(
  Iterable<String> categories, {
  bool toiletBuild = kToiletBuildFromEnvironment,
}) =>
    toiletBuild && firstRecommendCategory(categories) != null;

/// 发现页入口是否可用于某类源（漫画/小说共用）。
bool exploreEntryVisible({
  required bool hasExploreRule,
  required bool toiletBuild,
}) =>
    shouldShowExplore(hasExploreRule: hasExploreRule, toiletBuild: toiletBuild);
