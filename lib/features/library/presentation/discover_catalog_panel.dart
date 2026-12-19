import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/reel_emblems.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/print_poster_art.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import '../services/maccms_catalog_service.dart';
import '../providers/library_providers.dart';
import 'media_detail_screen.dart';

/// 片库发现页：红牛资源 12 万+ 条目，按分类无限翻页
class DiscoverCatalogPanel extends ConsumerStatefulWidget {
  const DiscoverCatalogPanel({super.key});

  @override
  ConsumerState<DiscoverCatalogPanel> createState() =>
      _DiscoverCatalogPanelState();
}

class _DiscoverCatalogPanelState extends ConsumerState<DiscoverCatalogPanel> {
  final ScrollController _scroll = ScrollController();

  static const List<(int, String, String)> _tabs = MaccmsCatalogService.tabs;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 600) {
        ref.read(discoverFeedProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _openEntry(CatalogEntry entry) async {
    final dao = ref.read(mediaDaoProvider);
    if (await dao.getById(entry.id) == null) {
      final meta = MediaMeta(
        year: entry.year,
        overview: entry.overview,
        epLabel: entry.episodeLabel,
        playbillTag: entry.episodeLabel.isEmpty ? null : entry.episodeLabel,
        emblemId: ReelEmblems.forSeed(entry.title).id,
      );
      await dao.upsertMedia(
        MediaItemsCompanion.insert(
          id: entry.id,
          title: entry.title,
          category: entry.category,
          posterUrl: Value(entry.posterUrl.isEmpty ? null : entry.posterUrl),
          status: Value(MediaStatus.wishlist.dbValue),
          totalEpisodes: Value(_parseEpisodes(entry.episodeLabel)),
          metaJson: Value(meta.toJsonString()),
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    }
    if (!mounted) return;
    await MediaDetailScreen.open(context, entry.id);
  }

  static int _parseEpisodes(String remark) {
    final m = RegExp(r'(?:全|更新至|更新到)\s*第?\s*(\d+)').firstMatch(remark);
    final n = int.tryParse(m?.group(1) ?? '');
    return (n != null && n > 0) ? n : 1;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final typeId = ref.watch(discoverCategoryProvider);
    final feed = ref.watch(discoverFeedProvider);

    return Column(
      children: <Widget>[
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: _tabs
                .map((tab) {
                  final selected = tab.$1 == typeId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => ref
                          .read(discoverCategoryProvider.notifier)
                          .select(tab.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? palette.accent : palette.surface,
                          border: Border.all(
                            color: selected
                                ? palette.accent
                                : palette.borderStrong,
                          ),
                        ),
                        child: Text(
                          tab.$2,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? const Color(0xFFEAE5DA)
                                : palette.text,
                          ),
                        ),
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
        ),
        _filterRow(
          context,
          '年份',
          const <String>[
            '2026',
            '2025',
            '2024',
            '2023',
            '2022',
            '2021',
            '2020',
            '更早',
          ],
          ref.watch(discoverYearProvider),
          (v) => ref.read(discoverYearProvider.notifier).select(v),
        ),
        _filterRow(
          context,
          '地区',
          const <String>['大陆', '美国', '日本', '韩国', '香港', '台湾', '英国', '法国'],
          ref.watch(discoverAreaProvider),
          (v) => ref.read(discoverAreaProvider.notifier).select(v),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: feed.when(
            loading: () => Center(
              child: Text(
                '正在翻片库…',
                style: TextStyle(color: palette.textMuted, fontSize: 12),
              ),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '片库暂时拉不到：$err',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.text, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => ref.invalidate(discoverFeedProvider),
                      child: Text(
                        '重试',
                        style: TextStyle(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            data: (state) {
              return CustomScrollView(
                controller: _scroll,
                slivers: <Widget>[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.56,
                          ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = state.items[index];
                        return GestureDetector(
                          onTap: () => _openEntry(item),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: AspectRatio(
                                  aspectRatio: 2 / 3,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0D1113),
                                      border: Border.all(
                                        color: palette.borderStrong,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: PrintPosterArt(
                                      title: item.title,
                                      subtitle: item.year,
                                      posterUrl: item.posterUrl.isEmpty
                                          ? null
                                          : item.posterUrl,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                              Text(
                                <String>[
                                  if (item.year.isNotEmpty) item.year,
                                  if (item.episodeLabel.isNotEmpty)
                                    item.episodeLabel,
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 9.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }, childCount: state.items.length),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Center(
                        child: state.loadingMore
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : state.hasMore
                            ? Text(
                                '继续往下滑，还有更多',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: palette.textMuted,
                                ),
                              )
                            : Text(
                                '到底了',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: palette.textMuted,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterRow(
    BuildContext context,
    String label,
    List<String> values,
    String selected,
    void Function(String) onSelect,
  ) {
    final palette = context.reelPalette;
    Widget chip(String text, String value) {
      final active = selected == value;
      return GestureDetector(
        onTap: () => onSelect(value),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: active ? palette.accent : Colors.transparent,
            border: Border.all(color: active ? palette.accent : palette.line),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w400,
              color: active ? const Color(0xFFEAE5DA) : palette.textMuted,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 28,
      child: Row(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 6),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9.5,
                color: palette.bronze,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: <Widget>[
                chip('全部', ''),
                for (final v in values) chip(v, v),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
