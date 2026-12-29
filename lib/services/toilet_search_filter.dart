/// arthur厕所 2.1 需求 9：搜索排除 AI 生成。
/// 默认开启、记住偏好、站内搜索语法拼排除标签；只产出查询串，不改主工程搜索流程。
library;

import 'package:shared_preferences/shared_preferences.dart';

const bool kDefaultExcludeAiGenerated = true;

/// 站内排除语法的操作符（主工程若用别的语法，注入 excludeOperator 覆盖）。
const String kDefaultExcludeOperator = '-';

/// 默认排除标签集合。
const List<String> kAiGeneratedExcludeTags = <String>[
  'AI生成',
  'AI生成图',
  'AI绘图',
];

/// 偏好存储，key 沿用 toilet- 前缀；默认开（没存过就返回 true）。
class SearchFilterPrefs {
  SearchFilterPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const String excludeAiKey = 'toilet-search-exclude-ai';

  static Future<SearchFilterPrefs> load() async =>
      SearchFilterPrefs(await SharedPreferences.getInstance());

  bool get excludeAiGenerated =>
      _prefs.getBool(excludeAiKey) ?? kDefaultExcludeAiGenerated;

  Future<void> setExcludeAiGenerated(bool value) async {
    await _prefs.setBool(excludeAiKey, value);
  }
}

/// 把关键词与排除标签拼成站内搜索串。
/// 标签去重、去空；关闭开关时不拼任何标签；关键词为空则返回空串。
String buildExcludedSearchQuery(
  String keyword, {
  bool excludeAiGenerated = kDefaultExcludeAiGenerated,
  Iterable<String> excludeTags = kAiGeneratedExcludeTags,
  String excludeOperator = kDefaultExcludeOperator,
}) {
  final kw = keyword.trim();
  if (kw.isEmpty) return '';
  if (!excludeAiGenerated) return kw;
  final seen = <String>{};
  final parts = <String>[kw];
  for (final raw in excludeTags) {
    final tag = raw.trim();
    if (tag.isEmpty || !seen.add(tag)) continue;
    parts.add('$excludeOperator$tag');
  }
  return parts.join(' ');
}

/// 当前生效的排除标签（供设置页展示，不参与拼接逻辑）。
List<String> activeExcludeTags({
  bool excludeAiGenerated = kDefaultExcludeAiGenerated,
  Iterable<String> excludeTags = kAiGeneratedExcludeTags,
}) {
  if (!excludeAiGenerated) return <String>[];
  final seen = <String>{};
  final out = <String>[];
  for (final raw in excludeTags) {
    final tag = raw.trim();
    if (tag.isEmpty || !seen.add(tag)) continue;
    out.add(tag);
  }
  return List<String>.unmodifiable(out);
}
