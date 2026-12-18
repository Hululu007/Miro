import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../models/stats_module_config.dart';

/// 统计板块管理弹窗：支持自由开关隐藏与拖拽排序（严格遵循 SPEC 3.4：不提供删除）
class ModuleManagerDialog extends ConsumerWidget {
  const ModuleManagerDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => const ModuleManagerDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.reelPalette;
    final layout = ref.watch(statsLayoutControllerProvider);
    final controller = ref.read(statsLayoutControllerProvider.notifier);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 560),
        child: Container(
          key: const Key('stats-module-manager-dialog'),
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
              // 标题栏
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
                        '统计板块管理（隐藏与排序）',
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
                      key: const Key('module-manager-close'),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                child: Text(
                  '长按拖拽手柄或点击上下箭头调整顺序，勾选控制是否显示（仅隐藏，不可删除）。',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: palette.bronze,
                  ),
                ),
              ),
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  itemCount: layout.order.length,
                  onReorderItem: controller.moveToIndex,
                  itemBuilder: (context, index) {
                    final id = layout.order[index];
                    final visible = layout.isVisible(id);
                    return Container(
                      key: ValueKey<StatsModuleId>(id),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border(
                          bottom: BorderSide(color: palette.line, width: 1),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: <Widget>[
                          ReorderableDragStartListener(
                            index: index,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                Icons.drag_indicator,
                                size: 18,
                                color: palette.bronze,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              id.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: visible
                                    ? palette.text
                                    : palette.textMuted,
                              ),
                            ),
                          ),
                          // 上下微调按钮（同时保障触摸与测试精确重排）
                          GestureDetector(
                            key: Key('module-move-up-${id.key}'),
                            onTap: index > 0
                                ? () => controller.moveToIndex(index, index - 1)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              child: Text(
                                '↑',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: index > 0
                                      ? palette.text
                                      : palette.line,
                                ),
                              ),
                            ),
                          ),
                          GestureDetector(
                            key: Key('module-move-down-${id.key}'),
                            onTap: index < layout.order.length - 1
                                ? () => controller.moveToIndex(index, index + 1)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              child: Text(
                                '↓',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: index < layout.order.length - 1
                                      ? palette.text
                                      : palette.line,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            key: Key('module-toggle-${id.key}'),
                            onTap: () =>
                                controller.setModuleVisible(id, !visible),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: visible
                                    ? palette.accent
                                    : palette.surfaceAlt,
                                border: Border.all(
                                  color: visible
                                      ? palette.accent
                                      : palette.borderStrong,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: visible
                                  ? const Text(
                                      '✓',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFEAE5DA),
                                        height: 1.0,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: palette.line, width: 1),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    GestureDetector(
                      key: const Key('module-manager-reset'),
                      onTap: controller.resetDefaults,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.line, width: 1),
                        ),
                        child: Text(
                          '恢复默认',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            color: palette.bronze,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        color: palette.accent,
                        child: const Text(
                          '完成',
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
