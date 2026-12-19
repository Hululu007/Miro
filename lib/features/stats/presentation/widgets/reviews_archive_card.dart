import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/db/db_provider.dart';
import '../../../../data/db/models/db_enums.dart';
import '../../../reviews/presentation/widgets/cinema_ticket_card.dart';
import '../../../reviews/presentation/widgets/ticket_composer_dialog.dart';
import '../../../reviews/providers/reviews_providers.dart';
import 'stats_card_shell.dart';

/// 统计中心 · 影评票根册模块（原影评页的票根/写影评/编辑/软删全部收进统计）
class ReviewsArchiveCard extends ConsumerStatefulWidget {
  const ReviewsArchiveCard({super.key});

  @override
  ConsumerState<ReviewsArchiveCard> createState() => _ReviewsArchiveCardState();
}

class _ReviewsArchiveCardState extends ConsumerState<ReviewsArchiveCard> {
  String _filter = 'all';

  Future<void> _openComposer(
    List<MediaItem> choices, {
    Review? existing,
  }) async {
    if (choices.isEmpty) return;
    await TicketComposerDialog.show(
      context: context,
      mediaChoices: choices,
      existingReview: existing,
    );
  }

  Future<void> _toggleTicketStyle(Review review) async {
    final current = TicketStyle.fromDb(review.ticketStyle);
    final next = current == TicketStyle.light
        ? TicketStyle.dark
        : TicketStyle.light;
    await ref
        .read(reviewDaoProvider)
        .upsertReview(
          ReviewsCompanion.insert(
            reviewId: review.reviewId,
            mediaId: review.mediaId,
            rating: review.rating,
            content: review.content,
            ticketStyle: Value(next.dbValue),
            watchedSummary: Value(review.watchedSummary),
            isDeleted: Value(review.isDeleted),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final ticketsAsync = ref.watch(reviewTicketsProvider);
    final choices = ref.watch(reviewMediaChoicesProvider);
    final tickets = ticketsAsync.value ?? const <ReviewTicketItem>[];
    final filtered = tickets
        .where((item) {
          final style = TicketStyle.fromDb(item.review.ticketStyle);
          if (_filter == 'light') return style == TicketStyle.light;
          if (_filter == 'dark') return style == TicketStyle.dark;
          return true;
        })
        .toList(growable: false);

    return StatsLedgerCard(
      key: const Key('stats-card-reviews'),
      title: 'TICKET ARCHIVE · 影评票根',
      trailing: '${tickets.length} 枚',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 6,
                  children:
                      <(String, String)>[
                            ('all', '全部'),
                            ('light', '骨白'),
                            ('dark', '墨黑'),
                          ]
                          .map((entry) {
                            final active = _filter == entry.$1;
                            return GestureDetector(
                              key: Key('stats-reviews-filter-${entry.$1}'),
                              onTap: () => setState(() => _filter = entry.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: active
                                      ? palette.accent
                                      : palette.surfaceAlt,
                                  border: Border.all(color: palette.line),
                                ),
                                child: Text(
                                  entry.$2,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? const Color(0xFFEAE5DA)
                                        : palette.text,
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(growable: false),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                key: const Key('reviews-new-ticket-btn'),
                onTap: () => _openComposer(choices),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(color: palette.accent),
                  child: const Text(
                    '+ 印制票根',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFEAE5DA),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: <Widget>[
                  ReelStar(size: 12, color: palette.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '还没有影评票根 · 点右上角「+ 印制票根」写下第一张',
                      style: TextStyle(fontSize: 12, color: palette.textMuted),
                    ),
                  ),
                ],
              ),
            )
          else
            ...filtered.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CinemaTicketCard(
                  item: item,
                  onTap: () => _openComposer(choices, existing: item.review),
                  onToggleStyle: () => _toggleTicketStyle(item.review),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
