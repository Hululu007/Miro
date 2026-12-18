import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/video_sources_table.dart';

part 'source_dao.g.dart';

/// 开源影视源数据访问对象
@DriftAccessor(tables: <Type>[VideoSources])
class SourceDao extends DatabaseAccessor<AppDatabase> with _$SourceDaoMixin {
  SourceDao(super.db);

  Future<VideoSource?> getById(String sourceId) {
    return (select(videoSources)..where((t) => t.sourceId.equals(sourceId)))
        .getSingleOrNull();
  }

  Stream<List<VideoSource>> watchAll() {
    return (select(videoSources)
          ..orderBy(<OrderingTerm Function(VideoSources)>[
            (t) => OrderingTerm.asc(t.priority),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<VideoSource>> getEnabledSources() {
    return (select(videoSources)
          ..where((t) => t.enabled.equals(true))
          ..orderBy(<OrderingTerm Function(VideoSources)>[
            (t) => OrderingTerm.asc(t.priority),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .get();
  }

  Future<void> upsertSource(VideoSourcesCompanion entry) {
    return into(videoSources).insertOnConflictUpdate(entry);
  }

  Future<bool> upsertIfNewer(VideoSourcesCompanion entry) async {
    final existing = await getById(entry.sourceId.value);
    if (existing != null && !entry.updatedAt.value.isAfter(existing.updatedAt)) {
      return false;
    }
    await into(videoSources).insertOnConflictUpdate(entry);
    return true;
  }

  Future<int> setEnabled(String sourceId, bool enabled) {
    return (update(videoSources)..where((t) => t.sourceId.equals(sourceId)))
        .write(
          VideoSourcesCompanion(
            enabled: Value(enabled),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<int> deleteById(String sourceId) {
    return (delete(videoSources)..where((t) => t.sourceId.equals(sourceId)))
        .go();
  }
}
