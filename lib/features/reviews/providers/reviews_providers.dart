import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/duration_formatter.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/stats_models.dart';

/// 影评票根展示聚合模型
@immutable
class ReviewTicketItem {
  const ReviewTicketItem({
    required this.review,
    required this.mediaTitle,
    required this.category,
    required this.reelLetter,
  });

  final Review review;
  final String mediaTitle;
  final String category;

  /// A..Z 胶卷代号（严禁出现 01/02/03 序号，对齐 prototype.html）
  final String reelLetter;

  /// 解析 watchedSummary（如 "2026.12.16 · 11h 20m"）为 (datePart, durationPart)
  (String, String) get summaryParts {
    final raw = review.watchedSummary?.trim() ?? '';
    if (raw.contains('·')) {
      final parts = raw.split('·');
      final datePart = parts.first.trim();
      final durPart = parts.sublist(1).join('·').trim();
      return (
        datePart.isEmpty ? _fallbackDate : datePart,
        durPart.isEmpty ? '已归档' : durPart,
      );
    }
    if (raw.isNotEmpty) {
      return (_fallbackDate, raw);
    }
    return (_fallbackDate, '已归档');
  }

  String get _fallbackDate {
    final d = review.updatedAt.toLocal();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}.$m.$day';
  }
}

/// 撰写影评时自动带入的单部作品上下文（观影起止日期、总耗时、快门时间戳笔记）
@immutable
class MediaReviewContext {
  const MediaReviewContext({
    required this.summary,
    required this.notes,
  });

  final MediaWatchSummary summary;
  final List<TimestampNote> notes;

  String formatWatchedSummary() {
    final datePart = _formatDateRange(
      summary.firstWatchedAt,
      summary.lastWatchedAt,
    );
    final durPart = summary.totalWallSec > 0
        ? DurationFormatter.formatCompact(summary.totalWallSec)
        : '尚无计时';
    return '$datePart · $durPart';
  }

  static String _formatDateRange(DateTime? first, DateTime? last) {
    if (first == null && last == null) {
      final now = DateTime.now();
      return _fmt(now);
    }
    final start = (first ?? last)!.toLocal();
    final end = (last ?? first)!.toLocal();
    final sStr = _fmt(start);
    final eStr = _fmt(end);
    if (sStr == eStr) return sStr;
    return '$sStr - $eStr';
  }

  static String _fmt(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}.$m.$day';
  }
}

final _allMediaStreamProvider = StreamProvider<List<MediaItem>>(
  (ref) => ref.watch(mediaDaoProvider).watchAll(),
);

final _rawActiveReviewsProvider = StreamProvider<List<Review>>(
  (ref) => ref.watch(reviewDaoProvider).watchActiveReviews(),
);

/// 实时活跃票根流（关联作品名、分区与 A..Z 胶卷代号）
final reviewTicketsProvider = Provider<AsyncValue<List<ReviewTicketItem>>>((
  ref,
) {
  final reviewsAsync = ref.watch(_rawActiveReviewsProvider);
  final mediaAsync = ref.watch(_allMediaStreamProvider);

  return reviewsAsync.whenData((reviews) {
    final mediaMap = <String, MediaItem>{
      for (final m in mediaAsync.value ?? const <MediaItem>[]) m.id: m,
    };
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

    return List<ReviewTicketItem>.generate(reviews.length, (index) {
      final review = reviews[index];
      final media = mediaMap[review.mediaId];
      final letter = letters[index % letters.length];
      return ReviewTicketItem(
        review: review,
        mediaTitle: media?.title ?? review.mediaId,
        category: media?.category ?? '剧目',
        reelLetter: letter,
      );
    }, growable: false);
  });
});

/// 供印制票根弹窗选择作品的实时剧目列表
final reviewMediaChoicesProvider = Provider<List<MediaItem>>((ref) {
  return ref.watch(_allMediaStreamProvider).value ?? const <MediaItem>[];
});

/// 按作品 ID 拉取观影摘要与快门时间戳笔记，供印制票根弹窗自动带入
final mediaReviewContextProvider =
    FutureProvider.autoDispose.family<MediaReviewContext, String>(
      (ref, mediaId) async {
        final statsDao = ref.watch(statsDaoProvider);
        final noteDao = ref.watch(noteDaoProvider);
        final summary = await statsDao.getMediaWatchSummary(mediaId);
        final notes = await noteDao.getByMediaId(mediaId);
        return MediaReviewContext(summary: summary, notes: notes);
      },
    );
