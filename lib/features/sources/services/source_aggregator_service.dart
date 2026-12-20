import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;

import '../../../data/db/app_database.dart';
import '../../../data/db/daos/source_dao.dart';
import '../../../data/db/models/db_enums.dart';
import '../models/source_models.dart';
import 'rule_source_parser.dart';
import 'webdav_source_client.dart';

/// 开源影视源双轨聚合器：
/// 1. 并发检索全部已启用的 `rule_json` 规则解析源与 `webdav` 影片库，并附上 `webview_sniff` 嗅探入口；
/// 2. 一键全源测速（真实 HTTP 探测延迟）并按延迟自动重排 `video_sources.priority` 持久化落库。
class SourceAggregatorService {
  SourceAggregatorService({
    required this.sourceDao,
    Dio? dio,
    RuleSourceParser? ruleParser,
    WebDavSourceClient? webDavClient,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 4),
               receiveTimeout: const Duration(seconds: 5),
             ),
           ),
       _ruleParser = ruleParser ?? RuleSourceParser(dio: dio),
       _webDavClient = webDavClient ?? WebDavSourceClient(dio: dio);

  final SourceDao sourceDao;
  final Dio _dio;
  final RuleSourceParser _ruleParser;
  final WebDavSourceClient _webDavClient;

  /// 并发搜索全部已启用影视源
  Future<List<SourceSearchResult>> searchAllEnabled(String keyword) async {
    final sources = await sourceDao.getEnabledSources();
    if (sources.isEmpty) return const <SourceSearchResult>[];

    final tasks = sources.map((src) => _searchSingle(src, keyword));
    final batches = await Future.wait(tasks);
    return batches.expand((list) => list).toList(growable: false);
  }

  /// 对 Kazumi 规则的详情页进一步解析第一集播放页链接，直达视频嗅探页
  Future<String> resolvePlayPageForHit(SourceSearchResult hit) async {
    final fallback = hit.pageUrl ?? '';
    if (fallback.isEmpty) return fallback;
    final src = await sourceDao.getById(hit.sourceId);
    if (src == null ||
        VideoSourceType.fromDb(src.type) != VideoSourceType.ruleJson) {
      return fallback;
    }
    return await _ruleParser.resolvePlayPageUrl(
          source: src,
          detailOrSourceValue: fallback,
        ) ??
        fallback;
  }

  Future<List<SourceSearchResult>> _searchSingle(
    VideoSource source,
    String keyword,
  ) async {
    final type = VideoSourceType.fromDb(source.type);
    try {
      switch (type) {
        case VideoSourceType.ruleJson:
          final hits = await _ruleParser.search(source, keyword);
          return hits.map(_sanitizeHit).toList(growable: false);
        case VideoSourceType.webdav:
          final hits = await _webDavClient.search(source, keyword);
          return hits.map(_sanitizeHit).toList(growable: false);
        case VideoSourceType.webviewSniff:
          final config = RuleSourceParser.parsePayloadMap(source.rulePayload);
          final template = ((config?['searchUrl'] ?? config?['url']) as String?)
              ?.trim();
          if (template == null || template.isEmpty) {
            return const <SourceSearchResult>[];
          }
          final encoded = Uri.encodeQueryComponent(keyword.trim());
          final pageUrl = template
              .replaceAll('{keyword}', encoded)
              .replaceAll('{wd}', encoded);
          return <SourceSearchResult>[
            SourceSearchResult(
              sourceId: source.sourceId,
              sourceName: source.name,
              sourceType: VideoSourceType.webviewSniff,
              title: keyword.trim().isEmpty
                  ? source.name
                  : '网页嗅探 · ${keyword.trim()}',
              episodeLabel: 'SNIFF',
              pageUrl: pageUrl,
            ),
          ];
      }
    } catch (_) {
      return const <SourceSearchResult>[];
    }
  }

  /// MacCMS 的 vod_play_url 常把「分享页$$$线路$m3u8」整串塞进单字段，直接交给播放器必然打不开。
  /// 这里统一抽取真正的视频直链；抽不出就把 streamUrl 丢掉，让它退回网页嗅探。
  static SourceSearchResult _sanitizeHit(SourceSearchResult hit) {
    final raw = hit.streamUrl?.trim() ?? '';
    if (raw.isEmpty) return hit;
    final clean = sanitizeStreamUrl(raw);
    if (clean == raw) return hit;
    return SourceSearchResult(
      sourceId: hit.sourceId,
      sourceName: hit.sourceName,
      sourceType: hit.sourceType,
      title: hit.title,
      episodeLabel: hit.episodeLabel,
      streamUrl: clean,
      pageUrl: hit.pageUrl,
      headers: hit.headers,
      latencyMs: hit.latencyMs,
      episodes: hit.episodes,
    );
  }

  /// 从杂糅字符串中抽出可播放直链（优先 m3u8 / mp4）
  static String? sanitizeStreamUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final urls = RegExp(r'https?://[^\s$#]+')
        .allMatches(value)
        .map((m) => m.group(0)!)
        .toList(growable: false);
    if (urls.isEmpty) return null;
    for (final url in urls) {
      final low = url.toLowerCase();
      if (low.contains('.m3u8') || low.contains('.mp4')) return url;
    }
    if (urls.length == 1 && !value.contains(r'$')) return urls.first;
    return null;
  }

  /// 一键全源测速：并发探测每个影视源延迟，并将测速结果写入 `rulePayload.lastPingMs` 与 `priority`
  Future<List<SourceSpeedTestResult>> pingAllSources(
    List<VideoSource> sources,
  ) async {
    if (sources.isEmpty) return const <SourceSpeedTestResult>[];

    final results = await Future.wait(sources.map(_pingSingle));
    final sorted = List<SourceSpeedTestResult>.from(results)
      ..sort((a, b) {
        if (a.reachable != b.reachable) return a.reachable ? -1 : 1;
        return a.latencyMs.compareTo(b.latencyMs);
      });

    final now = DateTime.now().toUtc();
    final sourceMap = <String, VideoSource>{
      for (final s in sources) s.sourceId: s,
    };

    for (var i = 0; i < sorted.length; i++) {
      final res = sorted[i];
      final existing = sourceMap[res.sourceId];
      if (existing == null) continue;
      final updatedPayload = _embedPingInPayload(
        existing.rulePayload,
        res.latencyMs,
        res.reachable,
      );
      await sourceDao.upsertSource(
        VideoSourcesCompanion(
          sourceId: Value(existing.sourceId),
          name: Value(existing.name),
          type: Value(existing.type),
          rulePayload: Value(updatedPayload),
          priority: Value(i + 1),
          enabled: Value(existing.enabled),
          updatedAt: Value(now),
        ),
      );
    }

    return sorted;
  }

  Future<SourceSpeedTestResult> _pingSingle(VideoSource source) async {
    final probeUrl = RuleSourceParser.extractProbeUrl(source.rulePayload);
    if (probeUrl == null ||
        !(probeUrl.startsWith('http://') || probeUrl.startsWith('https://'))) {
      return SourceSpeedTestResult(
        sourceId: source.sourceId,
        sourceName: source.name,
        latencyMs: 999,
        reachable: false,
        error: '未配置有效探测 URL',
      );
    }

    final headers = RuleSourceParser.extractRuleHeaders(source.rulePayload);
    final sw = Stopwatch()..start();
    try {
      final response = await _dio.head<dynamic>(
        probeUrl,
        options: Options(
          headers: headers,
          followRedirects: true,
          validateStatus: (code) => code != null && code < 500,
        ),
      );
      sw.stop();
      return SourceSpeedTestResult(
        sourceId: source.sourceId,
        sourceName: source.name,
        latencyMs: sw.elapsedMilliseconds.clamp(1, 9999),
        reachable: true,
        statusCode: response.statusCode,
      );
    } on DioException catch (err) {
      sw.stop();
      // 多数动漫站不支持或拦截 HEAD，任意 HEAD 失败均降级尝试轻量 GET
      try {
        final sw2 = Stopwatch()..start();
        final getResp = await _dio.get<dynamic>(
          probeUrl,
          options: Options(
            headers: headers,
            followRedirects: true,
            responseType: ResponseType.plain,
            validateStatus: (code) => code != null && code < 500,
          ),
        );
        sw2.stop();
        return SourceSpeedTestResult(
          sourceId: source.sourceId,
          sourceName: source.name,
          latencyMs: sw2.elapsedMilliseconds.clamp(1, 9999),
          reachable: true,
          statusCode: getResp.statusCode,
        );
      } catch (_) {}

      return SourceSpeedTestResult(
        sourceId: source.sourceId,
        sourceName: source.name,
        latencyMs: sw.elapsedMilliseconds.clamp(1, 9999),
        reachable: false,
        statusCode: err.response?.statusCode,
        error: err.message ?? '连接超时',
      );
    }
  }

  /// 从影视源 `rulePayload` 中读取最近一次测速延迟（ms），未测速时返回 null
  static int? readCachedPingMs(String rawPayload) {
    final map = RuleSourceParser.parsePayloadMap(rawPayload);
    final raw = map?['lastPingMs'];
    if (raw is num) return raw.toInt();
    return null;
  }

  static bool? readCachedReachable(String rawPayload) {
    final map = RuleSourceParser.parsePayloadMap(rawPayload);
    final raw = map?['lastReachable'];
    if (raw is bool) return raw;
    return null;
  }

  static String _embedPingInPayload(
    String rawPayload,
    int latencyMs,
    bool reachable,
  ) {
    final map =
        RuleSourceParser.parsePayloadMap(rawPayload) ?? <String, dynamic>{};
    map['lastPingMs'] = latencyMs;
    map['lastReachable'] = reachable;
    return jsonEncode(map);
  }
}
