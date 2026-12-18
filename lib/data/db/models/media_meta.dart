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
  });

  final String year;
  final String? emblemId;
  final String? posterKey;
  final Color tintColor;
  final String? epLabel;
  final int? progressPct;
  final String? playbillTag;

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
