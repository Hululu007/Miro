import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../sources/models/source_models.dart';
import '../../providers/library_providers.dart';
import '../../services/metadata_models.dart';

/// 影库内嵌在线双轨检索结果面板（TMDB/Bangumi 元数据 + 开源影视源直链/嗅探）
class LibraryOnlineResultsPanel extends StatelessWidget {
  const LibraryOnlineResultsPanel({
    super.key,
    required this.state,
    required this.existingMediaIds,
    required this.onClose,
    required this.onImportMetadata,
    this.onLongPressMetadata,
    required this.onPlaySourceHit,
    required this.onSniffSourceHit,
  });

  final LibraryOnlineSearchState state;
  final Set<String> existingMediaIds;
  final VoidCallback onClose;
  final ValueChanged<MetadataCandidate> onImportMetadata;
  final ValueChanged<MetadataCandidate>? onLongPressMetadata;
  final ValueChanged<SourceSearchResult> onPlaySourceHit;
  final ValueChanged<SourceSearchResult> onSniffSourceHit;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Container(
      key: const Key('library-online-results'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.borderStrong, width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadowHard,
            offset: const Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              ReelStar(size: 10, color: palette.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'ONLINE DUAL-TRACK · “${state.query}”',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: palette.bronze,
                  ),
                ),
              ),
              GestureDetector(
                onTap: onClose,
                child: Text(
                  '收起 ✕',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (state.loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: palette.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '正在并发检索 TMDB / Bangumi 与开源影视源…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (state.error != null)
            Text(
              state.error!,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: palette.accent,
              ),
            )
          else ...<Widget>[
            // 1. TMDB / Bangumi 元数据条目
            Text(
              'METADATA · TMDB / Bangumi (${state.metadataHits.length})',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9.5,
                color: palette.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            if (state.metadataHits.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '未检索到远端元数据（可在设置中填入 TMDB Key 解锁全站影视检索）',
                  style: TextStyle(fontSize: 11, color: palette.textMuted),
                ),
              )
            else
              ...state.metadataHits.take(5).map((item) {
                final imported = existingMediaIds.contains(item.externalId);
                return GestureDetector(
                  key: Key('meta-candidate-${item.externalId}'),
                  onLongPress: imported
                      ? null
                      : () => onLongPressMetadata?.call(item),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceAlt,
                      border: Border.all(color: palette.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          color: palette.accent,
                          child: Text(
                            item.provider.badge,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEAE5DA),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                              Text(
                                '${item.category}${item.year.isNotEmpty ? ' · ${item.year}' : ''}'
                                '${item.rating != null ? ' · ★${item.rating!.toStringAsFixed(1)}' : ''}',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 9.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          key: Key('import-meta-${item.externalId}'),
                          onTap: imported ? null : () => onImportMetadata(item),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: imported ? palette.bg : palette.accent,
                              border: Border.all(
                                color: imported
                                    ? palette.borderStrong
                                    : palette.accent,
                              ),
                            ),
                            child: Text(
                              imported ? '已在影库' : '+ 收入影库',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: imported
                                    ? palette.textMuted
                                    : const Color(0xFFEAE5DA),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

            const SizedBox(height: 6),
            Container(height: 1, color: palette.line),
            const SizedBox(height: 8),

            // 2. 开源影视源直链 / 嗅探命中
            Text(
              'OPEN SOURCES · 规则源 / WebDAV / 嗅探 (${state.sourceHits.length})',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9.5,
                color: palette.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            if (state.sourceHits.isEmpty)
              Text(
                '当前已启用影视源未返回匹配直链，可在设置中配置规则 URL 或 WebDAV 端点。',
                style: TextStyle(fontSize: 11, color: palette.textMuted),
              )
            else
              ...state.sourceHits.take(5).map((hit) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceAlt,
                    border: Border.all(color: palette.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              hit.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: palette.text,
                              ),
                            ),
                            Text(
                              '${hit.sourceName} · ${hit.episodeLabel}'
                              '${hit.latencyMs != null ? ' · ${hit.latencyMs}ms' : ''}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => hit.isDirectPlayable
                            ? onPlaySourceHit(hit)
                            : onSniffSourceHit(hit),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.accent),
                          ),
                          child: Text(
                            hit.isDirectPlayable ? '直链放映 ▶' : '网页嗅探 ↗',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 9.5,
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
        ],
      ),
    );
  }
}
