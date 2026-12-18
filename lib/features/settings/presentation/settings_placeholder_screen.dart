import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/reel_emblems.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/reel_theme_type.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/reel_star.dart';

/// 设置页（阶段 2 已实装日夜切换、三套版画色系、海报滤镜、10 枚徽标图鉴与手动打板开关；
/// 阶段 5 将继续补全开源影视源管理、VPS 同步与 JSON/CSV 导出）
class SettingsPlaceholderScreen extends ConsumerWidget {
  const SettingsPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.reelPalette;
    final appearance = ref.watch(appearanceControllerProvider);
    final controller = ref.read(appearanceControllerProvider.notifier);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'PROJECTION ROOM · 系统偏好',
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
                text: appearance.isDarkMode ? 'NIGHT ROOM' : 'DAY PRINT',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: palette.line),
          const SizedBox(height: 16),

          // 日夜模式
          _SettingsBlock(
            title: 'DISPLAY MODE · 日夜双态',
            child: Row(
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
          ),
          const SizedBox(height: 14),

          // 三套版画色系
          _SettingsBlock(
            title: 'PRINT PALETTE · 三套版画色系',
            child: Column(
              children: ReelThemeType.values.map((type) {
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
                          color: selected
                              ? palette.accent
                              : palette.borderStrong,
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
              }).toList(growable: false),
            ),
          ),
          const SizedBox(height: 14),

          // 海报滤镜与手动打板开关
          _SettingsBlock(
            title: 'PROJECTION · 视觉与场记板',
            child: Column(
              children: <Widget>[
                _SwitchTile(
                  title: '真实海报版画双色滤镜',
                  subtitle: '通过 5×4 颜色矩阵将真实影视海报微调为低饱和高反差版画质感',
                  value: appearance.posterPrintFilter,
                  onChanged: controller.setPosterPrintFilter,
                ),
                Divider(color: palette.line, height: 18),
                _SwitchTile(
                  title: '手动打板模式',
                  subtitle: '进入播放前停留场记板，需手动点击/下滑打板条才正式开拍',
                  value: appearance.manualClapper,
                  onChanged: controller.setManualClapper,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 10 枚片名前置徽标图鉴
          _SettingsBlock(
            title: 'TITLE EMBLEMS · 10 枚片名前置徽标图鉴',
            trailing: GestureDetector(
              onTap: () => controller.setGlobalEmblem(null),
              child: Text(
                appearance.globalEmblemId == null ? '当前：按作品自动分配' : '恢复自动分配',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10,
                  color: palette.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ReelEmblems.all.map((emblem) {
                final selected = appearance.globalEmblemId == emblem.id;
                return GestureDetector(
                  onTap: () => controller.setGlobalEmblem(
                    selected ? null : emblem.id,
                  ),
                  child: Container(
                    width: 96,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? palette.surfaceAlt : palette.bg,
                      border: Border.all(
                        color:
                            selected ? palette.accent : palette.borderStrong,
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
                          width: 20,
                          height: 20,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          emblem.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 11,
                            color: selected ? palette.accent : palette.text,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsBlock extends StatelessWidget {
  const _SettingsBlock({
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
                    letterSpacing: 1.2,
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
