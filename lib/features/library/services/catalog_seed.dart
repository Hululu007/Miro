import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/reel_emblems.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import 'maccms_catalog_service.dart';

/// 把片库目录条目落成馆藏里的“想看”记录；已存在的不覆盖（保留本地状态与资料）。
Future<int> seedCatalogEntries(
  WidgetRef ref,
  List<CatalogEntry> entries,
) async {
  if (entries.isEmpty) return 0;
  final dao = ref.read(mediaDaoProvider);
  var added = 0;
  for (final entry in entries) {
    if (await dao.getById(entry.id) != null) continue;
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
        status: Value(MediaStatus.wishlist.dbValue),
        totalEpisodes: Value(_parseEpisodes(entry.episodeLabel)),
        metaJson: Value(meta.toJsonString()),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    added++;
  }
  return added;
}

int _parseEpisodes(String remark) {
  final m = RegExp(r'(?:全|更新至|更新到)\\s*第?\\s*(\\d+)').firstMatch(remark);
  final n = int.tryParse(m?.group(1) ?? '');
  return (n != null && n > 0) ? n : 1;
}
