import 'dart:async';

import 'package:drift/drift.dart' show Value;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/reel_shell.dart';
import '../../../core/constants/reel_emblems.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/print_poster_art.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import '../../home/providers/home_providers.dart';
import '../../player/presentation/reel_playback_launcher.dart';
import '../../sources/models/source_models.dart';
import '../../sources/presentation/webview_sniffer_screen.dart';
import '../../sync/providers/sync_providers.dart';
import '../providers/category_providers.dart';
import '../providers/library_providers.dart';
import '../services/catalog_seed.dart';
import '../services/maccms_catalog_service.dart';
import '../services/metadata_models.dart';
import 'widgets/library_online_results_panel.dart';
import 'media_detail_screen.dart';
import 'widgets/manual_log_dialog.dart';
import 'bilibili_shell_screen.dart';

/// 私人影库页（视觉严格对齐 docs/prototype.html 5.2，零装饰数字序号）
///
/// 结构：
/// - 页头（ARCHIVE · 私人影库 / 馆藏剧目 / `✦ N 部`）
/// - 内嵌轻量工具条（检索输入框 + 在线检索触发 + `源·N` 入口 + `+ 补录` 场记板）
/// - 可展开的在线双轨检索面板（TMDB/Bangumi 元数据入库 + 规则源/WebDAV/嗅探直链）
/// - 本周追更日历横滑条（WEEKLY AIRING）
/// - 分区筛选条（全部 / 日漫 / 美漫 / 国产剧 / 电影）
/// - 猜你喜欢推荐条（FOR YOU）
/// - 透气极简 2:3 竖版电影海报网格（手机 2 列 / iPad 4 列）
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  late final TextEditingController _searchController;
  final ScrollController _catalogScroll = ScrollController();
  Timer? _searchDebounce;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _nextPage = 1;
  int _searchToken = 0;
  List<CatalogEntry> _catalogItems = const <CatalogEntry>[];
  bool _discoverOpen = false;

  static bool _cleanedSeeded = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _catalogScroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_cleanedSeeded) {
        _cleanedSeeded = true;
        cleanupSeededCatalog(ref);
      }
      _loadCatalogPage();
    });
  }

  void _onScroll() {
    if (ref.read(libraryQueryProvider).trim().isNotEmpty) return;
    if (!_catalogScroll.hasClients) return;
    final pos = _catalogScroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 600) _loadCatalogPage();
  }

  /// 馆藏即片库：只把红牛全站目录挂在列表里浏览，不写进“想看”/更不落库。
  Future<void> _loadCatalogPage() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final page = await ref
          .read(maccmsCatalogServiceProvider)
          .fetchPage(page: _nextPage, pageSize: _nextPage == 1 ? 100 : 50);
      if (!mounted) return;
      setState(() {
        _catalogItems = <CatalogEntry>[..._catalogItems, ...page.items];
      });
      _nextPage++;
      _hasMore = page.hasMore;
    } catch (_) {
      // 网络差就停在这页，下次滚动再试
    } finally {
      _loadingMore = false;
    }
  }

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      _searchToken++;
      setState(() => _catalogItems = const <CatalogEntry>[]);
      _nextPage = 1;
      _hasMore = true;
      _loadCatalogPage();
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _searchCatalog(query);
    });
  }

  /// 片库接口按片名搜，结果只展示，同样不写库。
  Future<void> _searchCatalog(String query) async {
    final token = ++_searchToken;
    try {
      final page = await ref
          .read(maccmsCatalogServiceProvider)
          .fetchPage(query: query, page: 1, pageSize: 40);
      if (!mounted || token != _searchToken) return;
      setState(() => _catalogItems = page.items);
    } catch (_) {}
  }

  Future<void> _importCatalogItem(CatalogEntry entry) async {
    final choice = await _pickCategoryAndStatus(entry.title, entry.category);
    if (choice == null) return;
    await importCatalogEntry(ref, entry, choice.status, choice.category);
    if (mounted) {
      _showPrintToast(
        '已收入影库 ·《${entry.title}》${choice.status.label} · ${choice.category}',
      );
    }
  }

  Future<void> _openCatalogItem(CatalogEntry entry) async {
    await openCatalogEntry(context, ref, entry);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _catalogScroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showPrintToast(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    final palette = context.reelPalette;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: palette.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: palette.accent, width: 1.2),
          ),
          duration: const Duration(seconds: 3),
          content: Row(
            children: <Widget>[
              ReelStar(size: 11, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: palette.paper,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _openManualLog(List<MediaItem> allMedia) async {
    final result = await ManualLogDialog.show(
      context: context,
      mediaItems: allMedia,
    );
    if (result != null && mounted) {
      _showPrintToast(
        '已补录《${result.mediaTitle}》${result.episodeLabel} · ${result.minutes}m',
      );
    }
  }

  Future<void> _importMetadataCandidate(
    MetadataCandidate candidate, {
    String? categoryOverride,
    MediaStatus status = MediaStatus.wishlist,
  }) async {
    var resolved = candidate;
    try {
      if (candidate.provider == MetadataProviderType.douban) {
        resolved = await ref
            .read(metadataServiceProvider)
            .fetchDoubanDetail(candidate);
      } else if (candidate.provider == MetadataProviderType.bilibili) {
        resolved = await ref
            .read(metadataServiceProvider)
            .fetchBilibiliDetail(candidate);
      }
    } catch (_) {}
    final poster = (resolved.posterUrl ?? '').trim();
    final fixedPoster = poster.isEmpty
        ? null
        : (poster.startsWith('//') ? 'https:$poster' : poster);
    var companion = resolved.toMediaCompanion(status: status);
    companion = companion.copyWith(
      posterUrl: Value(fixedPoster),
      category: Value(categoryOverride ?? resolved.category),
    );
    await ref.read(mediaDaoProvider).upsertMedia(companion);
    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('import_meta_${candidate.externalId}'),
    );
    if (mounted) {
      _showPrintToast('已将《${candidate.title}》收入私人影库');
    }
  }

  Future<void> _importMetadataCandidateWithChoice(
    MetadataCandidate candidate,
  ) async {
    final choice = await _pickCategoryAndStatus(
      candidate.title,
      candidate.category,
    );
    if (choice == null) return;
    await _importMetadataCandidate(
      candidate,
      categoryOverride: choice.category,
      status: choice.status,
    );
  }

  Future<({String category, MediaStatus status})?> _pickCategoryAndStatus(
    String title,
    String defaultCategory,
  ) async {
    final allCats = ref.read(mediaCategoriesProvider);
    var pickedCat = allCats.contains(defaultCategory)
        ? defaultCategory
        : allCats.first;
    final pickedStatus = await showModalBottomSheet<MediaStatus>(
      context: context,
      backgroundColor: context.reelPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final palette = ctx.reelPalette;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '收入影库 · $title',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.bronze,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '分区',
                    style: TextStyle(fontSize: 11, color: palette.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allCats
                        .map(
                          (c) => GestureDetector(
                            key: Key('import-cat-$c'),
                            onTap: () => setSheet(() => pickedCat = c),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: pickedCat == c
                                    ? palette.accent
                                    : Colors.transparent,
                                border: Border.all(
                                  color: pickedCat == c
                                      ? palette.accent
                                      : palette.borderStrong,
                                ),
                              ),
                              child: Text(
                                c,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: palette.text,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '标记为',
                    style: TextStyle(fontSize: 11, color: palette.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: MediaStatus.values
                        .where(
                          (st) =>
                              st == MediaStatus.wishlist ||
                              st == MediaStatus.watching ||
                              st == MediaStatus.completed,
                        )
                        .map(
                          (st) => GestureDetector(
                            key: Key('import-status-${st.dbValue}'),
                            onTap: () => Navigator.of(ctx).pop(st),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: palette.accent),
                              ),
                              child: Text(
                                st.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (pickedStatus == null) return null;
    return (category: pickedCat, status: pickedStatus);
  }

  Future<void> _playRecommendation(LibraryRecommendation rec) async {
    if (rec.localMedia != null) {
      await ReelPlaybackLauncher.launch(
        context: context,
        ref: ref,
        item: rec.localMedia!,
      );
      return;
    }
    final remote = rec.remoteCandidate;
    if (remote == null) return;
    await _importMetadataCandidate(remote);
    final saved = await ref.read(mediaDaoProvider).getById(remote.externalId);
    if (saved != null && mounted) {
      await ReelPlaybackLauncher.launch(
        context: context,
        ref: ref,
        item: saved,
      );
    }
  }

  Future<void> _playSourceHit(
    SourceSearchResult hit,
    List<MediaItem> allMedia,
  ) async {
    final cleanTitle = hit.title
        .replaceAll(RegExp(r'[\[【(（].*?[\]】)）]'), '')
        .replaceAll(
          RegExp(r'(第\s*\d+\s*[集话期]|EP?\.?\s*\d+).*$', caseSensitive: false),
          '',
        )
        .trim();
    final matched = allMedia.where((m) {
      if (m.title == hit.title || m.title == cleanTitle) return true;
      if (cleanTitle.length >= 2 &&
          (m.title.contains(cleanTitle) || cleanTitle.contains(m.title))) {
        return true;
      }
      return false;
    }).firstOrNull;
    MediaItem target;
    if (matched != null) {
      target = matched;
    } else {
      final now = DateTime.now().toUtc();
      final slug = cleanTitle.isEmpty ? hit.title : cleanTitle;
      final id = 'src_${hit.sourceId}_${Uri.encodeComponent(slug)}';
      await ref
          .read(mediaDaoProvider)
          .upsertMedia(
            MediaItemsCompanion.insert(
              id: id,
              title: hit.title,
              category: MediaCategories.animeJp,
              status: Value(MediaStatus.watching.dbValue),
              totalEpisodes: const Value(1),
              currentEpisode: const Value(1),
              currentEpTitle: Value(hit.episodeLabel),
              metaJson: Value(
                MediaMeta(
                  year: now.year.toString(),
                  emblemId: ReelEmblems.forSeed(hit.title).id,
                  epLabel: hit.episodeLabel,
                ).toJsonString(),
              ),
              updatedAt: now,
            ),
          );
      target = (await ref.read(mediaDaoProvider).getById(id))!;
    }
    if (!mounted) return;
    var epIndex = target.currentEpisode - 1;
    if (epIndex < 0 || epIndex >= hit.episodes.length) epIndex = 0;
    final streamUrl = hit.episodes.isNotEmpty
        ? hit.episodes[epIndex].streamUrl
        : hit.streamUrl;
    await ReelPlaybackLauncher.launch(
      context: context,
      ref: ref,
      item: target,
      initialStreamUrl: streamUrl,
      initialEpisodes: hit.episodes,
      initialEpisodeIndex: epIndex,
    );
  }

  Future<void> _sniffSourceHit(
    SourceSearchResult hit,
    List<MediaItem> allMedia,
  ) async {
    final resolvedUrl = await ref
        .read(sourceAggregatorProvider)
        .resolvePlayPageForHit(hit);
    if (!mounted) return;
    final capturedUrl = await WebViewSnifferScreen.open(
      context: context,
      initialUrl: resolvedUrl.isNotEmpty
          ? resolvedUrl
          : (hit.pageUrl ?? 'https://example.com'),
      title: hit.title,
      headers: hit.headers,
    );
    if (capturedUrl == null || !mounted) return;
    await _playSourceHit(
      SourceSearchResult(
        sourceId: hit.sourceId,
        sourceName: hit.sourceName,
        sourceType: hit.sourceType,
        title: hit.title,
        episodeLabel: '嗅探直链',
        streamUrl: capturedUrl,
        headers: hit.headers,
      ),
      allMedia,
    );
  }

  Future<void> _showMediaQuickActions(MediaItem item) async {
    final palette = context.reelPalette;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: palette.borderStrong, width: 1.5),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'ARCHIVE ACTION · ${item.title}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: palette.bronze,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: MediaStatus.values
                      .where((st) => st != MediaStatus.browsed)
                      .map((st) {
                        final active = MediaStatus.fromDb(item.status) == st;
                        return GestureDetector(
                          onTap: () =>
                              Navigator.of(ctx).pop('status:${st.dbValue}'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active ? palette.accent : palette.bg,
                              border: Border.all(
                                color: active
                                    ? palette.accent
                                    : palette.borderStrong,
                              ),
                            ),
                            child: Text(
                              st.label,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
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
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(ctx).pop('search_sources'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.borderStrong),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '检索本片直链源',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: palette.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(ctx).pop('open_sniffer'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          color: palette.accent,
                          alignment: Alignment.center,
                          child: const Text(
                            '打开网页嗅探 ↗',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEAE5DA),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (action == null || !mounted) return;
    if (action.startsWith('status:')) {
      final statusVal = MediaStatus.fromDb(action.substring('status:'.length));
      await ref
          .read(mediaDaoProvider)
          .updatePlaybackProgress(
            mediaId: item.id,
            currentEpisode: item.currentEpisode,
            lastPositionSec: item.lastPositionSec,
            status: statusVal,
          );
      unawaited(
        ref
            .read(cloudSyncControllerProvider.notifier)
            .markDirtyAndSilentPush('media_status_${item.id}'),
      );
      if (mounted) {
        _showPrintToast('《${item.title}》状态已更新为「${statusVal.label}」');
      }
    } else if (action == 'search_sources') {
      _searchController.text = item.title;
      ref.read(libraryQueryProvider.notifier).update(item.title);
      await ref
          .read(libraryOnlineSearchProvider.notifier)
          .searchOnline(item.title);
    } else if (action == 'open_sniffer') {
      final url = await WebViewSnifferScreen.open(
        context: context,
        initialUrl:
            'https://www.google.com/search?q=${Uri.encodeQueryComponent(item.title)}',
        title: item.title,
      );
      if (url != null && mounted) {
        await ReelPlaybackLauncher.launch(
          context: context,
          ref: ref,
          item: item,
          initialStreamUrl: url,
        );
      }
    }
  }

  Future<void> _openCandidate(MetadataCandidate candidate) async {
    await _importMetadataCandidate(candidate);
    if (!mounted) return;
    await MediaDetailScreen.open(context, candidate.externalId);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final appearance = ref.watch(appearanceControllerProvider);
    ref.listen<String>(
      libraryQueryProvider,
      (_, next) => _onQueryChanged(next),
    );
    final selectedCat = ref.watch(libraryCategoryProvider);
    final filterCategories = <String>[
      '全部',
      ...ref.watch(mediaCategoriesProvider),
    ];
    final query = ref.watch(libraryQueryProvider);
    final allMedia =
        ref.watch(allLibraryMediaProvider).value ?? const <MediaItem>[];
    final filteredMedia =
        ref.watch(filteredLibraryMediaProvider).value ?? const <MediaItem>[];
    final queryNow = query.trim();
    final localIds = allMedia.map((m) => m.id).toSet();
    final catalogItems = _catalogItems
        .where(
          (e) =>
              !localIds.contains(e.id) &&
              (selectedCat == '全部' || e.category == selectedCat) &&
              (queryNow.isEmpty || e.title.contains(queryNow)),
        )
        .toList();
    final airingList = ref.watch(weeklyAiringProvider);
    final sources =
        ref.watch(videoSourcesStreamProvider).value ?? const <VideoSource>[];
    final activeSourceCount = sources.where((s) => s.enabled).length;
    final recommendation = ref.watch(libraryRecommendationProvider).value;
    final onlineState = ref.watch(libraryOnlineSearchProvider);
    final mode = ref.watch(libraryModeProvider);

    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;
    final gridColumns = isWide ? 4 : 2;
    final existingIds = allMedia.map((m) => m.id).toSet();

    if (mode == 'bilibili') {
      return SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '馆藏 · 内置 B 站',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('library-mode-library'),
                    onTap: () => ref
                        .read(libraryModeProvider.notifier)
                        .select('library'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: palette.borderStrong),
                      ),
                      child: Text(
                        '片库',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          color: palette.text,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Expanded(child: BilibiliShellScreen(embedded: true)),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        key: const Key('library-scroll-view'),
        controller: _catalogScroll,
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            sliver: SliverList(
              delegate: SliverChildListDelegate(<Widget>[
                // 1. 页头（与 prototype.html 一致，无装饰序号）
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'ARCHIVE · 私人影库',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              letterSpacing: 1.5,
                              color: palette.bronze,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '馆藏剧目',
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
                    const SizedBox(width: 6),
                    GestureDetector(
                      key: const Key('library-mode-bilibili'),
                      onTap: () => ref
                          .read(libraryModeProvider.notifier)
                          .select('bilibili'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.accent),
                        ),
                        child: Text(
                          'B站 ↗',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ReelIndexBox(
                      text: '✦ ${filteredMedia.length + catalogItems.length} 部',
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 2. 内嵌轻量工具条（全局搜索框 / 源状态入口 / + 补录）
                Container(
                  key: const Key('library-wire-toolbar'),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border.all(color: palette.borderStrong, width: 1.5),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 10,
                                  right: 6,
                                ),
                                child: Text(
                                  '⌕',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  key: const Key('library-search-input'),
                                  controller: _searchController,
                                  onChanged: (val) {
                                    ref
                                        .read(libraryQueryProvider.notifier)
                                        .update(val);
                                    if (val.trim().isEmpty &&
                                        onlineState.hasSession) {
                                      ref
                                          .read(
                                            libraryOnlineSearchProvider
                                                .notifier,
                                          )
                                          .clear();
                                    }
                                  },
                                  onSubmitted: (val) => ref
                                      .read(
                                        libraryOnlineSearchProvider.notifier,
                                      )
                                      .searchOnline(val),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                    color: palette.text,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    hintText: '检索片名或分区...',
                                    hintStyle: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11.5,
                                      color: palette.textMuted,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                              if (query.trim().isNotEmpty)
                                GestureDetector(
                                  key: const Key('library-online-search-btn'),
                                  onTap: () => ref
                                      .read(
                                        libraryOnlineSearchProvider.notifier,
                                      )
                                      .searchOnline(query),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      '在线',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accent,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // 影视源状态按钮（点击前往设置页管理源）
                        GestureDetector(
                          key: const Key('library-source-status-btn'),
                          onTap: () => ref
                              .read(activeTabProvider.notifier)
                              .select(ReelTab.settings),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: palette.borderStrong,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            child: Text(
                              '源·$activeSourceCount',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                        // 手动场记板补录按钮
                        GestureDetector(
                          key: const Key('library-manual-log-btn'),
                          onTap: () => _openManualLog(allMedia),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: palette.accent,
                              border: Border(
                                left: BorderSide(
                                  color: palette.borderStrong,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            child: const Text(
                              '+ 补录',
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
                ),

                // 在线元数据 + 开源影视源检索展开区
                if (onlineState.hasSession) ...<Widget>[
                  const SizedBox(height: 12),
                  LibraryOnlineResultsPanel(
                    state: onlineState,
                    existingMediaIds: existingIds,
                    onClose: () =>
                        ref.read(libraryOnlineSearchProvider.notifier).clear(),
                    onImportMetadata: _importMetadataCandidate,
                    onLongPressMetadata: _importMetadataCandidateWithChoice,
                    onPlaySourceHit: (hit) => _playSourceHit(hit, allMedia),
                    onSniffSourceHit: (hit) => _sniffSourceHit(hit, allMedia),
                  ),
                ],

                // 3. 本周追更日历条
                if (airingList.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  Text(
                    'WEEKLY AIRING · 本周追更日历',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      letterSpacing: 1.2,
                      color: palette.bronze,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    key: const Key('library-airing-strip'),
                    height: 52,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: airingList.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final item = airingList[idx];
                        final meta = MediaMeta.parse(item.metaJson);
                        return GestureDetector(
                          key: Key('airing-pill-${item.id}'),
                          onTap: () => ReelPlaybackLauncher.launch(
                            context: context,
                            ref: ref,
                            item: item,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              border: Border.all(color: palette.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  color: palette.accent,
                                  child: Text(
                                    weekdayShortLabel(item.airWeekday ?? 1),
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFEAE5DA),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        fontFamily: 'serif',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: palette.text,
                                      ),
                                    ),
                                    Text(
                                      meta.resolveEpisodeBadge(
                                        item.currentEpisode,
                                      ),
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 9,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // 4. 分区筛选条
                const SizedBox(height: 14),
                SizedBox(
                  height: 30,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: filterCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      final cat = filterCategories[idx];
                      final active = cat == selectedCat;
                      return GestureDetector(
                        key: Key('library-cat-$cat'),
                        onTap: () => ref
                            .read(libraryCategoryProvider.notifier)
                            .select(cat),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? palette.accent : Colors.transparent,
                            border: Border.all(
                              color: active
                                  ? palette.accent
                                  : palette.borderStrong,
                            ),
                          ),
                          child: Text(
                            cat,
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
                    },
                  ),
                ),

                // 5. 猜你喜欢极简推荐条
                if (recommendation != null) ...<Widget>[
                  const SizedBox(height: 14),
                  Container(
                    key: const Key('library-for-you-banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border.all(color: palette.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                recommendation.reasonLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 9,
                                  letterSpacing: 1.0,
                                  color: palette.accent,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                recommendation.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          key: const Key('library-for-you-play'),
                          onTap: () => _playRecommendation(recommendation),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(color: palette.accent),
                            ),
                            child: Text(
                              '放映 ▶',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 4),
              ]),
            ),
          ),

          // 发现好片 + 内置 B 站入口
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          key: const Key('library-discover-btn'),
                          onTap: () =>
                              setState(() => _discoverOpen = !_discoverOpen),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              border: Border.all(color: palette.borderStrong),
                            ),
                            child: Text(
                              _discoverOpen ? '收起发现好片' : '✦ 发现好片',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          key: const Key('library-bilibili-btn'),
                          onTap: () => ref
                              .read(libraryModeProvider.notifier)
                              .select('bilibili'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              border: Border.all(color: palette.borderStrong),
                            ),
                            child: Text(
                              'B站 · 登录看片',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_discoverOpen) _DiscoverStrip(onPick: _openCandidate),
                ],
              ),
            ),
          ),

          // 6. 2:3 海报网格（手机 2 列 / iPad 4 列）
          if (filteredMedia.isEmpty && catalogItems.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    border: Border.all(color: palette.line),
                  ),
                  child: Column(
                    children: <Widget>[
                      ReelStar(size: 14, color: palette.accent),
                      const SizedBox(height: 8),
                      Text(
                        query.trim().isNotEmpty
                            ? '本地影库无匹配《$query》'
                            : '该分区暂无馆藏剧目',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                      if (query.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => ref
                              .read(libraryOnlineSearchProvider.notifier)
                              .searchOnline(query),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            color: palette.accent,
                            child: const Text(
                              '检索 TMDB / Bangumi 与开源源',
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
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              sliver: SliverGrid(
                key: const Key('library-poster-grid'),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: gridColumns,
                  crossAxisSpacing: isWide ? 16 : 14,
                  mainAxisSpacing: isWide ? 20 : 18,
                  // 2:3 海报 + 下方约 44px 片名与分区元信息
                  childAspectRatio: isWide ? 0.57 : 0.56,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (index < filteredMedia.length) {
                    final item = filteredMedia[index];
                    return _LibraryPosterCard(
                      item: item,
                      globalEmblemId: appearance.globalEmblemId,
                      applyPrintFilter: appearance.posterPrintFilter,
                      onTap: () => MediaDetailScreen.open(context, item.id),
                      onLongPress: () => _showMediaQuickActions(item),
                    );
                  }
                  final entry = catalogItems[index - filteredMedia.length];
                  return _CatalogPosterCard(
                    entry: entry,
                    applyPrintFilter: appearance.posterPrintFilter,
                    onTap: () => _openCatalogItem(entry),
                    onLongPress: () => _importCatalogItem(entry),
                  );
                }, childCount: filteredMedia.length + catalogItems.length),
              ),
            ),
        ],
      ),
    );
  }
}

class _DiscoverStrip extends ConsumerWidget {
  const _DiscoverStrip({required this.onPick});

  final ValueChanged<MetadataCandidate> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.reelPalette;
    final async = ref.watch(libraryDiscoverProvider);
    return async.when(
      loading: () => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          '正在从豆瓣一周口碑榜和 Bangumi 取片…',
          style: TextStyle(fontSize: 11.5, color: palette.textMuted),
        ),
      ),
      error: (_, _) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          '联网取片失败，检查网络后再试。',
          style: TextStyle(fontSize: 11.5, color: palette.textMuted),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '这次没取到片单，稍后再试。',
              style: TextStyle(fontSize: 11.5, color: palette.textMuted),
            ),
          );
        }
        return SizedBox(
          height: 196,
          child: ListView.separated(
            padding: const EdgeInsets.only(top: 10),
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final c = items[index];
              return GestureDetector(
                key: Key('discover-card-${c.externalId}'),
                onTap: () => onPick(c),
                child: SizedBox(
                  width: 92,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: palette.borderStrong),
                            ),
                            child: PrintPosterArt(
                              title: c.title,
                              subtitle: c.year,
                              posterUrl: c.posterUrl,
                              applyPrintFilter: false,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                      Text(
                        '${c.provider.badge} · ${c.year.isNotEmpty ? c.year : c.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _LibraryPosterCard extends StatelessWidget {
  const _LibraryPosterCard({
    required this.item,
    required this.globalEmblemId,
    required this.applyPrintFilter,
    required this.onTap,
    required this.onLongPress,
  });

  final MediaItem item;
  final String? globalEmblemId;
  final bool applyPrintFilter;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final meta = MediaMeta.parse(item.metaJson);
    final status = MediaStatus.fromDb(item.status);
    final emblem = globalEmblemId != null
        ? ReelEmblems.byId(globalEmblemId)
        : ReelEmblems.byId(meta.emblemId ?? ReelEmblems.forSeed(item.title).id);

    return GestureDetector(
      key: Key('library-poster-${item.id}'),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0D1113),
                  border: Border.all(color: palette.borderStrong, width: 1.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: palette.shadowHard,
                      offset: const Offset(3, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    PrintPosterArt(
                      title: item.title,
                      subtitle: meta.year,
                      posterUrl: item.posterUrl,
                      posterKey: meta.posterKey,
                      applyPrintFilter: applyPrintFilter,
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        color: palette.accent,
                        child: Text(
                          status.label,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFEAE5DA),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              SvgPicture.string(
                emblem.buildSvg(palette.accent),
                width: 14,
                height: 14,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${item.category} · ${meta.resolveEpisodeBadge(item.currentEpisode)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogPosterCard extends StatelessWidget {
  const _CatalogPosterCard({
    required this.entry,
    required this.applyPrintFilter,
    required this.onTap,
    this.onLongPress,
  });

  final CatalogEntry entry;
  final bool applyPrintFilter;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return GestureDetector(
      key: Key('library-catalog-${entry.id}'),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0D1113),
                  border: Border.all(color: palette.borderStrong, width: 1.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: palette.shadowHard,
                      offset: const Offset(3, 3),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: PrintPosterArt(
                  title: entry.title,
                  subtitle: entry.year,
                  posterUrl: entry.posterUrl.isEmpty ? null : entry.posterUrl,
                  applyPrintFilter: applyPrintFilter,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
          Text(
            '${entry.year.isNotEmpty ? entry.year : '—'} · ${entry.category}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
