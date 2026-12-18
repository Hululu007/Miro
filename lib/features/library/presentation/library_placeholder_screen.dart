import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/reel_star.dart';

/// 影库模块占位视图（阶段 3 / 阶段 5 接入完整元数据、追更日历、猜你喜欢与开源源双轨搜索）
class LibraryPlaceholderScreen extends StatelessWidget {
  const LibraryPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return SafeArea(
      bottom: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ReelStar(size: 16, color: palette.accent),
              const SizedBox(height: 12),
              Text(
                'ARCHIVE · 私人影库',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  letterSpacing: 1.8,
                  color: palette.bronze,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '馆藏剧目与开源影视源将在后续阶段接入',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
