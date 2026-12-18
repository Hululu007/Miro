import 'package:flutter/foundation.dart';

/// 统计中心时间维度（日 / 月 / 年 / 全部）
enum StatsPeriod {
  day('日'),
  month('月'),
  year('年'),
  all('全部');

  const StatsPeriod(this.label);

  final String label;

  /// 计算闭开区间 [start, end)（按本地自然日/月/年边界），all 返回 null
  (DateTime, DateTime)? resolveRange(DateTime reference) {
    final local = reference.toLocal();
    return switch (this) {
      StatsPeriod.day => (
        DateTime(local.year, local.month, local.day),
        DateTime(local.year, local.month, local.day + 1),
      ),
      StatsPeriod.month => (
        DateTime(local.year, local.month, 1),
        DateTime(local.year, local.month + 1, 1),
      ),
      StatsPeriod.year => (
        DateTime(local.year, 1, 1),
        DateTime(local.year + 1, 1, 1),
      ),
      StatsPeriod.all => null,
    };
  }
}

/// 时间维度基础聚合概览
@immutable
class PeriodStatsSummary {
  const PeriodStatsSummary({
    required this.period,
    required this.totalWallSec,
    required this.totalMediaSec,
    required this.sessionCount,
    required this.distinctMediaCount,
    required this.activeDays,
  });

  final StatsPeriod period;

  /// 真实物理观影总耗时（秒）
  final int totalWallSec;

  /// 影片内容推进总时长（秒）
  final int totalMediaSec;

  /// 放映场次数
  final int sessionCount;

  /// 涉及作品数
  final int distinctMediaCount;

  /// 有观影记录的自然天数
  final int activeDays;

  /// 通过倍速累计节省的物理时间（秒，最小为 0）
  int get savedBySpeedSec =>
      totalMediaSec > totalWallSec ? totalMediaSec - totalWallSec : 0;
}

/// 精确放映日志条目（关联影片信息）
@immutable
class WatchTimelineEntry {
  const WatchTimelineEntry({
    required this.sessionId,
    required this.mediaId,
    required this.mediaTitle,
    required this.category,
    required this.episodeNum,
    required this.episodeTitle,
    required this.startTime,
    required this.endTime,
    required this.wallDurationSec,
    required this.mediaDurationSec,
    required this.playbackSpeed,
    required this.rewatchCount,
    required this.deviceType,
    required this.isManual,
    this.metaJson,
  });

  final String sessionId;
  final String mediaId;
  final String mediaTitle;
  final String category;
  final int episodeNum;
  final String? episodeTitle;
  final DateTime startTime;
  final DateTime endTime;
  final int wallDurationSec;
  final int mediaDurationSec;
  final double playbackSpeed;
  final int rewatchCount;
  final String deviceType;
  final bool isManual;
  final String? metaJson;
}

/// 28 天月相观影热力图单日桶
@immutable
class DailyHeatmapBucket {
  const DailyHeatmapBucket({
    required this.date,
    required this.wallDurationSec,
    required this.sessionCount,
  });

  final DateTime date;
  final int wallDurationSec;
  final int sessionCount;

  /// 映射为 0~4 五阶月相强度（0=新月无记录，4=满月深度沉浸）
  int get moonPhaseLevel {
    if (wallDurationSec <= 0) return 0;
    if (wallDurationSec < 1800) return 1; // < 30m
    if (wallDurationSec < 5400) return 2; // < 1.5h
    if (wallDurationSec < 10800) return 3; // < 3h
    return 4; // >= 3h
  }
}

/// 24 小时星象作息盘单时段桶
@immutable
class HourlyDistributionBucket {
  const HourlyDistributionBucket({
    required this.hour,
    required this.wallDurationSec,
    required this.sessionCount,
  });

  /// 0..23
  final int hour;
  final int wallDurationSec;
  final int sessionCount;
}

/// 单项纪录：累计最久作品
@immutable
class LongestMediaRecord {
  const LongestMediaRecord({
    required this.mediaId,
    required this.title,
    required this.totalWallSec,
  });

  final String mediaId;
  final String title;
  final int totalWallSec;
}

/// 单项纪录：单日观影最长
@immutable
class LongestDayRecord {
  const LongestDayRecord({
    required this.date,
    required this.totalWallSec,
  });

  final DateTime date;
  final int totalWallSec;
}

/// 单项纪录：单次连看最久
@immutable
class LongestSessionRecord {
  const LongestSessionRecord({
    required this.sessionId,
    required this.mediaId,
    required this.title,
    required this.wallDurationSec,
    required this.startTime,
  });

  final String sessionId;
  final String mediaId;
  final String title;
  final int wallDurationSec;
  final DateTime startTime;
}

/// 单项纪录：最晚熬夜观影点
@immutable
class LatestNightRecord {
  const LatestNightRecord({
    required this.sessionId,
    required this.mediaId,
    required this.title,
    required this.endTime,
  });

  final String sessionId;
  final String mediaId;
  final String title;
  final DateTime endTime;
}

/// 个人最高纪录殿堂聚合对象
@immutable
class PersonalRecords {
  const PersonalRecords({
    this.longestMedia,
    this.longestDay,
    this.longestSession,
    this.latestNight,
  });

  final LongestMediaRecord? longestMedia;
  final LongestDayRecord? longestDay;
  final LongestSessionRecord? longestSession;
  final LatestNightRecord? latestNight;
}

/// 分区偏好统计项
@immutable
class CategorySplitItem {
  const CategorySplitItem({
    required this.category,
    required this.wallDurationSec,
    required this.distinctMediaCount,
    required this.sessionCount,
  });

  final String category;
  final int wallDurationSec;
  final int distinctMediaCount;
  final int sessionCount;
}

/// 设备对比统计项（手机 vs iPad）
@immutable
class DeviceSplitItem {
  const DeviceSplitItem({
    required this.deviceType,
    required this.wallDurationSec,
    required this.sessionCount,
  });

  final String deviceType;
  final int wallDurationSec;
  final int sessionCount;
}

/// 追剧通关率统计
@immutable
class CompletionStats {
  const CompletionStats({
    required this.totalCount,
    required this.completedCount,
    required this.watchingCount,
    required this.wishlistCount,
    required this.onHoldCount,
    required this.droppedCount,
  });

  final int totalCount;
  final int completedCount;
  final int watchingCount;
  final int wishlistCount;
  final int onHoldCount;
  final int droppedCount;

  /// 已开看作品通关率 = completed / (total - wishlist)
  double get completionRate {
    final started = totalCount - wishlistCount;
    if (started <= 0) return 0;
    return completedCount / started;
  }
}

/// 单部作品的观影统计摘要（供影评票根自动带入起止日期与总耗时）
@immutable
class MediaWatchSummary {
  const MediaWatchSummary({
    required this.mediaId,
    required this.totalWallSec,
    required this.totalMediaSec,
    required this.sessionCount,
    required this.maxRewatchCount,
    this.firstWatchedAt,
    this.lastWatchedAt,
  });

  final String mediaId;
  final int totalWallSec;
  final int totalMediaSec;
  final int sessionCount;
  final int maxRewatchCount;
  final DateTime? firstWatchedAt;
  final DateTime? lastWatchedAt;
}
