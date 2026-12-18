import 'package:drift/drift.dart';

/// 开源影视源配置表 (`video_sources`)
///
/// 对应 SPEC.md 4.1：
/// source_id, name, type (rule_json/webview_sniff/webdav),
/// rule_payload, priority, enabled, updated_at
@TableIndex(name: 'idx_video_sources_priority', columns: {#priority})
class VideoSources extends Table {
  @override
  String get tableName => 'video_sources';

  TextColumn get sourceId => text()();

  TextColumn get name => text()();

  /// rule_json / webview_sniff / webdav
  TextColumn get type => text()();

  TextColumn get rulePayload => text()();

  IntColumn get priority => integer().withDefault(const Constant(0))();

  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {sourceId};
}
