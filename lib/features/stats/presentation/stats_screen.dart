import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/reel_shell.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/models/stats_models.dart';
import '../models/stats_module_config.dart';
import '../providers/stats_providers.dart';
import '../../../data/db/db_provider.dart';
import 'widgets/badge_hall_card.dart';
import 'widgets/module_manager_dialog.dart';
import 'widgets/reviews_archive_card.dart';
import 'widgets/stats_overview_cards.dart';
import 'widgets/stats_visual_cards.dart';

/// 统计中心模块化看板（对齐 docs/prototype.html 5.3 与 SPEC 3.4）
///
/// - 顶栏：日 / 月 / 年 / 全部 分段切换 + 「板块管理」（隐藏与拖拽排序）
/// - 手机单列、iPad 横屏 (>= 720dp) 自动双列网格
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  Widget _buildModuleWidget({
    required WidgetRef ref,
    required StatsModuleId id,
    required StatsDashboardData data,
    required String? globalEmblemId,
    required bool isWide,
  }) {
    return switch (id) {
      StatsModuleId.summary => SummaryLedgerCard(
        summary: data.summary,
        longestStreakDays: data.longestStreakDays,
      ),
      StatsModuleId.chronicle => ChronicleCard(chronicle: data.chronicle),
      StatsModuleId.badges => BadgeHallCard(
        badges: data.badges,
        isWide: isWide,
      ),
      StatsModuleId.timeline => TimelineLedgerCard(
        entries: data.timeline,
        globalEmblemId: globalEmblemId,
        onDeleteEntry: (entry) =>
            ref.read(sessionDaoProvider).deleteById(entry.sessionId),
      ),
      StatsModuleId.moon => LunarHeatmapCard(buckets: data.heatmap),
      StatsModuleId.dial => AstronomicalDialCard(
        hourly: data.hourly,
        personaLabel: data.viewingPersona,
      ),
      StatsModuleId.records => PersonalRecordsCard(records: data.records),
      StatsModuleId.split => VinylGenreCard(items: data.categorySplit),
      StatsModuleId.deviceSplit => DualDeviceCard(items: data.deviceSplit),
      StatsModuleId.completion => CompletionLedgerCard(
        completion: data.completion,
      ),
      StatsModuleId.reviews => const ReviewsArchiveCard(),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.reelPalette;
    final period = ref.watch(statsPeriodProvider);
    final layout = ref.watch(statsLayoutControllerProvider);
    final appearance = ref.watch(appearanceControllerProvider);
    final dashboardAsync = ref.watch(statsDashboardProvider);
    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const Key('stats-screen'),
        padding: EdgeInsets.fromLTRB(
          isWide ? 24 : 16,
          18,
          isWide ? 24 : 16,
          28,
        ),
        children: <Widget>[
          // 顶部控制栏：日/月/年/全部 分段器 + 板块管理按钮
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: palette.borderStrong, width: 1.5),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: palette.borderStrong, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: StatsPeriod.values
                        .map((p) {
                          final active = p == period;
                          final isLast = p == StatsPeriod.values.last;
                          return GestureDetector(
                            key: Key('stats-period-${p.name}'),
                            onTap: () => ref
                                .read(statsPeriodProvider.notifier)
                                .select(p),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? palette.accent
                                    : Colors.transparent,
                                border: isLast
                                    ? null
                                    : Border(
                                        right: BorderSide(
                                          color: palette.line,
                                          width: 1,
                                        ),
                                      ),
                              ),
                              child: Text(
                                p.label,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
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
                  key: const Key('stats-module-manager-btn'),
                  onTap: () => ModuleManagerDialog.show(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      '板块管理',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          dashboardAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'COMPILING ARCHIVAL LEDGER…',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: palette.bronze,
                  ),
                ),
              ),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                '统计读取异常：$err',
                style: TextStyle(color: palette.accent),
              ),
            ),
            data: (data) {
              final visibleIds = layout.visibleOrdered;
              if (visibleIds.isEmpty) {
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
                        '所有统计板块均已隐藏，点击右上角「板块管理」重新开启。',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.textMuted),
                      ),
                    ],
                  ),
                );
              }

              final cards = visibleIds
                  .map(
                    (id) => _buildModuleWidget(
                      ref: ref,
                      id: id,
                      data: data,
                      globalEmblemId: appearance.globalEmblemId,
                      isWide: isWide,
                    ),
                  )
                  .toList(growable: false);

              if (!isWide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List<Widget>.generate(cards.length, (i) {
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: i == cards.length - 1 ? 0 : 14,
                      ),
                      child: cards[i],
                    );
                  }),
                );
              }

              // iPad 横屏：双列瀑布式排布（左列偶数位、右列奇数位，对齐 prototype.html）
              final leftCol = <Widget>[];
              final rightCol = <Widget>[];
              for (var i = 0; i < cards.length; i++) {
                if (i.isEven) {
                  leftCol.add(cards[i]);
                } else {
                  rightCol.add(cards[i]);
                }
              }

              return Row(
                key: const Key('stats-ipad-two-col'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List<Widget>.generate(leftCol.length, (i) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == leftCol.length - 1 ? 0 : 14,
                          ),
                          child: leftCol[i],
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List<Widget>.generate(rightCol.length, (i) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == rightCol.length - 1 ? 0 : 14,
                          ),
                          child: rightCol[i],
                        );
                      }),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
