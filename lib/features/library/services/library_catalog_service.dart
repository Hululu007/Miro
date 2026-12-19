import 'package:drift/drift.dart' show Value;

import '../../../data/db/app_database.dart';
import '../../../data/db/daos/media_dao.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import 'metadata_models.dart';
import 'metadata_service.dart';

/// 馆藏剧目首次启动/再次打开时自动铺底：豆瓣周榜（电影/国产剧/海外剧）+ Bangumi 高分日漫。
/// 只补库里没有的条目，绝不动用户已有的收藏、进度与资料。
class LibraryCatalogService {
  LibraryCatalogService({
    required this.metadataService,
    required this.mediaDao,
  });

  final MetadataService metadataService;
  final MediaDao mediaDao;

  /// 每次冷启动调用一次即可：已有条目跳过，只补新增与下榜后重新上榜的。
  Future<int> refreshCatalog() async {
    final candidates = await metadataService.discoverFilms(limit: 40);
    if (candidates.isEmpty) return 0;

    final added = <MetadataCandidate>[];
    final now = DateTime.now().toUtc();
    for (final c in candidates) {
      if (await mediaDao.getById(c.externalId) != null) continue;
      await mediaDao.upsertMedia(
        MediaItemsCompanion.insert(
          id: c.externalId,
          title: c.title,
          category: c.category,
          posterUrl: Value(c.posterUrl),
          status: Value(MediaStatus.wishlist.dbValue),
          totalEpisodes: Value(c.totalEpisodes > 0 ? c.totalEpisodes : 1),
          currentEpisode: const Value(1),
          metaJson: Value(
            MediaMeta(
              year: c.year,
              overview: c.overview,
              rating: c.rating,
              externalUrl: c.externalUrl,
              emblemId: c.emblemId,
            ).toJsonString(),
          ),
          updatedAt: now,
        ),
      );
      added.add(c);
    }

    // 剧集列表接口不给总集数，入库后后台补齐（失败不影响目录）
    for (final c in added) {
      if (c.totalEpisodes != 0) continue;
      try {
        final detail = await metadataService.fetchDoubanDetail(c);
        if (detail.totalEpisodes > 1) {
          final row = await mediaDao.getById(c.externalId);
          if (row == null) continue;
          await mediaDao.upsertMedia(
            row
                .copyWith(totalEpisodes: detail.totalEpisodes)
                .toCompanion(false),
          );
        }
      } catch (_) {}
    }
    return added.length;
  }
}
