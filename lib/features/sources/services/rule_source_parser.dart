import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:xpath_selector_html_parser/xpath_selector_html_parser.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import '../models/source_models.dart';
import 'stream_url_sniffer.dart';

/// 导入后的单条标准化影视源草稿（支持批量导入 Kazumi 数组 / TVBox sites）
class ImportedSourceDraft {
  const ImportedSourceDraft({
    required this.name,
    required this.type,
    required this.rulePayload,
  });

  final String name;
  final VideoSourceType type;
  final String rulePayload;
}

/// 开源规则解析引擎
///
/// 原生兼容三大社区标准格式：
/// 1. **Kazumi 规则（XPath 模式 & 2026 API 模式 v8/v9）**：
///    - 支持 `baseURL` / `searchURL`（`@keyword`）/ `usePost` / `searchList` / `searchName` / `searchResult` / `chapterRoads` / `chapterResult` / `referer` / `userAgent`；
///    - 支持 `searchMode: "api"`、`searchApiConfig`、`chapterMode: "api"`、`chapterApiConfig`（含嵌套 JSON 与 MacCMS 分隔字符串）与 Kazumi JSONPath 子集（`$.a.b[*]`、`$['k']`、`$.a[0]`）。
/// 2. **MacCMS / TVBox JSON API 规则**：`searchUrl` + `listPath` + `titleField` + `urlField`。
/// 3. **直链 / 静态测试流规则**：`streamUrl` / `stream_url` / `playUrl`。
class RuleSourceParser {
  RuleSourceParser({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 12),
              responseType: ResponseType.plain,
            ),
          );

  final Dio _dio;

  static const String _defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  /// 解析单个 `rule_json` 源并返回检索到的直链或嗅探页面列表
  Future<List<SourceSearchResult>> search(
    VideoSource source,
    String keyword,
  ) async {
    final config = parsePayloadMap(source.rulePayload);
    if (config == null) return const <SourceSearchResult>[];

    final headers = _extractHeaders(config);
    final baseUrl = _readString(config, const <String>[
      'baseURL',
      'baseUrl',
      'base_url',
    ]);

    // 1. 静态直链源（如自建 m3u8 / 公开测试流）
    final direct = _extractStaticDirectUrl(config);
    final hasKazumiApi = _isKazumiApiSearch(config);
    final searchTemplate = _readString(config, const <String>[
      'searchURL',
      'searchUrl',
      'search_url',
      'api',
    ]);
    if (direct != null && !hasKazumiApi && searchTemplate.isEmpty) {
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

    // 2. Kazumi API 模式 (`searchMode == "api"` 且配置了 `searchApiConfig`)
    if (hasKazumiApi) {
      return _searchKazumiApi(
        source: source,
        config: config,
        keyword: keyword.trim(),
        baseUrl: baseUrl,
        baseHeaders: headers,
      );
    }

    if (searchTemplate.isEmpty) {
      return const <SourceSearchResult>[];
    }

    // 3. 标准 GET / POST 搜索请求（兼容 Kazumi `@keyword` 与 `{keyword}`/`{wd}`）
    final trimmedKeyword = keyword.trim();
    final encodedKeyword = Uri.encodeComponent(trimmedKeyword);
    final usePost = config['usePost'] == true;

    final sw = Stopwatch()..start();
    final Response<String> response;
    String requestUrl;

    if (usePost && searchTemplate.contains(',')) {
      // Kazumi POST 写法常为 "https://site/search.php,wd=@keyword" 或 query 拆分为表单体
      final splitIdx = searchTemplate.indexOf(',');
      requestUrl = searchTemplate.substring(0, splitIdx).trim();
      final bodyTemplate = searchTemplate.substring(splitIdx + 1).trim();
      final bodyStr = bodyTemplate
          .replaceAll('@keyword', encodedKeyword)
          .replaceAll('{keyword}', encodedKeyword)
          .replaceAll('{wd}', encodedKeyword);
      response = await _dio.post<String>(
        requestUrl,
        data: bodyStr,
        options: Options(
          headers: <String, Object>{
            ...headers,
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          responseType: ResponseType.plain,
        ),
      );
    } else {
      requestUrl = _replaceKeyword(searchTemplate, encodedKeyword);
      if (usePost) {
        final uri = Uri.parse(requestUrl);
        response = await _dio.post<String>(
          uri.replace(queryParameters: const <String, String>{}).toString(),
          data: uri.queryParameters,
          options: Options(
            headers: headers,
            contentType: Headers.formUrlEncodedContentType,
            responseType: ResponseType.plain,
          ),
        );
      } else {
        response = await _dio.get<String>(
          requestUrl,
          options: Options(headers: headers, responseType: ResponseType.plain),
        );
      }
    }
    sw.stop();

    final body = response.data ?? '';
    if (body.trim().isEmpty) return const <SourceSearchResult>[];

    // 4. 自动按 JSON API 或 HTML XPath 解析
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

    return parseHtmlResponse(
      source: source,
      rawHtml: body,
      config: config,
      baseUrl: baseUrl.isNotEmpty ? baseUrl : requestUrl,
      headers: headers,
      latencyMs: sw.elapsedMilliseconds,
    );
  }

  /// 为 Kazumi 详情页进一步解析第一集播放页链接（当规则配置了 `chapterRoads`/`chapterResult` 或 `chapterApiConfig`）
  Future<String?> resolvePlayPageUrl({
    required VideoSource source,
    required String detailOrSourceValue,
  }) async {
    final config = parsePayloadMap(source.rulePayload);
    if (config == null) return detailOrSourceValue;

    final baseUrl = _readString(config, const <String>[
      'baseURL',
      'baseUrl',
      'base_url',
    ]);
    final headers = _extractHeaders(config);

    // 1. Kazumi API 选集模式
    if (config['chapterMode'] == 'api' &&
        config['chapterApiConfig'] is Map<String, dynamic>) {
      try {
        final resolved = await _resolveKazumiApiFirstEpisode(
          chapterConfig: config['chapterApiConfig'] as Map<String, dynamic>,
          sourceVal: detailOrSourceValue,
          baseUrl: baseUrl,
          baseHeaders: headers,
        );
        if (resolved != null && resolved.isNotEmpty) return resolved;
      } catch (_) {}
    }

    // 2. Kazumi XPath 选集模式（chapterRoads + chapterResult）
    final chapterRoads = _readString(config, const <String>['chapterRoads']);
    final chapterResult = _readString(config, const <String>['chapterResult']);
    final resolvedDetail = _resolveUrl(detailOrSourceValue, baseUrl);

    if (chapterRoads.isEmpty || chapterResult.isEmpty) {
      return resolvedDetail;
    }

    try {
      final resp = await _dio.get<String>(
        resolvedDetail,
        options: Options(headers: headers, responseType: ResponseType.plain),
      );
      final html = resp.data ?? '';
      if (html.trim().isEmpty) return resolvedDetail;

      final doc = html_parser.parse(html);
      if (doc.documentElement == null) return resolvedDetail;
      final rootXPath = HtmlXPath.node(doc.documentElement!);
      final roads = rootXPath.query(chapterRoads).nodes;
      for (final road in roads) {
        final relEpXpath = _normalizeRelativeXPath(chapterResult);
        final epNodes = HtmlXPath.node(road.node).query(relEpXpath).nodes;
        for (final ep in epNodes) {
          final href = _extractHrefFromXPathNode(ep);
          if (href != null && href.isNotEmpty) {
            return _resolveUrl(
              href,
              baseUrl.isNotEmpty ? baseUrl : resolvedDetail,
            );
          }
        }
      }
    } catch (_) {}

    return resolvedDetail;
  }

  /// 解析 JSON API 响应（MacCMS / TVBox JSON 接口）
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
      final title =
          (item[titleField] ?? item['title'] ?? item['name'])
              ?.toString()
              .trim() ??
          '';
      if (title.isEmpty) continue;

      final rawUrlVal =
          (item[urlField] ??
                  item['playUrl'] ??
                  item['streamUrl'] ??
                  item['url'])
              ?.toString()
              .trim() ??
          '';
      final epLabel =
          (item[epField] ?? item['episode'])?.toString().trim() ?? '正片';

      final extracted = _extractPlayableOrPageUrl(rawUrlVal, baseUrl);
      final episodes = _extractEpisodes(rawUrlVal);
      results.add(
        SourceSearchResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          sourceType: VideoSourceType.ruleJson,
          title: title,
          episodeLabel: episodes.isNotEmpty
              ? episodes.first.label
              : (epLabel.isEmpty ? '正片' : epLabel),
          streamUrl:
              extracted.streamUrl ??
              (episodes.isNotEmpty ? episodes.first.streamUrl : null),
          pageUrl: extracted.pageUrl,
          headers: headers,
          latencyMs: latencyMs,
          episodes: episodes,
        ),
      );
    }
    return results;
  }

  /// 解析 HTML XPath 响应（同时兼容标准 XPath 与 Kazumi `searchList`/`searchName`/`searchResult`）
  List<SourceSearchResult> parseHtmlResponse({
    required VideoSource source,
    required String rawHtml,
    required Map<String, dynamic> config,
    String baseUrl = '',
    Map<String, String> headers = const <String, String>{},
    int? latencyMs,
  }) {
    final doc = html_parser.parse(rawHtml);
    if (doc.documentElement == null) return const <SourceSearchResult>[];
    final htmlXPath = HtmlXPath.node(doc.documentElement!);

    final listXpath = _readString(config, const <String>[
      'searchList',
      'searchListXpath',
    ]);
    final titleXpath = _readString(config, const <String>[
      'searchName',
      'titleXpath',
    ]);
    final hrefXpath = _readString(config, const <String>[
      'searchResult',
      'hrefXpath',
    ]);
    final playXpath = _readString(config, const <String>['playUrlXpath']);

    final effectiveTitleXpath = titleXpath.isNotEmpty
        ? _normalizeRelativeXPath(titleXpath)
        : './/a';
    final effectiveHrefXpath = hrefXpath.isNotEmpty
        ? _normalizeRelativeXPath(hrefXpath)
        : './/a';

    final results = <SourceSearchResult>[];

    if (listXpath.isNotEmpty) {
      final nodes = htmlXPath.query(listXpath).nodes;
      for (final node in nodes) {
        final nodeXPath = HtmlXPath.node(node.node);

        // Kazumi 规则的 searchName 常写为 "//div/h2/a"（无 /text()）
        final titleResult = nodeXPath.query(effectiveTitleXpath);
        final title =
            _extractTextFromQuery(titleResult) ?? node.text?.trim() ?? '';

        // Kazumi 规则的 searchResult 常写为 "//div/h2/a"（无 /@href）
        final hrefResult = nodeXPath.query(effectiveHrefXpath);
        final rawHref = _extractHrefFromQuery(hrefResult) ?? '';

        final rawPlay = playXpath.isNotEmpty
            ? (_extractHrefFromQuery(
                    nodeXPath.query(_normalizeRelativeXPath(playXpath)),
                  ) ??
                  '')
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

  /// 智能解析用户粘贴或导入的任意规则文本：
  /// 支持 Kazumi 单条 JSON、Kazumi 数组 JSON `[...]`、Kazumi Base64 分享串、TVBox `{ "sites": [...] }`（含 `//` 注释）
  static List<ImportedSourceDraft> parseImportPayload(
    String rawInput, {
    VideoSourceType defaultType = VideoSourceType.ruleJson,
    String? fallbackName,
  }) {
    var trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('请输入或粘贴规则 JSON 内容');
    }

    // 移除 UTF-8 BOM
    if (trimmed.startsWith('\uFEFF')) {
      trimmed = trimmed.substring(1).trim();
    }

    // 若不是以 { 或 [ 开头，尝试按 Kazumi Base64 分享串解码
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      final maybeDecoded = _tryDecodeKazumiBase64(trimmed);
      if (maybeDecoded != null) {
        trimmed = maybeDecoded;
      }
    }

    // 清理 TVBox 配置中常见的 // 单行注释
    final cleanedJson = _stripJsonLineComments(trimmed);

    final dynamic decoded;
    try {
      decoded = jsonDecode(cleanedJson);
    } catch (e) {
      throw const FormatException(
        'JSON 语法解析失败，请确认已完整复制（支持单条规则对象、规则数组 [...] 或 Kazumi Base64 分享串）',
      );
    }

    // 1. 规则数组（例如 Kazumi 批量导出 / index.json / 多源合集）
    if (decoded is List) {
      final drafts = <ImportedSourceDraft>[];
      for (var i = 0; i < decoded.length; i++) {
        final item = decoded[i];
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final inferredName = _inferRuleName(map, fallback: '规则源 ${i + 1}');
        final inferredType = _inferSourceType(map, defaultType);
        drafts.add(
          ImportedSourceDraft(
            name: inferredName,
            type: inferredType,
            rulePayload: jsonEncode(map),
          ),
        );
      }
      if (drafts.isEmpty) {
        throw const FormatException('JSON 数组中未找到有效的影视源规则对象');
      }
      return drafts;
    }

    // 2. 单个 JSON 对象（支持 Kazumi 单条规则、TVBox { "sites": [...] }、WebDAV 或嗅探配置）
    if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);

      // TVBox 订阅对象含 sites 数组
      if (map['sites'] is List) {
        final sites = map['sites'] as List;
        final drafts = <ImportedSourceDraft>[];
        for (final rawSite in sites) {
          if (rawSite is! Map) continue;
          final site = Map<String, dynamic>.from(rawSite);
          final api = (site['api'] as String?)?.trim() ?? '';
          final name =
              (site['name'] as String?)?.trim() ??
              (site['key'] as String?)?.trim() ??
              '';
          if (name.isEmpty) continue;
          // 仅提取基于 HTTP JSON/MacCMS 接口的可用站点（跳过需独立 Android jar 的 csp_*）
          if (api.startsWith('http://') || api.startsWith('https://')) {
            final searchUrl = api.contains('?')
                ? '$api&ac=detail&wd={keyword}'
                : '$api?ac=detail&wd={keyword}';
            drafts.add(
              ImportedSourceDraft(
                name: name,
                type: VideoSourceType.ruleJson,
                rulePayload: jsonEncode(<String, Object?>{
                  ...site,
                  'baseUrl': api,
                  'searchUrl': searchUrl,
                  'listPath': 'list',
                  'titleField': 'vod_name',
                  'urlField': 'vod_play_url',
                }),
              ),
            );
          }
        }
        if (drafts.isNotEmpty) return drafts;
      }

      final name = (fallbackName != null && fallbackName.trim().isNotEmpty)
          ? fallbackName.trim()
          : _inferRuleName(map, fallback: '自定义影视源');
      final type = _inferSourceType(map, defaultType);
      return <ImportedSourceDraft>[
        ImportedSourceDraft(
          name: name,
          type: type,
          rulePayload: jsonEncode(map),
        ),
      ];
    }

    throw const FormatException('仅支持 JSON 对象 {...} 或规则数组 [...]');
  }

  /// 将 GitHub blob 网页链接自动转换为 raw 直链，方便直接拉取 JSON
  static String normalizeRawJsonUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    final ghBlob = RegExp(
      r'^https?://github\.com/([^/]+)/([^/]+)/blob/([^/]+)/(.+)$',
    ).firstMatch(trimmed);
    if (ghBlob != null) {
      return 'https://raw.githubusercontent.com/'
          '${ghBlob.group(1)}/${ghBlob.group(2)}/${ghBlob.group(3)}/${ghBlob.group(4)}';
    }
    return trimmed;
  }

  /// 从影视源 JSON payload 解析 Map，非法 JSON 返回 null
  static Map<String, dynamic>? parsePayloadMap(String rawPayload) {
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  /// 提取用于测速或默认打开的探测 URL（兼容 Kazumi `baseURL`/`searchURL`/`searchApiConfig`）
  static String? extractProbeUrl(String rawPayload) {
    final map = parsePayloadMap(rawPayload);
    if (map == null) return null;

    // 优先检查 Kazumi API 模式搜索地址
    final searchApi = map['searchApiConfig'];
    if (searchApi is Map<String, dynamic>) {
      final req = searchApi['request'];
      if (req is Map<String, dynamic>) {
        final u = (req['url'] as String?)?.trim();
        if (u != null && u.startsWith('http')) return u;
      }
    }

    for (final key in const <String>[
      'pingUrl',
      'baseURL',
      'baseUrl',
      'base_url',
      'url',
      'searchURL',
      'searchUrl',
      'search_url',
      'streamUrl',
      'stream_url',
      'api',
    ]) {
      final val = map[key];
      if (val is String && val.trim().startsWith('http')) {
        return val
            .trim()
            .split(',')
            .first
            .replaceAll('@keyword', 'test')
            .replaceAll('{keyword}', 'test')
            .replaceAll('{wd}', 'test');
      }
    }
    return null;
  }

  /// 提取规则里声明的 Referer 与 User-Agent 请求头（供 WebView 嗅探与播放器使用）
  static Map<String, String> extractRuleHeaders(String rawPayload) {
    final map = parsePayloadMap(rawPayload);
    if (map == null) return const <String, String>{};
    return _extractHeaders(map);
  }

  // --- Kazumi API 模式内部实现 ---

  static bool _isKazumiApiSearch(Map<String, dynamic> config) {
    return config['searchMode'] == 'api' &&
        config['searchApiConfig'] is Map<String, dynamic>;
  }

  Future<List<SourceSearchResult>> _searchKazumiApi({
    required VideoSource source,
    required Map<String, dynamic> config,
    required String keyword,
    required String baseUrl,
    required Map<String, String> baseHeaders,
  }) async {
    final apiCfg = config['searchApiConfig'] as Map<String, dynamic>;
    final reqCfg = apiCfg['request'];
    if (reqCfg is! Map<String, dynamic>) return const <SourceSearchResult>[];

    final vars = <String, String>{'keyword': keyword};
    final sw = Stopwatch()..start();
    final decoded = await _executeKazumiApiRequest(
      reqCfg: reqCfg,
      vars: vars,
      baseHeaders: baseHeaders,
    );
    sw.stop();

    if (decoded == null) return const <SourceSearchResult>[];

    final listPath = (apiCfg['listPath'] as String?) ?? r'$[*]';
    final namePath = (apiCfg['namePath'] as String?) ?? r'$.name';
    final sourcePath = (apiCfg['sourcePath'] as String?) ?? r'$.id';
    final sourceTemplate = (apiCfg['sourceTemplate'] as String?)?.trim() ?? '';

    final listItems = evalKazumiJsonPathList(decoded, listPath);
    final results = <SourceSearchResult>[];

    for (final item in listItems) {
      final nameVal = evalKazumiJsonPathScalar(item, namePath)?.trim() ?? '';
      final rawSrcVal =
          evalKazumiJsonPathScalar(item, sourcePath)?.trim() ?? '';
      if (nameVal.isEmpty) continue;

      String effectiveSource = rawSrcVal;
      if (sourceTemplate.isNotEmpty && rawSrcVal.isNotEmpty) {
        effectiveSource = sourceTemplate.replaceAll(
          '@source',
          Uri.encodeComponent(rawSrcVal),
        );
      }

      // 若同时配置了 chapterApiConfig，尝试直接构造第一集播放页供嗅探
      String? resolvedPage = effectiveSource.isNotEmpty
          ? _resolveUrl(effectiveSource, baseUrl)
          : null;
      String? resolvedStream;

      if (resolvedPage != null &&
          StreamUrlSniffer.isMediaStreamUrl(resolvedPage)) {
        resolvedStream = resolvedPage;
        resolvedPage = null;
      } else if (config['chapterMode'] == 'api' &&
          config['chapterApiConfig'] is Map<String, dynamic> &&
          effectiveSource.isNotEmpty &&
          results.length < 3) {
        try {
          final playUrl = await _resolveKazumiApiFirstEpisode(
            chapterConfig: config['chapterApiConfig'] as Map<String, dynamic>,
            sourceVal: effectiveSource,
            baseUrl: baseUrl,
            baseHeaders: baseHeaders,
          );
          if (playUrl != null && playUrl.isNotEmpty) {
            if (StreamUrlSniffer.isMediaStreamUrl(playUrl)) {
              resolvedStream = playUrl;
              resolvedPage = null;
            } else {
              resolvedPage = playUrl;
            }
          }
        } catch (_) {}
      }

      results.add(
        SourceSearchResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          sourceType: VideoSourceType.ruleJson,
          title: nameVal,
          episodeLabel: resolvedStream != null ? 'API 直链' : 'API · 嗅探播放',
          streamUrl: resolvedStream,
          pageUrl: resolvedPage,
          headers: baseHeaders,
          latencyMs: sw.elapsedMilliseconds,
        ),
      );
    }

    return results;
  }

  Future<String?> _resolveKazumiApiFirstEpisode({
    required Map<String, dynamic> chapterConfig,
    required String sourceVal,
    required String baseUrl,
    required Map<String, String> baseHeaders,
  }) async {
    final reqCfg = chapterConfig['request'];
    if (reqCfg is! Map<String, dynamic>) return null;

    final decoded = await _executeKazumiApiRequest(
      reqCfg: reqCfg,
      vars: <String, String>{'source': sourceVal},
      baseHeaders: baseHeaders,
    );
    if (decoded == null) return null;

    // 1. 提取响应变量（例如 TvTFun 的 {"slug": "$.data.slug"}）
    final vars = <String, String>{
      'source': sourceVal,
      'roadIndex': '0',
      'episodeIndex': '0',
      'roadNumber': '1',
      'episodeNumber': '1',
    };
    final rawVars = chapterConfig['variables'];
    if (rawVars is Map) {
      rawVars.forEach((k, path) {
        if (k is String && path is String) {
          final val = evalKazumiJsonPathScalar(decoded, path);
          if (val != null) vars[k] = val;
        }
      });
    }

    // 2. 提取第一集 URL（支持 nested 与 delimited）
    String? episodeUrl;
    final format = (chapterConfig['format'] as String?) ?? 'nested';
    if (format == 'delimited') {
      final urlsPath =
          (chapterConfig['episodeUrlsPath'] ??
                  chapterConfig['urlsPath'] ??
                  r'$.list[0].vod_play_url')
              as String;
      final roadSep = (chapterConfig['roadSeparator'] as String?) ?? r'$$$';
      final epSep = (chapterConfig['episodeSeparator'] as String?) ?? '#';
      final nameUrlSep = (chapterConfig['nameUrlSeparator'] as String?) ?? r'$';
      final rawStr = evalKazumiJsonPathScalar(decoded, urlsPath) ?? '';
      if (rawStr.isNotEmpty) {
        final firstRoad = rawStr.split(roadSep).first;
        final firstEp = firstRoad.split(epSep).first;
        final parts = firstEp.split(nameUrlSep);
        episodeUrl = parts.length > 1 ? parts.last.trim() : parts.first.trim();
      }
    } else {
      final roadsPath = (chapterConfig['roadsPath'] as String?) ?? '';
      final episodesPath = (chapterConfig['episodesPath'] as String?) ?? '';
      final epUrlPath = (chapterConfig['episodeUrlPath'] as String?) ?? '';
      if (roadsPath.isNotEmpty &&
          episodesPath.isNotEmpty &&
          epUrlPath.isNotEmpty) {
        final roads = evalKazumiJsonPathList(decoded, roadsPath);
        if (roads.isNotEmpty) {
          final eps = evalKazumiJsonPathList(roads.first, episodesPath);
          if (eps.isNotEmpty) {
            episodeUrl = evalKazumiJsonPathScalar(eps.first, epUrlPath);
          }
        }
      }
    }

    if (episodeUrl != null && episodeUrl.isNotEmpty) {
      vars['episodeUrl'] = episodeUrl;
    }

    // 3. 若配置了 episodePage 模板则按变量构造最终播放页
    final epPage = chapterConfig['episodePage'];
    if (epPage is Map<String, dynamic>) {
      final urlTpl = (epPage['url'] as String?)?.trim() ?? '';
      if (urlTpl.isNotEmpty) {
        var built = _interpolateVars(urlTpl, vars);
        final queryMap = epPage['query'];
        if (queryMap is Map && queryMap.isNotEmpty) {
          final qp = <String, String>{};
          queryMap.forEach((k, v) {
            qp[k.toString()] = _interpolateVars(v.toString(), vars);
          });
          built = Uri.parse(built).replace(queryParameters: qp).toString();
        }
        return _resolveUrl(built, baseUrl);
      }
    }

    if (episodeUrl != null && episodeUrl.isNotEmpty) {
      return _resolveUrl(episodeUrl, baseUrl);
    }
    return null;
  }

  Future<dynamic> _executeKazumiApiRequest({
    required Map<String, dynamic> reqCfg,
    required Map<String, String> vars,
    required Map<String, String> baseHeaders,
  }) async {
    final method = ((reqCfg['method'] as String?) ?? 'GET').toUpperCase();
    final rawUrl = (reqCfg['url'] as String?)?.trim() ?? '';
    if (rawUrl.isEmpty) return null;

    final url = _interpolateVars(rawUrl, vars, urlEncodeValues: true);
    final headers = <String, Object>{...baseHeaders};
    if (reqCfg['headers'] is Map) {
      (reqCfg['headers'] as Map).forEach((k, v) {
        headers[k.toString()] = _interpolateVars(v.toString(), vars);
      });
    }

    final queryParams = <String, Object>{};
    if (reqCfg['query'] is Map) {
      (reqCfg['query'] as Map).forEach((k, v) {
        queryParams[k.toString()] = _interpolateValue(v, vars);
      });
    }

    final bodyType = ((reqCfg['bodyType'] as String?) ?? 'none').toLowerCase();
    Object? bodyData;
    if (method == 'POST' && reqCfg['body'] != null && bodyType != 'none') {
      bodyData = _interpolateValue(reqCfg['body'], vars);
    }

    final resp = await _dio.request<String>(
      url,
      queryParameters: queryParams.isEmpty ? null : queryParams,
      data: bodyData,
      options: Options(
        method: method,
        headers: headers,
        contentType: bodyType == 'form'
            ? Headers.formUrlEncodedContentType
            : (bodyType == 'json' ? Headers.jsonContentType : null),
        responseType: ResponseType.plain,
      ),
    );
    final text = resp.data ?? '';
    if (text.trim().isEmpty) return null;
    return jsonDecode(text);
  }

  /// 求值 Kazumi 受限 JSONPath 子集（支持 `$.data.videos[*]`、`$.a[0]`、`$['play-sources']`），返回列表
  static List<dynamic> evalKazumiJsonPathList(dynamic root, String path) {
    final results = _evalJsonPath(root, path);
    final flat = <dynamic>[];
    for (final r in results) {
      if (r is List) {
        flat.addAll(r);
      } else if (r != null) {
        flat.add(r);
      }
    }
    return flat;
  }

  /// 求值 Kazumi 受限 JSONPath 子集，返回首个标量字符串
  static String? evalKazumiJsonPathScalar(dynamic root, String path) {
    final results = _evalJsonPath(root, path);
    for (final r in results) {
      if (r != null && r is! Map && r is! List) {
        return r.toString();
      }
    }
    return null;
  }

  static List<dynamic> _evalJsonPath(dynamic root, String rawPath) {
    final path = rawPath.trim();
    if (path.isEmpty || path == r'$') return <dynamic>[root];

    // 匹配字段、['field']、["field"]、[0]、[*]
    final tokenRe = RegExp(
      r"""\.([a-zA-Z0-9_\-$]+)|\[(\*|\d+)\]|\[['"]([^'"]+)['"]\]""",
    );
    final normalized = path.startsWith(r'$') ? path.substring(1) : '.$path';
    final matches = tokenRe.allMatches(normalized).toList();
    if (matches.isEmpty) return const <dynamic>[];

    var current = <dynamic>[root];
    for (final m in matches) {
      final next = <dynamic>[];
      final dotKey = m.group(1);
      final bracketIdx = m.group(2);
      final quotedKey = m.group(3);
      final key = dotKey ?? quotedKey;

      for (final node in current) {
        if (key != null) {
          if (node is Map && node.containsKey(key)) {
            next.add(node[key]);
          }
        } else if (bracketIdx == '*') {
          if (node is List) {
            next.addAll(node);
          }
        } else if (bracketIdx != null) {
          final idx = int.tryParse(bracketIdx);
          if (idx != null && node is List && idx >= 0 && idx < node.length) {
            next.add(node[idx]);
          }
        }
      }
      current = next;
      if (current.isEmpty) break;
    }
    return current;
  }

  // --- 通用辅助方法 ---

  static String _readString(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  static String _replaceKeyword(String template, String encodedKeyword) {
    return template
        .replaceAll('@keyword', encodedKeyword)
        .replaceAll('{keyword}', encodedKeyword)
        .replaceAll('{wd}', encodedKeyword);
  }

  static String _interpolateVars(
    String template,
    Map<String, String> vars, {
    bool urlEncodeValues = false,
  }) {
    var out = template;
    vars.forEach((k, v) {
      final rep = urlEncodeValues ? Uri.encodeComponent(v) : v;
      out = out.replaceAll('@$k', rep).replaceAll('{$k}', rep);
    });
    return out;
  }

  static Object _interpolateValue(dynamic val, Map<String, String> vars) {
    if (val is String) {
      return _interpolateVars(val, vars);
    }
    if (val is Map) {
      return val.map(
        (k, v) => MapEntry(k.toString(), _interpolateValue(v, vars)),
      );
    }
    if (val is List) {
      return val.map((e) => _interpolateValue(e, vars)).toList();
    }
    return val ?? '';
  }

  static String _normalizeRelativeXPath(String xpath) {
    final trimmed = xpath.trim();
    if (trimmed.startsWith('.')) return trimmed;
    if (trimmed.startsWith('//') || trimmed.startsWith('/')) {
      return '.$trimmed';
    }
    return trimmed;
  }

  static String? _extractTextFromQuery(dynamic queryResult) {
    final attr = queryResult.attr as String?;
    if (attr != null && attr.trim().isNotEmpty) return attr.trim();
    final nodes = queryResult.nodes as List;
    for (final n in nodes) {
      final text = (n.text as String?)?.trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  static String? _extractHrefFromQuery(dynamic queryResult) {
    final attr = queryResult.attr as String?;
    if (attr != null &&
        attr.trim().isNotEmpty &&
        (attr.contains('/') || attr.startsWith('http'))) {
      return attr.trim();
    }
    final nodes = queryResult.nodes as List;
    for (final n in nodes) {
      final href = _extractHrefFromXPathNode(n);
      if (href != null && href.isNotEmpty) return href;
    }
    return attr?.trim();
  }

  static String? _extractHrefFromXPathNode(dynamic xpathNode) {
    final rawNode = xpathNode.node;
    if (rawNode is dom.Element) {
      final directHref = rawNode.attributes['href']?.trim();
      if (directHref != null && directHref.isNotEmpty) return directHref;
      final nestedA = rawNode.querySelector('a');
      final nestedHref = nestedA?.attributes['href']?.trim();
      if (nestedHref != null && nestedHref.isNotEmpty) return nestedHref;
    }
    final text = (xpathNode.text as String?)?.trim();
    if (text != null && (text.startsWith('http') || text.startsWith('/'))) {
      return text;
    }
    return null;
  }

  static String? _tryDecodeKazumiBase64(String input) {
    try {
      final compact = input.replaceAll(RegExp(r'\s+'), '');
      final padded = base64.normalize(compact);
      final bytes = base64Decode(padded);
      final decoded = utf8.decode(bytes).trim();
      if (decoded.startsWith('{') || decoded.startsWith('[')) {
        return decoded;
      }
    } catch (_) {}
    return null;
  }

  static String _stripJsonLineComments(String raw) {
    final lines = raw.split('\n');
    final out = StringBuffer();
    for (final line in lines) {
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('//')) continue;
      out.writeln(line);
    }
    return out.toString().trim();
  }

  static String _inferRuleName(
    Map<String, dynamic> map, {
    required String fallback,
  }) {
    for (final key in const <String>['name', 'title', 'key']) {
      final v = map[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return fallback;
  }

  static VideoSourceType _inferSourceType(
    Map<String, dynamic> map,
    VideoSourceType fallback,
  ) {
    if (map.containsKey('username') &&
        map.containsKey('url') &&
        !map.containsKey('searchURL')) {
      return VideoSourceType.webdav;
    }
    return fallback;
  }

  static Map<String, String> _extractHeaders(Map<String, dynamic> config) {
    final out = <String, String>{};
    final raw = config['headers'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (k != null && v != null && v.toString().trim().isNotEmpty) {
          out[k.toString()] = v.toString().trim();
        }
      });
    }
    final referer = (config['referer'] as String?)?.trim() ?? '';
    if (referer.isNotEmpty && !out.containsKey('Referer')) {
      out['Referer'] = referer;
    }
    final ua = (config['userAgent'] as String?)?.trim() ?? '';
    if (ua.isNotEmpty && !out.containsKey('User-Agent')) {
      out['User-Agent'] = ua;
    } else if (!out.containsKey('User-Agent')) {
      out['User-Agent'] = _defaultUserAgent;
    }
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
    if (path.startsWith(r'$')) {
      return evalKazumiJsonPathList(root, path);
    }
    dynamic current = root;
    for (final segment in path.split('.')) {
      if (segment.isEmpty) continue;
      if (current is Map<String, dynamic> && current.containsKey(segment)) {
        current = current[segment];
      } else {
        current =
            root['list'] ?? root['data'] ?? root['items'] ?? root['results'];
        break;
      }
    }
    return current is List ? current : const <dynamic>[];
  }

  /// 把 MacCMS `第01集$https://...#第02集$https://...` 拆成剧集列表
  static List<SourceEpisode> _extractEpisodes(String rawValue) {
    if (!rawValue.contains('#')) return const <SourceEpisode>[];
    final out = <SourceEpisode>[];
    final parts = rawValue.split('#');
    for (var i = 0; i < parts.length; i++) {
      final seg = parts[i].trim();
      if (seg.isEmpty) continue;
      String label = '';
      String url = seg;
      final dollar = seg.lastIndexOf(r'$');
      if (dollar >= 0) {
        label = seg.substring(0, dollar).trim();
        url = seg.substring(dollar + 1).trim();
      }
      if (!StreamUrlSniffer.isMediaStreamUrl(url)) continue;
      out.add(
        SourceEpisode(
          label: label.isEmpty ? '第${i + 1}集' : label,
          streamUrl: url,
        ),
      );
    }
    return out.length > 1 ? out : const <SourceEpisode>[];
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
