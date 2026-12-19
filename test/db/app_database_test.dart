import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/models/stats_models.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('Drift core tables & sync conflict rules', () {
    test('media_items upsertIfNewer preserves newer updated_at', () async {
      final t1 = DateTime.utc(2026, 12, 10, 12, 0);
      final t2 = DateTime.utc(2026, 12, 12, 12, 0);

      await db.mediaDao.upsertMedia(
        MediaItemsCompanion.insert(
          id: 'bgm_400602',
          title: '葬送的芙莉莲',
          category: MediaCategories.animeJp,
          status: Value(MediaStatus.watching.dbValue),
          totalEpisodes: const Value(28),
          currentEpisode: const Value(8),
          currentEpTitle: const Value('葬送的芙莉莲'),
          airWeekday: const Value(5),
          updatedAt: t2,
        ),
      );

      // Older sync payload must be ignored
      final staleApplied = await db.mediaDao.upsertIfNewer(
        MediaItemsCompanion.insert(
          id: 'bgm_400602',
          title: '旧标题',
          category: MediaCategories.animeJp,
          status: Value(MediaStatus.wishlist.dbValue),
          updatedAt: t1,
        ),
      );
      expect(staleApplied, isFalse);

      final item = await db.mediaDao.getById('bgm_400602');
      expect(item, isNotNull);
      expect(item!.title, '葬送的芙莉莲');
      expect(item.currentEpisode, 8);

      final schedule = await db.mediaDao.getAiringSchedule();
      expect(schedule.length, 1);
      expect(schedule.first.airWeekday, 5);
    });

    test('watch_sessions enforces append-only INSERT OR IGNORE', () async {
      final now = DateTime.utc(2026, 12, 15, 13, 0);
      await db.sessionDao.appendSession(
        WatchSessionsCompanion.insert(
          sessionId: 'sess-uuid-001',
          mediaId: 'bgm_400602',
          episodeNum: const Value(8),
          episodeTitle: const Value('葬送的芙莉莲'),
          startTime: now,
          endTime: now.add(const Duration(minutes: 48)),
          wallDurationSec: 2880,
          mediaDurationSec: 2880,
          deviceType: ReelDeviceType.androidPhone.dbValue,
          createdAt: now,
        ),
      );

      // Re-inserting same UUID with different duration MUST be ignored
      await db.sessionDao.appendSession(
        WatchSessionsCompanion.insert(
          sessionId: 'sess-uuid-001',
          mediaId: 'bgm_400602',
          startTime: now,
          endTime: now.add(const Duration(minutes: 5)),
          wallDurationSec: 300,
          mediaDurationSec: 300,
          deviceType: ReelDeviceType.ipad.dbValue,
          createdAt: now,
        ),
      );

      final stored = await db.sessionDao.getById('sess-uuid-001');
      expect(stored, isNotNull);
      expect(stored!.wallDurationSec, 2880);
      expect(stored.deviceType, ReelDeviceType.androidPhone.dbValue);
    });

    test('reviews, timestamp_notes, and video_sources CRUD work', () async {
      final t1 = DateTime.utc(2026, 12, 16, 10, 0);
      await db.reviewDao.upsertReview(
        ReviewsCompanion.insert(
          reviewId: 'rev-1',
          mediaId: 'bgm_400602',
          rating: 5.0,
          content: '像一卷缓慢显影的银盐底片。',
          ticketStyle: Value(TicketStyle.dark.dbValue),
          watchedSummary: const Value('2026.12.01 - 2026.12.16 · 11h 20m'),
          updatedAt: t1,
        ),
      );

      expect((await db.reviewDao.watchActiveReviews().first).length, 1);

      await db.reviewDao.softDelete(
        'rev-1',
        deletedAt: t1.add(const Duration(minutes: 1)),
      );
      expect((await db.reviewDao.watchActiveReviews().first).length, 0);

      await db.noteDao.addNote(
        TimestampNotesCompanion.insert(
          noteId: 'note-1',
          mediaId: 'bgm_400602',
          episodeNum: const Value(8),
          mediaTimestampSec: 1245,
          noteText: '流星雨构图极美',
          snapshotPath: const Value('/local/only/frame_1245.jpg'),
          createdAt: t1,
        ),
      );
      final notes = await db.noteDao.getByMediaId('bgm_400602');
      expect(notes.length, 1);
      expect(notes.first.mediaTimestampSec, 1245);

      await db.sourceDao.upsertSource(
        VideoSourcesCompanion.insert(
          sourceId: 'src-1',
          name: 'Kazumi 开源规则库',
          type: VideoSourceType.ruleJson.dbValue,
          rulePayload: '{"searchUrl":"https://example.org"}',
          priority: const Value(1),
          updatedAt: t1,
        ),
      );
      final enabled = await db.sourceDao.getEnabledSources();
      expect(enabled.length, 1);
      expect(enabled.first.name, 'Kazumi 开源规则库');
    });
  });

  group('StatsDao aggregation queries', () {
    late DateTime refDate;

    setUp(() async {
      refDate = DateTime(2026, 12, 18, 20, 0);
      final updatedAt = refDate.toUtc();

      await db.mediaDao.upsertMedia(
        MediaItemsCompanion.insert(
          id: 'm_frieren',
          title: '葬送的芙莉莲',
          category: MediaCategories.animeJp,
          status: Value(MediaStatus.watching.dbValue),
          totalEpisodes: const Value(28),
          currentEpisode: const Value(8),
          updatedAt: updatedAt,
        ),
      );
      await db.mediaDao.upsertMedia(
        MediaItemsCompanion.insert(
          id: 'm_season',
          title: '漫长的季节',
          category: MediaCategories.dramaCn,
          status: Value(MediaStatus.completed.dbValue),
          totalEpisodes: const Value(12),
          currentEpisode: const Value(12),
          updatedAt: updatedAt,
        ),
      );
      await db.mediaDao.upsertMedia(
        MediaItemsCompanion.insert(
          id: 'm_actress',
          title: '千年女优',
          category: MediaCategories.movie,
          status: Value(MediaStatus.wishlist.dbValue),
          totalEpisodes: const Value(1),
          currentEpisode: const Value(0),
          updatedAt: updatedAt,
        ),
      );

      // Session 1: Today 21:00 - 21:30 (1800s wall, 2700s media at 1.5x) on phone
      final s1Start = DateTime(2026, 12, 18, 21, 0);
      // Session 2: Today 01:30 - 02:45 (4500s wall, 4500s media at 1.0x) on ipad (late night!)
      final s2Start = DateTime(2026, 12, 18, 1, 30);
      // Session 3: Yesterday 22:00 - 23:00 (3600s wall) on phone
      final s3Start = DateTime(2026, 12, 17, 22, 0);
      // Session 4: Previous month 2026-11-10 20:00 - 20:30 (1800s wall) on ipad
      final s4Start = DateTime(2026, 11, 10, 20, 0);

      await db.sessionDao.appendSessionsBatch(<WatchSessionsCompanion>[
        WatchSessionsCompanion.insert(
          sessionId: 's1',
          mediaId: 'm_frieren',
          episodeNum: const Value(8),
          episodeTitle: const Value('葬送的芙莉莲'),
          startTime: s1Start.toUtc(),
          endTime: s1Start.add(const Duration(seconds: 1800)).toUtc(),
          wallDurationSec: 1800,
          mediaDurationSec: 2700,
          playbackSpeed: const Value(1.5),
          rewatchCount: const Value(1),
          deviceType: ReelDeviceType.androidPhone.dbValue,
          createdAt: s1Start.toUtc(),
        ),
        WatchSessionsCompanion.insert(
          sessionId: 's2',
          mediaId: 'm_frieren',
          episodeNum: const Value(7),
          episodeTitle: const Value('宛如童话一般'),
          startTime: s2Start.toUtc(),
          endTime: s2Start.add(const Duration(seconds: 4500)).toUtc(),
          wallDurationSec: 4500,
          mediaDurationSec: 4500,
          playbackSpeed: const Value(1.0),
          rewatchCount: const Value(2),
          deviceType: ReelDeviceType.ipad.dbValue,
          createdAt: s2Start.toUtc(),
        ),
        WatchSessionsCompanion.insert(
          sessionId: 's3',
          mediaId: 'm_season',
          episodeNum: const Value(12),
          episodeTitle: const Value('漫长的季节'),
          startTime: s3Start.toUtc(),
          endTime: s3Start.add(const Duration(seconds: 3600)).toUtc(),
          wallDurationSec: 3600,
          mediaDurationSec: 3600,
          playbackSpeed: const Value(1.0),
          rewatchCount: const Value(1),
          deviceType: ReelDeviceType.androidPhone.dbValue,
          createdAt: s3Start.toUtc(),
        ),
        WatchSessionsCompanion.insert(
          sessionId: 's4',
          mediaId: 'm_season',
          episodeNum: const Value(1),
          startTime: s4Start.toUtc(),
          endTime: s4Start.add(const Duration(seconds: 1800)).toUtc(),
          wallDurationSec: 1800,
          mediaDurationSec: 1800,
          playbackSpeed: const Value(1.0),
          rewatchCount: const Value(1),
          deviceType: ReelDeviceType.ipad.dbValue,
          createdAt: s4Start.toUtc(),
        ),
      ]);
    });

    test(
      'getPeriodSummary aggregates day / month / year / all accurately',
      () async {
        final day = await db.statsDao.getPeriodSummary(
          StatsPeriod.day,
          reference: refDate,
        );
        expect(day.totalWallSec, 1800 + 4500);
        expect(day.totalMediaSec, 2700 + 4500);
        expect(day.savedBySpeedSec, 900);
        expect(day.sessionCount, 2);
        expect(day.distinctMediaCount, 1);
        expect(day.activeDays, 1);

        final month = await db.statsDao.getPeriodSummary(
          StatsPeriod.month,
          reference: refDate,
        );
        expect(month.totalWallSec, 1800 + 4500 + 3600);
        expect(month.sessionCount, 3);
        expect(month.distinctMediaCount, 2);
        expect(month.activeDays, 2);

        final all = await db.statsDao.getPeriodSummary(
          StatsPeriod.all,
          reference: refDate,
        );
        expect(all.totalWallSec, 1800 + 4500 + 3600 + 1800);
        expect(all.sessionCount, 4);
        expect(all.activeDays, 3);
      },
    );

    test(
      'getWatchTimeline returns joined titles ordered newest first',
      () async {
        final timeline = await db.statsDao.getWatchTimeline(limit: 10);
        expect(timeline.length, 4);
        expect(timeline.first.sessionId, 's1');
        expect(timeline.first.mediaTitle, '葬送的芙莉莲');
        expect(timeline.first.category, MediaCategories.animeJp);
      },
    );

    test(
      'getDailyHeatmap returns 28 contiguous days with moonPhaseLevel',
      () async {
        final heatmap = await db.statsDao.getDailyHeatmap(
          days: 28,
          endDate: refDate,
        );
        expect(heatmap.length, 28);
        // Last bucket is 2026-12-18 (6300s => level 3)
        expect(heatmap.last.wallDurationSec, 6300);
        expect(heatmap.last.sessionCount, 2);
        expect(heatmap.last.moonPhaseLevel, 3);
        // Second to last bucket is 2026-12-17 (3600s => level 2)
        expect(heatmap[26].wallDurationSec, 3600);
        expect(heatmap[26].moonPhaseLevel, 2);
        // Earlier empty day has level 0
        expect(heatmap.first.moonPhaseLevel, 0);
      },
    );

    test('getHourlyDistribution fills all 24 hours', () async {
      final hourly = await db.statsDao.getHourlyDistribution();
      expect(hourly.length, 24);
      expect(hourly[1].wallDurationSec, 4500);
      expect(hourly[21].wallDurationSec, 1800);
      expect(hourly[22].wallDurationSec, 3600);
      expect(hourly[12].wallDurationSec, 0);
    });

    test(
      'getPersonalRecords finds longest media, day, session, and latest night',
      () async {
        final records = await db.statsDao.getPersonalRecords();
        expect(records.longestMedia?.mediaId, 'm_frieren');
        expect(records.longestMedia?.totalWallSec, 6300);

        expect(records.longestDay?.date, DateTime(2026, 12, 18));
        expect(records.longestDay?.totalWallSec, 6300);

        expect(records.longestSession?.sessionId, 's2');
        expect(records.longestSession?.wallDurationSec, 4500);

        // 02:45 post-midnight beats 23:00
        expect(records.latestNight?.sessionId, 's2');
      },
    );

    test(
      'category split, device split, completion stats & media summary',
      () async {
        final categories = await db.statsDao.getCategorySplit();
        expect(categories.length, 2);
        expect(categories.first.category, MediaCategories.animeJp);
        expect(categories.first.wallDurationSec, 6300);
        expect(categories.last.category, MediaCategories.dramaCn);
        expect(categories.last.wallDurationSec, 5400);

        final devices = await db.statsDao.getDeviceSplit();
        expect(devices.length, 2);
        expect(devices.first.deviceType, ReelDeviceType.ipad.dbValue);
        expect(devices.first.wallDurationSec, 6300);
        expect(devices.last.deviceType, ReelDeviceType.androidPhone.dbValue);
        expect(devices.last.wallDurationSec, 5400);

        final completion = await db.statsDao.getCompletionStats();
        expect(completion.totalCount, 3);
        expect(completion.completedCount, 1);
        expect(completion.watchingCount, 1);
        expect(completion.wishlistCount, 1);
        expect(completion.completionRate, closeTo(0.5, 0.001));

        final summary = await db.statsDao.getMediaWatchSummary('m_frieren');
        expect(summary.totalWallSec, 6300);
        expect(summary.sessionCount, 2);
        expect(summary.maxRewatchCount, 2);
        expect(summary.firstWatchedAt, isNotNull);
        expect(summary.lastWatchedAt, isNotNull);
      },
    );
  });
}
