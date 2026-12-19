import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/reel_shell.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/print_poster_art.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import 'media_detail_screen.dart';

/// 「看过」档案：放映过的影片，可按分区 / 标签筛选，点开进详情
class WatchedScreen extends ConsumerStatefulWidget {
  const WatchedScreen({super.key});

  @override
  ConsumerState<WatchedScreen> createState() => _WatchedScreenState();
}

class _WatchedScreenState extends ConsumerState<WatchedScreen> {
  String _category = '全部';
  String? _tag;

  Future<void> _editTags(MediaItem item, MediaMeta meta) async {
    final ctrl = TextEditingController(text: meta.tags.join('，'));
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.reelPalette.surface,
        title: Text('给《${item.title}》打标签'),
        content: TextField(
          key: const Key('watched-tags-input'),
          controller: ctrl,
          decoration: const InputDecoration(hintText: '逗号分隔，例如：治愈，二刷，神作'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('watched-tags-save'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final tags = ctrl.text
        .split(RegExp(r'[,，、]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    await ref
        .read(mediaDaoProvider)
        .upsertMedia(
          MediaItemsCompanion(
            id: Value(item.id),
            metaJson: Value(meta.copyWith(tags: tags).toJsonString()),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final db = ref.watch(appDatabaseProvider);
    final appearance = ref.watch(appearanceControllerProvider);
    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;

    return SafeArea(
      bottom: false,
      child: StreamBuilder<List<MediaItem>>(
        stream: db.mediaDao.watchAll(),
        builder: (context, mediaSnap) {
          return StreamBuilder<List<WatchSession>>(
            stream: db.sessionDao.watchRecent(limit: 400),
            builder: (context, sessionSnap) {
              final sessions = sessionSnap.data ?? const <WatchSession>[];
              final totals = <String, int>{};
              final lastAt = <String, DateTime>{};
              for (final s in sessions) {
                totals[s.mediaId] =
                    (totals[s.mediaId] ?? 0) + s.wallDurationSec;
                if (lastAt[s.mediaId] == null ||
                    s.startTime.isAfter(lastAt[s.mediaId]!)) {
                  lastAt[s.mediaId] = s.startTime;
                }
              }
              final media = mediaSnap.data ?? const <MediaItem>[];
              var watched = media.where((m) => (totals[m.id] ?? 0) > 0).toList()
                ..sort(
                  (a, b) => (lastAt[b.id] ?? DateTime(1970)).compareTo(
                    lastAt[a.id] ?? DateTime(1970),
                  ),
                );
              final allTags = <String>{
                for (final m in watched) ...MediaMeta.parse(m.metaJson).tags,
              }.toList()..sort();
              if (_tag != null && !allTags.contains(_tag)) {
                _tag = null;
              }
              if (_category != '全部') {
                watched = watched
                    .where((m) => m.category == _category)
                    .toList();
              }
              if (_tag != null) {
                watched = watched
                    .where(
                      (m) => MediaMeta.parse(m.metaJson).tags.contains(_tag),
                    )
                    .toList();
              }

              return ListView(
                key: const Key('watched-screen'),
                padding: EdgeInsets.fromLTRB(
                  isWide ? 24 : 16,
                  18,
                  isWide ? 24 : 16,
                  28,
                ),
                children: <Widget>[
                  Text(
                    'WATCHED · 放映档案',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      letterSpacing: 1.5,
                      color: palette.accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '我看过的',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                      ),
                      Text(
                        '${watched.length} 部',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children:
                          <String>[
                                '全部',
                                MediaCategories.animeJp,
                                MediaCategories.animeUs,
                                MediaCategories.dramaCn,
                                MediaCategories.movie,
                              ]
                              .map(
                                (c) => Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: GestureDetector(
                                    key: Key('watched-cat-$c'),
                                    onTap: () => setState(() => _category = c),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _category == c
                                            ? palette.accent
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: _category == c
                                              ? palette.accent
                                              : palette.borderStrong,
                                        ),
                                      ),
                                      child: Text(
                                        c,
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11,
                                          color: _category == c
                                              ? const Color(0xFFEAE5DA)
                                              : palette.text,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(growable: false),
                    ),
                  ),
                  if (allTags.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <String?>[null, ...allTags]
                            .map(
                              (t) => Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: GestureDetector(
                                  key: Key('watched-tag-${t ?? 'all'}'),
                                  onTap: () => setState(() => _tag = t),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _tag == t
                                          ? palette.bronze
                                          : Colors.transparent,
                                      border: Border.all(color: palette.line),
                                    ),
                                    child: Text(
                                      t == null ? '所有标签' : '#$t',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: _tag == t
                                            ? const Color(0xFF13191B)
                                            : palette.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (watched.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border.all(color: palette.borderStrong),
                      ),
                      child: Text(
                        sessions.isEmpty
                            ? '还没有看过的影片。放映满 10 秒或补录时间后会出现在这里；也可以先去影库的「发现好片」挑一部。'
                            : '当前筛选下没有影片。',
                        style: TextStyle(color: palette.textMuted, height: 1.6),
                      ),
                    )
                  else
                    ...watched.map((item) {
                      final meta = MediaMeta.parse(item.metaJson);
                      final totalSec = totals[item.id] ?? 0;
                      return GestureDetector(
                        key: Key('watched-item-${item.id}'),
                        onTap: () => MediaDetailScreen.open(context, item.id),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            border: Border.all(color: palette.line),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              SizedBox(
                                width: 46,
                                height: 66,
                                child: PrintPosterArt(
                                  title: item.title,
                                  subtitle: meta.year,
                                  posterUrl: item.posterUrl,
                                  posterKey: meta.posterKey,
                                  applyPrintFilter:
                                      appearance.posterPrintFilter,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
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
                                        const SizedBox(width: 6),
                                        Text(
                                          DurationFormatter.formatCompact(
                                            totalSec,
                                          ),
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: palette.bronze,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      <String>[
                                        item.category,
                                        if (meta.year.isNotEmpty) meta.year,
                                      ].join(' · '),
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 5,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: <Widget>[
                                        ...meta.tags.map(
                                          (t) => GestureDetector(
                                            onTap: () =>
                                                setState(() => _tag = t),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: palette.line,
                                                ),
                                              ),
                                              child: Text(
                                                '#$t',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: palette.textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        GestureDetector(
                                          key: Key(
                                            'watched-edit-tags-${item.id}',
                                          ),
                                          onTap: () => _editTags(item, meta),
                                          child: Text(
                                            meta.tags.isEmpty ? '+ 打标签' : '改标签',
                                            style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: palette.accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
