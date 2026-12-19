import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/home/providers/home_providers.dart';
import '../theme/reel_palette.dart';

/// 5 枚纯矢量版画导航图标（无文字、无数字序号，路径严格对齐 docs/prototype.html）
class ReelNavIconAssets {
  const ReelNavIconAssets._();

  static String svgFor(ReelTab tab, Color color) {
    final c = _hex(color);
    return switch (tab) {
      ReelTab.home =>
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">'
            '<g transform="rotate(-12 14 14)">'
            '<rect x="3" y="7" width="22" height="14" stroke="$c" stroke-width="1.6"/>'
            '<line x1="7" y1="7" x2="7" y2="21" stroke="$c" stroke-width="1.2"/>'
            '<line x1="21" y1="7" x2="21" y2="21" stroke="$c" stroke-width="1.2"/>'
            '</g>'
            '<path d="M14 8.5 L15.4 12.6 L19.5 14 L15.4 15.4 L14 19.5 L12.6 15.4 L8.5 14 L12.6 12.6 Z" fill="$c"/>'
            '</svg>',
      ReelTab.library =>
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">'
            '<rect x="4" y="4" width="8.5" height="9" stroke="$c" stroke-width="1.6"/>'
            '<rect x="15.5" y="4" width="8.5" height="9" fill="$c"/>'
            '<rect x="4" y="16" width="8.5" height="8" fill="$c" fill-opacity="0.35" stroke="$c" stroke-width="1.6"/>'
            '<rect x="15.5" y="16" width="8.5" height="8" stroke="$c" stroke-width="1.6"/>'
            '</svg>',
      ReelTab.stats =>
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">'
            '<circle cx="14" cy="14" r="9.5" stroke="$c" stroke-width="1.5" stroke-dasharray="3 2"/>'
            '<circle cx="14" cy="14" r="4.5" stroke="$c" stroke-width="1.5"/>'
            '<path d="M14 9.5 A4.5 4.5 0 0 1 14 18.5 Z" fill="$c"/>'
            '<line x1="14" y1="2" x2="14" y2="5" stroke="$c" stroke-width="1.6"/>'
            '<line x1="14" y1="23" x2="14" y2="26" stroke="$c" stroke-width="1.6"/>'
            '</svg>',
      ReelTab.reviews =>
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">'
            '<path d="M3.5 8 H24.5 V11.5 A2.5 2.5 0 0 0 24.5 16.5 V20 H3.5 V16.5 A2.5 2.5 0 0 0 3.5 11.5 Z" stroke="$c" stroke-width="1.6"/>'
            '<line x1="17.5" y1="8.5" x2="17.5" y2="19.5" stroke="$c" stroke-width="1.3" stroke-dasharray="2 2"/>'
            '<circle cx="10.5" cy="14" r="2.2" fill="$c"/>'
            '</svg>',
      ReelTab.settings =>
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 28" fill="none">'
            '<circle cx="14" cy="14" r="5" stroke="$c" stroke-width="1.6"/>'
            '<circle cx="14" cy="14" r="1.8" fill="$c"/>'
            '<path d="M14 3 V6.5 M14 21.5 V25 M3 14 H6.5 M21.5 14 H25 M6.2 6.2 L8.7 8.7 M19.3 19.3 L21.8 21.8 M21.8 6.2 L19.3 8.7 M8.7 19.3 L6.2 21.8" stroke="$c" stroke-width="1.6" stroke-linecap="square"/>'
            '</svg>',
    };
  }

  static String _hex(Color color) {
    final r = (color.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (color.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (color.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }
}

/// 单个版画导航图标按钮：选中态带虚线星环与 45° 菱形点标
class ReelNavIconButton extends StatefulWidget {
  const ReelNavIconButton({
    super.key,
    required this.tab,
    required this.active,
    required this.onTap,
    this.isRail = false,
  });

  final ReelTab tab;
  final bool active;
  final VoidCallback onTap;
  final bool isRail;

  @override
  State<ReelNavIconButton> createState() => _ReelNavIconButtonState();
}

class _ReelNavIconButtonState extends State<ReelNavIconButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final iconColor = widget.active
        ? palette.accent
        : (_hovering ? palette.navHover : palette.navInactive);

    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.tab.tooltip,
      child: Tooltip(
        message: widget.tab.tooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovering = true),
          onExit: (_) => setState(() => _hovering = false),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: SizedBox(
              width: widget.isRail ? 48 : double.infinity,
              height: widget.isRail ? 48 : 58,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // 虚线星环（选中态淡入缩放）
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 280),
                    opacity: widget.active ? 0.38 : 0.0,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 340),
                      curve: const Cubic(0.22, 1, 0.36, 1),
                      scale: widget.active ? 1.0 : 0.45,
                      child: CustomPaint(
                        size: const Size(34, 34),
                        painter: _DashedAuraPainter(color: palette.accent),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AnimatedScale(
                        duration: const Duration(milliseconds: 250),
                        curve: const Cubic(0.22, 1, 0.36, 1),
                        scale: widget.active ? 1.12 : 1.0,
                        child: SvgPicture.string(
                          ReelNavIconAssets.svgFor(widget.tab, iconColor),
                          width: 24,
                          height: 24,
                        ),
                      ),
                      const SizedBox(height: 5),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: widget.active ? 1.0 : 0.0,
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 320),
                          curve: const Cubic(0.22, 1, 0.36, 1),
                          scale: widget.active ? 1.0 : 0.35,
                          child: Transform.rotate(
                            angle: math.pi / 4,
                            child: Container(
                              width: 5,
                              height: 5,
                              color: palette.accent,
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
      ),
    );
  }
}

class _DashedAuraPainter extends CustomPainter {
  const _DashedAuraPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 1) / 2;
    const dashCount = 18;
    const sweepStep = (2 * math.pi) / dashCount;
    const dashSweep = sweepStep * 0.55;

    final rect = Rect.fromCircle(center: center, radius: radius);
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * sweepStep, dashSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedAuraPainter oldDelegate) =>
      oldDelegate.color != color;
}
