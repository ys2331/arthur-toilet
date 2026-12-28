/// arthur厕所版 v1.1：独立包名/图标/数据，视频/漫画/小说/磁力四入口
/// + 追番（樱花隐藏预置）+ 源导入 + 进入密码 + 历史。
/// 已有源包作 UI 层隐藏预置（只露「内置源」），全页强制黑。
/// 小屋保持干净，两边数据互不相通。
library;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../services/toilet_services.dart';
import 'manga_page.dart';
import 'reader_page.dart';
import 'sakura_anime_page.dart';
import 'source_import_page.dart';
import 'toilet_lock_page.dart';
import 'toilet_magnet_page.dart';
import 'video_page.dart';

class ToiletApp extends StatefulWidget {
  const ToiletApp({super.key, required this.state, this.settings});
  final AppState state;

  /// 测试可注入；生产启动时从 prefs 加载。
  final ToiletSettings? settings;

  @override
  State<ToiletApp> createState() => _ToiletAppState();
}

class _ToiletAppState extends State<ToiletApp> {
  ToiletSettings? _settings;

  @override
  void initState() {
    super.initState();
    // 全黑：厕所版恒 black 色板，子页面（小说书架/阅读）不再白。
    widget.state.themeId = 'black';
    _settings = widget.settings;
    if (_settings == null) {
      ToiletSettings.load().then((s) {
        if (mounted) setState(() => _settings = s);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return MaterialApp(
      title: 'arthur厕所',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF111111),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2DD4BF),
          brightness: Brightness.dark,
          surface: const Color(0xFF1C1C1C),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF111111),
          foregroundColor: Color(0xFFF2F2F2),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Color(0xFF17171C),
          indicatorColor: Color(0xFF134E4A),
        ),
        dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF1C1C1C)),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Color(0xFF1C1C1C),
        ),
      ),
      home: settings == null
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : ToiletLockGate(
              settings: settings,
              child: ToiletShell(state: widget.state, settings: settings),
            ),
    );
  }
}

class ToiletShell extends StatefulWidget {
  const ToiletShell({
    super.key,
    required this.state,
    required this.settings,
    this.pageOverrides,
  });
  final AppState state;
  final ToiletSettings settings;

  /// 测试可替换四入口页面（真实 tap 切换验证）；生产恒 null。
  final List<Widget>? pageOverrides;

  @override
  State<ToiletShell> createState() => _ToiletShellState();
}

class _ToiletShellState extends State<ToiletShell> {
  int _index = 0;

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ToiletSettingsPage(settings: widget.settings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages =
        widget.pageOverrides ??
        <Widget>[
          VideoPage(state: widget.state),
          MangaPage(state: widget.state),
          ReaderPage(state: widget.state),
          ToiletMagnetPage(
            settings: widget.settings,
            onOpenSettings: _openSettings,
          ),
        ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('arthur厕所'),
        actions: [
          IconButton(
            tooltip: '追番',
            icon: const Icon(Icons.live_tv_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SakuraAnimePage(state: widget.state),
              ),
            ),
          ),
          IconButton(
            tooltip: '最近看过',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ToiletHistoryPage(state: widget.state),
              ),
            ),
          ),
          IconButton(
            tooltip: '导入源',
            icon: const Icon(Icons.library_add_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SourceImportPage(state: widget.state),
              ),
            ),
          ),
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_rounded),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.movie_rounded), label: '视频'),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_rounded),
            label: '漫画',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_rounded),
            label: '小说',
          ),
          NavigationDestination(icon: Icon(Icons.link_rounded), label: '磁力'),
        ],
      ),
    );
  }
}
