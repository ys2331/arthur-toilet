/// arthur厕所 2.1 需求 1：搜书手动验证区默认收起的一条横条 + 展开。
/// 只做状态与文案逻辑：展开才露逐源验证入口，验证流程本身不变；
/// 结果列表优先占屏由主工程布局负责（小屋共用组件按 flavor 分流受益）。
library;

/// 横条文案：N 个源需验证；0 个源时不显示横条（返回空串）。
String verificationBannerLabel(int pendingCount) {
  if (pendingCount <= 0) return '';
  return '$pendingCount 个源需验证';
}

enum VerificationBannerMode { collapsed, expanded }

/// 手动验证区状态机，默认收起。
class VerificationBannerState {
  VerificationBannerState({
    this.pendingCount = 0,
    VerificationBannerMode? initialMode,
  }) : _mode = initialMode ?? VerificationBannerMode.collapsed;

  final int pendingCount;
  VerificationBannerMode _mode;

  VerificationBannerMode get mode => _mode;
  bool get isExpanded => _mode == VerificationBannerMode.expanded;
  bool get isCollapsed => _mode == VerificationBannerMode.collapsed;

  /// 逐源验证入口只在展开时出现。
  bool get showsPerSourceEntries => isExpanded;

  /// 0 个源时横条整个不显示。
  bool get showsBanner => pendingCount > 0;
  String get label => verificationBannerLabel(pendingCount);

  void expand() => _mode = VerificationBannerMode.expanded;
  void collapse() => _mode = VerificationBannerMode.collapsed;
  void toggle() => isExpanded ? collapse() : expand();
}
