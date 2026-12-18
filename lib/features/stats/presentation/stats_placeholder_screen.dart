import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/reel_star.dart';

/// 统计中心占位视图（阶段 4 对接 StatsDao 聚合看板：月相热力图、星象作息盘、徽章殿堂）
class StatsPlaceholderScreen extends StatelessWidget {
  const StatsPlaceholderScreen({super.key});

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
                'OBSERVATORY · 统计中心',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  letterSpacing: 1.8,
                  color: palette.bronze,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '月相热力图、24 小时星象盘与观影徽章殿堂将在阶段 4 呈现',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
