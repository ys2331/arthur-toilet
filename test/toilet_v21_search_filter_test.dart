/// 需求 9：搜索排除 AI 生成，默认开、记偏好、拼站内排除标签语法。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yayahouse/services/toilet_search_filter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('默认开：关键词拼排除标签，标签去重去空', () {
    final q = buildExcludedSearchQuery(' 番号 ');
    expect(q, startsWith('番号'));
    expect(q, contains('-AI生成'));
    // 精确 token 计数：默认标签含 -AI生成图，子串判断会误报重复。
    expect(q.split(' ').where((t) => t == '-AI生成').length, 1);
    expect(activeExcludeTags(), isNotEmpty);
    expect(
      buildExcludedSearchQuery(
        'abc',
        excludeTags: const <String>['AI生成', ' AI生成 ', '', 'AI绘图'],
      ),
      'abc -AI生成 -AI绘图',
    );
  });

  test('关闭开关后不拼任何标签', () {
    expect(buildExcludedSearchQuery('番号', excludeAiGenerated: false), '番号');
    expect(activeExcludeTags(excludeAiGenerated: false), isEmpty);
  });

  test('自定义站内排除语法操作符', () {
    expect(
      buildExcludedSearchQuery(
        'abc',
        excludeTags: const <String>['AI生成'],
        excludeOperator: 'exclude:',
      ),
      'abc exclude:AI生成',
    );
  });

  test('空关键词返回空串', () {
    expect(buildExcludedSearchQuery('   '), isEmpty);
  });

  test('偏好默认开，写入后记住，可关闭', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SearchFilterPrefs.load();
    expect(kDefaultExcludeAiGenerated, isTrue);
    expect(prefs.excludeAiGenerated, isTrue);
    await prefs.setExcludeAiGenerated(false);
    expect((await SearchFilterPrefs.load()).excludeAiGenerated, isFalse);
    await prefs.setExcludeAiGenerated(true);
    expect((await SearchFilterPrefs.load()).excludeAiGenerated, isTrue);
  });
}
