import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/widgets/reel_star.dart';

/// 影评票根占位视图（阶段 4 实现骨白纸质 / 墨黑典藏实体电影票根）
class ReviewsPlaceholderScreen extends StatelessWidget {
  const ReviewsPlaceholderScreen({super.key});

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
                'TICKET STUB · 剧场影评',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  letterSpacing: 1.8,
                  color: palette.bronze,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '缺口复古电影票根与时间戳笔记将在阶段 4 呈现',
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
