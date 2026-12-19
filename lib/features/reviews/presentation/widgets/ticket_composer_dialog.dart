import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/db/db_provider.dart';
import '../../../../data/db/models/db_enums.dart';
import '../../../sync/providers/sync_providers.dart';
import '../../providers/reviews_providers.dart';

/// 印制/编辑剧场票根弹窗
///
/// 严格对齐 SPEC 3.5 与 docs/prototype.html：
/// - 选中作品后自动调用 `StatsDao.getMediaWatchSummary` 带入观影起止日期与累计总耗时；
/// - 自动拉取该作品的 `TimestampNotes` 快门笔记，支持一键引用插入评语；
/// - 支持骨白纸质版 / 墨黑典藏版切换与软删除。
class TicketComposerDialog extends ConsumerStatefulWidget {
  const TicketComposerDialog({
    super.key,
    required this.mediaChoices,
    this.existingReview,
    this.initialMediaId,
  });

  final List<MediaItem> mediaChoices;
  final Review? existingReview;
  final String? initialMediaId;

  static Future<bool?> show({
    required BuildContext context,
    required List<MediaItem> mediaChoices,
    Review? existingReview,
    String? initialMediaId,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => TicketComposerDialog(
        mediaChoices: mediaChoices,
        existingReview: existingReview,
        initialMediaId: initialMediaId,
      ),
    );
  }

  @override
  ConsumerState<TicketComposerDialog> createState() =>
      _TicketComposerDialogState();
}

class _TicketComposerDialogState extends ConsumerState<TicketComposerDialog> {
  late String _selectedMediaId;
  late double _rating;
  late TicketStyle _ticketStyle;
  late final TextEditingController _contentController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReview;
    final preferredId = existing?.mediaId ?? widget.initialMediaId;
    _selectedMediaId = preferredId ??
        (widget.mediaChoices.isNotEmpty ? widget.mediaChoices.first.id : '');
    _rating = existing?.rating ?? 5.0;
    _ticketStyle = existing != null
        ? TicketStyle.fromDb(existing.ticketStyle)
        : TicketStyle.light;
    _contentController = TextEditingController(text: existing?.content ?? '');
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  void _insertNote(TimestampNote note) {
    final ts = DurationFormatter.formatHms(note.mediaTimestampSec);
    final snippet = '[$ts] ${note.noteText}';
    final current = _contentController.text.trim();
    final next = current.isEmpty ? snippet : '$current\n$snippet';
    _contentController
      ..text = next
      ..selection = TextSelection.collapsed(offset: next.length);
  }

  Future<void> _openSnapshotPreview(TimestampNote note) async {
    final palette = context.reelPalette;
    final ts = DurationFormatter.formatHms(note.mediaTimestampSec);
    final future = ref
        .read(cloudSyncControllerProvider.notifier)
        .fetchNoteSnapshotOnDemand(note);

    await showDialog<void>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Container(
          key: const Key('note-snapshot-preview-dialog'),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border.all(color: palette.borderStrong, width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.accent,
                offset: const Offset(5, 5),
                blurRadius: 0,
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'STILL FRAME · [$ts]',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: palette.accent,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Text(
                      '✕',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FutureBuilder<File?>(
                future: future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        children: <Widget>[
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '正在从 R2 按需下载并本地 AES-256-GCM 解密截帧…',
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
                  final file = snap.data;
                  if (snap.hasError || file == null || !file.existsSync()) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        snap.hasError
                            ? '截帧拉取或解密失败：${snap.error}'
                            : '未找到本地或云端加密截帧文件',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: palette.textMuted,
                        ),
                      ),
                    );
                  }
                  return Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.borderStrong),
                      color: const Color(0xFF0A0D0E),
                    ),
                    child: Image.file(
                      file,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          '已解密缓存至本地：${file.path}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: palette.bronze,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                note.noteText,
                style: TextStyle(fontSize: 12, color: palette.text),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(MediaReviewContext? ctx) async {
    if (_saving || _selectedMediaId.isEmpty) return;
    setState(() => _saving = true);

    final content = _contentController.text.trim().isEmpty
        ? '幕布落下，银盐光影仍留存在记忆的暗房里。'
        : _contentController.text.trim();
    final summaryText = ctx?.formatWatchedSummary() ??
        widget.existingReview?.watchedSummary;

    final reviewId = widget.existingReview?.reviewId ?? const Uuid().v4();
    await ref.read(reviewDaoProvider).upsertReview(
      ReviewsCompanion.insert(
        reviewId: reviewId,
        mediaId: _selectedMediaId,
        rating: _rating,
        content: content,
        ticketStyle: Value(_ticketStyle.dbValue),
        watchedSummary: Value(summaryText),
        isDeleted: const Value(false),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('review_upsert_$reviewId'),
    );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _deleteExisting() async {
    final existing = widget.existingReview;
    if (existing == null || _saving) return;
    setState(() => _saving = true);
    await ref.read(reviewDaoProvider).softDelete(existing.reviewId);
    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('review_delete_${existing.reviewId}'),
    );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final contextAsync = _selectedMediaId.isEmpty
        ? const AsyncValue<MediaReviewContext>.loading()
        : ref.watch(mediaReviewContextProvider(_selectedMediaId));
    final reviewCtx = contextAsync.value;
    final isEdit = widget.existingReview != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 620),
        child: Container(
          key: const Key('ticket-composer-dialog'),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 顶部栏
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: palette.borderStrong, width: 1.5),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        isEdit ? '编辑剧场票根' : '印制新剧场票根',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const Key('ticket-composer-close'),
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          '✕',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // 1. 作品选择
                      Text(
                        'FILM · 选择归档剧目',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          letterSpacing: 1.1,
                          color: palette.bronze,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: palette.surfaceAlt,
                          border: Border.all(
                            color: palette.borderStrong,
                            width: 1,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            key: const Key('ticket-media-dropdown'),
                            value: widget.mediaChoices.any(
                                    (m) => m.id == _selectedMediaId,
                                  )
                                ? _selectedMediaId
                                : null,
                            isExpanded: true,
                            dropdownColor: palette.surface,
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.text,
                            ),
                            items: widget.mediaChoices
                                .map(
                                  (m) => DropdownMenuItem<String>(
                                    value: m.id,
                                    child: Text(
                                      '${m.title} (${m.category})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(growable: false),
                            onChanged: (next) {
                              if (next != null) {
                                setState(() => _selectedMediaId = next);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 2. 自动带入该作品的观影起止日期与总耗时摘要
                      Container(
                        key: const Key('ticket-auto-summary-box'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: palette.bg,
                          border: Border.all(color: palette.line, width: 1),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              '自动带入观影档案',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                color: palette.bronze,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                reviewCtx?.formatWatchedSummary() ?? '读取观影日志中…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 3. 星级评分 + 骨白/墨黑票面切换
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'RATING · 评分',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 9.5,
                                    color: palette.bronze,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: List<Widget>.generate(5, (i) {
                                    final starVal = i + 1;
                                    final filled = starVal <= _rating.round();
                                    return GestureDetector(
                                      key: Key('ticket-rate-$starVal'),
                                      onTap: () => setState(
                                        () => _rating = starVal.toDouble(),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                          top: 2,
                                          bottom: 2,
                                        ),
                                        child: ReelStar(
                                          size: 18,
                                          color: filled
                                              ? palette.accent
                                              : palette.line,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'TICKET FACE · 票面',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 9.5,
                                    color: palette.bronze,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _FaceChoiceChip(
                                        key: const Key('ticket-face-light'),
                                        label: '骨白纸质',
                                        selected:
                                            _ticketStyle == TicketStyle.light,
                                        onTap: () => setState(
                                          () =>
                                              _ticketStyle = TicketStyle.light,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: _FaceChoiceChip(
                                        key: const Key('ticket-face-dark'),
                                        label: '墨黑典藏',
                                        selected:
                                            _ticketStyle == TicketStyle.dark,
                                        onTap: () => setState(
                                          () => _ticketStyle = TicketStyle.dark,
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
                      const SizedBox(height: 12),

                      // 4. 评语正文
                      Text(
                        'REVIEW · 暗房影评',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 9.5,
                          color: palette.bronze,
                        ),
                      ),
                      const SizedBox(height: 5),
                      TextField(
                        key: const Key('ticket-content-input'),
                        controller: _contentController,
                        minLines: 3,
                        maxLines: 5,
                        style: TextStyle(fontSize: 13, color: palette.text),
                        decoration: InputDecoration(
                          hintText: '写下你的观影评语，或点击下方快门笔记一键引用…',
                          contentPadding: const EdgeInsets.all(10),
                          filled: true,
                          fillColor: palette.surfaceAlt,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.zero,
                            borderSide: BorderSide(color: palette.borderStrong),
                          ),
                        ),
                      ),

                      // 5. 自动带入该作品的快门时间戳笔记，支持一键引用
                      if (reviewCtx != null &&
                          reviewCtx.notes.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          'SHUTTER NOTES · 本片快门笔记（点击引用）',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                            color: palette.bronze,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...reviewCtx.notes.map((note) {
                          final ts = DurationFormatter.formatHms(
                            note.mediaTimestampSec,
                          );
                          final hasShot = ref
                              .read(cloudSyncControllerProvider.notifier)
                              .noteHasAvailableSnapshot(note);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: GestureDetector(
                              key: Key('ticket-insert-note-${note.noteId}'),
                              onTap: () => _insertNote(note),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.bg,
                                  border: Border.all(
                                    color: palette.line,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Text(
                                      ts,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: palette.accent,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        note.noteText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: palette.text,
                                        ),
                                      ),
                                    ),
                                    if (hasShot) ...<Widget>[
                                      const SizedBox(width: 6),
                                      GestureDetector(
                                        key: Key(
                                          'ticket-view-snapshot-${note.noteId}',
                                        ),
                                        onTap: () => _openSnapshotPreview(note),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color: palette.accent,
                                            ),
                                          ),
                                          child: Text(
                                            '截帧',
                                            style: TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: palette.accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(width: 6),
                                    Text(
                                      '+ 引用',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 9.5,
                                        color: palette.bronze,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),

              // 底部操作按钮
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: palette.line, width: 1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    if (isEdit) ...<Widget>[
                      GestureDetector(
                        key: const Key('ticket-delete-button'),
                        onTap: _deleteExisting,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: palette.accent,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            '作废票根',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: GestureDetector(
                        key: const Key('ticket-submit-button'),
                        onTap: () => _submit(reviewCtx),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          color: palette.accent,
                          alignment: Alignment.center,
                          child: Text(
                            isEdit ? '更新并重新盖章' : '盖章印制票根',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaceChoiceChip extends StatelessWidget {
  const _FaceChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.surfaceAlt,
          border: Border.all(
            color: selected ? palette.accent : palette.borderStrong,
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? const Color(0xFFEAE5DA) : palette.text,
          ),
        ),
      ),
    );
  }
}
