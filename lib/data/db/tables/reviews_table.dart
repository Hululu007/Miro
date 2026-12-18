import 'package:drift/drift.dart';

/// 实体电影票根影评表 (`reviews`)
///
/// 对应 SPEC.md 4.1：
/// review_id (UUID PK), media_id, rating, content, ticket_style (light/dark),
/// watched_summary, is_deleted, updated_at
@TableIndex(name: 'idx_reviews_media_id', columns: {#mediaId})
@TableIndex(name: 'idx_reviews_updated_at', columns: {#updatedAt})
class Reviews extends Table {
  @override
  String get tableName => 'reviews';

  TextColumn get reviewId => text()();

  TextColumn get mediaId => text()();

  RealColumn get rating => real()();

  TextColumn get content => text()();

  /// light（骨白纸质版） / dark（墨黑典藏版）
  TextColumn get ticketStyle => text().withDefault(const Constant('light'))();

  TextColumn get watchedSummary => text().nullable()();

  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {reviewId};
}
