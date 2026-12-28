/// arthur厕所 v1.1 应用锁 + 设置页 + 历史页。
/// 第一次进不查密码、走设置 PIN 并选「以后每次进入要不要密码」；
/// 开关开 = 冷启动与回前台都验，关 = 直进但 PIN 保留。
/// 截图已放行（无 FLAG_SECURE）；最近任务预览由原生
/// setRecentsScreenshotEnabled(false) 在 Android 13+ 关闭。
library;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../services/manga_service.dart';
import '../services/toilet_services.dart';
import '../services/video_history.dart';

bool _validPin(String pin) => pin.length >= 4 && RegExp(r'^\d+$').hasMatch(pin);

/// 应用锁门：未完成首次设置 → 设置流程；已设置且开关开 →
/// 启动先锁、回前台再锁；开关关 → 直进。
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
  late bool _needsSetup = !widget.settings.pinSetupDone;
  late bool _locked =
      !_needsSetup &&
      widget.settings.pinEnabled &&
      widget.settings.requirePinEachEntry;
  bool _wentBackground = false;
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _pinAgain = TextEditingController();
  bool _requireEachEntry = true;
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
    _pinAgain.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wentBackground = true;
    } else if (state == AppLifecycleState.resumed && _wentBackground) {
      _wentBackground = false;
      final s = widget.settings;
      if (!_needsSetup && s.pinEnabled && s.requirePinEachEntry && !_locked) {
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

  Future<void> _finishSetup() async {
    final pin = _pin.text.trim();
    if (!_validPin(pin)) {
      setState(() => _error = 'PIN 至少 4 位数字');
      return;
    }
    if (_pinAgain.text.trim() != pin) {
      setState(() => _error = '两次输入不一致');
      return;
    }
    await widget.settings.completePinSetup(
      pin,
      requireEachEntry: _requireEachEntry,
    );
    if (!mounted) return;
    setState(() {
      _needsSetup = false;
      _locked = false;
      _pin.clear();
      _pinAgain.clear();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_needsSetup) return _setupScaffold();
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

  Widget _setupScaffold() {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.lock_person_rounded, size: 48),
              const SizedBox(height: 16),
              const Text(
                '第一次进，先设个密码',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                '这次不用输密码。设好之后，要不要每次进都输，你说了算。',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  hintText: '设置 PIN（至少 4 位数字）',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pinAgain,
                obscureText: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _finishSetup(),
                decoration: InputDecoration(
                  hintText: '再输入一次确认',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('以后每次进入都要输密码'),
                subtitle: const Text('冷启动和切回来都要输；关掉就直进，密码保留'),
                value: _requireEachEntry,
                onChanged: (v) => setState(() => _requireEachEntry = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _finishSetup,
                child: const Text('设置好，进入厕所'),
              ),
              const SizedBox(height: 12),
              const Text(
                '忘记 PIN 没有后门，只能清应用数据重来，记牢一点。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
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

  /// 验当前 PIN（改 PIN / 拨开关前都要过这一关）。
  Future<bool> _verifyCurrentPin() async {
    final old = await _askPin('输入当前 PIN', hint: '当前 PIN');
    if (!mounted || old == null) return false;
    if (!widget.settings.verifyPin(old)) {
      _toast('当前 PIN 不对');
      return false;
    }
    return true;
  }

  Future<void> _setOrChangePin() async {
    final s = widget.settings;
    if (s.pinEnabled && !await _verifyCurrentPin()) return;
    if (!mounted) return;
    final pin = await _askPin(s.pinEnabled ? '设置新 PIN' : '设置 PIN');
    if (!mounted) return;
    if (pin == null || !_validPin(pin)) {
      if (pin != null) _toast('PIN 至少 4 位数字');
      return;
    }
    final again = await _askPin('再输入一次确认');
    if (!mounted) return;
    if (again != pin) {
      _toast('两次输入不一致');
      return;
    }
    await s.setPin(pin);
    if (!mounted) return;
    setState(() {});
    _toast('PIN 已保存');
  }

  Future<void> _toggleRequireEachEntry(bool value) async {
    if (!await _verifyCurrentPin()) {
      if (mounted) setState(() {});
      return;
    }
    await widget.settings.setRequirePinEachEntry(value);
    if (!mounted) return;
    setState(() {});
    _toast(value ? '以后每次进入都要输 PIN' : '以后直进，PIN 保留');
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
          Text(
            s.magnetTemplateIsDefault
                ? '已默认 ØMagnet（0mag.net），不用填就能搜。'
                      '想换站就改下面的模板，{keyword} 是关键词位置；'
                      '清空保存即恢复默认。'
                : '当前用你自定义的模板，{keyword} 是关键词位置；'
                      '清空保存即恢复默认 ØMagnet。',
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
              if (!mounted) return;
              _template.text = s.magnetTemplate;
              setState(() {});
              _toast(s.magnetTemplateIsDefault ? '已恢复默认 ØMagnet' : '磁力搜索地址已保存');
            },
            child: const Text('保存搜索地址'),
          ),
          const Divider(height: 40),
          const Text(
            '进入密码',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            s.pinEnabled
                ? (s.requirePinEachEntry
                      ? '已开启：冷启动和切回来都要输 PIN。'
                      : 'PIN 已设置，但每次进入不查，打开下面开关就恢复查。')
                : '还没设置 PIN。',
          ),
          if (s.pinEnabled)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('每次进入都要输密码'),
              subtitle: const Text('拨动开关要先验当前 PIN'),
              value: s.requirePinEachEntry,
              onChanged: _toggleRequireEachEntry,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilledButton(
                onPressed: _setOrChangePin,
                child: Text(s.pinEnabled ? '修改 PIN' : '设置 PIN'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '截图可以正常截。最近任务预览在 Android 13 以上不露内容。\n'
            '忘记 PIN 没有后门，只能清应用数据重来。',
            style: TextStyle(fontSize: 12),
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
          ? const Center(child: Text('还没有历史，看点东西就会出现在这里'))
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
