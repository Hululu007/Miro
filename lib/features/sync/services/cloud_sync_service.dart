import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;

import '../../../data/db/app_database.dart';
import '../models/cloud_sync_config.dart';
import 'snapshot_sync_service.dart';
import 'sync_crypto_service.dart';

/// Cloudflare Workers + R2 零知识加密增量同步引擎
///
/// 协议接口（明文放映密钥永不离开本地，云端仅以 SHA-256 前 32 位 `user_hash` 隔离目录）：
/// 1. `GET  /api/sync/:user_hash/version` — 冷启动极速校验最新 `version`；
/// 2. `GET  /api/sync/:user_hash/pull?since=N` — 拉取 `version > N` 的加密增量包并在本地逐一解密合并；
/// 3. `POST /api/sync/:user_hash/push` — 将本地快照经 Gzip + AES-256-GCM 加密后推送至 R2 并递增 `version`。
///
/// 合并防冲突原则（严格保留）：
/// - `watch_sessions`：按 `session_id` 严格 `INSERT OR IGNORE`（只追加、永不覆盖）；
/// - `media_items` / `reviews` / `video_sources`：按 `updated_at` 较新者覆盖（LWW）；
/// - `timestamp_notes`：同步文本与 `has_snapshot` 标记，保留本地已有 `snapshotPath`，截帧文件走独立异步队列按需同步。
class CloudSyncService {
  CloudSyncService({
    required this.db,
    required this.crypto,
    required this.snapshotQueue,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 6),
               receiveTimeout: const Duration(seconds: 12),
             ),
           );

  final AppDatabase db;
  final SyncCryptoService crypto;
  final SnapshotQueueStorage snapshotQueue;
  final Dio _dio;

  Options get _jsonOptions => Options(
    headers: const <String, Object>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  );

  /// 1. 冷启动极速校验云端最新版本号
  Future<int> fetchRemoteVersion({
    required String endpoint,
    required String syncCode,
  }) async {
    final userHash = await crypto.deriveUserHash(syncCode);
    final resp = await _dio.get<dynamic>(
      '$endpoint/api/sync/$userHash/version',
      options: _jsonOptions,
    );
    final data = resp.data;
    if (data is Map<String, dynamic> && data['version'] is num) {
      return (data['version'] as num).toInt();
    }
    throw const FormatException('Cloudflare Worker /version 返回格式异常');
  }

  /// 2. 拉取 sinceVersion 之后的加密增量包，本地解密后合并进 Drift SQLite
  Future<({int version, int appliedCount})> pullIncremental({
    required String endpoint,
    required String syncCode,
    required int sinceVersion,
  }) async {
    final userHash = await crypto.deriveUserHash(syncCode);
    final resp = await _dio.get<dynamic>(
      '$endpoint/api/sync/$userHash/pull',
      queryParameters: <String, Object>{'since': sinceVersion},
      options: _jsonOptions,
    );
    final data = resp.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Cloudflare Worker /pull 返回格式异常');
    }

    final remoteVer = (data['version'] as num?)?.toInt() ?? sinceVersion;
    final rawDeltas = data['deltas'];
    int applied = 0;

    if (rawDeltas is List) {
      for (final item in rawDeltas) {
        if (item is! Map<String, dynamic>) continue;
        final encodedPayload = item['payload'];
        if (encodedPayload is! String || encodedPayload.trim().isEmpty) {
          continue;
        }
        final decrypted = await crypto.decryptJsonPayload(
          syncCode: syncCode,
          encoded: encodedPayload,
        );
        applied += await _mergeDecryptedPayload(decrypted);
      }
    }

    return (version: remoteVer, appliedCount: applied);
  }

  /// 3. 将本地记录打包 -> Gzip -> AES-256-GCM 加密后推送至 Cloudflare Workers + R2
  Future<({int version, int recordCount})> pushEncryptedSnapshot({
    required String endpoint,
    required String syncCode,
  }) async {
    final userHash = await crypto.deriveUserHash(syncCode);
    final media = await db.select(db.mediaItems).get();
    final sessions = await db.select(db.watchSessions).get();
    final reviews = await db.select(db.reviews).get();
    final notes = await db.select(db.timestampNotes).get();
    final sources = await db.select(db.videoSources).get();

    final plainPayload = <String, Object?>{
      'schema_version': 2,
      'pushed_at': DateTime.now().toUtc().toIso8601String(),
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
      // 本地绝对文件路径永不上传；仅携带 has_snapshot 布尔标记以便其他设备按需从 R2 下载加密 WebP
      'timestamp_notes': notes
          .map(
            (n) => <String, Object?>{
              'note_id': n.noteId,
              'media_id': n.mediaId,
              'episode_num': n.episodeNum,
              'media_timestamp_sec': n.mediaTimestampSec,
              'note_text': n.noteText,
              'has_snapshot':
                  (n.snapshotPath != null &&
                      n.snapshotPath!.trim().isNotEmpty) ||
                  snapshotQueue.hasCloudSnapshot(n.noteId),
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

    final encryptedBase64 = await crypto.encryptJsonPayload(
      syncCode: syncCode,
      payload: plainPayload,
    );

    final resp = await _dio.post<dynamic>(
      '$endpoint/api/sync/$userHash/push',
      data: <String, Object>{'payload': encryptedBase64},
      options: _jsonOptions,
    );
    final data = resp.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Cloudflare Worker /push 返回格式异常');
    }
    final newVer = (data['version'] as num?)?.toInt() ?? 0;
    final totalRecords =
        media.length +
        sessions.length +
        reviews.length +
        notes.length +
        sources.length;
    return (version: newVer, recordCount: totalRecords);
  }

  /// 完整双端零知识校验与增量同步：
  /// 1. 极速校验云端 version；
  /// 2. 若云端 version > localVersion，逐包拉取并本地解密合并；
  /// 3. 若本地有待推送变更或 forcePush 为 true，加密推送至 R2 并更新最新 version。
  Future<CloudSyncResult> synchronize({
    required String endpoint,
    required String syncCode,
    required int localVersion,
    required bool shouldPush,
  }) async {
    final remoteVer = await fetchRemoteVersion(
      endpoint: endpoint,
      syncCode: syncCode,
    );

    int currentVer = localVersion;
    int pulled = 0;
    if (remoteVer > localVersion) {
      final pullRes = await pullIncremental(
        endpoint: endpoint,
        syncCode: syncCode,
        sinceVersion: localVersion,
      );
      currentVer = pullRes.version;
      pulled = pullRes.appliedCount;
    }

    int pushed = 0;
    if (shouldPush) {
      final pushRes = await pushEncryptedSnapshot(
        endpoint: endpoint,
        syncCode: syncCode,
      );
      if (pushRes.version >= currentVer) {
        currentVer = pushRes.version;
      }
      pushed = pushRes.recordCount;
    }

    final summary = (pulled == 0 && pushed == 0 && currentVer == localVersion)
        ? '加密云端校验完成 · 已是最新 v.$currentVer'
        : '零知识云同步完成 · v.$localVersion → v.$currentVer（解密合并 $pulled 条）';

    return CloudSyncResult(
      success: true,
      previousVersion: localVersion,
      newVersion: currentVer,
      pulledCount: pulled,
      pushedCount: pushed,
      message: summary,
    );
  }

  Future<int> _mergeDecryptedPayload(Map<String, dynamic> data) async {
    int applied = 0;

    // 1. media_items (updated_at LWW)
    final mediaList = data['media_items'];
    if (mediaList is List) {
      for (final raw in mediaList) {
        if (raw is! Map<String, dynamic>) continue;
        final id = raw['id'] as String?;
        final title = raw['title'] as String?;
        final category = raw['category'] as String?;
        final updatedAt = _parseDateTime(raw['updated_at']);
        if (id == null ||
            title == null ||
            category == null ||
            updatedAt == null) {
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
            currentEpisode: Value(
              (raw['current_episode'] as num?)?.toInt() ?? 0,
            ),
            currentEpTitle: Value(raw['current_ep_title'] as String?),
            lastPositionSec: Value(
              (raw['last_position_sec'] as num?)?.toInt() ?? 0,
            ),
            airWeekday: Value((raw['air_weekday'] as num?)?.toInt()),
            metaJson: Value((raw['meta_json'] as String?) ?? '{}'),
            updatedAt: updatedAt,
          ),
        );
        if (updated) applied++;
      }
    }

    // 2. watch_sessions (严格按 session_id 只追加去重，永不覆盖)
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
        final existing = await db.sessionDao.getById(sessionId);
        if (existing != null) continue;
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
            playbackSpeed: Value(
              (raw['playback_speed'] as num?)?.toDouble() ?? 1.0,
            ),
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

    // 3. reviews (updated_at LWW，支持软删除)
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
            isDeleted: Value(
              raw['is_deleted'] == true || raw['is_deleted'] == 1,
            ),
            updatedAt: updatedAt,
          ),
        );
        if (updated) applied++;
      }
    }

    // 4. timestamp_notes (保留本地已缓存的 snapshotPath，并登记云端存在加密截帧的 noteId 供按需下载)
    final noteList = data['timestamp_notes'];
    if (noteList is List) {
      final cloudSnapshotNoteIds = <String>[];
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
        final existing = await (db.select(
          db.timestampNotes,
        )..where((t) => t.noteId.equals(noteId))).getSingleOrNull();
        await db.noteDao.addNote(
          TimestampNotesCompanion.insert(
            noteId: noteId,
            mediaId: mediaId,
            episodeNum: Value((raw['episode_num'] as num?)?.toInt() ?? 1),
            mediaTimestampSec:
                (raw['media_timestamp_sec'] as num?)?.toInt() ?? 0,
            noteText: noteText,
            snapshotPath: existing?.snapshotPath != null
                ? Value(existing!.snapshotPath)
                : const Value.absent(),
            createdAt: createdAt,
          ),
        );
        if (raw['has_snapshot'] == true) {
          cloudSnapshotNoteIds.add(noteId);
        }
        if (existing == null) applied++;
      }
      if (cloudSnapshotNoteIds.isNotEmpty) {
        await snapshotQueue.markCloudSnapshotsAvailable(cloudSnapshotNoteIds);
      }
    }

    // 5. video_sources (updated_at LWW)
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

    return applied;
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toUtc();
  }
}
