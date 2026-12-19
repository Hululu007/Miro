import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/media_meta.dart';
import '../../../data/db/models/stats_models.dart';
import '../models/reel_badges.dart';

/// 光影编年史单年代桶
@immutable
class EraBucket {
  const EraBucket({
    required this.label,
    required this.count,
    required this.ratio,
    required this.isPeak,
  });

  final String label;
  final int count;
  final double ratio;
  final bool isPeak;
}

/// 光影编年史聚合数据（最早/最新上映影片与年代跨度标尺）
@immutable
class ChronicleSummary {
  const ChronicleSummary({
    this.earliestTitle,
    this.earliestYear,
    this.earliestCategory,
    this.latestTitle,
    this.latestYear,
    this.latestCategory,
    required this.yearSpan,
    required this.averageYear,
    required this.favoriteEraLabel,
    required this.favoriteEraPct,
    required this.eras,
  });

  final String? earliestTitle;
  final int? earliestYear;
  final String? earliestCategory;
  final String? latestTitle;
  final int? latestYear;
  final String? latestCategory;
  final int yearSpan;
  final int? averageYear;
  final String favoriteEraLabel;
  final int favoriteEraPct;
  final List<EraBucket> eras;
}

/// 统计中心完整看板快照
@immutable
class StatsDashboardData {
  const StatsDashboardData({
    required this.period,
    required this.summary,
    required this.longestStreakDays,
    required this.chronicle,
    required this.timeline,
    required this.heatmap,
    required this.hourly,
    required this.records,
    required this.categorySplit,
    required this.deviceSplit,
    required this.completion,
    required this.badges,
  });

  final StatsPeriod period;
  final PeriodStatsSummary summary;
  final int longestStreakDays;
  final ChronicleSummary chronicle;
  final List<WatchTimelineEntry> timeline;
  final List<DailyHeatmapBucket> heatmap;
  final List<HourlyDistributionBucket> hourly;
  final PersonalRecords records;
  final List<CategorySplitItem> categorySplit;
  final List<DeviceSplitItem> deviceSplit;
  final CompletionStats completion;
  final List<EvaluatedBadge> badges;

  int get unlockedBadgeCount => badges.where((b) => b.unlocked).length;

  /// 根据 24 小时作息峰值推断放映人格标签
  String get viewingPersona {
    var peakHour = 21;
    var peakWall = -1;
    for (final b in hourly) {
      if (b.wallDurationSec > peakWall) {
        peakWall = b.wallDurationSec;
        peakHour = b.hour;
      }
    }
    if (peakWall <= 0) return '暗房候场中';
    if (peakHour >= 22 || peakHour < 5) return '深夜放映党';
    if (peakHour >= 5 && peakHour < 12) return '晨间银幕派';
    if (peakHour >= 12 && peakHour < 18) return '午后沙龙派';
    return '黄金剧场派';
  }
}

class StatsPeriodController extends Notifier<StatsPeriod> {
  @override
  StatsPeriod build() => StatsPeriod.month;

  void select(StatsPeriod period) => state = period;
}

final statsPeriodProvider =
    NotifierProvider<StatsPeriodController, StatsPeriod>(
      StatsPeriodController.new,
    );

/// 监听底层场次/作品/影评变化的触发信号，保证放映归档或新增票根后统计看板自动刷新
final _statsRefreshTickProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  var tick = 0;
  return db.sessionDao.watchRecent(limit: 5).map((_) => ++tick);
});

final _mediaRefreshTickProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  var tick = 0;
  return db.mediaDao.watchAll().map((_) => ++tick);
});

final _reviewsRefreshTickProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  var tick = 0;
  return db.reviewDao.watchActiveReviews().map((_) => ++tick);
});

final statsDashboardProvider = FutureProvider<StatsDashboardData>((ref) async {
  final period = ref.watch(statsPeriodProvider);
  ref.watch(_statsRefreshTickProvider);
  ref.watch(_mediaRefreshTickProvider);
  ref.watch(_reviewsRefreshTickProvider);

  final db = ref.watch(appDatabaseProvider);
  final statsDao = db.statsDao;
  final now = DateTime.now();
  final range = period.resolveRange(now);
  final from = range?.$1;
  final to = range?.$2;

  final summary = await statsDao.getPeriodSummary(period, reference: now);
  final timeline = await statsDao.getWatchTimeline(
    from: from,
    to: to,
    limit: 30,
  );
  final heatmap = await statsDao.getDailyHeatmap(days: 28, endDate: now);
  final hourly = await statsDao.getHourlyDistribution(from: from, to: to);
  final records = await statsDao.getPersonalRecords(from: from, to: to);
  final categorySplit = await statsDao.getCategorySplit(from: from, to: to);
  final deviceSplit = await statsDao.getDeviceSplit(from: from, to: to);
  final completion = await statsDao.getCompletionStats();

  final allMedia = await db.select(db.mediaItems).get();
  final allSessions = await db.sessionDao.getInRange();
  final activeReviews = await db.reviewDao.getActiveReviews();
  final allNotes = await db.select(db.timestampNotes).get();

  final streak = ReelBadgesCatalog.computeLongestStreak(allSessions);
  final chronicle = _computeChronicle(allMedia);
  final badges = ReelBadgesCatalog.evaluate(
    allMedia: allMedia,
    allSessions: allSessions,
    activeReviews: activeReviews,
    allNotes: allNotes,
  );

  return StatsDashboardData(
    period: period,
    summary: summary,
    longestStreakDays: streak,
    chronicle: chronicle,
    timeline: timeline,
    heatmap: heatmap,
    hourly: hourly,
    records: records,
    categorySplit: categorySplit,
    deviceSplit: deviceSplit,
    completion: completion,
    badges: badges,
  );
});

ChronicleSummary _computeChronicle(List<MediaItem> allMedia) {
  final dated = <(MediaItem, int)>[];
  for (final item in allMedia) {
    final meta = MediaMeta.parse(item.metaJson);
    final year = int.tryParse(meta.year);
    if (year != null && year >= 1900 && year <= 2100) {
      dated.add((item, year));
    }
  }

  final bucketCounts = <String, int>{
    '80s': 0,
    '90s': 0,
    '00s': 0,
    '10s': 0,
    '20s': 0,
  };

  for (final pair in dated) {
    final y = pair.$2;
    if (y < 1990) {
      bucketCounts['80s'] = bucketCounts['80s']! + 1;
    } else if (y < 2000) {
      bucketCounts['90s'] = bucketCounts['90s']! + 1;
    } else if (y < 2010) {
      bucketCounts['00s'] = bucketCounts['00s']! + 1;
    } else if (y < 2020) {
      bucketCounts['10s'] = bucketCounts['10s']! + 1;
    } else {
      bucketCounts['20s'] = bucketCounts['20s']! + 1;
    }
  }

  dated.sort((a, b) => a.$2.compareTo(b.$2));
  final earliest = dated.isEmpty ? null : dated.first;
  final latest = dated.isEmpty ? null : dated.last;
  final span = (earliest != null && latest != null)
      ? (latest.$2 - earliest.$2)
      : 0;
  final avgYear = dated.isEmpty
      ? null
      : (dated.fold<int>(0, (s, p) => s + p.$2) / dated.length).round();

  var peakLabel = '20s';
  var peakCount = 0;
  for (final e in bucketCounts.entries) {
    if (e.value >= peakCount) {
      peakCount = e.value;
      peakLabel = e.key;
    }
  }
  final totalDated = dated.length;
  final favPct = totalDated > 0 ? ((peakCount / totalDated) * 100).round() : 0;

  final eras = bucketCounts.entries
      .map((e) {
        final ratio = peakCount > 0 ? (e.value / peakCount) : 0.0;
        return EraBucket(
          label: e.key,
          count: e.value,
          ratio: ratio,
          isPeak: peakCount > 0 && e.key == peakLabel,
        );
      })
      .toList(growable: false);

  return ChronicleSummary(
    earliestTitle: earliest?.$1.title,
    earliestYear: earliest?.$2,
    earliestCategory: earliest?.$1.category,
    latestTitle: latest?.$1.title,
    latestYear: latest?.$2,
    latestCategory: latest?.$1.category,
    yearSpan: span,
    averageYear: avgYear,
    favoriteEraLabel: peakLabel,
    favoriteEraPct: favPct,
    eras: eras,
  );
}
