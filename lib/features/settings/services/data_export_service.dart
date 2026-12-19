import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../data/db/app_database.dart';

/// 本地数据导出结果
@immutable
class DataExportResult {
  const DataExportResult({
    required this.format,
    required this.filePath,
    required this.content,
    required this.recordCount,
  });

  final String format;
  final String filePath;
  final String content;
  final int recordCount;
}

/// 本地观影档案 JSON / CSV 一键导出服务
class DataExportService {
  DataExportService({
    required this.db,
    Future<Directory> Function()? directoryResolver,
  }) : _directoryResolver =
           directoryResolver ?? getApplicationDocumentsDirectory;

  final AppDatabase db;
  final Future<Directory> Function() _directoryResolver;

  /// 构建完整 JSON 备份字符串（包含全部 5 张表，剔除本地截图绝对路径）
  Future<({String json, int totalRecords})> buildJsonBackup({
    int vpsVersion = 0,
  }) async {
    final media = await db.select(db.mediaItems).get();
    final sessions = await db.select(db.watchSessions).get();
    final reviews = await db.select(db.reviews).get();
    final notes = await db.select(db.timestampNotes).get();
    final sources = await db.select(db.videoSources).get();

    final payload = <String, Object?>{
      'app': 'ReelLog',
      'schema_version': 1,
      'vps_version': vpsVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'media_items': media
          .map(
            (m) => <String, Object?>{
              'id': m.id,
              'title': m.title,
              'category': m.category,
              'poster_url': m.posterUrl,
              'status': m.status,
              'total_episodes': m.totalEpisodes,
              'current_episode': m.currentEpisode,
              'current_ep_title': m.currentEpTitle,
              'last_position_sec': m.lastPositionSec,
              'air_weekday': m.airWeekday,
              'meta_json': m.metaJson,
              'updated_at': m.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
      'watch_sessions': sessions
          .map(
            (s) => <String, Object?>{
              'session_id': s.sessionId,
              'media_id': s.mediaId,
              'episode_num': s.episodeNum,
              'episode_title': s.episodeTitle,
              'start_time': s.startTime.toUtc().toIso8601String(),
              'end_time': s.endTime.toUtc().toIso8601String(),
              'wall_duration_sec': s.wallDurationSec,
              'media_duration_sec': s.mediaDurationSec,
              'playback_speed': s.playbackSpeed,
              'rewatch_count': s.rewatchCount,
              'device_type': s.deviceType,
              'is_manual': s.isManual,
              'created_at': s.createdAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
      'reviews': reviews
          .map(
            (r) => <String, Object?>{
              'review_id': r.reviewId,
              'media_id': r.mediaId,
              'rating': r.rating,
              'content': r.content,
              'ticket_style': r.ticketStyle,
              'watched_summary': r.watchedSummary,
              'is_deleted': r.isDeleted,
              'updated_at': r.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
      'timestamp_notes': notes
          .map(
            (n) => <String, Object?>{
              'note_id': n.noteId,
              'media_id': n.mediaId,
              'episode_num': n.episodeNum,
              'media_timestamp_sec': n.mediaTimestampSec,
              'note_text': n.noteText,
              'created_at': n.createdAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
      'video_sources': sources
          .map(
            (v) => <String, Object?>{
              'source_id': v.sourceId,
              'name': v.name,
              'type': v.type,
              'rule_payload': v.rulePayload,
              'priority': v.priority,
              'enabled': v.enabled,
              'updated_at': v.updatedAt.toUtc().toIso8601String(),
            },
          )
          .toList(growable: false),
    };

    const encoder = JsonEncoder.withIndent('  ');
    final total =
        media.length +
        sessions.length +
        reviews.length +
        notes.length +
        sources.length;
    return (json: encoder.convert(payload), totalRecords: total);
  }

  /// 构建观影场次明细 CSV（带 UTF-8 BOM 以兼容 Excel 中文打开）
  Future<({String csv, int rowCount})> buildSessionsCsv() async {
    final media = await db.select(db.mediaItems).get();
    final mediaMap = <String, MediaItem>{for (final m in media) m.id: m};
    final sessions = await db.sessionDao.getInRange();

    final buf = StringBuffer('\uFEFF');
    buf.writeln(
      'session_id,media_id,title,category,episode_num,episode_title,'
      'start_time,end_time,wall_duration_sec,media_duration_sec,'
      'playback_speed,rewatch_count,device_type,is_manual',
    );

    for (final s in sessions) {
      final item = mediaMap[s.mediaId];
      final fields = <String>[
        s.sessionId,
        s.mediaId,
        item?.title ?? '',
        item?.category ?? '',
        s.episodeNum.toString(),
        s.episodeTitle ?? '',
        s.startTime.toUtc().toIso8601String(),
        s.endTime.toUtc().toIso8601String(),
        s.wallDurationSec.toString(),
        s.mediaDurationSec.toString(),
        s.playbackSpeed.toStringAsFixed(2),
        s.rewatchCount.toString(),
        s.deviceType,
        s.isManual ? 'true' : 'false',
      ];
      buf.writeln(fields.map(_escapeCsv).join(','));
    }

    return (csv: buf.toString(), rowCount: sessions.length);
  }

  /// 导出完整 JSON 文件至本地目录
  Future<DataExportResult> exportJsonToFile({int vpsVersion = 0}) async {
    final built = await buildJsonBackup(vpsVersion: vpsVersion);
    final dir = await _directoryResolver();
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final fileName = 'reellog_backup_v${vpsVersion}_${_timestampSlug()}.json';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(built.json, encoding: utf8);
    return DataExportResult(
      format: 'JSON',
      filePath: file.path,
      content: built.json,
      recordCount: built.totalRecords,
    );
  }

  /// 导出观影场次 CSV 文件至本地目录
  Future<DataExportResult> exportCsvToFile() async {
    final built = await buildSessionsCsv();
    final dir = await _directoryResolver();
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final fileName = 'reellog_sessions_${_timestampSlug()}.csv';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(built.csv, encoding: utf8);
    return DataExportResult(
      format: 'CSV',
      filePath: file.path,
      content: built.csv,
      recordCount: built.rowCount,
    );
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static String _timestampSlug() {
    final n = DateTime.now();
    String p2(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${p2(n.month)}${p2(n.day)}_${p2(n.hour)}${p2(n.minute)}${p2(n.second)}';
  }
}
