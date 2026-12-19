import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/reel_star.dart';

/// 快门时间戳笔记采集弹窗（零圆角剧场版画模态框，定格按下快门瞬间的片内时间点）
class ShutterNoteDialog extends StatefulWidget {
  const ShutterNoteDialog({
    super.key,
    required this.mediaTitle,
    required this.episodeBadge,
    required this.mediaTimestampSec,
    this.hasSnapshot = false,
  });

  final String mediaTitle;
  final String episodeBadge;
  final int mediaTimestampSec;
  final bool hasSnapshot;

  static Future<String?> show({
    required BuildContext context,
    required String mediaTitle,
    required String episodeBadge,
    required int mediaTimestampSec,
    bool hasSnapshot = false,
  }) {
    return showDialog<String>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => ShutterNoteDialog(
        mediaTitle: mediaTitle,
        episodeBadge: episodeBadge,
        mediaTimestampSec: mediaTimestampSec,
        hasSnapshot: hasSnapshot,
      ),
    );
  }

  @override
  State<ShutterNoteDialog> createState() => _ShutterNoteDialogState();
}

class _ShutterNoteDialogState extends State<ShutterNoteDialog> {
  static const List<String> _quickStamps = <String>[
    '绝美构图',
    '名台词',
    '神配乐',
    '关键伏笔',
  ];

  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _appendTag(String tag) {
    final current = _controller.text.trim();
    final next = current.isEmpty ? '[$tag] ' : '$current [$tag] ';
    _controller
      ..text = next
      ..selection = TextSelection.collapsed(offset: next.length);
  }

  void _submit() {
    final text = _controller.text.trim();
    final finalNote = text.isEmpty
        ? '快门标记 · ${DurationFormatter.formatHms(widget.mediaTimestampSec)}'
        : text;
    Navigator.of(context).pop(finalNote);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final ts = DurationFormatter.formatHms(widget.mediaTimestampSec);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          key: const Key('shutter-note-dialog'),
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
                            'SHUTTER · 快门笔记',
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: palette.ink,
                      border: Border.all(color: palette.accent, width: 1),
                    ),
                    child: Text(
                      ts,
                      key: const Key('shutter-note-timestamp'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEAE5DA),
                        fontFeatures: <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.mediaTitle} · ${widget.episodeBadge}'
                '${widget.hasSnapshot ? ' · 已留存本地截帧' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: palette.bronze,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('shutter-note-input'),
                controller: _controller,
                autofocus: true,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                style: TextStyle(fontSize: 13.5, color: palette.text),
                decoration: InputDecoration(
                  hintText: '记录此刻镜头、台词或瞬间灵感（留空将直接封存快门标记）…',
                  contentPadding: const EdgeInsets.all(10),
                  filled: true,
                  fillColor: palette.surfaceAlt,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.zero,
                    borderSide: BorderSide(color: palette.borderStrong),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.zero,
                    borderSide: BorderSide(color: palette.accent, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickStamps
                    .map((tag) {
                      return GestureDetector(
                        onTap: () => _appendTag(tag),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.bg,
                            border: Border.all(color: palette.line, width: 1),
                          ),
                          child: Text(
                            '+ $tag',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: palette.bronze,
                            ),
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GestureDetector(
                      key: const Key('shutter-note-cancel'),
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: palette.borderStrong,
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GestureDetector(
                      key: const Key('shutter-note-save'),
                      onTap: _submit,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        color: palette.accent,
                        alignment: Alignment.center,
                        child: const Text(
                          '✦ 封存时间戳笔记',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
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
      ),
    );
  }
}
