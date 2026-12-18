import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;

import '../../../data/db/app_database.dart';
import '../models/vps_sync_config.dart';

/// 个人 VPS 极简免登录增量同步服务（严格对齐 SPEC 4.3）
///
/// 协议端点（统一携带 `X-ReelLog-Token` 请求头）：
/// 1. `GET /api/sync/version` — 极速校验远端全局版本号；
/// 2. `GET /api/sync/pull?since_version=N` — 拉取远端增量数据并无冲突合并到本地 Drift 库；
/// 3. `POST /api/sync/push` — 推送本地数据（`watch_sessions` 只追加不覆盖，其余表按 `updated_at` 较新者覆盖；`timestamp_notes.snapshot_path` 永不上传）。
class VpsSyncService {
  VpsSyncService({
    required this.db,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 12),
              ),
            );

  final AppDatabase db;
  final Dio _dio;

  Options _authOptions(String token) => Options(
        headers: <String, Object>{
          'X-ReelLog-Token': token.trim(),
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      );

  /// 1. 冷启动极速校验远端全局 version
  Future<int> fetchRemoteVersion({
    required String endpoint,
    required String token,
  }) async {
    final resp = await _dio.get<dynamic>(
      '$endpoint/api/sync/version',
      options: _authOptions(token),
    );
    final data = resp.data;
    if (data is Map<String, dynamic> && data['version'] is num) {
      return (data['version'] as num).toInt();
    }
    throw const FormatException('VPS /api/sync/version 返回格式异常');
  }

  /// 2. 拉取 since_version 之后的远端增量并按防冲突策略落入本地 SQLite
  Future<({int version, int appliedCount})> pullIncremental({
    required String endpoint,
    required String token,
    required int sinceVersion,
  }) async {
    final resp = await _dio.get<dynamic>(
      '$endpoint/api/sync/pull',
      queryParameters: <String, Object>{'since_version': sinceVersion},
      options: _authOptions(token),
    );
    final data = resp.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('VPS /api/sync/pull 返回格式异常');
    }

    final remoteVer = (data['version'] as num?)?.toInt() ?? sinceVersion;
    int applied = 0;

    // media_items: upsertIfNewer
    final mediaList = data['media_items'];
    if (mediaList is List) {
      for (final raw in mediaList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = raw['id'] as String?;
        final title = raw['title'] as String?;
        final category = raw['category'] as String?;
        final updatedAt = _parseDateTime(raw['updated_at']);
        if (id == null || title == null || category == null || updatedAt == null) {
          continue;
        }
        final updated = await db.mediaDao.upsertIfNewer(
          MediaItemsCompanion.insert(
            id: id,
            title: title,
            category: category,
            posterUrl: Value(raw['poster_url'] as String?),
            status: Value((raw['status'] as String?) ?? 'wishlist'),
            totalEpisodes: Value((raw['total_episodes'] as num?)?.toInt() ?? 0),
            currentEpisode:
                Value((raw['current_episode'] as num?)?.toInt() ?? 0),
            currentEpTitle: Value(raw['current_ep_title'] as String?),
            lastPositionSec:
                Value((raw['last_position_sec'] as num?)?.toInt() ?? 0),
            airWeekday: Value((raw['air_weekday'] as num?)?.toInt()),
            metaJson: Value((raw['meta_json'] as String?) ?? '{}'),
            updatedAt: updatedAt,
          ),
        );
        if (updated) applied++;
      }
    }

    // watch_sessions: 严格 INSERT OR IGNORE（只追加、不覆盖）
    final sessionList = data['watch_sessions'];
    if (sessionList is List && sessionList.isNotEmpty) {
      final companions = <WatchSessionsCompanion>[];
      for (final raw in sessionList) {
        if (raw is! Map<String, dynamic>) continue;
        final sessionId = raw['session_id'] as String?;
        final mediaId = raw['media_id'] as String?;
        final startTime = _parseDateTime(raw['start_time']);
        final endTime = _parseDateTime(raw['end_time']);
        final createdAt = _parseDateTime(raw['created_at']);
        if (sessionId == null ||
            mediaId == null ||
            startTime == null ||
            endTime == null ||
            createdAt == null) {
          continue;
        }
        companions.add(
          WatchSessionsCompanion.insert(
            sessionId: sessionId,
            mediaId: mediaId,
            episodeNum: Value((raw['episode_num'] as num?)?.toInt() ?? 1),
            episodeTitle: Value(raw['episode_title'] as String?),
            startTime: startTime,
            endTime: endTime,
            wallDurationSec: (raw['wall_duration_sec'] as num?)?.toInt() ?? 0,
            mediaDurationSec: (raw['media_duration_sec'] as num?)?.toInt() ?? 0,
            playbackSpeed:
                Value((raw['playback_speed'] as num?)?.toDouble() ?? 1.0),
            rewatchCount: Value((raw['rewatch_count'] as num?)?.toInt() ?? 1),
            deviceType: (raw['device_type'] as String?) ?? 'android_phone',
            isManual: Value(raw['is_manual'] == true || raw['is_manual'] == 1),
            createdAt: createdAt,
          ),
        );
      }
      if (companions.isNotEmpty) {
        await db.sessionDao.appendSessionsBatch(companions);
        applied += companions.length;
      }
    }

    // reviews: upsertIfNewer（含软删除状态）
    final reviewList = data['reviews'];
    if (reviewList is List) {
      for (final raw in reviewList) {
        if (raw is! Map<String, dynamic>) continue;
        final reviewId = raw['review_id'] as String?;
        final mediaId = raw['media_id'] as String?;
        final content = raw['content'] as String?;
        final updatedAt = _parseDateTime(raw['updated_at']);
        if (reviewId == null ||
            mediaId == null ||
            content == null ||
            updatedAt == null) {
          continue;
        }
        final updated = await db.reviewDao.upsertIfNewer(
          ReviewsCompanion.insert(
            reviewId: reviewId,
            mediaId: mediaId,
            rating: (raw['rating'] as num?)?.toDouble() ?? 5.0,
            content: content,
            ticketStyle: Value((raw['ticket_style'] as String?) ?? 'light'),
            watchedSummary: Value(raw['watched_summary'] as String?),
            isDeleted:
                Value(raw['is_deleted'] == true || raw['is_deleted'] == 1),
            updatedAt: updatedAt,
          ),
        );
        if (updated) applied++;
      }
    }

    // timestamp_notes: 保留本地已存在的 snapshotPath，仅同步文本与时间戳
    final noteList = data['timestamp_notes'];
    if (noteList is List) {
      for (final raw in noteList) {
        if (raw is! Map<String, dynamic>) continue;
        final noteId = raw['note_id'] as String?;
        final mediaId = raw['media_id'] as String?;
        final noteText = raw['note_text'] as String?;
        final createdAt = _parseDateTime(raw['created_at']);
        if (noteId == null ||
            mediaId == null ||
            noteText == null ||
            createdAt == null) {
          continue;
        }
        await db.noteDao.addNote(
          TimestampNotesCompanion.insert(
            noteId: noteId,
            mediaId: mediaId,
            episodeNum: Value((raw['episode_num'] as num?)?.toInt() ?? 1),
            mediaTimestampSec:
                (raw['media_timestamp_sec'] as num?)?.toInt() ?? 0,
            noteText: noteText,
            createdAt: createdAt,
          ),
        );
        applied++;
      }
    }

    // video_sources: upsertIfNewer
    final sourceList = data['video_sources'];
    if (sourceList is List) {
      for (final raw in sourceList) {
        if (raw is! Map<String, dynamic>) continue;
        final sourceId = raw['source_id'] as String?;
        final name = raw['name'] as String?;
        final type = raw['type'] as String?;
        final rulePayload = raw['rule_payload'] as String?;
        final updatedAt = _parseDateTime(raw['updated_at']);
        if (sourceId == null ||
            name == null ||
            type == null ||
            rulePayload == null ||
            updatedAt == null) {
          continue;
        }
        final updated = await db.sourceDao.upsertIfNewer(
          VideoSourcesCompanion.insert(
            sourceId: sourceId,
            name: name,
            type: type,
            rulePayload: rulePayload,
            priority: Value((raw['priority'] as num?)?.toInt() ?? 0),
            enabled: Value(raw['enabled'] != false && raw['enabled'] != 0),
            updatedAt: updatedAt,
          ),
        );
        if (updated) applied++;
      }
    }

    return (version: remoteVer, appliedCount: applied);
  }

  /// 3. 推送本地状态至个人 VPS（服务端幂等处理只追加与 LWW）
  Future<({int version, int appliedCount})> pushLocalSnapshot({
    required String endpoint,
    required String token,
  }) async {
    final media = await db.select(db.mediaItems).get();
    final sessions = await db.select(db.watchSessions).get();
    final reviews = await db.select(db.reviews).get();
    final notes = await db.select(db.timestampNotes).get();
    final sources = await db.select(db.videoSources).get();

    final body = <String, Object?>{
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
      // 严守 SPEC 4.1：timestamp_notes.snapshot_path 仅存本地，永不同步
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

    final resp = await _dio.post<dynamic>(
      '$endpoint/api/sync/push',
      data: body,
      options: _authOptions(token),
    );
    final data = resp.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('VPS /api/sync/push 返回格式异常');
    }
    final newVer = (data['version'] as num?)?.toInt() ?? 0;
    int pushed = 0;
    final applied = data['applied'];
    if (applied is Map) {
      for (final v in applied.values) {
        if (v is num) pushed += v.toInt();
      }
    }
    return (version: newVer, appliedCount: pushed);
  }

  /// 完整双端校验与增量合并流程：
  /// 1. 极速校验远端 version；
  /// 2. 若远端 version > localVersion 则拉取合并；
  /// 3. 若本地有待推送变更或 forcePush 为 true 则推送至 VPS。
  Future<VpsSyncResult> synchronize({
    required String endpoint,
    required String token,
    required int localVersion,
    required bool shouldPush,
  }) async {
    final remoteVer = await fetchRemoteVersion(
      endpoint: endpoint,
      token: token,
    );

    int currentVer = localVersion;
    int pulled = 0;
    if (remoteVer > localVersion) {
      final pullRes = await pullIncremental(
        endpoint: endpoint,
        token: token,
        sinceVersion: localVersion,
      );
      currentVer = pullRes.version;
      pulled = pullRes.appliedCount;
    }

    int pushed = 0;
    if (shouldPush) {
      final pushRes = await pushLocalSnapshot(
        endpoint: endpoint,
        token: token,
      );
      if (pushRes.version >= currentVer) {
        currentVer = pushRes.version;
      }
      pushed = pushRes.appliedCount;
    }

    final summary = (pulled == 0 && pushed == 0 && currentVer == localVersion)
        ? 'VPS 校验完成 · 已是最新 v.$currentVer'
        : 'VPS 增量合并完成 · v.$localVersion → v.$currentVer（拉取 $pulled / 推送 $pushed）';

    return VpsSyncResult(
      success: true,
      previousVersion: localVersion,
      newVersion: currentVer,
      pulledCount: pulled,
      pushedCount: pushed,
      message: summary,
    );
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toUtc();
  }
}
