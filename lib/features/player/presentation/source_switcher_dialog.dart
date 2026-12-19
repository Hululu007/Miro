import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import '../../sources/models/source_models.dart';

/// 切源选择结果（携带目标源名称与可选直链 URL，播放页将严格保留当前进度）
@immutable
class SourceSwitchSelection {
  const SourceSwitchSelection({
    required this.sourceId,
    required this.sourceName,
    this.streamUrl,
  });

  final String sourceId;
  final String sourceName;
  final String? streamUrl;
}

/// 无缝切源弹窗：列出已启用的开源影视源、支持按片名即时检索源、一键打开网页流嗅探及直链输入
class SourceSwitcherDialog extends StatefulWidget {
  const SourceSwitcherDialog({
    super.key,
    required this.sources,
    required this.activeSourceId,
    required this.currentPositionSec,
    this.currentStreamUrl,
    this.mediaTitle,
    this.onSearchSources,
    this.onOpenSniffer,
    this.onSniffHit,
  });

  final List<VideoSource> sources;
  final String? activeSourceId;
  final int currentPositionSec;
  final String? currentStreamUrl;
  final String? mediaTitle;
  final Future<List<SourceSearchResult>> Function()? onSearchSources;
  final Future<String?> Function()? onOpenSniffer;
  final Future<String?> Function(SourceSearchResult hit)? onSniffHit;

  static Future<SourceSwitchSelection?> show({
    required BuildContext context,
    required List<VideoSource> sources,
    required String? activeSourceId,
    required int currentPositionSec,
    String? currentStreamUrl,
    String? mediaTitle,
    Future<List<SourceSearchResult>> Function()? onSearchSources,
    Future<String?> Function()? onOpenSniffer,
    Future<String?> Function(SourceSearchResult hit)? onSniffHit,
  }) {
    return showDialog<SourceSwitchSelection>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => SourceSwitcherDialog(
        sources: sources,
        activeSourceId: activeSourceId,
        currentPositionSec: currentPositionSec,
        currentStreamUrl: currentStreamUrl,
        mediaTitle: mediaTitle,
        onSearchSources: onSearchSources,
        onOpenSniffer: onOpenSniffer,
        onSniffHit: onSniffHit,
      ),
    );
  }

  /// 从影视源 JSON payload 中提取可能存在的直链地址（如 WebDAV 或自定义直链）
  static String? extractDirectUrl(String payload) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        for (final key in const <String>[
          'streamUrl',
          'stream_url',
          'playUrl',
        ]) {
          final val = decoded[key];
          if (val is String && val.trim().isNotEmpty) {
            return val.trim();
          }
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  State<SourceSwitcherDialog> createState() => _SourceSwitcherDialogState();
}

class _SourceSwitcherDialogState extends State<SourceSwitcherDialog> {
  late final TextEditingController _urlController;
  bool _searching = false;
  List<SourceSearchResult> _searchHits = const <SourceSearchResult>[];

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.currentStreamUrl ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _runSourceSearch() async {
    final cb = widget.onSearchSources;
    if (cb == null || _searching) return;
    setState(() => _searching = true);
    try {
      final hits = await cb();
      if (mounted) {
        setState(() {
          _searchHits = hits;
          _searching = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _launchSniffer() async {
    final cb = widget.onOpenSniffer;
    if (cb == null) return;
    final capturedUrl = await cb();
    if (capturedUrl != null && capturedUrl.trim().isNotEmpty && mounted) {
      Navigator.of(context).pop(
        SourceSwitchSelection(
          sourceId: 'webview_sniffer',
          sourceName: '网页嗅探直链',
          streamUrl: capturedUrl.trim(),
        ),
      );
    }
  }

  void _submitCustomUrl() {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    Navigator.of(context).pop(
      SourceSwitchSelection(
        sourceId: 'custom_direct_url',
        sourceName: '直链流 · MPV',
        streamUrl: url,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final posStr = DurationFormatter.formatHms(widget.currentPositionSec);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390, maxHeight: 540),
        child: Container(
          key: const Key('source-switcher-dialog'),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border.all(color: palette.borderStrong, width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.accent,
                offset: const Offset(6, 6),
                blurRadius: 0,
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        ReelStar(size: 11, color: palette.accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'SEAMLESS SOURCE · 无缝切源',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ReelIndexBox(text: '进度 $posStr'),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (widget.sources.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            '当前暂无已启用影视源，可直接在下方粘贴直链测试 MPV 播放。',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textMuted,
                            ),
                          ),
                        )
                      else
                        ...widget.sources.map((src) {
                          final selected =
                              src.sourceId == widget.activeSourceId;
                          final type = VideoSourceType.fromDb(src.type);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GestureDetector(
                              key: Key('source-item-${src.sourceId}'),
                              onTap: () => Navigator.of(context).pop(
                                SourceSwitchSelection(
                                  sourceId: src.sourceId,
                                  sourceName: src.name,
                                  streamUrl:
                                      SourceSwitcherDialog.extractDirectUrl(
                                        src.rulePayload,
                                      ),
                                ),
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? palette.surfaceAlt
                                      : palette.bg,
                                  border: Border.all(
                                    color: selected
                                        ? palette.accent
                                        : palette.borderStrong,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            src.name,
                                            style: TextStyle(
                                              fontFamily: 'serif',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.text,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            type.label,
                                            style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 10,
                                              color: palette.bronze,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (selected)
                                      const ReelIndexBox(
                                        text: 'ACTIVE',
                                        accent: true,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 6),
                      if (widget.onSearchSources != null ||
                          widget.onOpenSniffer != null) ...<Widget>[
                        Row(
                          children: <Widget>[
                            if (widget.onSearchSources != null)
                              Expanded(
                                child: GestureDetector(
                                  key: const Key('source-switcher-search-btn'),
                                  onTap: _searching ? null : _runSourceSearch,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: palette.borderStrong,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      _searching ? '检索中…' : '按片名检索源',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: palette.text,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (widget.onSearchSources != null &&
                                widget.onOpenSniffer != null)
                              const SizedBox(width: 8),
                            if (widget.onOpenSniffer != null)
                              Expanded(
                                child: GestureDetector(
                                  key: const Key('source-switcher-sniff-btn'),
                                  onTap: _launchSniffer,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: palette.accent),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '网页嗅探抓流 ↗',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (_searchHits.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 8),
                          ..._searchHits
                              .take(5)
                              .map(
                                (hit) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: GestureDetector(
                                    onTap: () async {
                                      if (hit.isDirectPlayable) {
                                        Navigator.of(context).pop(
                                          SourceSwitchSelection(
                                            sourceId: hit.sourceId,
                                            sourceName:
                                                '${hit.sourceName} · ${hit.episodeLabel}',
                                            streamUrl: hit.streamUrl,
                                          ),
                                        );
                                        return;
                                      }
                                      if (widget.onSniffHit != null) {
                                        final sniffed =
                                            await widget.onSniffHit!(hit);
                                        if (sniffed != null &&
                                            sniffed.trim().isNotEmpty &&
                                            context.mounted) {
                                          Navigator.of(context).pop(
                                            SourceSwitchSelection(
                                              sourceId: hit.sourceId,
                                              sourceName:
                                                  '${hit.sourceName} · 嗅探直链',
                                              streamUrl: sniffed.trim(),
                                            ),
                                          );
                                        }
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.surfaceAlt,
                                        border: Border.all(
                                          color: palette.accent,
                                        ),
                                      ),
                                      child: Text(
                                        '${hit.isDirectPlayable ? '▶' : '↗'} ${hit.title} (${hit.sourceName})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 10.5,
                                          color: palette.text,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                        const SizedBox(height: 8),
                      ],
                      Container(height: 1, color: palette.line),
                      const SizedBox(height: 10),
                      Text(
                        'DIRECT STREAM · 输入直链 (m3u8 / mp4 / 本地路径)',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          letterSpacing: 1.0,
                          color: palette.bronze,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              key: const Key('source-direct-url-input'),
                              controller: _urlController,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: palette.text,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'https://.../index.m3u8',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                filled: true,
                                fillColor: palette.surfaceAlt,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.zero,
                                  borderSide: BorderSide(
                                    color: palette.borderStrong,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const Key('source-direct-url-apply'),
                            onTap: _submitCustomUrl,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              color: palette.accent,
                              child: const Text(
                                '载入',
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    border: Border.all(color: palette.borderStrong, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '关闭',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: palette.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
