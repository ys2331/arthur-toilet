/// 需求 1：手动验证区默认收起横条「N 个源需验证」，展开才露逐源入口。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_verification_banner.dart';

void main() {
  test('横条文案与 0 源不显示', () {
    expect(verificationBannerLabel(3), '3 个源需验证');
    expect(verificationBannerLabel(1), '1 个源需验证');
    expect(verificationBannerLabel(0), isEmpty);
    expect(verificationBannerLabel(-1), isEmpty);
  });

  test('默认收起，逐源验证入口不露', () {
    final s = VerificationBannerState(pendingCount: 4);
    expect(s.mode, VerificationBannerMode.collapsed);
    expect(s.isCollapsed, isTrue);
    expect(s.isExpanded, isFalse);
    expect(s.showsBanner, isTrue);
    expect(s.label, '4 个源需验证');
    expect(s.showsPerSourceEntries, isFalse);
  });

  test('展开/收起往返，验证流程入口只在展开时出现', () {
    final s = VerificationBannerState(pendingCount: 2);
    s.expand();
    expect(s.showsPerSourceEntries, isTrue);
    s.collapse();
    expect(s.showsPerSourceEntries, isFalse);
    s.toggle();
    expect(s.showsPerSourceEntries, isTrue);
    s.toggle();
    expect(s.showsPerSourceEntries, isFalse);
  });

  test('0 个源时整条横条不占屏', () {
    final s = VerificationBannerState();
    expect(s.showsBanner, isFalse);
    expect(s.label, isEmpty);
    s.expand();
    expect(s.showsPerSourceEntries, isTrue); // 状态机仍可用，但 UI 不显示横条
    expect(s.showsBanner, isFalse);
  });

  test('可注入初始展开（便于主工程恢复用户上次状态）', () {
    final s = VerificationBannerState(
      pendingCount: 5,
      initialMode: VerificationBannerMode.expanded,
    );
    expect(s.isExpanded, isTrue);
    expect(s.showsPerSourceEntries, isTrue);
  });
}
