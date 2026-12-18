import 'dart:io' show Platform;

import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart';

import '../app_database.dart';
import '../models/db_enums.dart';
import '../models/media_meta.dart';

/// 首次启动本地数据库空表时的默认剧目种子数据（仅在自动化测试环境写入，真机安装保持纯净空库）
class DemoSeedService {
  const DemoSeedService._();

  static Future<bool> seedIfEmpty(AppDatabase db) async {
    // 非 flutter test 环境（即手机/iPad 真机运行）直接跳过，不写入任何示范数据
    if (!Platform.environment.containsKey('FLUTTER_TEST')) return false;
    if (await db.mediaDao.hasAny()) return false;

    final now = DateTime.now().toUtc();

    final seedMedia = <MediaItemsCompanion>[
      MediaItemsCompanion.insert(
        id: 'bgm_frieren',
        title: '葬送的芙莉莲',
        category: MediaCategories.animeJp,
        status: Value(MediaStatus.watching.dbValue),
        totalEpisodes: const Value(28),
        currentEpisode: const Value(8),
        currentEpTitle: const Value('葬送的芙莉莲'),
        lastPositionSec: const Value(980),
        airWeekday: const Value(5),
        metaJson: Value(
          const MediaMeta(
            year: '2023',
            emblemId: 'lunar',
            posterKey: 'frieren',
            tintColor: Color(0xFF2E5254),
            epLabel: 'EP.08',
            progressPct: 68,
            playbillTag: '日漫 · EP.08',
          ).toJsonString(),
        ),
        updatedAt: now,
      ),
      MediaItemsCompanion.insert(
        id: 'bgm_ghost',
        title: '攻壳机动队',
        category: MediaCategories.animeJp,
        status: Value(MediaStatus.watching.dbValue),
        totalEpisodes: const Value(26),
        currentEpisode: const Value(14),
        currentEpTitle: const Value('全自动资本主义'),
        lastPositionSec: const Value(720),
        metaJson: Value(
          const MediaMeta(
            year: '2002',
            emblemId: 'eye',
            posterKey: 'ghost',
            tintColor: Color(0xFF1F4E5F),
            epLabel: 'EP.14',
            progressPct: 54,
            playbillTag: '日漫 · EP.14',
          ).toJsonString(),
        ),
        updatedAt: now.subtract(const Duration(minutes: 10)),
      ),
      MediaItemsCompanion.insert(
        id: 'tmdb_arcane',
        title: '双城之战',
        category: MediaCategories.animeUs,
        status: Value(MediaStatus.watching.dbValue),
        totalEpisodes: const Value(18),
        currentEpisode: const Value(9),
        currentEpTitle: const Value('你创造的怪物'),
        lastPositionSec: const Value(1140),
        airWeekday: const Value(6),
        metaJson: Value(
          const MediaMeta(
            year: '2024',
            emblemId: 'curtain',
            posterKey: 'arcane',
            tintColor: Color(0xFF8A2320),
            epLabel: 'EP.09',
            progressPct: 42,
            playbillTag: '美漫 · S2 EP.09',
          ).toJsonString(),
        ),
        updatedAt: now.subtract(const Duration(minutes: 20)),
      ),
      MediaItemsCompanion.insert(
        id: 'tmdb_season',
        title: '漫长的季节',
        category: MediaCategories.dramaCn,
        status: Value(MediaStatus.watching.dbValue),
        totalEpisodes: const Value(12),
        currentEpisode: const Value(6),
        currentEpTitle: const Value('向前看，别回头'),
        lastPositionSec: const Value(2400),
        metaJson: Value(
          const MediaMeta(
            year: '2023',
            emblemId: 'chess',
            posterKey: 'season',
            tintColor: Color(0xFF9B7438),
            epLabel: 'EP.06',
            progressPct: 76,
            playbillTag: '国产剧 · EP.06',
          ).toJsonString(),
        ),
        updatedAt: now.subtract(const Duration(minutes: 30)),
      ),
      MediaItemsCompanion.insert(
        id: 'tmdb_actress',
        title: '千年女优',
        category: MediaCategories.movie,
        status: Value(MediaStatus.wishlist.dbValue),
        totalEpisodes: const Value(1),
        currentEpisode: const Value(1),
        currentEpTitle: const Value('追寻画家的钥匙'),
        lastPositionSec: const Value(4680),
        metaJson: Value(
          const MediaMeta(
            year: '2001',
            emblemId: 'key',
            posterKey: 'actress',
            tintColor: Color(0xFFA82820),
            epLabel: '正片',
            progressPct: 90,
            playbillTag: '电影 · 4K 修复',
          ).toJsonString(),
        ),
        updatedAt: now.subtract(const Duration(minutes: 40)),
      ),
      MediaItemsCompanion.insert(
        id: 'bgm_mononoke',
        title: '怪化猫',
        category: MediaCategories.animeJp,
        status: Value(MediaStatus.wishlist.dbValue),
        totalEpisodes: const Value(12),
        currentEpisode: const Value(3),
        currentEpTitle: const Value('座敷童子'),
        lastPositionSec: const Value(510),
        airWeekday: const Value(7),
        metaJson: Value(
          const MediaMeta(
            year: '2007',
            emblemId: 'bird',
            posterKey: 'mononoke',
            tintColor: Color(0xFF8C231B),
            epLabel: 'EP.03',
            progressPct: 35,
            playbillTag: '日漫 · EP.03',
          ).toJsonString(),
        ),
        updatedAt: now.subtract(const Duration(minutes: 50)),
      ),
    ];

    for (final entry in seedMedia) {
      await db.mediaDao.upsertMedia(entry);
    }

    final todayBase = DateTime(now.year, now.month, now.day, 21, 14, 5);
    final yesterdayBase = todayBase.subtract(const Duration(days: 1));
    final twoDaysAgoBase = DateTime(now.year, now.month, now.day - 2, 0, 12, 4);

    await db.sessionDao.appendSessionsBatch(<WatchSessionsCompanion>[
      WatchSessionsCompanion.insert(
        sessionId: 'seed-session-frieren-08',
        mediaId: 'bgm_frieren',
        episodeNum: const Value(8),
        episodeTitle: const Value('葬送的芙莉莲'),
        startTime: todayBase.toUtc(),
        endTime: todayBase.add(const Duration(seconds: 2893)).toUtc(),
        wallDurationSec: 2893,
        mediaDurationSec: 2893,
        playbackSpeed: const Value(1.0),
        rewatchCount: const Value(1),
        deviceType: ReelDeviceType.androidPhone.dbValue,
        createdAt: todayBase.toUtc(),
      ),
      WatchSessionsCompanion.insert(
        sessionId: 'seed-session-season-06',
        mediaId: 'tmdb_season',
        episodeNum: const Value(6),
        episodeTitle: const Value('向前看，别回头'),
        startTime: yesterdayBase.toUtc(),
        endTime: yesterdayBase.add(const Duration(seconds: 3728)).toUtc(),
        wallDurationSec: 3728,
        mediaDurationSec: 3728,
        playbackSpeed: const Value(1.0),
        rewatchCount: const Value(1),
        deviceType: ReelDeviceType.ipad.dbValue,
        createdAt: yesterdayBase.toUtc(),
      ),
      WatchSessionsCompanion.insert(
        sessionId: 'seed-session-ghost-14',
        mediaId: 'bgm_ghost',
        episodeNum: const Value(14),
        episodeTitle: const Value('全自动资本主义'),
        startTime: twoDaysAgoBase.toUtc(),
        endTime: twoDaysAgoBase.add(const Duration(seconds: 3206)).toUtc(),
        wallDurationSec: 3206,
        mediaDurationSec: 3206,
        playbackSpeed: const Value(1.0),
        rewatchCount: const Value(1),
        deviceType: ReelDeviceType.ipad.dbValue,
        createdAt: twoDaysAgoBase.toUtc(),
      ),
    ]);

    await db.reviewDao.upsertReview(
      ReviewsCompanion.insert(
        reviewId: 'seed-review-frieren',
        mediaId: 'bgm_frieren',
        rating: 5.0,
        content: '勇者离去之后的漫长余生，像一卷缓慢显影的银盐底片，克制而温柔。',
        ticketStyle: Value(TicketStyle.light.dbValue),
        watchedSummary: const Value('2026.12.16 · 11h 20m'),
        updatedAt: now,
      ),
    );
    await db.reviewDao.upsertReview(
      ReviewsCompanion.insert(
        reviewId: 'seed-review-season',
        mediaId: 'tmdb_season',
        rating: 5.0,
        content: '打个响指吧，吹起小喇叭。那场秋天的雪，一直下到了观众心里。',
        ticketStyle: Value(TicketStyle.dark.dbValue),
        watchedSummary: const Value('2026.12.11 · 6h 15m'),
        updatedAt: now.subtract(const Duration(days: 5)),
      ),
    );

    await db.sourceDao.upsertSource(
      VideoSourcesCompanion.insert(
        sourceId: 'seed-src-kazumi',
        name: 'Kazumi 开源直链规则库',
        type: VideoSourceType.ruleJson.dbValue,
        rulePayload: '{"type":"kazumi","enabled":true}',
        priority: const Value(1),
        updatedAt: now,
      ),
    );
    await db.sourceDao.upsertSource(
      VideoSourcesCompanion.insert(
        sourceId: 'seed-src-tvbox',
        name: 'TVBox 社区 4K 聚合源',
        type: VideoSourceType.ruleJson.dbValue,
        rulePayload: '{"type":"tvbox","enabled":true}',
        priority: const Value(2),
        updatedAt: now,
      ),
    );
    await db.sourceDao.upsertSource(
      VideoSourcesCompanion.insert(
        sourceId: 'seed-src-webdav',
        name: '个人 VPS WebDAV 影片库',
        type: VideoSourceType.webdav.dbValue,
        rulePayload: '{"url":"https://webdav.example.invalid"}',
        priority: const Value(3),
        enabled: const Value(false),
        updatedAt: now,
      ),
    );

    return true;
  }
}
