/// arthur厕所 v1.0 真实 tap 测试：四入口切换、磁力未配置提示、
/// 单点结果底部菜单三操作、应用锁设置与解锁、历史入口可达。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yayahouse/core/app_state.dart';
import 'package:yayahouse/pages/toilet_lock_page.dart';
import 'package:yayahouse/pages/toilet_magnet_page.dart';
import 'package:yayahouse/pages/toilet_page.dart';
import 'package:yayahouse/services/toilet_services.dart';

Future<ToiletSettings> freshSettings() async {
  SharedPreferences.setMockInitialValues({});
  return ToiletSettings.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('磁力解析：通用 HTML 提取链接/标题/大小并去重', () {
    const html = '''
      <div><a href="magnet:?xt=urn:btih:ABC123&dn=Test%20Movie">下载</a>
      <span>1.5 GB</span><span>2026-12-01</span></div>
      <a href="magnet:?xt=urn:btih:ABC123&dn=Dup">dup</a>
      <a href="magnet:?xt=urn:btih:DEF456">Second Title</a> 700 MB
    ''';
    final r = parseMagnetResults(html);
    expect(r, hasLength(2));
    expect(r.first.title, 'Test Movie');
    expect(r.first.size, '1.5 GB');
    expect(r.first.date, '2026-12-01');
    expect(r.first.infoHash, 'ABC123');
    expect(r.last.title, 'Second Title');
  });

  test('搜索模板：未配置返回 null，占位符与追加两种拼法', () {
    expect(buildMagnetSearchUri('', 'abc'), isNull);
    expect(
      buildMagnetSearchUri(
        'https://example.invalid/s/{keyword}',
        'a b',
      ).toString(),
      'https://example.invalid/s/a+b',
    );
    expect(
      buildMagnetSearchUri('https://example.invalid/s', 'abc').toString(),
      'https://example.invalid/s/abc',
    );
    expect(thunderUrl('magnet:?xt=urn:btih:X'), startsWith('thunder://'));
  });

  testWidgets('四入口真实 tap 切换 + 历史入口可达', (tester) async {
    final settings = await freshSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: ToiletShell(
          state: AppState(),
          settings: settings,
          pageOverrides: const [
            Text('视频页占位'),
            Text('漫画页占位'),
            Text('小说页占位'),
            Text('磁力页占位'),
          ],
        ),
      ),
    );
    expect(find.text('视频页占位'), findsOneWidget);
    await tester.tap(find.text('漫画'));
    await tester.pumpAndSettle();
    expect(find.text('漫画页占位'), findsOneWidget);
    await tester.tap(find.text('小说'));
    await tester.pumpAndSettle();
    expect(find.text('小说页占位'), findsOneWidget);
    await tester.tap(find.text('磁力'));
    await tester.pumpAndSettle();
    expect(find.text('磁力页占位'), findsOneWidget);
    await tester.tap(find.text('视频'));
    await tester.pumpAndSettle();
    expect(find.text('视频页占位'), findsOneWidget);
    // 历史入口
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    expect(find.text('最近看过'), findsOneWidget);
  });

  testWidgets('磁力默认模板：不用配置就能搜（v1.1 默认 ØMagnet）', (tester) async {
    final settings = await freshSettings();
    expect(settings.magnetTemplate, kDefaultMagnetTemplate);
    expect(settings.magnetTemplateIsDefault, isTrue);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ToiletMagnetPage(settings: settings)),
      ),
    );
    expect(find.text('输入关键词，点搜索'), findsOneWidget);
    expect(find.text('磁力搜索源还没配置'), findsNothing);
  });

  testWidgets('单点结果弹底部菜单：迅雷/详情/复制三操作', (tester) async {
    final settings = await freshSettings();
    await settings.setMagnetTemplate('https://example.invalid/s/{keyword}');
    final launched = <Uri>[];
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    const result = MagnetResult(
      title: 'Test Movie',
      magnet: 'magnet:?xt=urn:btih:ABC123&dn=Test%20Movie',
      size: '1.5 GB',
      date: '2026-12-01',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToiletMagnetPage(
            settings: settings,
            initialResults: const [result],
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    // 1) 迅雷下载
    await tester.tap(find.text('Test Movie'));
    await tester.pumpAndSettle();
    expect(find.text('迅雷下载'), findsOneWidget);
    expect(find.text('查看详情'), findsOneWidget);
    expect(find.text('复制磁力链接'), findsOneWidget);
    await tester.tap(find.text('迅雷下载'));
    await tester.pumpAndSettle();
    expect(launched, hasLength(1));
    expect(launched.first.scheme, 'thunder');
    // 2) 查看详情
    await tester.tap(find.text('Test Movie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('查看详情'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1.5 GB'), findsWidgets);
    expect(find.textContaining('ABC123'), findsWidgets);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    // 3) 复制磁力链接
    await tester.tap(find.text('Test Movie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制磁力链接'));
    await tester.pumpAndSettle();
    expect(copied, result.magnet);
  });

  testWidgets('应用锁：设置 PIN（哈希存储）→ 锁定 → 错 PIN 拒绝 → 解锁 → 回前台再锁', (tester) async {
    final settings = await freshSettings();
    await tester.pumpWidget(
      MaterialApp(home: ToiletSettingsPage(settings: settings)),
    );
    await tester.ensureVisible(find.text('设置 PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置 PIN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1234');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '1234');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(settings.pinEnabled, isTrue);
    // 明文不落盘：prefs 里只有盐+哈希
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ToiletSettings.pinHashKey), isNot('1234'));
    expect(prefs.getString(ToiletSettings.pinHashKey)!.length, 64);

    await tester.pumpWidget(
      MaterialApp(
        home: ToiletLockGate(
          settings: settings,
          child: const Scaffold(body: Text('厕所内容')),
        ),
      ),
    );
    expect(find.text('arthur厕所已锁定'), findsOneWidget);
    expect(find.text('厕所内容'), findsNothing);
    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.text('解锁'));
    await tester.pumpAndSettle();
    expect(find.text('PIN 不对，再试一次'), findsOneWidget);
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
}
