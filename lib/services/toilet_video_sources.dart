/// arthur厕所 2.1 需求 2：厕所视频页只放成人源。
/// 去掉「追剧小屋」通用源入口；视频 tab 默认成人源专属页；
/// 顶部源切换条 = 现有成人源 + 待接入占位。小屋视频页不变。
library;

import 'toilet_display_name.dart';

const String kHouseVideoEntryId = 'house-video';
const String kHouseVideoEntryLabel = '追剧小屋';
const String kPlaceholderTabId = 'placeholder';
const String kPlaceholderTabLabel = '待接入';

/// 一条视频源的最小描述（不引用主工程 VideoSource 类）。
class AdultVideoSource {
  const AdultVideoSource({
    required this.id,
    required this.name,
    this.isAdult = true,
  });

  final String id;
  final String name;
  final bool isAdult;
}

/// 顶部源切换条的一项。
class ToiletVideoTab {
  const ToiletVideoTab({
    required this.id,
    required this.label,
    this.placeholder = false,
  });

  final String id;
  final String label;
  final bool placeholder;
}

/// 构造厕所视频页顶部切换条。
/// 非厕所构建返回空列表：小屋侧完全不参与，视频页不变。
List<ToiletVideoTab> buildToiletVideoTabs(
  Iterable<AdultVideoSource> sources, {
  bool toiletBuild = kToiletBuildFromEnvironment,
  String placeholderLabel = kPlaceholderTabLabel,
}) {
  if (!toiletBuild) return const <ToiletVideoTab>[];
  final tabs = <ToiletVideoTab>[];
  final seen = <String>{};
  for (final s in sources) {
    // 「追剧小屋」通用源入口不进厕所视频页。
    if (!s.isAdult) continue;
    if (s.id == kHouseVideoEntryId || s.name == kHouseVideoEntryLabel) continue;
    if (!seen.add(s.id)) continue;
    tabs.add(ToiletVideoTab(id: s.id, label: s.name));
  }
  tabs.add(
    ToiletVideoTab(
      id: kPlaceholderTabId,
      label: placeholderLabel,
      placeholder: true,
    ),
  );
  return List<ToiletVideoTab>.unmodifiable(tabs);
}

/// 视频 tab 默认进成人源专属页：第一个真实成人源；没有则占位。
String defaultToiletVideoTabId(List<ToiletVideoTab> tabs) {
  for (final t in tabs) {
    if (!t.placeholder) return t.id;
  }
  return kPlaceholderTabId;
}
