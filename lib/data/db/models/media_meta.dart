import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// 对应 media_items.meta_json 的结构化扩展字段
@immutable
class MediaMeta {
  const MediaMeta({
    this.year = '',
    this.emblemId,
    this.posterKey,
    this.tintColor = const Color(0xFF2E5254),
    this.epLabel,
    this.progressPct,
    this.playbillTag,
    this.overview = '',
    this.tags = const <String>[],
    this.externalUrl = '',
    this.rating,
    this.sourceId,
    this.sourceName,
    this.episodes = const <MediaEpisode>[],
  });

  final String year;
  final String? emblemId;
  final String? posterKey;
  final Color tintColor;
  final String? epLabel;
  final int? progressPct;
  final String? playbillTag;

  /// 豆瓣 / B 站等外部详情页地址，以及用户手动补全的简介、标签
  final String overview;
  final List<String> tags;
  final String externalUrl;
  final double? rating;

  /// 上次播放使用的源与剧集直链（用于继续观看 / 详情页选集）
  final String? sourceId;
  final String? sourceName;
  final List<MediaEpisode> episodes;

  MediaMeta copyWith({
    String? year,
    String? emblemId,
    String? posterKey,
    Color? tintColor,
    String? epLabel,
    int? progressPct,
    String? playbillTag,
    String? overview,
    List<String>? tags,
    String? externalUrl,
    double? rating,
    String? sourceId,
    String? sourceName,
    List<MediaEpisode>? episodes,
  }) {
    return MediaMeta(
      year: year ?? this.year,
      emblemId: emblemId ?? this.emblemId,
      posterKey: posterKey ?? this.posterKey,
      tintColor: tintColor ?? this.tintColor,
      epLabel: epLabel ?? this.epLabel,
      progressPct: progressPct ?? this.progressPct,
      playbillTag: playbillTag ?? this.playbillTag,
      overview: overview ?? this.overview,
      tags: tags ?? this.tags,
      externalUrl: externalUrl ?? this.externalUrl,
      rating: rating ?? this.rating,
      sourceId: sourceId ?? this.sourceId,
      sourceName: sourceName ?? this.sourceName,
      episodes: episodes ?? this.episodes,
    );
  }

  static MediaMeta parse(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return const MediaMeta();
    }
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return const MediaMeta();
      final tintRaw = decoded['tintHex'];
      Color tint = const Color(0xFF2E5254);
      if (tintRaw is int) {
        tint = Color(tintRaw);
      } else if (tintRaw is String) {
        final parsed = int.tryParse(tintRaw.replaceFirst('#', ''), radix: 16);
        if (parsed != null) {
          tint = Color(parsed <= 0xFFFFFF ? (0xFF000000 | parsed) : parsed);
        }
      }
      return MediaMeta(
        year: (decoded['year'] as String?) ?? '',
        emblemId: decoded['emblem'] as String?,
        posterKey: decoded['posterKey'] as String?,
        tintColor: tint,
        epLabel: decoded['epLabel'] as String?,
        progressPct: (decoded['progressPct'] as num?)?.toInt(),
        playbillTag: decoded['playbillTag'] as String?,
        overview: (decoded['overview'] as String?) ?? '',
        tags:
            (decoded['tags'] as List?)?.map((e) => e.toString()).toList() ??
            const <String>[],
        externalUrl: (decoded['externalUrl'] as String?) ?? '',
        rating: (decoded['rating'] as num?)?.toDouble(),
        sourceId: decoded['sourceId'] as String?,
        sourceName: decoded['sourceName'] as String?,
        episodes:
            (decoded['episodes'] as List?)
                ?.whereType<Map>()
                .map(
                  (m) => MediaEpisode(
                    label: (m['label'] ?? '').toString(),
                    url: (m['url'] ?? '').toString(),
                  ),
                )
                .where((e) => e.url.isNotEmpty)
                .toList(growable: false) ??
            const <MediaEpisode>[],
      );
    } catch (_) {
      return const MediaMeta();
    }
  }

  String toJsonString() {
    return jsonEncode(<String, Object?>{
      'year': year,
      if (emblemId != null) 'emblem': emblemId,
      if (posterKey != null) 'posterKey': posterKey,
      'tintHex': tintColor.toARGB32(),
      if (epLabel != null) 'epLabel': epLabel,
      if (progressPct != null) 'progressPct': progressPct,
      if (playbillTag != null) 'playbillTag': playbillTag,
      if (overview.isNotEmpty) 'overview': overview,
      if (tags.isNotEmpty) 'tags': tags,
      if (externalUrl.isNotEmpty) 'externalUrl': externalUrl,
      if (rating != null) 'rating': rating,
      if (sourceId != null) 'sourceId': sourceId,
      if (sourceName != null) 'sourceName': sourceName,
      if (episodes.isNotEmpty)
        'episodes': episodes
            .map((e) => <String, String>{'label': e.label, 'url': e.url})
            .toList(growable: false),
    });
  }

  /// 计算用于游标进度条展示的百分比 (0..100)
  int resolveProgressPct({
    required int currentEpisode,
    required int totalEpisodes,
  }) {
    if (progressPct != null) {
      return progressPct!.clamp(0, 100);
    }
    if (totalEpisodes > 0 && currentEpisode > 0) {
      return ((currentEpisode / totalEpisodes) * 100).round().clamp(0, 100);
    }
    return 0;
  }

  /// 生成用于胶卷与信息栏的集数标签（如 EP.08 / 正片）
  String resolveEpisodeBadge(int currentEpisode) {
    if (epLabel != null && epLabel!.isNotEmpty) return epLabel!;
    if (currentEpisode <= 0) return '未开播';
    return 'EP.${currentEpisode.toString().padLeft(2, '0')}';
  }
}

/// 剧集直链条目（存于 metaJson，供继续观看 / 详情页选集）
class MediaEpisode {
  const MediaEpisode({required this.label, required this.url});

  final String label;
  final String url;
}
