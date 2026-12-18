import 'package:drift/drift.dart';

/// 观影快门时间戳笔记表 (`timestamp_notes`)
///
/// 对应 SPEC.md 4.1：
/// note_id, media_id, episode_num, media_timestamp_sec, note_text,
/// snapshot_path (仅存本地不同步), created_at
@TableIndex(name: 'idx_timestamp_notes_media_id', columns: {#mediaId})
@TableIndex(name: 'idx_timestamp_notes_created_at', columns: {#createdAt})
class TimestampNotes extends Table {
  @override
  String get tableName => 'timestamp_notes';

  TextColumn get noteId => text()();

  TextColumn get mediaId => text()();

  IntColumn get episodeNum => integer().withDefault(const Constant(1))();

  IntColumn get mediaTimestampSec => integer()();

  TextColumn get noteText => text()();

  /// 仅存本地截帧路径，不同步至 VPS
  TextColumn get snapshotPath => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {noteId};
}
