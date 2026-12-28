/// arthur厕所 v1.1 磁力搜索页（第四入口）。
/// 默认 ØMagnet（0mag.net），设置里可改模板；两段式解析：
/// 搜索页详情链接 → 详情页 input#input-magnet。主站连不上时
/// 切中文镜像 xcili.net 并在页面上明说，不静默换源。
/// 单点结果弹底部菜单：迅雷下载 / 查看详情 / 复制磁力链接。
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../services/toilet_services.dart';

typedef MagnetFetcher = Future<String> Function(Uri uri);
typedef MagnetLauncher = Future<bool> Function(Uri uri);

Future<String> _defaultFetcher(Uri uri) async {
  final resp = await http
      .get(
        uri,
        headers: const {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36',
        },
      )
      .timeout(const Duration(seconds: 20));
  if (resp.statusCode != 200) {
    throw Exception('搜索源返回 ${resp.statusCode}');
  }
  return resp.body;
}

Future<bool> _defaultLauncher(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class ToiletMagnetPage extends StatefulWidget {
  const ToiletMagnetPage({
    super.key,
    required this.settings,
    this.fetcher,
    this.launcher,
    this.onOpenSettings,
    this.initialResults,
  });

  final ToiletSettings settings;

  /// 可注入（测试用）；默认真实 http 抓取 / url_launcher 跳转。
  final MagnetFetcher? fetcher;
  final MagnetLauncher? launcher;

  /// 未配置时「去设置」回调（外壳打开设置页）。
  final VoidCallback? onOpenSettings;

  /// 测试注入的初始结果（生产恒 null）。
  final List<MagnetResult>? initialResults;

  @override
  State<ToiletMagnetPage> createState() => _ToiletMagnetPageState();
}

class _ToiletMagnetPageState extends State<ToiletMagnetPage> {
  final TextEditingController _keyword = TextEditingController();
  List<MagnetResult> _results = const [];
  bool _searched = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialResults != null) {
      _results = widget.initialResults!;
      _searched = true;
    }
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  String? _mirrorNotice;

  Future<void> _search() async {
    final kw = _keyword.text.trim();
    if (kw.isEmpty) return;
    final uri = buildMagnetSearchUri(widget.settings.magnetTemplate, kw);
    if (uri == null) {
      setState(() {
        _searched = true;
        _results = const [];
        _error = '搜索地址模板拼不出有效链接，检查一下设置里的模板';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _mirrorNotice = null;
    });
    final fetch = widget.fetcher ?? _defaultFetcher;
    try {
      var searchUri = uri;
      String html;
      try {
        html = await fetch(searchUri);
      } catch (e) {
        // 默认模板主站连不上：切中文镜像同路径，页面上明说。
        if (!widget.settings.magnetTemplateIsDefault ||
            uri.host == kMagnetMirrorHost) {
          rethrow;
        }
        searchUri = uri.replace(host: kMagnetMirrorHost);
        html = await fetch(searchUri);
        _mirrorNotice = '主站 0mag.net 连不上，已切镜像 $kMagnetMirrorHost';
      }
      // 两段式：搜索页先拿详情链接，再逐条进详情页取磁力；
      // 搜索页直接带磁力的站走通用解析，两边合并去重。
      final direct = parseMagnetResults(html);
      final hits = parseMagnetSearchHits(html, searchUri);
      final resolved = hits.isEmpty
          ? const <MagnetResult>[]
          : await resolveMagnetHits(hits, fetch);
      final seen = <String>{};
      final merged = <MagnetResult>[];
      for (final r in [...resolved, ...direct]) {
        final key = (r.infoHash.isEmpty ? r.magnet : r.infoHash).toLowerCase();
        if (seen.add(key)) merged.add(r);
      }
      if (!mounted) return;
      setState(() {
        _results = merged;
        _searched = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _searched = true;
        _results = const [];
        _error = '搜索失败：$e';
      });
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openThunder(MagnetResult r) async {
    final launch = widget.launcher ?? _defaultLauncher;
    var ok = false;
    try {
      ok = await launch(Uri.parse(thunderUrl(r.magnet)));
    } catch (_) {}
    if (!ok) {
      try {
        ok = await launch(Uri.parse(r.magnet));
      } catch (_) {}
    }
    if (!mounted) return;
    _toast(ok ? '已跳转下载' : '没找到能打开磁力链接的应用，链接已可复制');
  }

  void _showDetail(MagnetResult r) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.title),
        content: SingleChildScrollView(
          child: SelectableText(
            [
              if (r.size.isNotEmpty) '大小：${r.size}',
              if (r.date.isNotEmpty) '日期：${r.date}',
              if (r.infoHash.isNotEmpty) 'InfoHash：${r.infoHash}',
              '磁力链接：${r.magnet}',
              if (r.detail.isNotEmpty) '\n${r.detail}',
            ].join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  void _showActions(MagnetResult r) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                r.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                [r.size, r.date].where((s) => s.isNotEmpty).join(' · '),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: const Text('迅雷下载'),
              onTap: () {
                Navigator.of(ctx).pop();
                _openThunder(r);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('查看详情'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showDetail(r);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('复制磁力链接'),
              onTap: () async {
                Navigator.of(ctx).pop();
                await Clipboard.setData(ClipboardData(text: r.magnet));
                if (mounted) _toast('磁力链接已复制');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _keyword,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: const InputDecoration(
                    hintText: '输入关键词搜磁力',
                    prefixIcon: Icon(Icons.search_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loading ? null : _search,
                child: const Text('搜索'),
              ),
            ],
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('搜索中，正在逐条取磁力链接…'),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)),
      );
    }
    if (!_searched) {
      return const Center(child: Text('输入关键词，点搜索'));
    }
    if (_results.isEmpty) {
      return const Center(child: Text('没搜到磁力结果，换个关键词试试'));
    }
    return Column(
      children: [
        if (_mirrorNotice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(_mirrorNotice!, style: const TextStyle(fontSize: 12)),
            ),
          ),
        Expanded(
          child: ListView.separated(
            itemCount: _results.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final r = _results[i];
              return ListTile(
                leading: const Icon(Icons.link_rounded),
                title: Text(
                  r.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [r.size, r.date].where((s) => s.isNotEmpty).join(' · '),
                ),
                onTap: () => _showActions(r),
              );
            },
          ),
        ),
      ],
    );
  }
}
