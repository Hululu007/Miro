import 'package:drift/drift.dart';

import '../app_database.dart';
import '../models/db_enums.dart';
import '../models/stats_models.dart';
import '../tables/media_items_table.dart';
import '../tables/watch_sessions_table.dart';

part 'stats_dao.g.dart';

/// 统计中心基础聚合查询 DAO
///
/// 覆盖 SPEC.md 3.4 & 5 阶段 1 所需的全部基础聚合能力：
/// - 日/月/年/全部 维度总览（物理耗时、推进时长、倍速省时、活跃天数）
/// - 精确放映日志（关联片名与分区）
/// - 28 天月相观影热力图
/// - 24 小时星象作息盘
/// - 个人最高纪录殿堂（累计最久作品 / 单日最长 / 单次连看最久 / 最晚熬夜点）
/// - 分区偏好分布、设备对比（手机 vs iPad）、追剧通关率
/// - 单部作品观影汇总（影评票根自动带入）
@DriftAccessor(tables: <Type>[MediaItems, WatchSessions])
class StatsDao extends DatabaseAccessor<AppDatabase> with _$StatsDaoMixin {
  StatsDao(super.db);

  /// 1. 指定时间维度聚合总览（日 / 月 / 年 / 全部）
  Future<PeriodStatsSummary> getPeriodSummary(
    StatsPeriod period, {
    DateTime? reference,
  }) async {
    final range = period.resolveRange(reference ?? DateTime.now());
    final sessions = await _fetchSessionsInRange(range?.$1, range?.$2);

    var totalWallSec = 0;
    var totalMediaSec = 0;
    final mediaIds = <String>{};
    final activeDayKeys = <String>{};

    for (final s in sessions) {
      totalWallSec += s.wallDurationSec;
      totalMediaSec += s.mediaDurationSec;
      mediaIds.add(s.mediaId);
      final local = s.startTime.toLocal();
      activeDayKeys.add('${local.year}-${local.month}-${local.day}');
    }

    return PeriodStatsSummary(
      period: period,
      totalWallSec: totalWallSec,
      totalMediaSec: totalMediaSec,
      sessionCount: sessions.length,
      distinctMediaCount: mediaIds.length,
      activeDays: activeDayKeys.length,
    );
  }

  /// 2. 精确放映日志（关联 media_items 获取片名、分区、元信息）
  Future<List<WatchTimelineEntry>> getWatchTimeline({
    DateTime? from,
    DateTime? to,
    int limit = 50,
  }) async {
    final query = _buildJoinedSessionsQuery(from: from, to: to, limit: limit);
    final rows = await query.get();
    return rows.map(_mapTimelineRow).toList(growable: false);
  }

  Stream<List<WatchTimelineEntry>> watchTimeline({
    DateTime? from,
    DateTime? to,
    int limit = 50,
  }) {
    final query = _buildJoinedSessionsQuery(from: from, to: to, limit: limit);
    return query.watch().map(
      (rows) => rows.map(_mapTimelineRow).toList(growable: false),
    );
  }

  /// 3. 28 天月相观影热力图（含无观影日的 0 值补齐，按日期升序排列）
  Future<List<DailyHeatmapBucket>> getDailyHeatmap({
    int days = 28,
    DateTime? endDate,
  }) async {
    final localEnd = (endDate ?? DateTime.now()).toLocal();
    final endExclusive = DateTime(
      localEnd.year,
      localEnd.month,
      localEnd.day + 1,
    );
    final startInclusive = DateTime(
      localEnd.year,
      localEnd.month,
      localEnd.day - (days - 1),
    );

    final sessions = await _fetchSessionsInRange(startInclusive, endExclusive);

    final wallByDay = <DateTime, int>{};
    final countByDay = <DateTime, int>{};
    for (final s in sessions) {
      final local = s.startTime.toLocal();
      final dayKey = DateTime(local.year, local.month, local.day);
      wallByDay[dayKey] = (wallByDay[dayKey] ?? 0) + s.wallDurationSec;
      countByDay[dayKey] = (countByDay[dayKey] ?? 0) + 1;
    }

    return List<DailyHeatmapBucket>.generate(days, (index) {
      final day = DateTime(
        startInclusive.year,
        startInclusive.month,
        startInclusive.day + index,
      );
      return DailyHeatmapBucket(
        date: day,
        wallDurationSec: wallByDay[day] ?? 0,
        sessionCount: countByDay[day] ?? 0,
      );
    }, growable: false);
  }

  /// 4. 24 小时星象作息盘分布（固定返回 0..23 共 24 个桶）
  Future<List<HourlyDistributionBucket>> getHourlyDistribution({
    DateTime? from,
    DateTime? to,
  }) async {
    final sessions = await _fetchSessionsInRange(from, to);
    final wall = List<int>.filled(24, 0);
    final count = List<int>.filled(24, 0);

    for (final s in sessions) {
      final hour = s.startTime.toLocal().hour;
      wall[hour] += s.wallDurationSec;
      count[hour] += 1;
    }

    return List<HourlyDistributionBucket>.generate(
      24,
      (hour) => HourlyDistributionBucket(
        hour: hour,
        wallDurationSec: wall[hour],
        sessionCount: count[hour],
      ),
      growable: false,
    );
  }

  /// 5. 个人最高纪录殿堂（累计最久作品 / 单日最长 / 单次连看最久 / 最晚熬夜点）
  Future<PersonalRecords> getPersonalRecords({
    DateTime? from,
    DateTime? to,
  }) async {
    final rows = await _buildJoinedSessionsQuery(
      from: from,
      to: to,
      limit: null,
    ).get();

    if (rows.isEmpty) return const PersonalRecords();

    final wallByMedia = <String, int>{};
    final titleByMedia = <String, String>{};
    final wallByDay = <DateTime, int>{};

    LongestSessionRecord? longestSession;
    LatestNightRecord? latestNight;
    var bestLateNightScore = -1;

    for (final row in rows) {
      final s = row.readTable(watchSessions);
      final media = row.readTableOrNull(mediaItems);
      final title = media?.title ?? s.mediaId;

      // 累计最久作品
      wallByMedia[s.mediaId] =
          (wallByMedia[s.mediaId] ?? 0) + s.wallDurationSec;
      titleByMedia[s.mediaId] = title;

      // 单日最长
      final localStart = s.startTime.toLocal();
      final dayKey = DateTime(
        localStart.year,
        localStart.month,
        localStart.day,
      );
      wallByDay[dayKey] = (wallByDay[dayKey] ?? 0) + s.wallDurationSec;

      // 单次连看最久
      if (longestSession == null ||
          s.wallDurationSec > longestSession.wallDurationSec) {
        longestSession = LongestSessionRecord(
          sessionId: s.sessionId,
          mediaId: s.mediaId,
          title: title,
          wallDurationSec: s.wallDurationSec,
          startTime: s.startTime,
        );
      }

      // 最晚熬夜点：将 00:00~05:59 视为午夜后延伸（24:00~29:59），其余按当日秒数比较
      final localEnd = s.endTime.toLocal();
      final rawSec =
          localEnd.hour * 3600 + localEnd.minute * 60 + localEnd.second;
      final lateScore = localEnd.hour < 6 ? rawSec + 86400 : rawSec;
      if (lateScore > bestLateNightScore) {
        bestLateNightScore = lateScore;
        latestNight = LatestNightRecord(
          sessionId: s.sessionId,
          mediaId: s.mediaId,
          title: title,
          endTime: s.endTime,
        );
      }
    }

    LongestMediaRecord? longestMedia;
    for (final entry in wallByMedia.entries) {
      if (longestMedia == null || entry.value > longestMedia.totalWallSec) {
        longestMedia = LongestMediaRecord(
          mediaId: entry.key,
          title: titleByMedia[entry.key] ?? entry.key,
          totalWallSec: entry.value,
        );
      }
    }

    LongestDayRecord? longestDay;
    for (final entry in wallByDay.entries) {
      if (longestDay == null || entry.value > longestDay.totalWallSec) {
        longestDay = LongestDayRecord(
          date: entry.key,
          totalWallSec: entry.value,
        );
      }
    }

    return PersonalRecords(
      longestMedia: longestMedia,
      longestDay: longestDay,
      longestSession: longestSession,
      latestNight: latestNight,
    );
  }

  /// 6. 分区偏好分布（按观看时长降序）
  Future<List<CategorySplitItem>> getCategorySplit({
    DateTime? from,
    DateTime? to,
  }) async {
    final rows = await _buildJoinedSessionsQuery(
      from: from,
      to: to,
      limit: null,
    ).get();

    final wallByCat = <String, int>{};
    final sessionsByCat = <String, int>{};
    final mediaByCat = <String, Set<String>>{};

    for (final row in rows) {
      final s = row.readTable(watchSessions);
      final media = row.readTableOrNull(mediaItems);
      final category = media?.category ?? MediaCategories.other;
      wallByCat[category] = (wallByCat[category] ?? 0) + s.wallDurationSec;
      sessionsByCat[category] = (sessionsByCat[category] ?? 0) + 1;
      (mediaByCat[category] ??= <String>{}).add(s.mediaId);
    }

    final result =
        wallByCat.entries
            .map(
              (e) => CategorySplitItem(
                category: e.key,
                wallDurationSec: e.value,
                distinctMediaCount: mediaByCat[e.key]?.length ?? 0,
                sessionCount: sessionsByCat[e.key] ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) => b.wallDurationSec.compareTo(a.wallDurationSec));
    return result;
  }

  /// 7. 设备对比（android_phone vs ipad）
  Future<List<DeviceSplitItem>> getDeviceSplit({
    DateTime? from,
    DateTime? to,
  }) async {
    final wallSum = watchSessions.wallDurationSec.sum();
    final rowCount = watchSessions.sessionId.count();
    final query = selectOnly(watchSessions)
      ..addColumns(<Expression<Object>>[
        watchSessions.deviceType,
        wallSum,
        rowCount,
      ])
      ..groupBy(<Expression<Object>>[watchSessions.deviceType]);

    if (from != null) {
      query.where(watchSessions.startTime.isBiggerOrEqualValue(from.toUtc()));
    }
    if (to != null) {
      query.where(watchSessions.startTime.isSmallerThanValue(to.toUtc()));
    }

    final rows = await query.get();
    final items =
        rows
            .map(
              (r) => DeviceSplitItem(
                deviceType:
                    r.read(watchSessions.deviceType) ??
                    ReelDeviceType.androidPhone.dbValue,
                wallDurationSec: r.read(wallSum) ?? 0,
                sessionCount: r.read(rowCount) ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) => b.wallDurationSec.compareTo(a.wallDurationSec));
    return items;
  }

  /// 8. 追剧通关率统计
  Future<CompletionStats> getCompletionStats() async {
    final statusCount = mediaItems.id.count();
    final query = selectOnly(mediaItems)
      ..addColumns(<Expression<Object>>[mediaItems.status, statusCount])
      ..groupBy(<Expression<Object>>[mediaItems.status]);

    final rows = await query.get();
    var completed = 0;
    var watching = 0;
    var wishlist = 0;
    var onHold = 0;
    var dropped = 0;
    var total = 0;

    for (final row in rows) {
      final rawStatus = row.read(mediaItems.status);
      final count = row.read(statusCount) ?? 0;
      total += count;
      switch (MediaStatus.fromDb(rawStatus ?? '')) {
        case MediaStatus.completed:
          completed += count;
        case MediaStatus.watching:
          watching += count;
        case MediaStatus.wishlist:
          wishlist += count;
        case MediaStatus.onHold:
          onHold += count;
        case MediaStatus.dropped:
          dropped += count;
        case MediaStatus.browsed:
          total -= count;
      }
    }

    return CompletionStats(
      totalCount: total,
      completedCount: completed,
      watchingCount: watching,
      wishlistCount: wishlist,
      onHoldCount: onHold,
      droppedCount: dropped,
    );
  }

  /// 9. 单部作品观影汇总（影评票根起止日期与总耗时自动带入）
  Future<MediaWatchSummary> getMediaWatchSummary(String mediaId) async {
    final wallSum = watchSessions.wallDurationSec.sum();
    final mediaSum = watchSessions.mediaDurationSec.sum();
    final countExpr = watchSessions.sessionId.count();
    final minStart = watchSessions.startTime.min();
    final maxEnd = watchSessions.endTime.max();
    final maxRewatch = watchSessions.rewatchCount.max();

    final query = selectOnly(watchSessions)
      ..addColumns(<Expression<Object>>[
        wallSum,
        mediaSum,
        countExpr,
        minStart,
        maxEnd,
        maxRewatch,
      ])
      ..where(watchSessions.mediaId.equals(mediaId));

    final row = await query.getSingle();
    return MediaWatchSummary(
      mediaId: mediaId,
      totalWallSec: row.read(wallSum) ?? 0,
      totalMediaSec: row.read(mediaSum) ?? 0,
      sessionCount: row.read(countExpr) ?? 0,
      maxRewatchCount: row.read(maxRewatch) ?? 0,
      firstWatchedAt: row.read(minStart),
      lastWatchedAt: row.read(maxEnd),
    );
  }

  Future<List<WatchSession>> _fetchSessionsInRange(
    DateTime? from,
    DateTime? to,
  ) {
    final stmt = select(watchSessions);
    stmt.where((t) {
      Expression<bool> cond = const Constant<bool>(true);
      if (from != null) {
        cond = cond & t.startTime.isBiggerOrEqualValue(from.toUtc());
      }
      if (to != null) {
        cond = cond & t.startTime.isSmallerThanValue(to.toUtc());
      }
      return cond;
    });
    return stmt.get();
  }

  JoinedSelectStatement<HasResultSet, dynamic> _buildJoinedSessionsQuery({
    DateTime? from,
    DateTime? to,
    int? limit,
  }) {
    final query = select(watchSessions).join([
      leftOuterJoin(mediaItems, mediaItems.id.equalsExp(watchSessions.mediaId)),
    ]);

    if (from != null) {
      query.where(watchSessions.startTime.isBiggerOrEqualValue(from.toUtc()));
    }
    if (to != null) {
      query.where(watchSessions.startTime.isSmallerThanValue(to.toUtc()));
    }

    query.orderBy(<OrderingTerm>[OrderingTerm.desc(watchSessions.startTime)]);

    if (limit != null) {
      query.limit(limit);
    }

    return query;
  }

  WatchTimelineEntry _mapTimelineRow(TypedResult row) {
    final s = row.readTable(watchSessions);
    final media = row.readTableOrNull(mediaItems);
    return WatchTimelineEntry(
      sessionId: s.sessionId,
      mediaId: s.mediaId,
      mediaTitle: media?.title ?? s.mediaId,
      category: media?.category ?? MediaCategories.other,
      episodeNum: s.episodeNum,
      episodeTitle: s.episodeTitle,
      startTime: s.startTime,
      endTime: s.endTime,
      wallDurationSec: s.wallDurationSec,
      mediaDurationSec: s.mediaDurationSec,
      playbackSpeed: s.playbackSpeed,
      rewatchCount: s.rewatchCount,
      deviceType: s.deviceType,
      isManual: s.isManual,
      metaJson: media?.metaJson,
    );
  }
}
