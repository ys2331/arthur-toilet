/// 需求 2：厕所视频页只放成人源，去掉「追剧小屋」通用源入口，
/// 顶部切换条含待接入占位，默认进成人源专属页；小屋视频页不变。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_display_name.dart';
import 'package:yayahouse/services/toilet_video_sources.dart';

const List<AdultVideoSource> _sources = <AdultVideoSource>[
  AdultVideoSource(id: 'adult-1', name: '成人源A'),
  AdultVideoSource(id: kHouseVideoEntryId, name: kHouseVideoEntryLabel),
  AdultVideoSource(id: 'general-1', name: '通用源', isAdult: false),
  AdultVideoSource(id: 'adult-2', name: '成人源B'),
  AdultVideoSource(id: 'adult-1', name: '成人源A重复'),
];

void main() {
  test('厕所版切换条：现有成人源 + 待接入占位，无通用源入口', () {
    final tabs = buildToiletVideoTabs(_sources, toiletBuild: true);
    expect(tabs.map((t) => t.id), <String>['adult-1', 'adult-2', kPlaceholderTabId]);
    expect(tabs.last.placeholder, isTrue);
    expect(tabs.last.label, '待接入');
    expect(tabs.any((t) => t.label == kHouseVideoEntryLabel), isFalse);
    expect(tabs.any((t) => t.label == '通用源'), isFalse);
  });

  test('视频 tab 默认进第一个成人源专属页；无成人源时落占位', () {
    expect(defaultToiletVideoTabId(buildToiletVideoTabs(_sources, toiletBuild: true)),
        'adult-1');
    expect(
      defaultToiletVideoTabId(buildToiletVideoTabs(const <AdultVideoSource>[],
          toiletBuild: true)),
      kPlaceholderTabId,
    );
  });

  test('小屋 owner/clean 不参与，视频页不变', () {
    expect(buildToiletVideoTabs(_sources, toiletBuild: false), isEmpty);
  });

  test('不传 toiletBuild 时按编译期默认值分流', () {
    expect(buildToiletVideoTabs(_sources).isNotEmpty,
        kToiletBuildFromEnvironment);
  });

  test('占位文案可自定义', () {
    final tabs = buildToiletVideoTabs(
      const <AdultVideoSource>[],
      toiletBuild: true,
      placeholderLabel: '更多源敬请期待',
    );
    expect(tabs.single.label, '更多源敬请期待');
  });
}
