/// arthur厕所 v1.0 应用锁 + 设置页 + 历史页。
/// PIN 设置/修改/关闭（哈希存储见 toilet_services），启动与回前台锁定。
/// 最近任务模糊预览由原生 FLAG_SECURE 负责（toilet flavor，见 MainActivity）。
library;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../services/manga_service.dart';
import '../services/toilet_services.dart';
import '../services/video_history.dart';

/// 应用锁门：PIN 已开启时启动先锁，回前台（paused 后 resumed）再锁。
class ToiletLockGate extends StatefulWidget {
  const ToiletLockGate({
    super.key,
    required this.settings,
    required this.child,
  });

  final ToiletSettings settings;
  final Widget child;

  @override
  State<ToiletLockGate> createState() => _ToiletLockGateState();
}

class _ToiletLockGateState extends State<ToiletLockGate>
    with WidgetsBindingObserver {
  late bool _locked = widget.settings.pinEnabled;
  bool _wentBackground = false;
  final TextEditingController _pin = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pin.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wentBackground = true;
    } else if (state == AppLifecycleState.resumed && _wentBackground) {
      _wentBackground = false;
      if (widget.settings.pinEnabled && !_locked) {
        setState(() {
          _locked = true;
          _pin.clear();
          _error = null;
        });
      }
    }
  }

  void _unlock() {
    if (widget.settings.verifyPin(_pin.text.trim())) {
      setState(() {
        _locked = false;
        _pin.clear();
        _error = null;
      });
    } else {
      setState(() => _error = 'PIN 不对，再试一次');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_locked) return widget.child;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_rounded, size: 48),
              const SizedBox(height: 16),
              const Text(
                'arthur厕所已锁定',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _unlock(),
                decoration: InputDecoration(
                  hintText: '输入 PIN',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _unlock, child: const Text('解锁')),
            ],
          ),
        ),
      ),
    );
  }
}

/// 厕所版设置：磁力搜索地址模板 + 应用锁 PIN 管理。
class ToiletSettingsPage extends StatefulWidget {
  const ToiletSettingsPage({super.key, required this.settings});

  final ToiletSettings settings;

  @override
  State<ToiletSettingsPage> createState() => _ToiletSettingsPageState();
}

class _ToiletSettingsPageState extends State<ToiletSettingsPage> {
  late final TextEditingController _template = TextEditingController(
    text: widget.settings.magnetTemplate,
  );

  @override
  void dispose() {
    _template.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<String?> _askPin(String title, {String hint = '至少 4 位数字'}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  bool _validPin(String? pin) =>
      pin != null && pin.length >= 4 && RegExp(r'^\d+$').hasMatch(pin);

  Future<void> _setOrChangePin() async {
    final s = widget.settings;
    if (s.pinEnabled) {
      final old = await _askPin('输入当前 PIN', hint: '当前 PIN');
      if (!mounted) return;
      if (old == null) return;
      if (!s.verifyPin(old)) {
        _toast('当前 PIN 不对');
        return;
      }
    }
    final pin = await _askPin(s.pinEnabled ? '设置新 PIN' : '设置 PIN');
    if (!mounted) return;
    if (!_validPin(pin)) {
      if (pin != null) _toast('PIN 至少 4 位数字');
      return;
    }
    final again = await _askPin('再输入一次确认');
    if (!mounted) return;
    if (again != pin) {
      _toast('两次输入不一致');
      return;
    }
    await s.setPin(pin!);
    if (!mounted) return;
    setState(() {});
    _toast('应用锁已开启');
  }

  Future<void> _disablePin() async {
    final old = await _askPin('输入当前 PIN 关闭应用锁', hint: '当前 PIN');
    if (!mounted) return;
    if (old == null) return;
    if (!widget.settings.verifyPin(old)) {
      _toast('当前 PIN 不对');
      return;
    }
    await widget.settings.clearPin();
    if (!mounted) return;
    setState(() {});
    _toast('应用锁已关闭');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('厕所设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '磁力搜索源（0magnet）',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            '零预置：地址由你自己填。模板里用 {keyword} 表示关键词位置，'
            '例如 https://你的搜索站/search/{keyword}（示例域名不可用，'
            '请填你自己的地址）。留空即未配置。',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _template,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: '搜索地址模板，含 {keyword}',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              await s.setMagnetTemplate(_template.text);
              if (mounted) {
                setState(() {});
                _toast(s.magnetConfigured ? '磁力搜索地址已保存' : '已清空，磁力搜索未配置');
              }
            },
            child: const Text('保存搜索地址'),
          ),
          const Divider(height: 40),
          const Text(
            '应用锁',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            s.pinEnabled
                ? '已开启：启动与回前台要输入 PIN，最近任务预览已模糊（FLAG_SECURE）。'
                : '未开启。开启后启动与回前台要输入 PIN；'
                      '最近任务预览始终模糊（FLAG_SECURE）。',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton(
                onPressed: _setOrChangePin,
                child: Text(s.pinEnabled ? '修改 PIN' : '设置 PIN'),
              ),
              if (s.pinEnabled) ...[
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: _disablePin,
                  child: const Text('关闭应用锁'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 最小历史列表：视频观看记录 + 漫画书架最近阅读 + 小说最近阅读。
/// 书架本身在漫画/小说入口内，这里只聚合「最近看过」便于续看确认。
class ToiletHistoryPage extends StatefulWidget {
  const ToiletHistoryPage({super.key, required this.state});

  final AppState state;

  @override
  State<ToiletHistoryPage> createState() => _ToiletHistoryPageState();
}

class _ToiletHistoryPageState extends State<ToiletHistoryPage> {
  @override
  void initState() {
    super.initState();
    VideoHistoryService.instance.load().then((_) {
      if (mounted) setState(() {});
    });
    MangaService.instance.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final videos = VideoHistoryService.instance.records;
    final mangas = MangaService.instance.shelf
        .where((e) => e.lastReadAt > 0)
        .toList();
    final books = widget.state.books.where((b) => b.lastReadAt > 1).toList()
      ..sort((a, b) => b.lastReadAt.compareTo(a.lastReadAt));
    final empty = videos.isEmpty && mangas.isEmpty && books.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('最近看过')),
      body: empty
          ? const Center(child: Text('还没有历史，导入源看点东西就会出现在这里'))
          : ListView(
              children: [
                if (videos.isNotEmpty) ...[
                  const ListTile(title: Text('视频')),
                  for (final r in videos.take(30))
                    ListTile(
                      leading: const Icon(Icons.movie_rounded),
                      title: Text(r.title),
                      subtitle: Text(
                        [
                          r.episodeName,
                          r.sourceName,
                        ].where((s) => s.isNotEmpty).join(' · '),
                      ),
                    ),
                ],
                if (mangas.isNotEmpty) ...[
                  const ListTile(title: Text('漫画')),
                  for (final e in mangas.take(30))
                    ListTile(
                      leading: const Icon(Icons.auto_stories_rounded),
                      title: Text(e.title),
                      subtitle: Text('读到第 ${e.progressChapter + 1} 话'),
                    ),
                ],
                if (books.isNotEmpty) ...[
                  const ListTile(title: Text('小说')),
                  for (final b in books.take(30))
                    ListTile(
                      leading: const Icon(Icons.menu_book_rounded),
                      title: Text(b.title),
                      subtitle: Text('${b.chapterCount} 章'),
                    ),
                ],
              ],
            ),
    );
  }
}
