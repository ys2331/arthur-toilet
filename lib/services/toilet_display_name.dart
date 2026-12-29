/// arthur厕所 2.1 需求 6：源显示名按 kToiletBuild 分流。
/// 厕所 flavor 下隐藏预置源显示真实源名；小屋 owner/clean 仍只露「内置源」。
/// 片段不依赖主工程类：主工程已有 kToiletBuild 时直接把值传进来；
/// 未显式传入时按 --dart-define=TOILET_BUILD=true 编译期取值。
library;

/// 编译期 flavor 默认分流值。主工程若有自己的 kToiletBuild，优先传它。
const bool kToiletBuildFromEnvironment = bool.fromEnvironment('TOILET_BUILD');

/// 小屋侧隐藏预置源的统一打码名（与既有 v1.1 单测契约一致）。
const String kHiddenSourceLabel = '内置源';

/// 源显示名分流。
/// - 非隐藏源（用户自导入）：任何 flavor 都显真实源名。
/// - 隐藏预置源：厕所版显真实源名；小屋 owner/clean 仍只露「内置源」。
String displayNameFor({
  required String name,
  required bool hidden,
  bool toiletBuild = kToiletBuildFromEnvironment,
}) {
  if (!hidden) return name;
  return toiletBuild ? name : kHiddenSourceLabel;
}

/// 地址尾缀分流：小屋侧隐藏源不露地址，厕所版可露真名对应的地址。
String addressTailFor({
  required String tail,
  required bool hidden,
  bool toiletBuild = kToiletBuildFromEnvironment,
}) {
  if (!hidden) return tail;
  return toiletBuild ? tail : '';
}

/// 来源标签分流，语义与 displayNameFor 对齐。
String originLabelFor({
  required String label,
  required bool hidden,
  bool toiletBuild = kToiletBuildFromEnvironment,
}) {
  if (!hidden) return label;
  return toiletBuild ? label : '内置';
}
