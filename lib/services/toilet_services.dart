/// arthur厕所 v1.1：磁力搜索解析 + 应用锁 + 厕所版设置存储。
/// 磁力默认走 ØMagnet（0mag.net），设置里可改、清空恢复默认；
/// 解析适配 ØMagnet 两段式（搜索页 /!xxxx 详情链接 → 详情页
/// input#input-magnet）。PIN 只存加盐 SHA-256 哈希，不存明文。
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 磁力搜索默认模板（ØMagnet）。用户在设置里填了别的就用别的，
/// 清空即恢复这个默认，不再出现「未配置」空状态。
const String kDefaultMagnetTemplate = 'https://0mag.net/search?q={keyword}';

/// ØMagnet 中文镜像域名：主站连不上时同路径兜底，UI 会明说切了镜像。
const String kMagnetMirrorHost = 'xcili.net';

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

/// ØMagnet 搜索页的一条命中（还没取磁力，要进详情页拿）。
class MagnetSearchHit {
  const MagnetSearchHit({
    required this.title,
    required this.detailUrl,
    this.size = '',
    this.date = '',
  });

  final String title;
  final Uri detailUrl;
  final String size;
  final String date;
}

String _stripTags(String html) => html
    .replaceAll(RegExp(r'</?mark[^>]*>', caseSensitive: false), '')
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

final RegExp _sizeRe = RegExp(
  r'(\d+(?:\.\d+)?\s*(?:TB|GB|MB|KB|GiB|MiB|KiB))\b',
  caseSensitive: false,
);
final RegExp _dateRe = RegExp(r'(\d{4}[-/]\d{1,2}[-/]\d{1,2})');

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
    final size = _sizeRe.firstMatch(context)?.group(1) ?? '';
    final date = _dateRe.firstMatch(context)?.group(1) ?? '';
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

/// ØMagnet 搜索页解析：结果行是 result-title 锚点（/!xxxx）+
/// result-meta 单元格（大小/日期）。按详情路径去重。
List<MagnetSearchHit> parseMagnetSearchHits(String html, Uri base) {
  final hits = <MagnetSearchHit>[];
  final seen = <String>{};
  final anchorRe = RegExp(
    r'''<a[^>]*href\s*=\s*["']([^"']*/![A-Za-z0-9_-]+)["'][^>]*>([\s\S]*?)</a>''',
    caseSensitive: false,
  );
  for (final match in anchorRe.allMatches(html)) {
    final href = match.group(1)!.replaceAll('&amp;', '&');
    final detailUrl = base.resolve(href);
    if (!seen.add(detailUrl.path)) continue;
    final title = _stripTags(match.group(2)!);
    // 大小/日期在锚点后的 result-meta 单元格里，往后捞一小段。
    final after = html.substring(
      match.end,
      math.min(html.length, match.end + 400),
    );
    final metaText = _stripTags(after);
    hits.add(
      MagnetSearchHit(
        title: title.isEmpty ? '未命名结果' : title,
        detailUrl: detailUrl,
        size: _sizeRe.firstMatch(metaText)?.group(1) ?? '',
        date: _dateRe.firstMatch(metaText)?.group(1) ?? '',
      ),
    );
  }
  return hits;
}

/// ØMagnet 详情页取磁力：input#input-magnet 的 value，
/// 属性顺序不限；找不到再退回全文扫 magnet: 链接。
String? extractMagnetFromDetail(String html) {
  final inputRe = RegExp(
    r'''<input[^>]*id\s*=\s*["']input-magnet["'][^>]*>''',
    caseSensitive: false,
  );
  final tag = inputRe.firstMatch(html)?.group(0);
  if (tag != null) {
    final value = RegExp(
      r'''value\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    ).firstMatch(tag)?.group(1);
    if (value != null && value.contains('magnet:')) {
      return _decodeMagnet(value);
    }
  }
  final direct = parseMagnetResults(html);
  return direct.isEmpty ? null : direct.first.magnet;
}

/// 两段式第二段：限量并发抓详情页提取磁力，按 infohash 去重。
/// 单条失败跳过不拖垮整批；顺序保持搜索页顺序。
Future<List<MagnetResult>> resolveMagnetHits(
  List<MagnetSearchHit> hits,
  Future<String> Function(Uri uri) fetcher, {
  int limit = 20,
  int concurrency = 4,
}) async {
  final capped = hits.take(limit).toList();
  final resolved = List<MagnetResult?>.filled(capped.length, null);
  var next = 0;
  Future<void> worker() async {
    while (next < capped.length) {
      final i = next++;
      final hit = capped[i];
      try {
        final html = await fetcher(hit.detailUrl);
        final magnet = extractMagnetFromDetail(html);
        if (magnet == null || magnet.isEmpty) continue;
        resolved[i] = MagnetResult(
          title: hit.title,
          magnet: magnet,
          size: hit.size,
          date: hit.date,
          detail: '来源：${hit.detailUrl}',
        );
      } catch (_) {
        // 单条详情抓不到就跳过，其余照常。
      }
    }
  }

  await Future.wait([
    for (var w = 0; w < math.min(concurrency, capped.length); w++) worker(),
  ]);
  final seen = <String>{};
  final out = <MagnetResult>[];
  for (final r in resolved) {
    if (r == null) continue;
    final key = (r.infoHash.isEmpty ? r.magnet : r.infoHash).toLowerCase();
    if (seen.add(key)) out.add(r);
  }
  return out;
}

/// 把关键词拼进搜索地址模板。
/// 模板含 `{keyword}` / `{q}` 占位符则替换（URL 编码）；
/// 不含占位符则把关键词作为路径段追加（模板以 / 结尾直接拼，否则加 /）。
/// 模板为空返回 null（调用方一般先落默认模板，见 ToiletSettings）。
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
  static const String pinSetupDoneKey = 'toilet-pin-setup-done';
  static const String pinRequireEachEntryKey = 'toilet-pin-require-each-entry';

  static Future<ToiletSettings> load() async =>
      ToiletSettings(await SharedPreferences.getInstance());

  /// 生效中的磁力模板：用户填了用用户的，没填/清空用默认 ØMagnet。
  String get magnetTemplate {
    final stored = (_prefs.getString(magnetTemplateKey) ?? '').trim();
    return stored.isEmpty ? kDefaultMagnetTemplate : stored;
  }

  /// 用户是否自己改过模板（设置页标注默认/自定义用）。
  bool get magnetTemplateIsDefault =>
      (_prefs.getString(magnetTemplateKey) ?? '').trim().isEmpty;

  bool get magnetConfigured => magnetTemplate.trim().isNotEmpty;

  /// 保存模板；传空 = 清除自定义、恢复默认。
  Future<void> setMagnetTemplate(String template) async {
    final t = template.trim();
    if (t.isEmpty || t == kDefaultMagnetTemplate) {
      await _prefs.remove(magnetTemplateKey);
    } else {
      await _prefs.setString(magnetTemplateKey, t);
    }
  }

  bool get pinEnabled =>
      (_prefs.getString(pinHashKey) ?? '').isNotEmpty &&
      (_prefs.getString(pinSaltKey) ?? '').isNotEmpty;

  /// 是否已完成首次 PIN 设置。迁移：v1.0 已设 PIN 的视为已完成；
  /// v1.0 没设的升级后走一次设置流程（不锁人）。
  bool get pinSetupDone => _prefs.getBool(pinSetupDoneKey) ?? pinEnabled;

  /// 以后每次进入（冷启动+回前台）是否要输 PIN，默认要。
  bool get requirePinEachEntry =>
      _prefs.getBool(pinRequireEachEntryKey) ?? true;

  Future<void> setRequirePinEachEntry(bool require) async {
    await _prefs.setBool(pinRequireEachEntryKey, require);
  }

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
    await _prefs.setBool(pinSetupDoneKey, true);
  }

  /// 首次设置完成：设 PIN + 记住「每次进入要不要密码」的选择。
  Future<void> completePinSetup(
    String pin, {
    required bool requireEachEntry,
  }) async {
    await setPin(pin);
    await setRequirePinEachEntry(requireEachEntry);
  }

  Future<void> clearPin() async {
    await _prefs.remove(pinSaltKey);
    await _prefs.remove(pinHashKey);
    await _prefs.setBool(pinSetupDoneKey, false);
  }
}
