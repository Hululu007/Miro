import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/reel_palette.dart';

/// 轻量丝网印刷纸张/银盐胶片颗粒覆盖层（严格 IgnorePointer，不拦截交互）
class PrintGrainOverlay extends StatelessWidget {
  const PrintGrainOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _PrintGrainPainter(
            color: palette.isDark
                ? palette.paper.withValues(alpha: 0.032)
                : palette.ink.withValues(alpha: 0.035),
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _PrintGrainPainter extends CustomPainter {
  const _PrintGrainPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    // 确定性伪随机丝网微粒，避免每帧闪烁
    final rng = math.Random(198407);
    final count = ((size.width * size.height) / 1100).clamp(180, 900).toInt();
    for (var i = 0; i < count; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(dx, dy, 1.1, 1.1), paint);
    }
  }

  @override
  bool shouldRepaint(_PrintGrainPainter oldDelegate) =>
      oldDelegate.color != color;
}
