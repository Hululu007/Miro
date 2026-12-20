import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/utils/poster_cache.dart';
import '../../../core/widgets/print_poster_art.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import '../../player/presentation/reel_playback_launcher.dart';
import '../../reviews/presentation/widgets/ticket_composer_dialog.dart';
import '../../sources/models/source_models.dart';
import '../../sources/presentation/webview_sniffer_screen.dart';
import '../../sync/providers/sync_providers.dart';
import '../providers/category_providers.dart';
import '../services/metadata_models.dart';
import '../services/metadata_preferences.dart';
import 'widgets/manual_log_dialog.dart';

/// 作品详情页：封面点进来先看详情（简介 / 观看记录 / 影评 / 外部短评 / 资料补全 / 找源播放）
class MediaDetailScreen extends ConsumerStatefulWidget {
  const MediaDetailScreen({super.key, required this.mediaId});

  final String mediaId;

  static Future<void> open(BuildContext context, String mediaId) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MediaDetailScreen(mediaId: mediaId),
      ),
    );
  }

  @override
  ConsumerState<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends ConsumerState<MediaDetailScreen> {
  final TextEditingController _metaQueryController = TextEditingController();
  List<MetadataCandidate> _metaHits = const <MetadataCandidate>[];
  List<SourceSearchResult> _sourceHits = const <SourceSearchResult>[];
  List<ExternalComment> _comments = const <ExternalComment>[];
  MetadataCandidate? _activeCandidate;
  bool _loadingMeta = false;
  bool _loadingSource = false;
  bool _loadingComments = false;
  String? _hint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final item = await ref.read(mediaDaoProvider).getById(widget.mediaId);
      if (!mounted || item == null) return;
      _metaQueryController.text = item.title;
      final candidate = _candidateFromStored(item);
      if (candidate != null) {
        setState(() => _activeCandidate = candidate);
        unawaited(_loadComments(candidate));
      }
    });
  }

  @override
  void dispose() {
    _metaQueryController.dispose();
    super.dispose();
  }

  MetadataCandidate? _candidateFromStored(MediaItem item) {
    final meta = MediaMeta.parse(item.metaJson);
    if (item.id.startsWith('douban_')) {
      return MetadataCandidate(
        externalId: item.id,
        provider: MetadataProviderType.douban,
        title: item.title,
        category: item.category,
        year: meta.year,
        posterUrl: item.posterUrl,
        totalEpisodes: item.totalEpisodes,
        overview: meta.overview,
        rating: meta.rating,
        externalUrl: meta.externalUrl,
      );
    }
    if (item.id.startsWith('bili_')) {
      return MetadataCandidate(
        externalId: item.id,
        provider: MetadataProviderType.bilibili,
        title: item.title,
        category: item.category,
        year: meta.year,
        posterUrl: item.posterUrl,
        totalEpisodes: item.totalEpisodes,
        overview: meta.overview,
        externalUrl: meta.externalUrl,
      );
    }
    return null;
  }

  void _toast(String msg) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: context.reelPalette.ink,
          content: Text(
            msg,
            style: const TextStyle(color: Color(0xFFEAE5DA), fontSize: 12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  static String _cleanTitleQuery(String raw) {
    return raw
        .replaceAll(RegExp(r'[\[【(（].*?[\]】)）]'), '')
        .replaceAll(
          RegExp(r'\s*(第\s*\d+\s*[集话期]|EP?\.?\s*\d+).*$', caseSensitive: false),
          '',
        )
        .trim();
  }

  Future<void> _searchMetadata(String rawQuery) async {
    final cleaned = _cleanTitleQuery(rawQuery);
    final query = cleaned.isEmpty ? rawQuery.trim() : cleaned;
    if (query.isEmpty) return;
    setState(() {
      _loadingMeta = true;
      _hint = null;
      _metaHits = const <MetadataCandidate>[];
    });
    final order = ref.read(metadataSourceOrderProvider);
    final service = ref.read(metadataServiceProvider);
    try {
      final hits = await service.searchOrdered(query, order: order, limit: 8);
      if (!mounted) return;
      setState(() {
        _metaHits = hits;
        _loadingMeta = false;
        _hint = hits.isEmpty ? '按当前优先级没有搜到结果，可到设置里调整站点顺序' : null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loadingMeta = false;
        _hint = '搜索失败，请检查网络后重试';
      });
    }
  }

  Future<void> _applyCandidate(MetadataCandidate candidate) async {
    final service = ref.read(metadataServiceProvider);
    var resolved = candidate;
    try {
      if (candidate.provider == MetadataProviderType.douban) {
        resolved = await service.fetchDoubanDetail(candidate);
      } else if (candidate.provider == MetadataProviderType.bilibili) {
        resolved = await service.fetchBilibiliDetail(candidate);
      }
    } catch (_) {
      // 详情补全失败时退回到检索结果本身
    }
    try {
      final item = await ref.read(mediaDaoProvider).getById(widget.mediaId);
      if (item == null || !mounted) return;
      final total = resolved.totalEpisodes > 0
          ? resolved.totalEpisodes
          : item.totalEpisodes;
      final isMovie = resolved.category == MediaCategories.movie;
      final epLabel = isMovie
          ? '正片'
          : (total > 0
                ? (resolved.isReleased ? '完结 · 全$total集' : '连载中 · 共$total集')
                : MediaMeta.parse(item.metaJson).epLabel);
      final meta = MediaMeta.parse(item.metaJson).copyWith(
        year: resolved.year,
        overview: resolved.overview,
        externalUrl: resolved.externalUrl,
        rating: resolved.rating,
        epLabel: epLabel,
      );
      var remotePoster = (resolved.posterUrl ?? '').trim();
      if (remotePoster.isEmpty) {
        remotePoster = (candidate.posterUrl ?? '').trim();
      }
      if (remotePoster.startsWith('//')) remotePoster = 'https:$remotePoster';
      final cached = await cachePosterLocally(remotePoster);
      final finalPoster =
          cached ?? (remotePoster.isNotEmpty ? remotePoster : item.posterUrl);
      // 整行写回，避免只带部分字段的 companion 在 insertOnConflictUpdate 时丢必填列
      final companion = item
          .toCompanion(false)
          .copyWith(
            title: Value(resolved.title),
            posterUrl: Value(finalPoster),
            totalEpisodes: Value(total),
            metaJson: Value(meta.toJsonString()),
            updatedAt: Value(DateTime.now().toUtc()),
          );
      await ref.read(mediaDaoProvider).upsertMedia(companion);
      unawaited(
        ref
            .read(cloudSyncControllerProvider.notifier)
            .markDirtyAndSilentPush('meta_apply_${item.id}'),
      );
      if (!mounted) return;
      setState(() {
        _metaHits = const <MetadataCandidate>[];
        _activeCandidate = resolved;
      });
      _toast('已用${resolved.provider.badge}资料补全《${resolved.title}》');
      unawaited(_loadComments(resolved));
    } catch (err) {
      if (!mounted) return;
      setState(() => _hint = '采用失败：$err');
    }
  }

  Future<void> _loadComments(MetadataCandidate candidate) async {
    setState(() {
      _loadingComments = true;
      _comments = const <ExternalComment>[];
    });
    try {
      final comments = await ref
          .read(metadataServiceProvider)
          .fetchExternalComments(candidate);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _loadingComments = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingComments = false);
    }
  }

  Future<void> _loadCommentsForItem(MediaItem item) async {
    final stored = _activeCandidate ?? _candidateFromStored(item);
    if (stored != null) {
      await _loadComments(stored);
      return;
    }
    // 普通作品：按设置顺序找到匹配条目再拉短评
    final order = ref.read(metadataSourceOrderProvider);
    final hits = await ref
        .read(metadataServiceProvider)
        .searchOrdered(item.title, order: order, limit: 3);
    if (!mounted) return;
    if (hits.isEmpty) {
      _toast('没有找到可看短评的豆瓣 / B站条目');
      return;
    }
    final target = hits.firstWhere(
      (e) =>
          e.provider == MetadataProviderType.douban ||
          e.provider == MetadataProviderType.bilibili,
      orElse: () => hits.first,
    );
    setState(() => _activeCandidate = target);
    await _loadComments(target);
  }

  Future<void> _searchSources(MediaItem item) async {
    setState(() {
      _loadingSource = true;
      _sourceHits = const <SourceSearchResult>[];
    });
    try {
      final hits = await ref
          .read(sourceAggregatorProvider)
          .searchAllEnabled(item.title);
      if (!mounted) return;
      setState(() {
        _sourceHits = hits;
        _loadingSource = false;
      });
      if (hits.isEmpty) _toast('当前启用的影视源没有搜到《${item.title}》');
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSource = false);
      _toast('源搜索失败，请检查网络或源配置');
    }
  }

  Future<void> _playSourceHit(MediaItem item, SourceSearchResult hit) async {
    var streamUrl = hit.streamUrl?.trim() ?? '';
    if (streamUrl.isEmpty && hit.episodes.isEmpty) {
      // 非直链（分享页）：解析后进网页嗅探，嗅到流再起放映，避免空计时
      final pageUrl = await ref
          .read(sourceAggregatorProvider)
          .resolvePlayPageForHit(hit);
      if (!mounted) return;
      if (pageUrl.isEmpty) {
        _toast('这条源没有可播放的直链，也没有网页可供嗅探');
        return;
      }
      final sniffed = await WebViewSnifferScreen.open(
        context: context,
        initialUrl: pageUrl,
        title: hit.title,
        headers: hit.headers,
      );
      if (!mounted) return;
      streamUrl = sniffed?.trim() ?? '';
      if (streamUrl.isEmpty) return;
    }
    var episodeIndex = item.currentEpisode - 1;
    if (episodeIndex < 0 || episodeIndex >= hit.episodes.length) {
      episodeIndex = 0;
    }
    await _launchWithHit(
      item: item,
      hit: hit,
      episodeIndex: episodeIndex,
      fallbackStreamUrl: streamUrl,
    );
  }

  /// 用已解析的源起播某一集，并把源与分集直链写回 meta，供继续观看/选集复用
  Future<void> _launchWithHit({
    required MediaItem item,
    required SourceSearchResult hit,
    required int episodeIndex,
    String? fallbackStreamUrl,
  }) async {
    final episodes = hit.episodes;
    var idx = episodeIndex;
    if (episodes.isNotEmpty && (idx < 0 || idx >= episodes.length)) idx = 0;
    final streamUrl = episodes.isNotEmpty
        ? episodes[idx].streamUrl
        : (fallbackStreamUrl ?? hit.streamUrl?.trim() ?? '');
    if (streamUrl.isEmpty) {
      _toast('这条源没有可播放的直链');
      return;
    }
    final oldMeta = MediaMeta.parse(item.metaJson);
    final savedMeta = oldMeta.copyWith(
      sourceId: hit.sourceId,
      sourceName: hit.sourceName,
      episodes: episodes.isNotEmpty
          ? episodes
                .map((e) => MediaEpisode(label: e.label, url: e.streamUrl))
                .toList(growable: false)
          : <MediaEpisode>[
              MediaEpisode(label: hit.episodeLabel, url: streamUrl),
            ],
      epLabel: episodes.isNotEmpty ? episodes.first.label : oldMeta.epLabel,
    );
    final updated = item
        .toCompanion(false)
        .copyWith(
          metaJson: Value(savedMeta.toJsonString()),
          currentEpisode: Value(idx + 1),
          currentEpTitle: Value(
            episodes.isNotEmpty ? episodes[idx].label : item.currentEpTitle,
          ),
          updatedAt: Value(DateTime.now().toUtc()),
        );
    await ref.read(mediaDaoProvider).upsertMedia(updated);
    if (!mounted) return;
    await ReelPlaybackLauncher.launch(
      context: context,
      ref: ref,
      item: item,
      initialStreamUrl: streamUrl,
      initialEpisodes: episodes,
      initialEpisodeIndex: idx,
    );
  }

  Future<void> _playEpisode(MediaItem item, MediaMeta meta, int index) async {
    if (meta.episodes.isNotEmpty &&
        index >= 0 &&
        index < meta.episodes.length) {
      final eps = meta.episodes
          .map((e) => SourceEpisode(label: e.label, streamUrl: e.url))
          .toList(growable: false);
      final hit = SourceSearchResult(
        sourceId: meta.sourceId ?? 'saved',
        sourceName: meta.sourceName ?? '已记录源',
        sourceType: VideoSourceType.ruleJson,
        title: item.title,
        episodeLabel: eps[index].label,
        streamUrl: eps[index].streamUrl,
        episodes: eps,
      );
      await _launchWithHit(item: item, hit: hit, episodeIndex: index);
      return;
    }
    // 还没有记住源：现搜一个源再播这一集
    setState(() {
      _loadingSource = true;
      _sourceHits = const <SourceSearchResult>[];
    });
    try {
      final cleaned = _cleanTitleQuery(item.title);
      final hits = await ref
          .read(sourceAggregatorProvider)
          .searchAllEnabled(cleaned.isEmpty ? item.title : cleaned);
      if (!mounted) return;
      setState(() {
        _sourceHits = hits;
        _loadingSource = false;
      });
      final playable = hits
          .where((h) => h.episodes.length > index || h.isDirectPlayable)
          .toList(growable: false);
      if (playable.isEmpty) {
        _toast('没有找到可播放第 ${index + 1} 集的源');
        return;
      }
      await _launchWithHit(
        item: item,
        hit: playable.first,
        episodeIndex: index,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingSource = false);
      _toast('源搜索失败，请检查网络或源配置');
    }
  }

  Future<void> _editMedia(MediaItem item) async {
    final meta = MediaMeta.parse(item.metaJson);
    final titleCtrl = TextEditingController(text: item.title);
    final yearCtrl = TextEditingController(text: meta.year);
    final overviewCtrl = TextEditingController(text: meta.overview);
    final tagsCtrl = TextEditingController(text: meta.tags.join('，'));
    final posterCtrl = TextEditingController(text: item.posterUrl ?? '');
    final urlCtrl = TextEditingController(text: meta.externalUrl);
    var category = item.category;
    var categories = ref.read(mediaCategoriesProvider);
    if (!categories.contains(category)) {
      categories = <String>[...categories, category];
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          key: const Key('media-edit-dialog'),
          backgroundColor: dialogContext.reelPalette.surface,
          title: const Text('编辑作品资料'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: const Key('media-edit-title'),
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: '片名'),
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey('media-edit-category-$category'),
                    initialValue: category,
                    decoration: const InputDecoration(labelText: '分区'),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const Key('media-edit-manage-categories'),
                      onPressed: () async {
                        final ctrl = TextEditingController();
                        final added = await showDialog<String>(
                          context: dialogContext,
                          builder: (dctx) => StatefulBuilder(
                            builder: (dctx, setManage) {
                              final custom = ref.watch(
                                customCategoriesProvider,
                              );
                              return AlertDialog(
                                backgroundColor: dctx.reelPalette.surface,
                                title: const Text('新增 / 管理分区'),
                                content: SizedBox(
                                  width: 320,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      TextField(
                                        key: const Key('new-category-input'),
                                        controller: ctrl,
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          hintText: '例如：纪录片 / 韩剧 / 综艺',
                                        ),
                                      ),
                                      if (custom.isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 12),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: custom
                                              .map(
                                                (c) => Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    border: Border.all(
                                                      color: dctx
                                                          .reelPalette
                                                          .borderStrong,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: <Widget>[
                                                      Text(c),
                                                      const SizedBox(width: 4),
                                                      GestureDetector(
                                                        key: Key(
                                                          'delete-category-$c',
                                                        ),
                                                        onTap: () async {
                                                          await ref
                                                              .read(
                                                                customCategoriesProvider
                                                                    .notifier,
                                                              )
                                                              .remove(c);
                                                          if (dctx.mounted) {
                                                            setManage(() {});
                                                          }
                                                        },
                                                        child: Text(
                                                          '✕',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            color: dctx
                                                                .reelPalette
                                                                .accent,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              )
                                              .toList(growable: false),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                actions: <Widget>[
                                  TextButton(
                                    onPressed: () => Navigator.of(dctx).pop(),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    key: const Key('new-category-save'),
                                    onPressed: () =>
                                        Navigator.of(dctx).pop(ctrl.text),
                                    child: const Text('保存'),
                                  ),
                                ],
                              );
                            },
                          ),
                        );
                        ctrl.dispose();
                        if (added == null) return;
                        await ref
                            .read(customCategoriesProvider.notifier)
                            .add(added);
                        if (!mounted) return;
                        setDialogState(() {
                          categories = ref.read(mediaCategoriesProvider);
                          if (!categories.contains(category)) {
                            categories = <String>[...categories, category];
                          }
                          final name = added.trim();
                          if (name.isNotEmpty && name != '全部') {
                            category = name;
                          }
                        });
                      },
                      child: const Text('＋ 新增 / 管理分区'),
                    ),
                  ),
                  TextField(
                    controller: yearCtrl,
                    decoration: const InputDecoration(labelText: '年份'),
                  ),
                  TextField(
                    key: const Key('media-edit-overview'),
                    controller: overviewCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: '简介'),
                  ),
                  TextField(
                    key: const Key('media-edit-tags'),
                    controller: tagsCtrl,
                    decoration: const InputDecoration(
                      labelText: '标签（逗号分隔）',
                      hintText: '治愈，二刷，神作',
                    ),
                  ),
                  TextField(
                    controller: posterCtrl,
                    decoration: const InputDecoration(labelText: '海报图片地址'),
                  ),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(labelText: '豆瓣 / B站 链接'),
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const Key('media-edit-save'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final nextTags = tagsCtrl.text
        .split(RegExp(r'[,，、]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final nextMeta = meta.copyWith(
      year: yearCtrl.text.trim(),
      overview: overviewCtrl.text.trim(),
      tags: nextTags,
      externalUrl: urlCtrl.text.trim(),
    );
    await ref
        .read(mediaDaoProvider)
        .upsertMedia(
          MediaItemsCompanion(
            id: Value(item.id),
            title: Value(
              titleCtrl.text.trim().isEmpty
                  ? item.title
                  : titleCtrl.text.trim(),
            ),
            category: Value(category),
            posterUrl: Value(
              posterCtrl.text.trim().isEmpty ? null : posterCtrl.text.trim(),
            ),
            metaJson: Value(nextMeta.toJsonString()),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    if (mounted) _toast('作品资料已保存');
    titleCtrl.dispose();
    yearCtrl.dispose();
    overviewCtrl.dispose();
    tagsCtrl.dispose();
    posterCtrl.dispose();
    urlCtrl.dispose();
  }

  Future<void> _deleteMedia(MediaItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: dialogContext.reelPalette.surface,
        title: const Text('删除这部作品？'),
        content: Text('会同时删除《${item.title}》的观看记录、影评和快门笔记，且无法恢复。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留'),
          ),
          TextButton(
            key: const Key('media-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(mediaDaoProvider).deleteCascade(item.id);
    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('delete_media_${item.id}'),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _manualLog(MediaItem item) async {
    final allMedia = await ref.read(mediaDaoProvider).watchAll().first;
    if (!mounted) return;
    final result = await ManualLogDialog.show(
      context: context,
      mediaItems: allMedia,
      initialMediaId: item.id,
    );
    if (result != null && mounted) _toast('已补录 ${result.minutes} 分钟');
  }

  Future<void> _writeReview(MediaItem item) async {
    final allMedia = await ref.read(mediaDaoProvider).watchAll().first;
    if (!mounted) return;
    final existing = await ref
        .read(reviewDaoProvider)
        .watchActiveReviews()
        .first;
    final review = existing.where((r) => r.mediaId == item.id).firstOrNull;
    if (!mounted) return;
    await TicketComposerDialog.show(
      context: context,
      mediaChoices: allMedia,
      existingReview: review,
      initialMediaId: item.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final db = ref.watch(appDatabaseProvider);
    final appearance = ref.watch(appearanceControllerProvider);

    return Scaffold(
      backgroundColor: palette.bg,
      appBar: AppBar(
        backgroundColor: palette.bg,
        foregroundColor: palette.text,
        elevation: 0,
        title: const Text('作品详情'),
      ),
      body: StreamBuilder<List<MediaItem>>(
        stream: db.mediaDao.watchAll(),
        builder: (context, mediaSnap) {
          final items = mediaSnap.data ?? const <MediaItem>[];
          final item = items.where((e) => e.id == widget.mediaId).firstOrNull;
          if (item == null) {
            return Center(
              child: Text(
                mediaSnap.connectionState == ConnectionState.waiting
                    ? '读取中…'
                    : '这部作品已不在影库',
                style: TextStyle(color: palette.textMuted),
              ),
            );
          }
          final meta = MediaMeta.parse(item.metaJson);
          _currentItem = item;
          return ListView(
            key: const Key('media-detail-screen'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: <Widget>[
              _buildHeader(context, item, meta, appearance.posterPrintFilter),
              const SizedBox(height: 16),
              _buildActions(context, item),
              _buildEpisodes(context, item, meta),
              const SizedBox(height: 20),
              _buildWatchRecords(context, item),
              const SizedBox(height: 20),
              _buildReviews(context, item),
              const SizedBox(height: 20),
              _buildMetadataSection(context, item, meta),
              const SizedBox(height: 20),
              _buildCommentsSection(context),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEpisodes(BuildContext context, MediaItem item, MediaMeta meta) {
    final palette = context.reelPalette;
    List<String> labels;
    var playableStored = false;
    if (meta.episodes.isNotEmpty) {
      labels = meta.episodes.map((e) => e.label).toList(growable: false);
      playableStored = true;
    } else if (item.category != MediaCategories.movie &&
        item.totalEpisodes > 1) {
      final n = item.totalEpisodes > 200 ? 200 : item.totalEpisodes;
      labels = List<String>.generate(
        n,
        (i) => '第${(i + 1).toString().padLeft(2, '0')}集',
      );
    } else {
      labels = const <String>[];
    }
    if (labels.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('media-detail-episodes'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'EPISODES · 选集${playableStored && meta.sourceName != null ? ' · ${meta.sourceName}' : ''}',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: palette.bronze,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List<Widget>.generate(labels.length, (i) {
              final active = item.currentEpisode == i + 1;
              return GestureDetector(
                key: Key('media-detail-ep-$i'),
                onTap: () => _playEpisode(item, meta, i),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? palette.accent.withValues(alpha: 0.18)
                        : Colors.transparent,
                    border: Border.all(
                      color: active ? palette.accent : palette.borderStrong,
                    ),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: palette.text,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    final palette = context.reelPalette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10.5,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    String label, {
    Key? key,
    VoidCallback? onTap,
    bool filled = false,
  }) {
    final palette = context.reelPalette;
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: filled ? palette.accent : palette.surfaceAlt,
          border: Border.all(color: palette.borderStrong),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: filled ? const Color(0xFFEAE5DA) : palette.text,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    MediaItem item,
    MediaMeta meta,
    bool applyPrintFilter,
  ) {
    final palette = context.reelPalette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 112,
          child: AspectRatio(
            aspectRatio: 2 / 3,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: palette.borderStrong, width: 1.5),
              ),
              child: PrintPosterArt(
                title: item.title,
                subtitle: meta.year,
                posterUrl: item.posterUrl,
                posterKey: meta.posterKey,
                applyPrintFilter: applyPrintFilter,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                item.title,
                key: const Key('media-detail-title'),
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  Text(
                    <String>[
                      item.category,
                      if (meta.year.isNotEmpty) meta.year,
                      MediaStatus.fromDb(item.status).label,
                    ].join(' · '),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: palette.textMuted,
                    ),
                  ),
                  if (meta.rating != null && meta.rating! > 0)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ReelStar(size: 11, color: palette.bronze),
                        const SizedBox(width: 3),
                        Text(
                          meta.rating!.toStringAsFixed(1),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.bronze,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (meta.overview.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  meta.overview,
                  key: const Key('media-detail-overview'),
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: palette.text,
                  ),
                ),
              ],
              if (meta.tags.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: meta.tags
                      .map(
                        (t) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.line),
                          ),
                          child: Text(
                            '#$t',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context, MediaItem item) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _actionButton(
          context,
          '▶ 继续播放',
          key: const Key('media-detail-play'),
          filled: true,
          onTap: () => ReelPlaybackLauncher.launch(
            context: context,
            ref: ref,
            item: item,
          ),
        ),
        _actionButton(
          context,
          _loadingSource ? '找源中…' : '⌕ 找源播放',
          key: const Key('media-detail-find-sources'),
          onTap: _loadingSource ? null : () => _searchSources(item),
        ),
        _actionButton(
          context,
          '+ 补录时间',
          key: const Key('media-detail-manual-log'),
          onTap: () => _manualLog(item),
        ),
        _actionButton(
          context,
          '✎ 写影评',
          key: const Key('media-detail-write-review'),
          onTap: () => _writeReview(item),
        ),
        _actionButton(
          context,
          '编辑资料',
          key: const Key('media-detail-edit'),
          onTap: () => _editMedia(item),
        ),
        _actionButton(
          context,
          '删除作品',
          key: const Key('media-detail-delete'),
          onTap: () => _deleteMedia(item),
        ),
      ],
    );
  }

  Widget _buildWatchRecords(BuildContext context, MediaItem item) {
    final palette = context.reelPalette;
    return StreamBuilder<List<WatchSession>>(
      stream: ref.watch(appDatabaseProvider).sessionDao.watchRecent(limit: 200),
      builder: (context, snap) {
        final sessions = (snap.data ?? const <WatchSession>[])
            .where((s) => s.mediaId == item.id)
            .toList(growable: false);
        final totalSec = sessions.fold<int>(
          0,
          (sum, s) => sum + s.wallDurationSec,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _sectionTitle(
              context,
              'WATCH LOG · 观看记录 · ${DurationFormatter.formatCompact(totalSec)}',
            ),
            if (sessions.isEmpty)
              Text(
                '还没有观看记录。看满 10 秒后会自动记入，也可以点「补录时间」手动添加。',
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              )
            else
              ...sessions.map((s) {
                final local = s.startTime.toLocal();
                final date =
                    '${local.year}.${local.month.toString().padLeft(2, '0')}.${local.day.toString().padLeft(2, '0')}';
                final startClock = DurationFormatter.formatClockTime(
                  s.startTime,
                );
                return Container(
                  key: Key('media-session-${s.sessionId}'),
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    border: Border.all(color: palette.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '$date $startClock · EP.${s.episodeNum} · '
                          '${DurationFormatter.formatCompact(s.wallDurationSec)}'
                          '${s.isManual ? ' · 补录' : ''}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            color: palette.text,
                          ),
                        ),
                      ),
                      GestureDetector(
                        key: Key('media-session-delete-${s.sessionId}'),
                        onTap: () async {
                          await ref
                              .read(sessionDaoProvider)
                              .deleteById(s.sessionId);
                          unawaited(
                            ref
                                .read(cloudSyncControllerProvider.notifier)
                                .markDirtyAndSilentPush(
                                  'delete_session_${s.sessionId}',
                                ),
                          );
                          if (mounted) _toast('已删除这条观看记录');
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          child: Text(
                            '删除',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _buildReviews(BuildContext context, MediaItem item) {
    final palette = context.reelPalette;
    return StreamBuilder<List<Review>>(
      stream: ref.watch(appDatabaseProvider).reviewDao.watchActiveReviews(),
      builder: (context, snap) {
        final reviews = (snap.data ?? const <Review>[])
            .where((r) => r.mediaId == item.id)
            .toList(growable: false);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _sectionTitle(context, 'MY REVIEW · 我的影评'),
            if (reviews.isEmpty)
              Text(
                '还没写过这部作品的影评。',
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              )
            else
              ...reviews.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    border: Border.all(color: palette.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          ReelStar(size: 11, color: palette.bronze),
                          const SizedBox(width: 4),
                          Text(
                            r.rating.toStringAsFixed(0),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: palette.bronze,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.content,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMetadataSection(
    BuildContext context,
    MediaItem item,
    MediaMeta meta,
  ) {
    final palette = context.reelPalette;
    final order = ref.watch(metadataSourceOrderProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _sectionTitle(
          context,
          'METADATA · 识别资料（优先：${order.map((e) => e.label).join(' → ')}）',
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('media-detail-meta-query'),
                controller: _metaQueryController,
                decoration: InputDecoration(
                  hintText: '输入片名搜索豆瓣 / B站 / Bangumi',
                  hintStyle: TextStyle(color: palette.textMuted, fontSize: 12),
                  isDense: true,
                ),
                onSubmitted: _searchMetadata,
              ),
            ),
            const SizedBox(width: 8),
            _actionButton(
              context,
              _loadingMeta ? '搜索中…' : '搜索资料',
              key: const Key('media-detail-meta-search'),
              onTap: _loadingMeta
                  ? null
                  : () => _searchMetadata(_metaQueryController.text),
            ),
          ],
        ),
        if (_hint != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _hint!,
            style: TextStyle(fontSize: 11.5, color: palette.textMuted),
          ),
        ],
        if (meta.externalUrl.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            '已关联：${meta.externalUrl}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: palette.textMuted),
          ),
        ],
        if (_metaHits.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          ..._metaHits.map(
            (c) => GestureDetector(
              key: Key('media-meta-hit-${c.externalId}'),
              onTap: () => _applyCandidate(c),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  border: Border.all(color: palette.line),
                ),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 36,
                      height: 52,
                      child: PrintPosterArt(
                        title: c.title,
                        subtitle: c.year,
                        posterUrl: c.posterUrl,
                        applyPrintFilter: false,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${c.provider.badge} · ${c.category}'
                            '${c.year.isNotEmpty ? ' · ${c.year}' : ''}'
                            '${c.rating != null ? ' · ${c.rating!.toStringAsFixed(1)}' : ''}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: palette.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '采用',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (_sourceHits.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            '找到 ${_sourceHits.length} 条源结果，点一条播放：',
            style: TextStyle(fontSize: 11.5, color: palette.textMuted),
          ),
          const SizedBox(height: 6),
          ..._sourceHits
              .take(12)
              .map(
                (hit) => GestureDetector(
                  key: Key('media-source-hit-${hit.sourceId}-${hit.title}'),
                  onTap: () => _playSourceHit(item, hit),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      border: Border.all(color: palette.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            hit.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: palette.text),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${hit.sourceName} · ${hit.episodeLabel}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }

  Widget _buildCommentsSection(BuildContext context) {
    final palette = context.reelPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            _sectionTitle(
              context,
              _activeCandidate != null
                  ? 'COMMENTS · ${_activeCandidate!.provider.badge}短评'
                  : 'COMMENTS · 外部短评',
            ),
            GestureDetector(
              key: const Key('media-detail-load-comments'),
              onTap: () => _loadCommentsForItem(
                // 从当前 watchAll 取最新数据较绕，直接传占位由页面重建处理
                // ignore: avoid_dynamic_calls
                _currentItem!,
              ),
              child: Text(
                _loadingComments ? '加载中…' : '看短评',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.accent,
                ),
              ),
            ),
          ],
        ),
        if (_comments.isEmpty)
          Text(
            '点「看短评」可拉取豆瓣或 B 站的热门评论（需先能匹配到条目）。',
            style: TextStyle(fontSize: 12, color: palette.textMuted),
          )
        else
          ..._comments.map(
            (c) => Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                border: Border.all(color: palette.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          c.author,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.bronze,
                          ),
                        ),
                      ),
                      if (c.rating != null)
                        Text(
                          '${c.rating!.toStringAsFixed(0)}星',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: palette.textMuted,
                          ),
                        ),
                      if (c.likes > 0) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          '${c.likes}赞',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    c.content,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: palette.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  MediaItem? _currentItem;
}
