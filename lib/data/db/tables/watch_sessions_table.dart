import 'package:drift/drift.dart';

/// 观影计时场次流水表 (`watch_sessions`)
///
/// 核心防冲突约束：只追加、不覆盖（INSERT OR IGNORE by session_id）。
/// 对应 SPEC.md 4.1：
/// session_id (UUID v4 PK), media_id, episode_num, episode_title,
/// start_time, end_time, wall_duration_sec, media_duration_sec,
/// playback_speed, rewatch_count, device_type, is_manual, created_at
@TableIndex(name: 'idx_watch_sessions_media_id', columns: {#mediaId})
@TableIndex(name: 'idx_watch_sessions_start_time', columns: {#startTime})
@TableIndex(name: 'idx_watch_sessions_device_type', columns: {#deviceType})
class WatchSessions extends Table {
  @override
  String get tableName => 'watch_sessions';

  TextColumn get sessionId => text()();

  TextColumn get mediaId => text()();

  IntColumn get episodeNum => integer().withDefault(const Constant(1))();

  TextColumn get episodeTitle => text().nullable()();

  DateTimeColumn get startTime => dateTime()();

  DateTimeColumn get endTime => dateTime()();

  /// 真实物理耗时（秒）
  IntColumn get wallDurationSec => integer()();

  /// 影片推进时长（秒）
  IntColumn get mediaDurationSec => integer()();

  RealColumn get playbackSpeed => real().withDefault(const Constant(1.0))();

  /// 观看遍数（TAKE）
  IntColumn get rewatchCount => integer().withDefault(const Constant(1))();

  /// android_phone / ipad
  TextColumn get deviceType => text()();

  /// 是否手动场记板补录
  BoolColumn get isManual => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId};
}
