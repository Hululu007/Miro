import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models/db_enums.dart';
import '../tables/media_items_table.dart';

part 'media_dao.g.dart';

/// 影视作品主表数据访问对象
@DriftAccessor(tables: <Type>[MediaItems])
class MediaDao extends DatabaseAccessor<AppDatabase> with _$MediaDaoMixin {
  MediaDao(super.db);

  Future<MediaItem?> getById(String id) {
    return (select(
      mediaItems,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<bool> hasAny() async {
    final rows = await (select(mediaItems)..limit(1)).get();
    return rows.isNotEmpty;
  }

  Stream<List<MediaItem>> watchAll() {
    return (select(mediaItems)..orderBy(<OrderingTerm Function(MediaItems)>[
          (t) => OrderingTerm.desc(t.updatedAt),
        ]))
        .watch();
  }

  Stream<List<MediaItem>> watchByStatus(MediaStatus status) {
    return (select(mediaItems)
          ..where((t) => t.status.equals(status.dbValue))
          ..orderBy(<OrderingTerm Function(MediaItems)>[
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  /// 首页 35mm 胶卷与剧目单优先展示「在看」，并按最近更新倒序
  Stream<List<MediaItem>> watchActiveCarousel() {
    return (select(mediaItems)
          ..where(
            (t) => t.status.isIn(<String>[
              MediaStatus.watching.dbValue,
              MediaStatus.wishlist.dbValue,
            ]),
          )
          ..orderBy(<OrderingTerm Function(MediaItems)>[
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  /// 按分区和搜索关键词筛选影库作品
  Stream<List<MediaItem>> watchLibrary({String? category, String? query}) {
    final stmt = select(mediaItems);
    stmt.where((t) {
      Expression<bool> cond = t.status
          .equals(MediaStatus.browsed.dbValue)
          .not();
      if (category != null && category.isNotEmpty && category != '全部') {
        cond = cond & t.category.equals(category);
      }
      if (query != null && query.trim().isNotEmpty) {
        final pattern = '%${query.trim()}%';
        cond = cond & (t.title.like(pattern) | t.currentEpTitle.like(pattern));
      }
      return cond;
    });
    stmt.orderBy(<OrderingTerm Function(MediaItems)>[
      (t) => OrderingTerm.desc(t.updatedAt),
    ]);
    return stmt.watch();
  }

  /// 本周追更日历（按周几 1..7 排序）
  Future<List<MediaItem>> getAiringSchedule() {
    return (select(mediaItems)
          ..where((t) => t.airWeekday.isNotNull())
          ..orderBy(<OrderingTerm Function(MediaItems)>[
            (t) => OrderingTerm.asc(t.airWeekday),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .get();
  }

  /// 删除作品并清理其场次、影评与快门笔记
  Future<void> deleteCascade(String mediaId) async {
    await transaction(() async {
      await (delete(
        db.watchSessions,
      )..where((t) => t.mediaId.equals(mediaId))).go();
      await (delete(db.reviews)..where((t) => t.mediaId.equals(mediaId))).go();
      await (delete(
        db.timestampNotes,
      )..where((t) => t.mediaId.equals(mediaId))).go();
      await (delete(mediaItems)..where((t) => t.id.equals(mediaId))).go();
    });
  }

  /// 本地直接插入或覆盖更新
  Future<void> upsertMedia(MediaItemsCompanion entry) async {
    final id = entry.id.value;
    // 已存在时走局部 UPDATE：insertOnConflictUpdate 要求 INSERT 也带齐所有 NOT NULL 列，
    // 只改标题/标签/资料的局部 companion 会在冲突处理前就整条失败。
    if (await getById(id) != null) {
      await (update(mediaItems)..where((t) => t.id.equals(id))).write(entry);
      return;
    }
    await into(mediaItems).insert(entry);
  }

  /// VPS 增量同步拉取专用：仅当远端 updated_at 较新时覆盖本地记录
  Future<bool> upsertIfNewer(MediaItemsCompanion entry) async {
    final id = entry.id.value;
    final incomingUpdatedAt = entry.updatedAt.value;
    final existing = await getById(id);
    if (existing != null && !incomingUpdatedAt.isAfter(existing.updatedAt)) {
      return false;
    }
    await into(mediaItems).insertOnConflictUpdate(entry);
    return true;
  }

  /// 更新单部作品播放进度（退出播放页或切片结算时调用）
  Future<int> updatePlaybackProgress({
    required String mediaId,
    required int currentEpisode,
    String? currentEpTitle,
    required int lastPositionSec,
    MediaStatus? status,
    DateTime? updatedAt,
  }) {
    return (update(mediaItems)..where((t) => t.id.equals(mediaId))).write(
      MediaItemsCompanion(
        currentEpisode: Value(currentEpisode),
        currentEpTitle: currentEpTitle != null
            ? Value(currentEpTitle)
            : const Value.absent(),
        lastPositionSec: Value(lastPositionSec),
        status: status != null ? Value(status.dbValue) : const Value.absent(),
        updatedAt: Value((updatedAt ?? DateTime.now()).toUtc()),
      ),
    );
  }

  Future<int> deleteById(String id) {
    return (delete(mediaItems)..where((t) => t.id.equals(id))).go();
  }
}
