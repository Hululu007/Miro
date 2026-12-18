import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/reviews_table.dart';

part 'review_dao.g.dart';

/// 实体电影票根影评数据访问对象
@DriftAccessor(tables: <Type>[Reviews])
class ReviewDao extends DatabaseAccessor<AppDatabase> with _$ReviewDaoMixin {
  ReviewDao(super.db);

  Future<Review?> getById(String reviewId) {
    return (select(reviews)..where((t) => t.reviewId.equals(reviewId)))
        .getSingleOrNull();
  }

  /// 监听所有未软删除的影评票根
  Stream<List<Review>> watchActiveReviews() {
    return (select(reviews)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy(<OrderingTerm Function(Reviews)>[
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  /// 一次性查询所有未软删除的影评票根
  Future<List<Review>> getActiveReviews() {
    return (select(reviews)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy(<OrderingTerm Function(Reviews)>[
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .get();
  }

  Stream<List<Review>> watchByMediaId(String mediaId) {
    return (select(reviews)
          ..where(
            (t) => t.mediaId.equals(mediaId) & t.isDeleted.equals(false),
          )
          ..orderBy(<OrderingTerm Function(Reviews)>[
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  Future<void> upsertReview(ReviewsCompanion entry) {
    return into(reviews).insertOnConflictUpdate(entry);
  }

  /// VPS 增量同步拉取专用：按 updated_at 较新者覆盖
  Future<bool> upsertIfNewer(ReviewsCompanion entry) async {
    final existing = await getById(entry.reviewId.value);
    if (existing != null && !entry.updatedAt.value.isAfter(existing.updatedAt)) {
      return false;
    }
    await into(reviews).insertOnConflictUpdate(entry);
    return true;
  }

  /// 软删除影评以兼容双端增量同步
  Future<int> softDelete(String reviewId, {DateTime? deletedAt}) {
    return (update(reviews)..where((t) => t.reviewId.equals(reviewId))).write(
      ReviewsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value((deletedAt ?? DateTime.now()).toUtc()),
      ),
    );
  }
}
