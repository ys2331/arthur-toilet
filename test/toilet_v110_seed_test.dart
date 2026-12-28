/// arthur厕所 v1.1 隐藏预置源种子测试：首次种入源包并打码、
/// 重复种入不新增、删掉不复活。独立文件避免单例状态串扰。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yayahouse/services/book_source.dart';
import 'package:yayahouse/services/default_source_seed.dart';
import 'package:yayahouse/services/manga_service.dart';
import 'package:yayahouse/services/video_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('隐藏预置：种入源包、三类打码、删了不复活', () async {
    SharedPreferences.setMockInitialValues({});
    final added = await DefaultSourceSeed.seedToiletHiddenSources(
      forceForTest: true,
    );
    // 源包：视频通用 10（樱花专属不进通用列表）+ 小说 2
    // （第 3 个小说源同站去重）+ 漫画 0（schema 不兼容且
    // 源文件自带结论页图 CDN 403 不建议默认启用，不假装种上）
    expect(added, greaterThanOrEqualTo(10));

    final hiddenVideos = VideoSourceService.instance.sources
        .where((s) => s.hidden)
        .toList();
    expect(hiddenVideos, isNotEmpty);
    for (final s in hiddenVideos) {
      expect(s.displayName, '内置源');
      expect(s.addressTail, isEmpty);
    }
    final hiddenBooks = BookSourceService.instance.sources
        .where((s) => s.hidden)
        .toList();
    expect(hiddenBooks, isNotEmpty);
    for (final s in hiddenBooks) {
      expect(s.displayName, '内置源');
      expect(s.addressTail, isEmpty);
    }
    final hiddenMangas = MangaService.instance.sources
        .where((s) => s.hidden)
        .toList();
    for (final s in hiddenMangas) {
      expect(s.displayName, '内置源');
    }

    // 重复种入不新增
    final again = await DefaultSourceSeed.seedToiletHiddenSources(
      forceForTest: true,
    );
    expect(again, 0);

    // 删掉一个隐藏视频源，再种不复活
    final victim = hiddenVideos.first;
    await VideoSourceService.instance.remove(victim);
    final third = await DefaultSourceSeed.seedToiletHiddenSources(
      forceForTest: true,
    );
    expect(third, 0);
    expect(
      VideoSourceService.instance.sources.any((s) => s.id == victim.id),
      isFalse,
    );
  });
}
