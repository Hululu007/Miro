import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/reel_shell.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../providers/reviews_providers.dart';
import 'widgets/cinema_ticket_card.dart';
import 'widgets/ticket_composer_dialog.dart';

enum _TicketFilter { all, light, dark }

/// 实体电影票根影评页（对齐 docs/prototype.html 5.4 与 SPEC 3.5）
class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key});

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  _TicketFilter _filter = _TicketFilter.all;

  Future<void> _openComposer({Review? existing}) async {
    final choices = ref.read(reviewMediaChoicesProvider);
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
    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const Key('reviews-screen'),
        padding: EdgeInsets.fromLTRB(
          isWide ? 24 : 16,
          18,
          isWide ? 24 : 16,
          28,
        ),
        children: <Widget>[
          // 顶部剧场票根册页眉
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: palette.borderStrong, width: 1.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'TICKET ARCHIVE · 剧场票根册',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          letterSpacing: 1.5,
                          color: palette.accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '影评票根',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  key: const Key('reviews-new-ticket-btn'),
                  onTap: () => _openComposer(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accent,
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    child: const Text(
                      '+ 印制票根',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEAE5DA),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 票面风格筛选条
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _TicketFilterBtn(
                key: const Key('reviews-filter-all'),
                label: '全部票根',
                active: _filter == _TicketFilter.all,
                onTap: () => setState(() => _filter = _TicketFilter.all),
              ),
              _TicketFilterBtn(
                key: const Key('reviews-filter-light'),
                label: '骨白纸质版',
                active: _filter == _TicketFilter.light,
                onTap: () => setState(() => _filter = _TicketFilter.light),
              ),
              _TicketFilterBtn(
                key: const Key('reviews-filter-dark'),
                label: '墨黑典藏版',
                active: _filter == _TicketFilter.dark,
                onTap: () => setState(() => _filter = _TicketFilter.dark),
              ),
            ],
          ),
          const SizedBox(height: 16),

          ticketsAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'PRINTING TICKET ARCHIVE…',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: palette.bronze,
                  ),
                ),
              ),
            ),
            error: (err, _) =>
                Text('票根读取异常：$err', style: TextStyle(color: palette.accent)),
            data: (items) {
              final filtered = items
                  .where((item) {
                    final style = TicketStyle.fromDb(item.review.ticketStyle);
                    return switch (_filter) {
                      _TicketFilter.all => true,
                      _TicketFilter.light => style == TicketStyle.light,
                      _TicketFilter.dark => style == TicketStyle.dark,
                    };
                  })
                  .toList(growable: false);

              if (filtered.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border.all(color: palette.borderStrong, width: 1.5),
                  ),
                  child: Column(
                    children: <Widget>[
                      ReelStar(size: 16, color: palette.accent),
                      const SizedBox(height: 10),
                      Text(
                        '暂无符合条件的电影票根 · 点击右上角「+ 印制票根」留存第一张影评',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.textMuted),
                      ),
                    ],
                  ),
                );
              }

              final cards = filtered
                  .map(
                    (item) => CinemaTicketCard(
                      item: item,
                      onTap: () => _openComposer(existing: item.review),
                      onToggleStyle: () => _toggleTicketStyle(item.review),
                    ),
                  )
                  .toList(growable: false);

              if (!isWide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List<Widget>.generate(cards.length, (i) {
                    return Padding(
                      padding: EdgeInsets.only(
                        left: 6,
                        right: 6,
                        bottom: i == cards.length - 1 ? 0 : 16,
                      ),
                      child: cards[i],
                    );
                  }),
                );
              }

              // iPad 横屏：双列票根册排布
              final leftCol = <Widget>[];
              final rightCol = <Widget>[];
              for (var i = 0; i < cards.length; i++) {
                if (i.isEven) {
                  leftCol.add(cards[i]);
                } else {
                  rightCol.add(cards[i]);
                }
              }

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  key: const Key('reviews-ipad-two-col'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: List<Widget>.generate(leftCol.length, (i) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: i == leftCol.length - 1 ? 0 : 16,
                            ),
                            child: leftCol[i],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 22),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: List<Widget>.generate(rightCol.length, (i) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: i == rightCol.length - 1 ? 0 : 16,
                            ),
                            child: rightCol[i],
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TicketFilterBtn extends StatelessWidget {
  const _TicketFilterBtn({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? palette.accent : palette.surface,
          border: Border.all(
            color: active ? palette.accent : palette.borderStrong,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? const Color(0xFFEAE5DA) : palette.text,
          ),
        ),
      ),
    );
  }
}
