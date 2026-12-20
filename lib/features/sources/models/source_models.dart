import 'package:material_ui/material_ui.dart';

import '../../../data/db/models/db_enums.dart';

/// 开源影视源检索命中结果（统一抽象规则解析源 / WebDAV / 网页嗅探源）
@immutable
class SourceSearchResult {
  const SourceSearchResult({
    required this.sourceId,
    required this.sourceName,
    required this.sourceType,
    required this.title,
    this.episodeLabel = '正片',
    this.streamUrl,
    this.pageUrl,
    this.headers = const <String, String>{},
    this.latencyMs,
    this.episodes = const <SourceEpisode>[],
  });

  final String sourceId;
  final String sourceName;
  final VideoSourceType sourceType;
  final String title;
  final String episodeLabel;

  /// 若已直接提取到 m3u8/mp4/WebDAV 直链则非空，可直接交由 media_kit 播放
  final String? streamUrl;

  /// 若需进一步进入网页嗅探页提取流地址则提供目标页面地址
  final String? pageUrl;

  /// 附加 HTTP 请求头（如 Referer 或 WebDAV Basic Auth）
  final Map<String, String> headers;

  final int? latencyMs;

  /// 多集源拆出的剧集直链列表（MacCMS vod_play_url 等）
  final List<SourceEpisode> episodes;

  bool get isDirectPlayable =>
      streamUrl != null && streamUrl!.trim().isNotEmpty;
}

/// 单个影视源测速结果
@immutable
class SourceSpeedTestResult {
  const SourceSpeedTestResult({
    required this.sourceId,
    required this.sourceName,
    required this.latencyMs,
    required this.reachable,
    this.statusCode,
    this.error,
  });

  final String sourceId;
  final String sourceName;
  final int latencyMs;
  final bool reachable;
  final int? statusCode;
  final String? error;
}

/// WebDAV 目录条目
@immutable
class WebDavEntry {
  const WebDavEntry({
    required this.name,
    required this.url,
    required this.isDirectory,
    this.sizeBytes,
  });

  final String name;
  final String url;
  final bool isDirectory;
  final int? sizeBytes;
}

/// 单集播放信息
@immutable
class SourceEpisode {
  const SourceEpisode({required this.label, required this.streamUrl});

  final String label;
  final String streamUrl;
}
