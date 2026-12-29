/// arthur厕所 2.1 需求 7：成人小说源发现页规则刷新通道。
/// 包内新规则启动时覆盖已种入的隐藏源；本片段只写通用通道接口，
/// 不寻找、不提交任何隐藏源文件，具体实现由主工程注入。
library;

/// 一条声明式规则（内容由主工程源包提供，片段只透传）。
class ToiletRule {
  const ToiletRule({
    required this.sourceId,
    required this.version,
    required this.rule,
  });

  final String sourceId;
  final int version;
  final Map<String, Object?> rule;
}

/// 覆盖已种入源的接口；主工程接隐藏源，片段不碰源文件。
abstract class RuleRefreshSink {
  Future<void> overwrite(String sourceId, Map<String, Object?> rule);
  Future<int> currentVersion(String sourceId);
}

/// 启动时刷新通道：包内规则版本更高才覆盖，幂等可重复调用。
class ToiletRuleRefreshChannel {
  ToiletRuleRefreshChannel(this.sink);

  final RuleRefreshSink sink;
  final Set<String> _applied = <String>{};

  int get appliedCount => _applied.length;
  bool isApplied(String sourceId) => _applied.contains(sourceId);

  Future<int> refreshAtStartup(Iterable<ToiletRule> packageRules) async {
    var overwritten = 0;
    final seen = <String>{};
    for (final r in packageRules) {
      // 同源只取包内第一条，不重复覆盖。
      if (!seen.add(r.sourceId)) continue;
      final current = await sink.currentVersion(r.sourceId);
      if (current >= r.version) continue;
      await sink.overwrite(r.sourceId, r.rule);
      _applied.add(r.sourceId);
      overwritten++;
    }
    return overwritten;
  }
}
