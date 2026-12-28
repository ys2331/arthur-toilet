/// arthur厕所 v1.0：磁力搜索解析 + 应用锁 + 厕所版设置存储。
/// 零预置：磁力搜索地址模板默认留空，由 arthur 自己在设置里填，
/// 本文件不内置任何站点地址。PIN 只存加盐 SHA-256 哈希，不存明文。
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 一条磁力搜索结果（字段尽量从通用 HTML 里提取，缺失留空）。
class MagnetResult {
  const MagnetResult({
    required this.title,
    required this.magnet,
    this.size = '',
    this.date = '',
    this.detail = '',
  });

  final String title;
  final String magnet;
  final String size;
  final String date;

  /// 结果附近的纯文本摘要（大小/日期等原始字段都在里面）。
  final String detail;

  String get infoHash {
    final m = RegExp(r'urn:btih:([A-Za-z0-9]+)').firstMatch(magnet);
    return m?.group(1) ?? '';
  }
}

String _stripTags(String html) => html
    .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<[^>]+>'), ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&nbsp;', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _decodeMagnet(String raw) {
  var s = raw.replaceAll('&amp;', '&').trim();
  try {
    s = Uri.decodeFull(s);
  } catch (_) {}
  return s;
}

/// 通用 HTML 磁力结果解析：提取所有 magnet:?xt= 链接，
/// 标题优先取链接 dn 参数，其次取锚文本，再次取附近文本；
/// 大小/日期从链接附近文本里用正则捞。按 infohash 去重。
List<MagnetResult> parseMagnetResults(String html) {
  final results = <MagnetResult>[];
  final seen = <String>{};
  final magnetRe = RegExp(r'''magnet:\?xt=[^"'\s<>]+''', caseSensitive: false);
  for (final match in magnetRe.allMatches(html)) {
    final magnet = _decodeMagnet(match.group(0)!);
    final hashMatch = RegExp(r'urn:btih:([A-Za-z0-9]+)').firstMatch(magnet);
    final hash = (hashMatch?.group(1) ?? magnet).toLowerCase();
    if (!seen.add(hash)) continue;

    // 标题：dn 参数优先。
    var title = '';
    final dn = RegExp(r'[?&]dn=([^&]+)').firstMatch(magnet);
    if (dn != null) {
      try {
        title = Uri.decodeQueryComponent(dn.group(1)!).trim();
      } catch (_) {
        title = dn.group(1)!.trim();
      }
    }
    // 锚文本：找包裹该链接的 <a ...>文本</a>。
    if (title.isEmpty) {
      final start = math.max(0, match.start - 400);
      final before = html.substring(start, match.start);
      final anchor = RegExp(
        r'<a[^>]*href\s*=\s*["'
        "'"
        r']?$',
        caseSensitive: false,
      );
      if (anchor.hasMatch(before)) {
        final after = html.substring(
          match.end,
          math.min(html.length, match.end + 600),
        );
        final close = RegExp(
          r'^["'
          "'"
          r'][^>]*>([\s\S]*?)</a>',
          caseSensitive: false,
        ).firstMatch(after);
        if (close != null) title = _stripTags(close.group(1)!);
      }
    }
    // 附近文本（链接前后各一段）捞大小/日期/摘要。
    final ctxStart = math.max(0, match.start - 800);
    final ctxEnd = math.min(html.length, match.end + 800);
    final context = _stripTags(html.substring(ctxStart, ctxEnd));
    if (title.isEmpty) {
      title = context.length > 80 ? context.substring(0, 80) : context;
      if (title.isEmpty) title = '未命名结果';
    }
    final size =
        RegExp(
          r'(\d+(?:\.\d+)?\s*(?:TB|GB|MB|KB|GiB|MiB|KiB))\b',
          caseSensitive: false,
        ).firstMatch(context)?.group(1) ??
        '';
    final date =
        RegExp(r'(\d{4}[-/]\d{1,2}[-/]\d{1,2})')
            .firstMatch(context)
            ?.group(1) ??
        '';
    results.add(
      MagnetResult(
        title: title,
        magnet: magnet,
        size: size,
        date: date,
        detail: context.length > 300 ? context.substring(0, 300) : context,
      ),
    );
  }
  return results;
}

/// 把关键词拼进用户配置的搜索地址模板。
/// 模板含 `{keyword}` / `{q}` 占位符则替换（URL 编码）；
/// 不含占位符则把关键词作为路径段追加（模板以 / 结尾直接拼，否则加 /）。
/// 模板为空返回 null（未配置，调用方诚实提示）。
Uri? buildMagnetSearchUri(String template, String keyword) {
  final t = template.trim();
  final kw = keyword.trim();
  if (t.isEmpty || kw.isEmpty) return null;
  final encoded = Uri.encodeQueryComponent(kw);
  String url;
  if (t.contains('{keyword}')) {
    url = t.replaceAll('{keyword}', encoded);
  } else if (t.contains('{q}')) {
    url = t.replaceAll('{q}', encoded);
  } else if (t.endsWith('/') || t.endsWith('=') || t.endsWith('?')) {
    url = '$t$encoded';
  } else {
    url = '$t/$encoded';
  }
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return null;
  return uri;
}

/// 迅雷链接：thunder:// + base64("AA" + 原链接 + "ZZ")。
String thunderUrl(String magnet) =>
    'thunder://${base64Encode(utf8.encode('AA${magnet}ZZ'))}';

/// PIN 哈希：sha256(salt + ':' + pin)，盐随机生成、与哈希一起存。
String hashPin(String salt, String pin) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

String newPinSalt() {
  final rnd = math.Random.secure();
  return base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)));
}

/// 厕所版设置（磁力模板 + 应用锁），存 shared_preferences，
/// key 前缀 toilet-，与小屋数据同库不同 key、包名隔离天然分开。
class ToiletSettings {
  ToiletSettings(this._prefs);

  final SharedPreferences _prefs;

  static const String magnetTemplateKey = 'toilet-magnet-template';
  static const String pinSaltKey = 'toilet-pin-salt';
  static const String pinHashKey = 'toilet-pin-hash';

  static Future<ToiletSettings> load() async =>
      ToiletSettings(await SharedPreferences.getInstance());

  String get magnetTemplate => _prefs.getString(magnetTemplateKey) ?? '';
  bool get magnetConfigured => magnetTemplate.trim().isNotEmpty;

  Future<void> setMagnetTemplate(String template) async {
    await _prefs.setString(magnetTemplateKey, template.trim());
  }

  bool get pinEnabled =>
      (_prefs.getString(pinHashKey) ?? '').isNotEmpty &&
      (_prefs.getString(pinSaltKey) ?? '').isNotEmpty;

  bool verifyPin(String pin) {
    if (!pinEnabled) return false;
    return hashPin(_prefs.getString(pinSaltKey)!, pin) ==
        _prefs.getString(pinHashKey);
  }

  /// 设置/修改 PIN（只存盐+哈希）。PIN 至少 4 位数字。
  Future<void> setPin(String pin) async {
    final salt = newPinSalt();
    await _prefs.setString(pinSaltKey, salt);
    await _prefs.setString(pinHashKey, hashPin(salt, pin));
  }

  Future<void> clearPin() async {
    await _prefs.remove(pinSaltKey);
    await _prefs.remove(pinHashKey);
  }
}
