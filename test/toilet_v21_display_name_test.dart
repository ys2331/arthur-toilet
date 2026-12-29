/// 需求 6：源显示真名按 kToiletBuild 分流；小屋侧打码契约不被打破。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_display_name.dart';

void main() {
  test('厕所版隐藏预置源显真实源名', () {
    expect(displayNameFor(name: '某视频源', hidden: true, toiletBuild: true),
        '某视频源');
    expect(addressTailFor(tail: 'api.php/provide/vod', hidden: true,
        toiletBuild: true), 'api.php/provide/vod');
    expect(originLabelFor(label: '视频', hidden: true, toiletBuild: true), '视频');
  });

  test('小屋 owner/clean 隐藏源仍只露「内置源」，不露地址', () {
    expect(displayNameFor(name: '某视频源', hidden: true, toiletBuild: false),
        kHiddenSourceLabel);
    expect(addressTailFor(tail: 'api.php/provide/vod', hidden: true,
        toiletBuild: false), isEmpty);
    expect(originLabelFor(label: '视频', hidden: true, toiletBuild: false),
        '内置');
  });

  test('用户自导入源任何 flavor 都显真名', () {
    for (final build in <bool>[true, false]) {
      expect(displayNameFor(name: '我导入的', hidden: false, toiletBuild: build),
          '我导入的');
      expect(addressTailFor(tail: 'mine.example.com', hidden: false,
          toiletBuild: build), isNotEmpty);
    }
  });

  test('不传 toiletBuild 时走编译期默认值，与 v1.1 既有单测契约一致', () {
    // 无 --dart-define=TOILET_BUILD=true 的测试/小屋构建默认 false，
    // 结果仍是「内置源」；带 dart-define 的厕所构建才显真名。
    expect(
      displayNameFor(name: '某书源', hidden: true),
      kToiletBuildFromEnvironment ? '某书源' : '内置源',
    );
  });
}
