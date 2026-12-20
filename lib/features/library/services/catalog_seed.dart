import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/reel_emblems.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import '../presentation/media_detail_screen.dart';
import 'maccms_catalog_service.dart';

/// 从馆藏（片库）点开一部片：只落一条临时浏览记录，不当成“想看”。
/// 退出详情时若仍只是浏览、没有任何观看/影评/笔记数据，就删掉这条临时记录。
Future<void> openCatalogEntry(
  BuildContext context,
  WidgetRef ref,
  CatalogEntry entry,
) async {
  final dao = ref.read(mediaDaoProvider);
  if (await dao.getById(entry.id) == null) {
    final meta = MediaMeta(
      year: entry.year,
      overview: entry.overview,
      epLabel: entry.episodeLabel,
      playbillTag: entry.episodeLabel.isEmpty ? null : entry.episodeLabel,
      emblemId: ReelEmblems.forSeed(entry.title).id,
    );
    await dao.upsertMedia(
      MediaItemsCompanion.insert(
        id: entry.id,
        title: entry.title,
        category: entry.category,
        posterUrl: Value(entry.posterUrl.isEmpty ? null : entry.posterUrl),
        status: Value(MediaStatus.browsed.dbValue),
        totalEpisodes: Value(_parseEpisodes(entry.episodeLabel)),
        metaJson: Value(meta.toJsonString()),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }
  if (!context.mounted) return;
  await MediaDetailScreen.open(context, entry.id);
  if (!context.mounted) return;
  final item = await dao.getById(entry.id);
  if (item == null || item.status != MediaStatus.browsed.dbValue) return;
  final db = ref.read(appDatabaseProvider);
  final sessions = await db.select(db.watchSessions).get();
  final reviews = await db.select(db.reviews).get();
  final notes = await db.select(db.timestampNotes).get();
  final hasData =
      sessions.any((s) => s.mediaId == entry.id) ||
      reviews.any((r) => r.mediaId == entry.id) ||
      notes.any((n) => n.mediaId == entry.id);
  if (!hasData) await dao.deleteCascade(entry.id);
}

/// 长按馆藏卡片：按指定分区/状态收入影库
Future<void> importCatalogEntry(
  WidgetRef ref,
  CatalogEntry entry,
  MediaStatus status,
  String category,
) async {
  final dao = ref.read(mediaDaoProvider);
  if (await dao.getById(entry.id) != null) return;
  final meta = MediaMeta(
    year: entry.year,
    overview: entry.overview,
    epLabel: entry.episodeLabel,
    playbillTag: entry.episodeLabel.isEmpty ? null : entry.episodeLabel,
    emblemId: ReelEmblems.forSeed(entry.title).id,
  );
  await dao.upsertMedia(
    MediaItemsCompanion.insert(
      id: entry.id,
      title: entry.title,
      category: category,
      posterUrl: Value(entry.posterUrl.isEmpty ? null : entry.posterUrl),
      status: Value(status.dbValue),
      totalEpisodes: Value(_parseEpisodes(entry.episodeLabel)),
      metaJson: Value(meta.toJsonString()),
      updatedAt: DateTime.now().toUtc(),
    ),
  );
}

/// 清掉上一版误把片库批量写成“想看”的临时数据（只清整批、无观看/影评/笔记的记录）。
Future<void> cleanupSeededCatalog(WidgetRef ref) async {
  final db = ref.read(appDatabaseProvider);
  final rows = await db.select(db.mediaItems).get();
  final seeded = rows
      .where(
        (m) =>
            m.id.startsWith('hongniu_') &&
            m.status == MediaStatus.wishlist.dbValue,
      )
      .toList();
  if (seeded.length < 50) return;
  final sessions = await db.select(db.watchSessions).get();
  final reviews = await db.select(db.reviews).get();
  final notes = await db.select(db.timestampNotes).get();
  bool hasData(String id) =>
      sessions.any((s) => s.mediaId == id) ||
      reviews.any((r) => r.mediaId == id) ||
      notes.any((n) => n.mediaId == id);
  for (final m in seeded) {
    if (hasData(m.id)) continue;
    await db.mediaDao.deleteCascade(m.id);
  }
}

int _parseEpisodes(String remark) {
  final m = RegExp(r'(?:全|更新至|更新到)\s*第?\s*(\d+)').firstMatch(remark);
  final n = int.tryParse(m?.group(1) ?? '');
  return (n != null && n > 0) ? n : 1;
}
