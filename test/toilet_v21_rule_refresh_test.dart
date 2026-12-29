/// 需求 7：包内新规则启动覆盖已种入隐藏源，通道幂等、只走注入接口。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_rule_refresh.dart';

/// 内存 fake：模拟主工程侧的隐藏源读写，不碰任何源文件。
class _FakeSink implements RuleRefreshSink {
  final Map<String, int> versions = <String, int>{};
  final List<String> written = <String>[];

  @override
  Future<void> overwrite(String sourceId, Map<String, Object?> rule) async {
    written.add(sourceId);
    versions[sourceId] = (rule['_version'] as int?) ?? 1;
  }

  @override
  Future<int> currentVersion(String sourceId) async => versions[sourceId] ?? 0;
}

ToiletRule _rule(String id, int version) => ToiletRule(
      sourceId: id,
      version: version,
      rule: <String, Object?>{'_version': version, 'explore': '$id-rule'},
    );

void main() {
  test('启动刷新覆盖版本更高的规则', () async {
    final sink = _FakeSink();
    final channel = ToiletRuleRefreshChannel(sink);
    final n = await channel.refreshAtStartup(<ToiletRule>[
      _rule('novel-a', 1),
      _rule('novel-b', 2),
    ]);
    expect(n, 2);
    expect(sink.written, <String>['novel-a', 'novel-b']);
    expect(channel.appliedCount, 2);
    expect(channel.isApplied('novel-a'), isTrue);
  });

  test('重复刷新幂等，同源只取包内第一条', () async {
    final sink = _FakeSink();
    final channel = ToiletRuleRefreshChannel(sink);
    final rules = <ToiletRule>[_rule('novel-a', 2), _rule('novel-a', 9)];
    expect(await channel.refreshAtStartup(rules), 1);
    expect(sink.written, <String>['novel-a']);
    expect(await channel.refreshAtStartup(rules), 0);
    expect(sink.written, <String>['novel-a']);
  });

  test('无新规则时不动已种入源', () async {
    final sink = _FakeSink();
    sink.versions['novel-a'] = 5;
    final channel = ToiletRuleRefreshChannel(sink);
    expect(await channel.refreshAtStartup(<ToiletRule>[_rule('novel-a', 3)]), 0);
    expect(sink.written, isEmpty);
  });

  test('空包内规则：覆盖数为 0', () async {
    final sink = _FakeSink();
    expect(
      await ToiletRuleRefreshChannel(sink)
          .refreshAtStartup(const <ToiletRule>[]),
      0,
    );
    expect(sink.written, isEmpty);
  });
}
