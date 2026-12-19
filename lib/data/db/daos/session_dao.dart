import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/watch_sessions_table.dart';

part 'session_dao.g.dart';

/// 观影场次数据访问对象（核心防冲突原则：只追加、不覆盖）
@DriftAccessor(tables: <Type>[WatchSessions])
class SessionDao extends DatabaseAccessor<AppDatabase> with _$SessionDaoMixin {
  SessionDao(super.db);

  /// 追加单条观影场次（INSERT OR IGNORE，保证同一 session_id 永不被覆盖）
  Future<int> appendSession(WatchSessionsCompanion entry) {
    return into(watchSessions).insert(entry, mode: InsertMode.insertOrIgnore);
  }

  /// 批量追加观影场次（VPS 增量拉取专用：INSERT OR IGNORE）
  Future<void> appendSessionsBatch(List<WatchSessionsCompanion> entries) async {
    if (entries.isEmpty) return;
    await batch((Batch b) {
      b.insertAll(watchSessions, entries, mode: InsertMode.insertOrIgnore);
    });
  }

  /// 删除单条放映记录（用户主动清理误触 / 错误记录）
  Future<int> deleteById(String sessionId) {
    return (delete(watchSessions)
          ..where((t) => t.sessionId.equals(sessionId)))
        .go();
  }

  Future<WatchSession?> getById(String sessionId) {
    return (select(watchSessions)
          ..where((t) => t.sessionId.equals(sessionId)))
        .getSingleOrNull();
  }

  Stream<List<WatchSession>> watchRecent({int limit = 50}) {
    return (select(watchSessions)
          ..orderBy(<OrderingTerm Function(WatchSessions)>[
            (t) => OrderingTerm.desc(t.startTime),
          ])
          ..limit(limit))
        .watch();
  }

  Future<List<WatchSession>> getByMediaId(String mediaId) {
    return (select(watchSessions)
          ..where((t) => t.mediaId.equals(mediaId))
          ..orderBy(<OrderingTerm Function(WatchSessions)>[
            (t) => OrderingTerm.desc(t.startTime),
          ]))
        .get();
  }

  /// 获取某作品已记录的最高观看遍数（供场记板 TAKE 展示）
  Future<int> getLatestTakeCount(String mediaId) async {
    final maxExpr = watchSessions.rewatchCount.max();
    final query = selectOnly(watchSessions)
      ..addColumns(<Expression<Object>>[maxExpr])
      ..where(watchSessions.mediaId.equals(mediaId));
    final row = await query.getSingleOrNull();
    return row?.read(maxExpr) ?? 1;
  }

  /// 按时间区间拉取原始场次（供统计引擎与本地导出使用）
  Future<List<WatchSession>> getInRange({DateTime? from, DateTime? to}) {
    final stmt = select(watchSessions);
    stmt.where((t) {
      Expression<bool> cond = const Constant<bool>(true);
      if (from != null) {
        cond = cond & t.startTime.isBiggerOrEqualValue(from.toUtc());
      }
      if (to != null) {
        cond = cond & t.startTime.isSmallerThanValue(to.toUtc());
      }
      return cond;
    });
    stmt.orderBy(<OrderingTerm Function(WatchSessions)>[
      (t) => OrderingTerm.desc(t.startTime),
    ]);
    return stmt.get();
  }

  /// 防睡着检测确认后修正本地单条场次的结束时间与耗时
  Future<int> correctSessionEndTime({
    required String sessionId,
    required DateTime correctedEndTime,
    required int correctedWallDurationSec,
    required int correctedMediaDurationSec,
  }) {
    final safeWall = correctedWallDurationSec < 1 ? 1 : correctedWallDurationSec;
    final safeMedia =
        correctedMediaDurationSec < 1 ? 1 : correctedMediaDurationSec;
    return (update(watchSessions)..where((t) => t.sessionId.equals(sessionId)))
        .write(
          WatchSessionsCompanion(
            endTime: Value(correctedEndTime.toUtc()),
            wallDurationSec: Value(safeWall),
            mediaDurationSec: Value(safeMedia),
          ),
        );
  }
}
