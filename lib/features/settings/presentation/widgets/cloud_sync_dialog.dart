import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../sync/models/cloud_sync_config.dart';
import '../../../sync/providers/sync_providers.dart';
import '../../../sync/services/sync_crypto_service.dart';

/// 放映密钥（Sync Code）、Cloudflare Workers 地址与 TMDB/Bangumi 元数据接口配置弹窗
class CloudSyncDialog extends ConsumerStatefulWidget {
  const CloudSyncDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => const CloudSyncDialog(),
    );
  }

  @override
  ConsumerState<CloudSyncDialog> createState() => _CloudSyncDialogState();
}

class _CloudSyncDialogState extends ConsumerState<CloudSyncDialog> {
  late final TextEditingController _syncCodeCtrl;
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _tmdbCtrl;
  late final TextEditingController _bgmCtrl;
  bool _obscureCode = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final current = ref.read(cloudSyncControllerProvider);
    _syncCodeCtrl = TextEditingController(
      text: current.syncCode.isNotEmpty
          ? current.syncCode
          : SyncCryptoService.generateSyncCode(),
    );
    _endpointCtrl = TextEditingController(
      text: current.workerEndpoint.isNotEmpty
          ? current.workerEndpoint
          : CloudSyncState.defaultWorkerEndpoint,
    );
    _tmdbCtrl = TextEditingController(text: current.tmdbApiKey);
    _bgmCtrl = TextEditingController(text: current.bangumiToken);
  }

  @override
  void dispose() {
    _syncCodeCtrl.dispose();
    _endpointCtrl.dispose();
    _tmdbCtrl.dispose();
    _bgmCtrl.dispose();
    super.dispose();
  }

  void _generateFreshCode() {
    setState(() {
      _syncCodeCtrl.text = SyncCryptoService.generateSyncCode();
      _errorText = null;
    });
  }

  Future<void> _copyCode() async {
    final code = _syncCodeCtrl.text.trim();
    if (code.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    setState(() => _errorText = null);
  }

  Future<void> _save() async {
    final code = _syncCodeCtrl.text.trim();
    if (code.length < 6) {
      setState(() => _errorText = '放映密钥至少需要 6 位字符（建议使用自动生成密钥或长密码）');
      return;
    }
    final notifier = ref.read(cloudSyncControllerProvider.notifier);
    await notifier.configureCloudSync(
      syncCode: code,
      workerEndpoint: _endpointCtrl.text.trim(),
      enableNow: true,
    );
    await notifier.saveMetadataKeys(
      tmdbApiKey: _tmdbCtrl.text,
      bangumiToken: _bgmCtrl.text,
    );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          key: const Key('cloud-sync-dialog'),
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
                        '放映密钥与零知识云同步配置',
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
                _fieldLabel('SYNC CODE · 放映密钥（支持自动生成或自定义长密码）', palette),
                TextField(
                  key: const Key('cloud-sync-code-input'),
                  controller: _syncCodeCtrl,
                  obscureText: _obscureCode,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(
                    palette,
                    hint: '例如：REEL-8F9A-3C2B-7E1D',
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    GestureDetector(
                      key: const Key('cloud-generate-code-btn'),
                      onTap: _generateFreshCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.accent),
                        ),
                        child: Text(
                          '⟳ 随机生成新密钥',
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
                    GestureDetector(
                      onTap: _copyCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.borderStrong),
                        ),
                        child: Text(
                          '复制',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() => _obscureCode = !_obscureCode),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.line),
                        ),
                        child: Text(
                          _obscureCode ? '明文' : '遮蔽',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '零知识保护：明文密钥永不上传，仅本地计算 SHA-256 前 32 位目录前缀并派生 AES-256-GCM 密钥，在新设备输入同一密钥即可解密合并全部档案。',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.45,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                _fieldLabel('CLOUDFLARE WORKER ENDPOINT（R2 同步端点）', palette),
                TextField(
                  key: const Key('cloud-worker-endpoint-input'),
                  controller: _endpointCtrl,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(
                    palette,
                    hint: CloudSyncState.defaultWorkerEndpoint,
                  ),
                ),
                const SizedBox(height: 14),
                Container(height: 1, color: palette.line),
                const SizedBox(height: 12),
                _fieldLabel('TMDB API KEY / READ TOKEN（可选，用于电影/美剧检索）', palette),
                TextField(
                  key: const Key('tmdb-key-input'),
                  controller: _tmdbCtrl,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(
                    palette,
                    hint: 'TMDB v3 Key 或 Bearer Token',
                  ),
                ),
                const SizedBox(height: 10),
                _fieldLabel('BANGUMI ACCESS TOKEN（可选）', palette),
                TextField(
                  key: const Key('bgm-token-input'),
                  controller: _bgmCtrl,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(palette, hint: '留空也可检索 Bangumi 公开番剧'),
                ),
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      color: palette.accent,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: palette.borderStrong),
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        key: const Key('cloud-sync-save-btn'),
                        onTap: _save,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          color: palette.accent,
                          alignment: Alignment.center,
                          child: const Text(
                            '保存并启用',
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

  Widget _fieldLabel(String text, ReelPalette palette) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          color: palette.bronze,
        ),
      ),
    );
  }

  InputDecoration _fieldDeco(ReelPalette palette, {required String hint}) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      filled: true,
      fillColor: palette.surfaceAlt,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: palette.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: palette.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: palette.accent, width: 1.5),
      ),
    );
  }
}
