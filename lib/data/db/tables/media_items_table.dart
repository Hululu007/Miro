import 'package:drift/drift.dart';

/// 影视作品主表 (`media_items`)
///
/// 对应 SPEC.md 4.1：
/// id (PK), title, category, poster_url, status, total_episodes,
/// current_episode, current_ep_title, last_position_sec, air_weekday,
/// meta_json, updated_at
@TableIndex(name: 'idx_media_items_status', columns: {#status})
@TableIndex(name: 'idx_media_items_category', columns: {#category})
@TableIndex(name: 'idx_media_items_updated_at', columns: {#updatedAt})
class MediaItems extends Table {
  @override
  String get tableName => 'media_items';

  TextColumn get id => text()();

  TextColumn get title => text()();

  TextColumn get category => text()();

  TextColumn get posterUrl => text().nullable()();

  /// watching / wishlist / completed / on_hold / dropped
  TextColumn get status => text().withDefault(const Constant('wishlist'))();

  IntColumn get totalEpisodes => integer().withDefault(const Constant(0))();

  IntColumn get currentEpisode => integer().withDefault(const Constant(0))();

  TextColumn get currentEpTitle => text().nullable()();

  IntColumn get lastPositionSec => integer().withDefault(const Constant(0))();

  /// 连载更新星期几（1=周一 .. 7=周日）
  IntColumn get airWeekday => integer().nullable()();

  /// 扩展元数据 JSON（年份、默认徽标、导演、制作公司、简介等）
  TextColumn get metaJson => text().nullable()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
