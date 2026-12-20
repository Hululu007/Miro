import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../library/providers/library_layout_provider.dart';
import '../../../app/reel_shell.dart';
import '../../../core/constants/reel_emblems.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/reel_theme_type.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/seed/builtin_source_seeder.dart';
import '../../library/services/metadata_preferences.dart';
import '../../library/providers/library_providers.dart';
import '../../home/providers/home_providers.dart';
import '../../sources/services/source_aggregator_service.dart';
import '../../sync/models/cloud_sync_config.dart';
import '../../sync/providers/sync_providers.dart';
import 'widgets/cloud_sync_dialog.dart';
import 'widgets/source_editor_dialog.dart';

/// 暗房设置中控台（严格对齐 docs/prototype.html 5.5 视觉风格，零装饰数字序号）
///
/// 收纳全部 4 大设置板块（iPad 横屏自动双列排布）：
/// - 外观与日夜双态（三套版画色系、真实封面版画滤镜、手动打板开关）
/// - 10 枚片名前置徽标图鉴（实时预览条 + 全局统一 / 按作品自动分配）
/// - 零知识加密云同步（放映密钥 Sync Code + Cloudflare Workers/R2 + 时间戳截图流量控制 + 本地 JSON/CSV 导出）
/// - 开源影视源管理（规则源 / WebDAV / 嗅探）与一键全源测速自动排序
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _previewEmblemId = ReelEmblems.all.first.id;
  bool _revealSyncCode = false;
  bool _pingingSources = false;
  bool _exporting = false;

  void _showToast(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null || !messenger.mounted) return;
    final palette = context.reelPalette;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: palette.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: palette.accent, width: 1.2),
          ),
          duration: const Duration(seconds: 3),
          content: Row(
            children: <Widget>[
              ReelStar(size: 11, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: palette.paper,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _toggleCloudSync(bool next) async {
    final code = await ref
        .read(cloudSyncControllerProvider.notifier)
        .setCloudSyncEnabled(next);
    if (!mounted) return;
    if (next) {
      _showToast('已开启零知识云同步 · 放映密钥已就绪 ($code)');
    } else {
      _showToast('已暂停云端加密同步（本地数据不受影响）');
    }
  }

  Future<void> _copySyncCode(String code) async {
    if (code.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: code.trim()));
    if (mounted) {
      _showToast('已复制放映密钥至剪贴板，请妥善保存用于多端恢复');
    }
  }

  Future<void> _triggerSync() async {
    final res = await ref
        .read(cloudSyncControllerProvider.notifier)
        .syncNow(forcePush: true);
    if (mounted) {
      _showToast(res.message);
    }
  }

  Future<void> _exportJson() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final syncVer = ref.read(cloudSyncControllerProvider).lastSyncedVersion;
      final res = await ref
          .read(dataExportServiceProvider)
          .exportJsonToFile(vpsVersion: syncVer);
      if (mounted) {
        _showToast('已导出 JSON 备份（${res.recordCount} 条）· ${res.filePath}');
      }
    } catch (err) {
      if (mounted) _showToast('JSON 导出失败：$err');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final res = await ref.read(dataExportServiceProvider).exportCsvToFile();
      if (mounted) {
        _showToast('已导出观影日志 CSV（${res.recordCount} 条）· ${res.filePath}');
      }
    } catch (err) {
      if (mounted) _showToast('CSV 导出失败：$err');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _pingAllSources(List<VideoSource> sources) async {
    if (_pingingSources || sources.isEmpty) return;
    setState(() => _pingingSources = true);
    try {
      final results = await ref
          .read(sourceAggregatorProvider)
          .pingAllSources(sources);
      final reachable = results.where((r) => r.reachable).length;
      if (mounted) {
        _showToast('全源测速完成 · $reachable/${results.length} 可达，已按延迟自动排序');
      }
    } finally {
      if (mounted) setState(() => _pingingSources = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final appearance = ref.watch(appearanceControllerProvider);
    final controller = ref.read(appearanceControllerProvider.notifier);
    final syncState = ref.watch(cloudSyncControllerProvider);
    final sources =
        ref.watch(videoSourcesStreamProvider).value ?? const <VideoSource>[];
    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;

    final activePreviewId = appearance.globalEmblemId ?? _previewEmblemId;
    final previewEmblem = ReelEmblems.byId(activePreviewId);

    final appearanceCard = _buildAppearanceCard(
      context,
      palette,
      appearance,
      controller,
    );
    final emblemsCard = _buildEmblemsCard(
      palette,
      appearance,
      controller,
      previewEmblem,
    );
    final cloudSyncCard = _buildCloudSyncAndExportCard(palette, syncState);
    final metadataCard = _buildMetadataCard(palette);
    final sourcesCard = _buildSourcesCard(palette, sources);

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const Key('settings-scroll-view'),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: <Widget>[
          // 页头
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'CONTROL ROOM · 放映室中控台',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        letterSpacing: 1.4,
                        color: palette.bronze,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '暗房设置',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ReelIndexBox(
                text: 'SYNC v.${syncState.lastSyncedVersion}',
                accent: syncState.isConfigured,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: palette.line),
          const SizedBox(height: 16),

          if (isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    children: <Widget>[
                      appearanceCard,
                      const SizedBox(height: 14),
                      cloudSyncCard,
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      emblemsCard,
                      const SizedBox(height: 14),
                      metadataCard,
                      const SizedBox(height: 14),
                      sourcesCard,
                    ],
                  ),
                ),
              ],
            )
          else ...<Widget>[
            appearanceCard,
            const SizedBox(height: 14),
            emblemsCard,
            const SizedBox(height: 14),
            cloudSyncCard,
            const SizedBox(height: 14),
            metadataCard,
            const SizedBox(height: 14),
            sourcesCard,
          ],
        ],
      ),
    );
  }

  Widget _buildMetadataCard(ReelPalette palette) {
    final order = ref.watch(metadataSourceOrderProvider);
    final controller = ref.read(metadataSourceOrderProvider.notifier);
    return _SettingsBlock(
      title: 'METADATA · 影视资料识别优先级',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '点开封面先看详情页；按下面的顺序找豆瓣 / B站 / Bangumi / TMDB，前一个没结果才接着搜下一个。短评也从对应站点取。',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.6,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          ...order.asMap().entries.map((entry) {
            final site = entry.value;
            return Container(
              key: Key('metadata-priority-row-${site.name}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                border: Border.all(color: palette.line),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    site == order.first ? '首选' : '递补',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: site == order.first
                          ? palette.accent
                          : palette.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      site.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: Key('metadata-priority-up-${site.name}'),
                    onTap: entry.key == 0
                        ? null
                        : () => controller.moveUp(entry.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '↑',
                        style: TextStyle(
                          fontSize: 14,
                          color: entry.key == 0 ? palette.line : palette.accent,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: Key('metadata-priority-down-${site.name}'),
                    onTap: entry.key == order.length - 1
                        ? null
                        : () => controller.moveDown(entry.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '↓',
                        style: TextStyle(
                          fontSize: 14,
                          color: entry.key == order.length - 1
                              ? palette.line
                              : palette.accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
          GestureDetector(
            key: const Key('settings-seed-builtin-sources-btn'),
            onTap: () async {
              final added = await BuiltInSourceSeeder.forceSeed(
                ref.read(appDatabaseProvider),
              );
              _showToast(added == 0 ? '内置源都已在列表里了' : '已补回 $added 个内置影视源');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: palette.bronze),
              ),
              child: Text(
                '补回内置影视源（GitHub 仍在更新的 Kazumi 规则 + MacCMS 接口）',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: palette.bronze,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearanceCard(
    BuildContext context,
    ReelPalette palette,
    ReelAppearanceState appearance,
    AppearanceController controller,
  ) {
    return _SettingsBlock(
      title: 'APPEARANCE · 日夜模式与版画色系',
      trailing: Text(
        appearance.isDarkMode ? 'NIGHT' : 'DAY',
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          color: palette.textMuted,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _PrintChoiceBtn(
                  label: '☾ 夜间暗房',
                  selected: appearance.isDarkMode,
                  onTap: () => controller.setThemeMode(ThemeMode.dark),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PrintChoiceBtn(
                  label: '☀ 日间骨白',
                  selected: !appearance.isDarkMode,
                  onTap: () => controller.setThemeMode(ThemeMode.light),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...ReelThemeType.values.map((type) {
            final selected = appearance.themeType == type;
            final preview = ReelPalette.resolve(type, palette.brightness);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => controller.setThemeType(type),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: selected ? palette.surfaceAlt : palette.bg,
                    border: Border.all(
                      color: selected ? palette.accent : palette.borderStrong,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      _Swatch(color: preview.bg),
                      const SizedBox(width: 3),
                      _Swatch(color: preview.surface),
                      const SizedBox(width: 3),
                      _Swatch(color: preview.accent),
                      const SizedBox(width: 3),
                      _Swatch(color: preview.secondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              type.displayName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              type.subtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const ReelIndexBox(text: 'ACTIVE', accent: true),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          _SwitchTile(
            title: '真实封面版画滤镜',
            subtitle: '通过 5×4 颜色矩阵将真实海报统一渲染为高反差版画质感',
            value: appearance.posterPrintFilter,
            onChanged: controller.setPosterPrintFilter,
          ),
          Divider(color: palette.line, height: 18),
          _SwitchTile(
            title: '场记板手动打板模式',
            subtitle: '开启后停留场记板，需手动点击/下滑打板条才合板入画',
            value: appearance.manualClapper,
            onChanged: controller.setManualClapper,
          ),
          Divider(color: palette.line, height: 18),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('馆藏排列方式', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text('每行放几部作品', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Row(
                children: <int>[1, 2, 3]
                    .map((n) {
                      final active = ref.watch(libraryLayoutProvider) == n;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          key: Key('library-layout-$n'),
                          onTap: () => ref
                              .read(libraryLayoutProvider.notifier)
                              .setColumns(n),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? palette.accent
                                  : Colors.transparent,
                              border: Border.all(
                                color: active
                                    ? palette.accent
                                    : palette.borderStrong,
                              ),
                            ),
                            child: Text(
                              '$n 部/行',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: active
                                    ? const Color(0xFFEAE5DA)
                                    : palette.text,
                              ),
                            ),
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmblemsCard(
    ReelPalette palette,
    ReelAppearanceState appearance,
    AppearanceController controller,
    ReelEmblemSpec previewEmblem,
  ) {
    return _SettingsBlock(
      title: 'TITLE EMBLEMS · 10 枚片名徽标图鉴',
      trailing: Text(
        appearance.globalEmblemId == null ? '按作品分配' : '全局统一',
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          color: palette.accent,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              border: Border.all(color: palette.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    SvgPicture.string(
                      previewEmblem.buildSvg(palette.accent),
                      width: 18,
                      height: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '葬送的芙莉莲',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ],
                ),
                Text(
                  '[${previewEmblem.name}]',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: palette.bronze,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ReelEmblems.all
                .map((emblem) {
                  final selected = previewEmblem.id == emblem.id;
                  return GestureDetector(
                    onTap: () => setState(() => _previewEmblemId = emblem.id),
                    child: Container(
                      width: 92,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? palette.surfaceAlt : palette.bg,
                        border: Border.all(
                          color: selected
                              ? palette.accent
                              : palette.borderStrong,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SvgPicture.string(
                            emblem.buildSvg(
                              selected ? palette.accent : palette.text,
                            ),
                            width: 18,
                            height: 18,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            emblem.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 10.5,
                              color: selected ? palette.accent : palette.text,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    controller.setGlobalEmblem(previewEmblem.id);
                    _showToast('已将「${previewEmblem.name}」设为全局默认前缀');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    color: palette.accent,
                    alignment: Alignment.center,
                    child: const Text(
                      '设为全局统一前缀',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEAE5DA),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    controller.setGlobalEmblem(null);
                    _showToast('已恢复按作品自动分配不同徽标');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '按作品自动分配',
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
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCloudSyncAndExportCard(
    ReelPalette palette,
    CloudSyncState syncState,
  ) {
    final codeDisplay = syncState.syncCode.trim().isEmpty
        ? '开启后自动生成高强度随机密钥'
        : (_revealSyncCode ? syncState.syncCode : syncState.maskedSyncCode);

    return _SettingsBlock(
      key: const Key('settings-cloud-sync-card'),
      title: 'CLOUD SYNC · 零知识加密云同步 (R2)',
      trailing: GestureDetector(
        key: const Key('settings-cloud-config-btn'),
        onTap: () async {
          final saved = await CloudSyncDialog.show(context);
          if (saved == true && mounted) {
            _showToast('放映密钥与云同步端点已保存');
          }
        },
        child: Text(
          '更换密钥 / 配置 ✎',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: palette.accent,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 一键开启放映密钥云同步
          _SwitchTile(
            key: const Key('settings-cloud-enable-toggle'),
            title: '开启放映密钥加密同步',
            subtitle: '免登录 · AES-256-GCM 本地加密后同步至 Cloudflare R2',
            value: syncState.enabled,
            onChanged: _toggleCloudSync,
          ),
          const SizedBox(height: 10),

          // 放映密钥与 SHA-256 目录前缀展示
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              border: Border.all(color: palette.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'SYNC CODE · 放映密钥',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 9,
                        color: palette.textMuted,
                      ),
                    ),
                    if (syncState.syncCode.isNotEmpty)
                      Row(
                        children: <Widget>[
                          GestureDetector(
                            key: const Key('settings-reveal-code-btn'),
                            onTap: () => setState(
                              () => _revealSyncCode = !_revealSyncCode,
                            ),
                            child: Text(
                              _revealSyncCode ? '隐藏' : '明文',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                color: palette.bronze,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            key: const Key('settings-copy-code-btn'),
                            onTap: () => _copySyncCode(syncState.syncCode),
                            child: Text(
                              '复制',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  codeDisplay,
                  key: const Key('settings-sync-code-display'),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              border: Border.all(color: palette.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'USER HASH (SHA-256 前32位)',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9.5,
                    color: palette.textMuted,
                  ),
                ),
                Text(
                  syncState.shortUserHash,
                  key: const Key('settings-user-hash-display'),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: palette.bronze,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 时间戳笔记截图同步策略（仅 Wi-Fi / 始终 / 关闭）
          Text(
            'SNAPSHOT SYNC · 同步时间戳截图（1080px WebP q75 加密按需下载）',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              color: palette.bronze,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: SnapshotSyncPolicy.values
                .map((policy) {
                  final active = syncState.snapshotPolicy == policy;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: policy == SnapshotSyncPolicy.off ? 0 : 6,
                      ),
                      child: GestureDetector(
                        key: Key('snapshot-policy-${policy.storageValue}'),
                        onTap: () => ref
                            .read(cloudSyncControllerProvider.notifier)
                            .setSnapshotPolicy(policy),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? palette.accent : palette.bg,
                            border: Border.all(
                              color: active
                                  ? palette.accent
                                  : palette.borderStrong,
                            ),
                          ),
                          child: Text(
                            policy.label,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: active
                                  ? const Color(0xFFEAE5DA)
                                  : palette.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                })
                .toList(growable: false),
          ),

          if (syncState.pendingChanges > 0 ||
              syncState.pendingSnapshots > 0 ||
              syncState.lastError != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              syncState.lastError != null
                  ? '最近同步提示：${syncState.lastError}'
                  : '待推送文本 ${syncState.pendingChanges} 项 · 截图异步队列 ${syncState.pendingSnapshots} 张',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                color: palette.accent,
              ),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            key: const Key('settings-cloud-sync-btn'),
            onTap: syncState.isSyncing ? null : _triggerSync,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              color: palette.accent,
              alignment: Alignment.center,
              child: Text(
                syncState.isSyncing ? '⟳ 加密同步中...' : '校验并加密同步',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFEAE5DA),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  key: const Key('settings-export-json-btn'),
                  onTap: _exporting ? null : _exportJson,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '导出 JSON',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  key: const Key('settings-export-csv-btn'),
                  onTap: _exporting ? null : _exportCsv,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: palette.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '导出 CSV',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSourcesCard(ReelPalette palette, List<VideoSource> sources) {
    final enabledCount = sources.where((s) => s.enabled).length;

    return _SettingsBlock(
      key: const Key('settings-sources-card'),
      title: 'OPEN SOURCES · 开源影视源 ($enabledCount/${sources.length} 启用)',
      trailing: GestureDetector(
        key: const Key('settings-add-source-btn'),
        onTap: () async {
          final changed = await SourceEditorDialog.show(context);
          if (changed == true && mounted) {
            _showToast('影视源列表已更新');
          }
        },
        child: Text(
          '+ 添加源',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: palette.accent,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: GestureDetector(
              key: const Key('settings-open-bilibili'),
              onTap: () {
                ref.read(libraryModeProvider.notifier).select('bilibili');
                ref.read(activeTabProvider.notifier).select(ReelTab.home);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  border: Border.all(color: palette.accent),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '内置 B 站：登录自己账号看片 / 弹幕，右上角一键收进影库',
                        style: TextStyle(fontSize: 11.5, color: palette.text),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16, color: palette.accent),
                  ],
                ),
              ),
            ),
          ),
          if (sources.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '暂无开源影视源，点击右上角「+ 添加源」配置规则解析、WebDAV 或网页嗅探源。',
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
            )
          else
            ...sources.map((src) {
              final type = VideoSourceType.fromDb(src.type);
              final pingMs = SourceAggregatorService.readCachedPingMs(
                src.rulePayload,
              );
              final reachable = SourceAggregatorService.readCachedReachable(
                src.rulePayload,
              );
              final pingText = pingMs == null
                  ? '待测速'
                  : (reachable == false ? '超时 ${pingMs}ms' : '${pingMs}ms');
              final pingColor =
                  (pingMs != null && pingMs < 60 && reachable != false)
                  ? palette.bronze
                  : palette.accent;

              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: GestureDetector(
                  onTap: () => SourceEditorDialog.show(context, existing: src),
                  child: Container(
                    key: Key('settings-source-row-${src.sourceId}'),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                src.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 9.5,
                                    color: palette.textMuted,
                                  ),
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text:
                                          '[${type.dbValue.toUpperCase()}] · 延迟 ',
                                    ),
                                    TextSpan(
                                      text: pingText,
                                      style: TextStyle(
                                        color: pingColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          key: Key('settings-source-toggle-${src.sourceId}'),
                          onTap: () async {
                            await ref
                                .read(sourceDaoProvider)
                                .setEnabled(src.sourceId, !src.enabled);
                            unawaited(
                              ref
                                  .read(cloudSyncControllerProvider.notifier)
                                  .markDirtyAndSilentPush(
                                    'source_toggle_${src.sourceId}',
                                  ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: src.enabled ? palette.accent : palette.bg,
                              border: Border.all(
                                color: src.enabled
                                    ? palette.accent
                                    : palette.borderStrong,
                              ),
                            ),
                            child: Text(
                              src.enabled ? 'ON' : 'OFF',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: src.enabled
                                    ? const Color(0xFFEAE5DA)
                                    : palette.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 4),
          GestureDetector(
            key: const Key('settings-ping-sources-btn'),
            onTap: _pingingSources ? null : () => _pingAllSources(sources),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                border: Border.all(color: palette.borderStrong, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Text(
                _pingingSources ? '⟳ 正在并发测速...' : '一键全源测速',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsBlock extends StatelessWidget {
  const _SettingsBlock({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.borderStrong, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: palette.bronze,
                  ),
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PrintChoiceBtn extends StatelessWidget {
  const _PrintChoiceBtn({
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
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.accent : palette.surfaceAlt,
          border: Border.all(
            color: selected ? palette.accent : palette.borderStrong,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: selected ? palette.paper : palette.text,
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Container(
      width: 13,
      height: 22,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: palette.borderStrong, width: 0.8),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: value ? palette.accent : palette.bg,
              border: Border.all(
                color: value ? palette.accent : palette.borderStrong,
                width: 1.2,
              ),
            ),
            child: Text(
              value ? 'ON' : 'OFF',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: value ? palette.paper : palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
