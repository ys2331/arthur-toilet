/// arthur厕所 v1.1 真实 tap 测试：首次设 PIN（开关开/关）、
/// 冷启动与回前台锁定、设置页拨开关验 PIN、磁力默认模板与
/// ØMagnet 两段式解析、隐藏源打码、小说页全黑。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yayahouse/core/app_state.dart';
import 'package:yayahouse/pages/reader_page.dart';
import 'package:yayahouse/pages/toilet_lock_page.dart';
import 'package:yayahouse/pages/toilet_magnet_page.dart';
import 'package:yayahouse/pages/toilet_page.dart';
import 'package:yayahouse/services/book_source.dart';
import 'package:yayahouse/services/manga_service.dart';
import 'package:yayahouse/services/toilet_services.dart';
import 'package:yayahouse/services/video_source.dart';
import 'package:yayahouse/widgets/house_widgets.dart';

Future<ToiletSettings> freshSettings([
  Map<String, Object> values = const {},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return ToiletSettings.load();
}

const String _searchHtml = '''
<table class="table table-hover file-list"><tbody>
<tr>
  <td class="result-title"><a href="/!lFvU"><mark>ubuntu</mark>-24.04-desktop.iso</a></td>
  <td class="result-meta"><div>6.2GB</div><div class="result-date">2026-08-07</div></td>
</tr>
<tr>
  <td class="result-title"><a href="/!k2Z1">ubuntu-22.04-desktop.iso</a></td>
  <td class="result-meta"><div>4.44GB</div><div class="result-date">2025-08-08</div></td>
</tr>
<tr>
  <td class="result-title"><a href="/!lFvU">重复行</a></td>
  <td class="result-meta"><div>6.2GB</div><div class="result-date">2026-08-07</div></td>
</tr>
</tbody></table>
''';

String _detailHtml(String hash) =>
    '<input id="input-magnet" class="form-control" type="text" '
    'value="magnet:?xt=urn:btih:$hash&amp;dn=ubuntu.iso" readonly/>';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('磁力模板：空值默认 ØMagnet，用户填的不覆盖，清空恢复默认', () async {
    final s = await freshSettings();
    expect(s.magnetTemplate, 'https://0mag.net/search?q={keyword}');
    expect(s.magnetTemplateIsDefault, isTrue);
    await s.setMagnetTemplate('https://example.invalid/s/{keyword}');
    expect(s.magnetTemplate, 'https://example.invalid/s/{keyword}');
    expect(s.magnetTemplateIsDefault, isFalse);
    await s.setMagnetTemplate('');
    expect(s.magnetTemplate, kDefaultMagnetTemplate);
    expect(
      buildMagnetSearchUri(s.magnetTemplate, 'Ubuntu').toString(),
      'https://0mag.net/search?q=Ubuntu',
    );
  });

  test('ØMagnet 两段式：搜索页命中解析 + 详情页取磁力 + 去重', () async {
    final hits = parseMagnetSearchHits(
      _searchHtml,
      Uri.parse('https://0mag.net/search?q=Ubuntu'),
    );
    expect(hits, hasLength(2));
    expect(hits.first.title, 'ubuntu-24.04-desktop.iso');
    expect(hits.first.size, '6.2GB');
    expect(hits.first.date, '2026-08-07');
    expect(hits.first.detailUrl.toString(), 'https://0mag.net/!lFvU');

    expect(
      extractMagnetFromDetail(_detailHtml('ABC123')),
      'magnet:?xt=urn:btih:ABC123&dn=ubuntu.iso',
    );

    final fetched = <String>[];
    final results = await resolveMagnetHits(hits, (uri) async {
      fetched.add(uri.path);
      return _detailHtml(uri.path == '/!lFvU' ? 'HASHONE' : 'HASHTWO');
    });
    expect(fetched, containsAll(<String>['/!lFvU', '/!k2Z1']));
    expect(results, hasLength(2));
    expect(results.first.infoHash, 'HASHONE');
    expect(results.first.size, '6.2GB');
  });

  testWidgets('磁力页真实 tap 搜索：两段式出结果，单点弹菜单', (tester) async {
    final settings = await freshSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToiletMagnetPage(
            settings: settings,
            fetcher: (uri) async {
              if (uri.path == '/search') return _searchHtml;
              return _detailHtml(uri.path == '/!lFvU' ? 'HASHONE' : 'HASHTWO');
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Ubuntu');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('ubuntu-24.04-desktop.iso'), findsOneWidget);
    expect(find.textContaining('6.2GB'), findsWidgets);
    await tester.tap(find.text('ubuntu-24.04-desktop.iso'));
    await tester.pumpAndSettle();
    expect(find.text('迅雷下载'), findsOneWidget);
    expect(find.text('查看详情'), findsOneWidget);
    expect(find.text('复制磁力链接'), findsOneWidget);
  });

  testWidgets('首次进：不查密码走设置，开关默认开，之后冷启动+回前台都锁', (tester) async {
    final settings = await freshSettings();
    expect(settings.pinSetupDone, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    expect(find.text('第一次进，先设个密码'), findsOneWidget);
    expect(find.text('厕所内容'), findsNothing);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1234');
    await tester.enterText(fields.at(1), '1234');
    await tester.tap(find.text('设置好，进入厕所'));
    await tester.pumpAndSettle();
    expect(find.text('厕所内容'), findsOneWidget);
    expect(settings.pinSetupDone, isTrue);
    expect(settings.requirePinEachEntry, isTrue);

    // 冷启动（新 gate，换 key 强制新 State）要输 PIN
    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          key: UniqueKey(),
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    expect(find.text('arthur厕所已锁定'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('解锁'));
    await tester.pumpAndSettle();
    expect(find.text('厕所内容'), findsOneWidget);
    // 回前台再锁
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('arthur厕所已锁定'), findsOneWidget);
  });

  testWidgets('首次设置关掉开关：以后直进，回前台不锁，PIN 保留', (tester) async {
    final settings = await freshSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '4321');
    await tester.enterText(fields.at(1), '4321');
    await tester.tap(find.text('设置好，进入厕所'));
    await tester.pumpAndSettle();
    expect(find.text('厕所内容'), findsOneWidget);
    expect(settings.requirePinEachEntry, isFalse);
    expect(settings.verifyPin('4321'), isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          key: UniqueKey(),
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    expect(find.text('厕所内容'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('厕所内容'), findsOneWidget);
    expect(find.text('arthur厕所已锁定'), findsNothing);
  });

  testWidgets('v1.0 已设 PIN 迁移：不走设置流程，直接锁定', (tester) async {
    final settings = await freshSettings();
    await settings.setPin('1234');
    // 模拟 v1.0 数据：只有盐+哈希，没有 setup 标记
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ToiletSettings.pinSetupDoneKey);
    await prefs.remove(ToiletSettings.pinRequireEachEntryKey);
    expect(settings.pinSetupDone, isTrue);
    expect(settings.requirePinEachEntry, isTrue);
    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    expect(find.text('arthur厕所已锁定'), findsOneWidget);
    expect(find.text('第一次进，先设个密码'), findsNothing);
  });

  testWidgets('设置页拨开关：先验当前 PIN，错 PIN 不生效', (tester) async {
    final settings = await freshSettings();
    await settings.completePinSetup('1234', requireEachEntry: true);
    await tester.pumpWidget(
      MaterialApp(home: ToiletSettingsPage(settings: settings)),
    );
    await tester.ensureVisible(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('输入当前 PIN'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '9999');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(settings.requirePinEachEntry, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1234');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(settings.requirePinEachEntry, isFalse);
  });

  test('隐藏预置源打码：三类源只露「内置源」，不露名称与地址', () {
    final video = VideoSource(
      id: 'v1',
      name: '某视频源',
      apiUrl: 'https://secret.example.com/api.php/provide/vod',
      hidden: true,
    );
    expect(video.displayName, '内置源');
    expect(video.addressTail, isEmpty);
    expect(video.originLabel, '内置');

    final book = BookSource(
      id: 'b1',
      name: '某书源',
      kind: BookSourceKind.legado,
      url: 'https://secret.example.com',
      hidden: true,
    );
    expect(book.displayName, '内置源');
    expect(book.addressTail, isEmpty);

    final manga = MangaSource(
      id: 'm1',
      name: '某漫画源',
      url: 'https://secret.example.com',
      ruleJson: const {},
      hidden: true,
    );
    expect(manga.displayName, '内置源');

    // 用户自导入源不受影响
    final mine = VideoSource(
      id: 'v2',
      name: '我导入的',
      apiUrl: 'https://mine.example.com/api',
    );
    expect(mine.displayName, contains('我导入的'));
    expect(mine.addressTail, isNotEmpty);
  });

  testWidgets('小说页全黑：厕所外壳强制 black 色板', (tester) async {
    final settings = await freshSettings();
    await settings.completePinSetup('1234', requireEachEntry: false);
    final state = AppState();
    expect(state.themeId, 'white');
    await tester.pumpWidget(ToiletApp(state: state, settings: settings));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(state.themeId, 'black');
    expect(state.colors.isDark, isTrue);
    await tester.tap(find.text('小说'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ReaderPage), findsOneWidget);
    final bg = tester.widget<HouseBackground>(
      find.descendant(
        of: find.byType(ReaderPage),
        matching: find.byType(HouseBackground),
      ),
    );
    expect(bg.colors.phoneMid.computeLuminance(), lessThan(0.05));
    expect(bg.colors.ink.computeLuminance(), greaterThan(0.5));
  });
}
