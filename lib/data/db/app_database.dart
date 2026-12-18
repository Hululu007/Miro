import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/media_dao.dart';
import 'daos/note_dao.dart';
import 'daos/review_dao.dart';
import 'daos/session_dao.dart';
import 'daos/source_dao.dart';
import 'daos/stats_dao.dart';
import 'tables/media_items_table.dart';
import 'tables/reviews_table.dart';
import 'tables/timestamp_notes_table.dart';
import 'tables/video_sources_table.dart';
import 'tables/watch_sessions_table.dart';

part 'app_database.g.dart';

/// 放映室 ReelLog 本地 SQLite 数据库（Drift）
@DriftDatabase(
  tables: <Type>[
    MediaItems,
    WatchSessions,
    Reviews,
    TimestampNotes,
    VideoSources,
  ],
  daos: <Type>[
    MediaDao,
    SessionDao,
    ReviewDao,
    NoteDao,
    SourceDao,
    StatsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // 后续版本迁移逻辑预留入口
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'reellog_db');
  }
}
