import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import '../models/source_models.dart';
import 'stream_url_sniffer.dart';

/// 开源规则解析引擎（兼容 JSON API / MacCMS / TVBox 规则与 Kazumi 风格 HTML XPath 规则）
///
/// 支持的 `rule_payload` JSON 字段：
/// - `searchUrl` / `search_url`: 含 `{keyword}` 占位符的搜索地址
/// - `baseUrl` / `base_url`: 用于补全相对路径的基础域名
/// - `headers`: 可选自定义 HTTP 请求头 Map
/// - JSON 规则模式：`listPath` (如 `list` 或 `data.items`)、`titleField`、`urlField`、`episodeField`
/// - XPath 规则模式：`searchListXpath`、`titleXpath`、`hrefXpath`、`playUrlXpath`
/// - 直链回退：`streamUrl` / `stream_url` / `playUrl`
class RuleSourceParser {
  RuleSourceParser({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                responseType: ResponseType.plain,
              ),
            );

  final Dio _dio;

  /// 解析单个 `rule_json` 源并返回检索到的直链或嗅探页面列表
  Future<List<SourceSearchResult>> search(
    VideoSource source,
    String keyword,
  ) async {
    final config = parsePayloadMap(source.rulePayload);
    if (config == null) return const <SourceSearchResult>[];

    final headers = _extractHeaders(config);
    final baseUrl =
        ((config['baseUrl'] ?? config['base_url']) as String?)?.trim() ?? '';

    // 1. 若规则本身配置了静态直链（如自建 m3u8/测试源）直接返回
    final direct = _extractStaticDirectUrl(config);
    if (direct != null &&
        ((config['searchUrl'] ?? config['search_url']) as String?) == null) {
      return <SourceSearchResult>[
        SourceSearchResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          sourceType: VideoSourceType.ruleJson,
          title: keyword.trim().isEmpty ? source.name : keyword.trim(),
          episodeLabel: '直链源',
          streamUrl: direct,
          headers: headers,
        ),
      ];
    }

    final template =
        ((config['searchUrl'] ?? config['search_url']) as String?)?.trim();
    if (template == null || template.isEmpty) {
      return const <SourceSearchResult>[];
    }

    final encodedKeyword = Uri.encodeQueryComponent(keyword.trim());
    final requestUrl = template
        .replaceAll('{keyword}', encodedKeyword)
        .replaceAll('{wd}', encodedKeyword)
        .replaceAll('@keyword', encodedKeyword);

    final sw = Stopwatch()..start();
    final response = await _dio.get<String>(
      requestUrl,
      options: Options(
        headers: headers,
        responseType: ResponseType.plain,
      ),
    );
    sw.stop();

    final body = response.data ?? '';
    if (body.trim().isEmpty) return const <SourceSearchResult>[];

    // 2. 尝试按 JSON API 规则解析（TVBox / MacCMS JSON 接口）
    final trimmedBody = body.trimLeft();
    if (trimmedBody.startsWith('{') || trimmedBody.startsWith('[')) {
      return parseJsonResponse(
        source: source,
        rawJson: body,
        config: config,
        baseUrl: baseUrl,
        headers: headers,
        latencyMs: sw.elapsedMilliseconds,
      );
    }

    // 3. 按 HTML XPath 规则解析（Kazumi 风格）
    return parseHtmlResponse(
      source: source,
      rawHtml: body,
      config: config,
      baseUrl: baseUrl.isNotEmpty ? baseUrl : requestUrl,
      headers: headers,
      latencyMs: sw.elapsedMilliseconds,
    );
  }

  /// 解析 JSON API 响应（可单独用于单元测试）
  List<SourceSearchResult> parseJsonResponse({
    required VideoSource source,
    required String rawJson,
    required Map<String, dynamic> config,
    String baseUrl = '',
    Map<String, String> headers = const <String, String>{},
    int? latencyMs,
  }) {
    final dynamic decoded = jsonDecode(rawJson);
    final listPath = (config['listPath'] as String?) ?? 'list';
    final titleField = (config['titleField'] as String?) ?? 'vod_name';
    final urlField = (config['urlField'] as String?) ?? 'vod_play_url';
    final epField = (config['episodeField'] as String?) ?? 'vod_remarks';

    final items = _resolveJsonList(decoded, listPath);
    final results = <SourceSearchResult>[];

    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      final title = (item[titleField] ?? item['title'] ?? item['name'])
              ?.toString()
              .trim() ??
          '';
      if (title.isEmpty) continue;

      final rawUrlVal =
          (item[urlField] ?? item['playUrl'] ?? item['streamUrl'] ?? item['url'])
                  ?.toString()
                  .trim() ??
              '';
      final epLabel =
          (item[epField] ?? item['episode'])?.toString().trim() ?? '正片';

      final extracted = _extractPlayableOrPageUrl(rawUrlVal, baseUrl);
      results.add(
        SourceSearchResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          sourceType: VideoSourceType.ruleJson,
          title: title,
          episodeLabel: epLabel.isEmpty ? '正片' : epLabel,
          streamUrl: extracted.streamUrl,
          pageUrl: extracted.pageUrl,
          headers: headers,
          latencyMs: latencyMs,
        ),
      );
    }
    return results;
  }

  /// 解析 HTML XPath 响应（可单独用于单元测试）
  List<SourceSearchResult> parseHtmlResponse({
    required VideoSource source,
    required String rawHtml,
    required Map<String, dynamic> config,
    String baseUrl = '',
    Map<String, String> headers = const <String, String>{},
    int? latencyMs,
  }) {
    final doc = html_parser.parse(rawHtml);
    final htmlXPath = HtmlXPath.node(doc.documentElement!);

    final listXpath = (config['searchListXpath'] as String?)?.trim();
    final titleXpath = (config['titleXpath'] as String?)?.trim() ?? './/a/text()';
    final hrefXpath = (config['hrefXpath'] as String?)?.trim() ?? './/a/@href';
    final playXpath = (config['playUrlXpath'] as String?)?.trim();

    final results = <SourceSearchResult>[];

    if (listXpath != null && listXpath.isNotEmpty) {
      final nodes = htmlXPath.query(listXpath).nodes;
      for (final node in nodes) {
        final nodeXPath = HtmlXPath.node(node.node);
        final title = nodeXPath.query(titleXpath).attr?.trim() ??
            node.text?.trim() ??
            '';
        final rawHref = nodeXPath.query(hrefXpath).attr?.trim() ?? '';
        final rawPlay = playXpath != null && playXpath.isNotEmpty
            ? nodeXPath.query(playXpath).attr?.trim() ?? ''
            : '';

        if (title.isEmpty) continue;

        final candidateUrl = rawPlay.isNotEmpty ? rawPlay : rawHref;
        final extracted = _extractPlayableOrPageUrl(candidateUrl, baseUrl);

        results.add(
          SourceSearchResult(
            sourceId: source.sourceId,
            sourceName: source.name,
            sourceType: VideoSourceType.ruleJson,
            title: title,
            episodeLabel: extracted.streamUrl != null ? 'XPath 直链' : '待嗅探页',
            streamUrl: extracted.streamUrl,
            pageUrl: extracted.pageUrl,
            headers: headers,
            latencyMs: latencyMs,
          ),
        );
      }
    }

    // 兜底：若 HTML 内嵌 script 中直接包含 m3u8/mp4 链接，则直接嗅探提取
    if (results.isEmpty) {
      final sniffed = StreamUrlSniffer.extractStreamUrlsFromText(rawHtml);
      for (var i = 0; i < sniffed.length; i++) {
        results.add(
          SourceSearchResult(
            sourceId: source.sourceId,
            sourceName: source.name,
            sourceType: VideoSourceType.ruleJson,
            title: '${source.name} 直链流',
            episodeLabel: '直链',
            streamUrl: sniffed[i],
            headers: headers,
            latencyMs: latencyMs,
          ),
        );
      }
    }

    return results;
  }

  /// 从影视源 JSON payload 解析 Map，非法 JSON 返回 null
  static Map<String, dynamic>? parsePayloadMap(String rawPayload) {
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  /// 提取用于测速或默认打开的探测 URL
  static String? extractProbeUrl(String rawPayload) {
    final map = parsePayloadMap(rawPayload);
    if (map == null) return null;
    for (final key in const <String>[
      'pingUrl',
      'baseUrl',
      'base_url',
      'url',
      'searchUrl',
      'search_url',
      'streamUrl',
      'stream_url',
    ]) {
      final val = map[key];
      if (val is String && val.trim().isNotEmpty) {
        return val
            .trim()
            .replaceAll('{keyword}', 'test')
            .replaceAll('{wd}', 'test');
      }
    }
    return null;
  }

  static Map<String, String> _extractHeaders(Map<String, dynamic> config) {
    final raw = config['headers'];
    if (raw is! Map) return const <String, String>{};
    final out = <String, String>{};
    raw.forEach((k, v) {
      if (k != null && v != null) {
        out[k.toString()] = v.toString();
      }
    });
    return out;
  }

  static String? _extractStaticDirectUrl(Map<String, dynamic> config) {
    for (final key in const <String>['streamUrl', 'stream_url', 'playUrl']) {
      final val = config[key];
      if (val is String && val.trim().isNotEmpty) return val.trim();
    }
    return null;
  }

  static List<dynamic> _resolveJsonList(dynamic root, String path) {
    if (root is List) return root;
    if (root is! Map<String, dynamic>) return const <dynamic>[];
    dynamic current = root;
    for (final segment in path.split('.')) {
      if (segment.isEmpty) continue;
      if (current is Map<String, dynamic> && current.containsKey(segment)) {
        current = current[segment];
      } else {
        // 常见字段回退
        current = root['list'] ?? root['data'] ?? root['items'] ?? root['results'];
        break;
      }
    }
    return current is List ? current : const <dynamic>[];
  }

  static ({String? streamUrl, String? pageUrl}) _extractPlayableOrPageUrl(
    String rawValue,
    String baseUrl,
  ) {
    if (rawValue.isEmpty) return (streamUrl: null, pageUrl: null);

    // 兼容 MacCMS 多集格式："第01集$https://.../1.m3u8#第02集$https://.../2.m3u8"
    final sniffedInField = StreamUrlSniffer.extractStreamUrlsFromText(rawValue);
    if (sniffedInField.isNotEmpty) {
      return (streamUrl: sniffedInField.first, pageUrl: null);
    }

    final resolved = _resolveUrl(rawValue, baseUrl);
    if (StreamUrlSniffer.isMediaStreamUrl(resolved)) {
      return (streamUrl: resolved, pageUrl: null);
    }
    return (streamUrl: null, pageUrl: resolved);
  }

  static String _resolveUrl(String href, String baseUrl) {
    final trimmed = href.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (baseUrl.isEmpty) return trimmed;
    try {
      return Uri.parse(baseUrl).resolve(trimmed).toString();
    } catch (_) {
      return trimmed;
    }
  }
}
