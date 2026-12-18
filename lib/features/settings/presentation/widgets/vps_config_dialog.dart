import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/reel_star.dart';
import '../../../sync/providers/sync_providers.dart';

/// 个人 VPS 同步地址、X-ReelLog-Token 与 TMDB/Bangumi 元数据密钥配置弹窗
class VpsConfigDialog extends ConsumerStatefulWidget {
  const VpsConfigDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => const VpsConfigDialog(),
    );
  }

  @override
  ConsumerState<VpsConfigDialog> createState() => _VpsConfigDialogState();
}

class _VpsConfigDialogState extends ConsumerState<VpsConfigDialog> {
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _tokenCtrl;
  late final TextEditingController _tmdbCtrl;
  late final TextEditingController _bgmCtrl;

  @override
  void initState() {
    super.initState();
    final current = ref.read(vpsSyncControllerProvider);
    _endpointCtrl = TextEditingController(text: current.endpoint);
    _tokenCtrl = TextEditingController(text: current.token);
    _tmdbCtrl = TextEditingController(text: current.tmdbApiKey);
    _bgmCtrl = TextEditingController(text: current.bangumiToken);
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _tokenCtrl.dispose();
    _tmdbCtrl.dispose();
    _bgmCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final notifier = ref.read(vpsSyncControllerProvider.notifier);
    await notifier.saveVpsCredentials(
      endpoint: _endpointCtrl.text,
      token: _tokenCtrl.text,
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
        constraints: const BoxConstraints(maxWidth: 410),
        child: Container(
          key: const Key('vps-config-dialog'),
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
                        'VPS 同步与元数据接口配置',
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
                _fieldLabel('VPS ENDPOINT（个人服务器 HTTPS 地址）', palette),
                TextField(
                  key: const Key('vps-endpoint-input'),
                  controller: _endpointCtrl,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(
                    palette,
                    hint: 'https://sync.reellog.example.com',
                  ),
                ),
                const SizedBox(height: 10),
                _fieldLabel('X-ReelLog-Token（免登录个人密钥）', palette),
                TextField(
                  key: const Key('vps-token-input'),
                  controller: _tokenCtrl,
                  obscureText: true,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.text,
                  ),
                  decoration: _fieldDeco(palette, hint: '输入与服务端一致的个人密钥'),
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
                  decoration: _fieldDeco(palette, hint: 'TMDB v3 Key 或 Bearer Token'),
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
                        key: const Key('vps-config-save-btn'),
                        onTap: _save,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          color: palette.accent,
                          alignment: Alignment.center,
                          child: const Text(
                            '保存配置',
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
