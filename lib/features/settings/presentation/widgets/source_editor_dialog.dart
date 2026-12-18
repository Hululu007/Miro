import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/db/db_provider.dart';
import '../../../../data/db/models/db_enums.dart';
import '../../../sync/providers/sync_providers.dart';

/// 添加/编辑开源影视源弹窗（支持 Rule JSON/XPath、WebDAV、网页嗅探三种双轨类型）
class SourceEditorDialog extends ConsumerStatefulWidget {
  const SourceEditorDialog({
    super.key,
    this.existing,
  });

  final VideoSource? existing;

  static Future<bool?> show(
    BuildContext context, {
    VideoSource? existing,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => SourceEditorDialog(existing: existing),
    );
  }

  @override
  ConsumerState<SourceEditorDialog> createState() => _SourceEditorDialogState();
}

class _SourceEditorDialogState extends ConsumerState<SourceEditorDialog> {
  late VideoSourceType _type;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _payloadCtrl;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e != null
        ? VideoSourceType.fromDb(e.type)
        : VideoSourceType.ruleJson;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _payloadCtrl = TextEditingController(
      text: e?.rulePayload ?? _templateFor(_type),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _payloadCtrl.dispose();
    super.dispose();
  }

  static String _templateFor(VideoSourceType type) {
    switch (type) {
      case VideoSourceType.ruleJson:
        return '{"searchUrl":"https://api.example.com/search?wd={keyword}","listPath":"list","titleField":"vod_name","urlField":"vod_play_url"}';
      case VideoSourceType.webdav:
        return '{"url":"https://dav.example.com/videos/","username":"","password":""}';
      case VideoSourceType.webviewSniff:
        return '{"searchUrl":"https://video.example.com/search?q={keyword}"}';
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final payload = _payloadCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _validationError = '请输入影视源名称');
      return;
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) {
        setState(() => _validationError = '规则 Payload 必须为有效 JSON 对象');
        return;
      }
    } catch (_) {
      setState(() => _validationError = '规则 Payload JSON 语法错误');
      return;
    }

    final id = widget.existing?.sourceId ?? 'src_${const Uuid().v4().substring(0, 8)}';
    await ref.read(sourceDaoProvider).upsertSource(
      VideoSourcesCompanion(
        sourceId: Value(id),
        name: Value(name),
        type: Value(_type.dbValue),
        rulePayload: Value(payload),
        priority: Value(widget.existing?.priority ?? 10),
        enabled: Value(widget.existing?.enabled ?? true),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('source_upsert_$id'),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    await ref.read(sourceDaoProvider).deleteById(existing.sourceId);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final isEdit = widget.existing != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          key: const Key('source-editor-dialog'),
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ReelStar(size: 11, color: palette.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isEdit ? '编辑开源影视源' : '新增开源影视源',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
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
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: VideoSourceType.values.map((t) {
                    final active = _type == t;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _type = t;
                          if (!isEdit) {
                            _payloadCtrl.text = _templateFor(t);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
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
                          t.label,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? const Color(0xFFEAE5DA)
                                : palette.text,
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 10),
                Text(
                  'SOURCE NAME · 影视源名称',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    color: palette.bronze,
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  key: const Key('source-name-input'),
                  controller: _nameCtrl,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 13,
                    color: palette.text,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '例如：自建 NAS WebDAV / Kazumi 规则',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    filled: true,
                    fillColor: palette.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: palette.borderStrong),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'RULE PAYLOAD (JSON · 支持 JSONPath / XPath / WebDAV / 嗅探)',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    color: palette.bronze,
                  ),
                ),
                const SizedBox(height: 4),
                TextField(
                  key: const Key('source-payload-input'),
                  controller: _payloadCtrl,
                  maxLines: 5,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: palette.text,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.all(10),
                    filled: true,
                    fillColor: palette.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: palette.borderStrong),
                    ),
                  ),
                ),
                if (_validationError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _validationError!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: palette.accent,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    if (isEdit) ...<Widget>[
                      GestureDetector(
                        onTap: _delete,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.accent),
                          ),
                          child: Text(
                            '删除',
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
                        key: const Key('source-editor-save'),
                        onTap: _save,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          color: palette.accent,
                          alignment: Alignment.center,
                          child: const Text(
                            '保存影视源',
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
        ),
      ),
    );
  }
}
