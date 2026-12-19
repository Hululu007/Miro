import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/db/db_provider.dart';
import '../../../../data/db/models/db_enums.dart';
import '../../../sources/services/rule_source_parser.dart';
import '../../../sync/providers/sync_providers.dart';

/// 添加/编辑开源影视源弹窗
///
/// 原生支持：
/// - Kazumi 单条规则 JSON（XPath 模式 & 最新 API 模式）
/// - Kazumi 规则数组 `[...]` 批量导入
/// - Kazumi Base64 分享串自动解码
/// - TVBox `{ "sites": [...] }`（自动清理 `//` 注释并提取 HTTP 接口）
/// - 直接输入 GitHub / Raw `.json` 链接一键拉取导入
/// - WebDAV 与网页嗅探源
class SourceEditorDialog extends ConsumerStatefulWidget {
  const SourceEditorDialog({super.key, this.existing});

  final VideoSource? existing;

  static Future<bool?> show(BuildContext context, {VideoSource? existing}) {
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
  late final TextEditingController _urlImportCtrl;
  late final TextEditingController _payloadCtrl;
  bool _fetchingUrl = false;
  String? _validationError;
  String? _infoHint;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e != null
        ? VideoSourceType.fromDb(e.type)
        : VideoSourceType.ruleJson;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlImportCtrl = TextEditingController();
    _payloadCtrl = TextEditingController(
      text: e?.rulePayload ?? _templateFor(_type),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlImportCtrl.dispose();
    _payloadCtrl.dispose();
    super.dispose();
  }

  static String _templateFor(VideoSourceType type) {
    switch (type) {
      case VideoSourceType.ruleJson:
        return '{"name":"示例规则","baseURL":"https://example.com","searchURL":"https://example.com/search?wd=@keyword","searchList":"//ul/li","searchName":"//a","searchResult":"//a"}';
      case VideoSourceType.webdav:
        return '{"url":"https://dav.example.com/videos/","username":"","password":""}';
      case VideoSourceType.webviewSniff:
        return '{"searchUrl":"https://video.example.com/search?q=@keyword"}';
    }
  }

  Future<void> _fetchFromUrl() async {
    final rawUrl = _urlImportCtrl.text.trim();
    if (rawUrl.isEmpty || _fetchingUrl) return;
    if (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://')) {
      setState(() => _validationError = '请输入以 http:// 或 https:// 开头的 JSON 链接');
      return;
    }

    setState(() {
      _fetchingUrl = true;
      _validationError = null;
      _infoHint = null;
    });

    try {
      final normalized = RuleSourceParser.normalizeRawJsonUrl(rawUrl);
      final resp = await ref
          .read(reellogDioProvider)
          .get<String>(
            normalized,
            options: Options(responseType: ResponseType.plain),
          );
      final body = resp.data?.trim() ?? '';
      if (body.isEmpty) {
        setState(() => _validationError = '远端链接返回内容为空');
        return;
      }

      final drafts = RuleSourceParser.parseImportPayload(
        body,
        defaultType: _type,
      );
      if (!mounted) return;
      setState(() {
        _payloadCtrl.text = body;
        if (_nameCtrl.text.trim().isEmpty && drafts.length == 1) {
          _nameCtrl.text = drafts.first.name;
        }
        _infoHint = drafts.length > 1
            ? '已拉取 ${drafts.length} 条规则，点击「保存影视源」即可批量导入'
            : '已识别规则「${drafts.first.name}」，点击保存即可启用';
      });
    } catch (err) {
      if (mounted) {
        setState(() => _validationError = '拉取规则失败：$err');
      }
    } finally {
      if (mounted) setState(() => _fetchingUrl = false);
    }
  }

  Future<void> _save() async {
    final rawPayload = _payloadCtrl.text.trim();
    final manualName = _nameCtrl.text.trim();

    // 若用户直接把 .json 链接贴进了 Payload 框，自动提示并帮忙拉取
    if (rawPayload.startsWith('http://') || rawPayload.startsWith('https://')) {
      _urlImportCtrl.text = rawPayload;
      await _fetchFromUrl();
      return;
    }

    final List<ImportedSourceDraft> drafts;
    try {
      drafts = RuleSourceParser.parseImportPayload(
        rawPayload,
        defaultType: _type,
        fallbackName: manualName.isNotEmpty ? manualName : null,
      );
    } on FormatException catch (e) {
      setState(() => _validationError = e.message);
      return;
    }

    final dao = ref.read(sourceDaoProvider);
    final now = DateTime.now().toUtc();

    if (widget.existing != null) {
      final first = drafts.first;
      await dao.upsertSource(
        VideoSourcesCompanion(
          sourceId: Value(widget.existing!.sourceId),
          name: Value(manualName.isNotEmpty ? manualName : first.name),
          type: Value(_type.dbValue),
          rulePayload: Value(first.rulePayload),
          priority: Value(widget.existing!.priority),
          enabled: Value(widget.existing!.enabled),
          updatedAt: Value(now),
        ),
      );
    } else {
      for (var i = 0; i < drafts.length; i++) {
        final d = drafts[i];
        final id = 'src_${const Uuid().v4().substring(0, 8)}';
        await dao.upsertSource(
          VideoSourcesCompanion(
            sourceId: Value(id),
            name: Value(
              drafts.length == 1 && manualName.isNotEmpty ? manualName : d.name,
            ),
            type: Value(d.type.dbValue),
            rulePayload: Value(d.rulePayload),
            priority: Value(10 + i),
            enabled: const Value(true),
            updatedAt: Value(now),
          ),
        );
      }
    }

    unawaited(
      ref
          .read(cloudSyncControllerProvider.notifier)
          .markDirtyAndSilentPush('source_import_${drafts.length}'),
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
        constraints: const BoxConstraints(maxWidth: 430),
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
                        isEdit ? '编辑开源影视源' : '导入 / 新增开源影视源',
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
                  children: VideoSourceType.values
                      .map((t) {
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
                      })
                      .toList(growable: false),
                ),

                // 可选：从 GitHub / Raw URL 直接拉取 Kazumi 或 TVBox JSON
                if (!isEdit) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    'URL IMPORT · 从链接拉取规则 JSON（支持 GitHub 链接）',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 9.5,
                      color: palette.bronze,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('source-url-import-input'),
                          controller: _urlImportCtrl,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: palette.text,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'https://raw.githubusercontent.com/.../rule.json',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 8,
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
                      const SizedBox(width: 6),
                      GestureDetector(
                        key: const Key('source-url-import-btn'),
                        onTap: _fetchingUrl ? null : _fetchFromUrl,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.accent),
                          ),
                          child: Text(
                            _fetchingUrl ? '拉取中' : '拉取',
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
                ],

                const SizedBox(height: 10),
                Text(
                  'SOURCE NAME · 名称（留空自动读取 JSON 内 name）',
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
                    hintText: '留空自动从 Kazumi / TVBox JSON 识别',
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
                  'RULE PAYLOAD（支持 Kazumi 单条/数组/Base64、TVBox、WebDAV）',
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
                  maxLines: 6,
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
                if (_infoHint != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _infoHint!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: palette.bronze,
                    ),
                  ),
                ],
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
