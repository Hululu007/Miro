import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'daos/media_dao.dart';
import 'daos/note_dao.dart';
import 'daos/review_dao.dart';
import 'daos/session_dao.dart';
import 'daos/source_dao.dart';
import 'daos/stats_dao.dart';

/// 全局单例 Drift 数据库 Provider
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final mediaDaoProvider = Provider<MediaDao>(
  (ref) => ref.watch(appDatabaseProvider).mediaDao,
);

final sessionDaoProvider = Provider<SessionDao>(
  (ref) => ref.watch(appDatabaseProvider).sessionDao,
);

final reviewDaoProvider = Provider<ReviewDao>(
  (ref) => ref.watch(appDatabaseProvider).reviewDao,
);

final noteDaoProvider = Provider<NoteDao>(
  (ref) => ref.watch(appDatabaseProvider).noteDao,
);

final sourceDaoProvider = Provider<SourceDao>(
  (ref) => ref.watch(appDatabaseProvider).sourceDao,
);

final statsDaoProvider = Provider<StatsDao>(
  (ref) => ref.watch(appDatabaseProvider).statsDao,
);
