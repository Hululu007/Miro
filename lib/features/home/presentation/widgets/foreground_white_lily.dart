import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';

/// 首页前景白百合版画剪影（配虚线星象圆轨与微月相）
///
/// - 严格套用 IgnorePointer，不拦截下方 35mm 胶卷的任何拖拽与点击事件
/// - 随胶卷横向滑动实时触发平缓视差位移与轻微摇曳旋转，松手回弹
class ForegroundWhiteLily extends StatelessWidget {
  const ForegroundWhiteLily({
    super.key,
    required this.parallaxOffsetPx,
    required this.parallaxRotationDeg,
    required this.isWide,
    this.animateSnap = false,
  });

  final double parallaxOffsetPx;
  final double parallaxRotationDeg;
  final bool isWide;
  final bool animateSnap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final width = isWide ? 345.0 : 300.0;
    final height = isWide ? 228.0 : 215.0;

    final matrix = Matrix4.identity()
      ..translateByDouble(parallaxOffsetPx, 0.0, 0.0, 1.0)
      ..rotateZ(parallaxRotationDeg * math.pi / 180.0);

    return IgnorePointer(
      child: AnimatedContainer(
        duration: animateSnap
            ? const Duration(milliseconds: 600)
            : Duration.zero,
        curve: const Cubic(0.22, 1, 0.36, 1),
        transform: matrix,
        transformAlignment: Alignment.center,
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned.fill(
              child: SvgPicture.string(
                _buildLilySvg(palette),
                fit: BoxFit.contain,
                allowDrawingOutsideViewBox: true,
              ),
            ),
            Positioned(
              left: width * (26 / 320),
              top: height * (38 / 220),
              child: Text(
                '30° / 45° · FLORA ✦',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: palette.bronze,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildLilySvg(ReelPalette p) {
    final text = _hex(p.text);
    final bronze = _hex(p.bronze);
    final sub = _hex(p.secondary);
    final accent = _hex(p.accent);
    final petalLight = _hex(p.lilyPetalLight);
    final petalMid = _hex(p.lilyPetalMid);
    final stroke = _hex(p.lilyStroke);
    final sw = p.lilyStrokeWidth.toStringAsFixed(1);

    return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 220" fill="none">
  <circle cx="144" cy="94" r="82" stroke="$text" stroke-width="0.8" stroke-dasharray="3 5" opacity="0.45"/>
  <circle cx="144" cy="94" r="56" stroke="$bronze" stroke-width="0.8" opacity="0.55"/>
  <line x1="20" y1="54" x2="230" y2="54" stroke="$text" stroke-width="0.7" opacity="0.35"/>
  <circle cx="222" cy="64" r="4.8" fill="$text"/>
  <path d="M238 59.2 A4.8 4.8 0 1 0 238 68.8 A3.2 4.8 0 1 1 238 59.2 Z" fill="$text"/>
  <circle cx="254" cy="64" r="4.8" stroke="$text" stroke-width="1" fill="none"/>
  <path d="M16 40 C 70 62, 110 82, 144 106 C 174 128, 206 154, 232 168" stroke="$sub" stroke-width="3.6" stroke-linecap="square"/>
  <path d="M46 54 C 30 86, 54 114, 90 120 C 72 98, 64 76, 62 58 Z" fill="$sub" stroke="$stroke" stroke-width="1.2"/>
  <path d="M96 74 C 124 46, 162 44, 190 56 C 158 58, 128 68, 108 82 Z" fill="$sub" stroke="$stroke" stroke-width="1.2"/>
  <path d="M160 122 C 148 156, 158 188, 178 202 C 176 174, 174 148, 172 130 Z" fill="$sub" stroke="$stroke" stroke-width="1.2"/>
  <g transform="translate(144, 102) rotate(10)">
    <path d="M0 0 C -32 -14, -48 -42, -40 -64 C -14 -56, -2 -32, 0 0 Z" fill="$petalMid" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C 16 -32, 42 -52, 62 -46 C 52 -20, 28 -4, 0 0 Z" fill="$petalMid" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C -12 30, -34 52, -54 46 C -44 22, -22 6, 0 0 Z" fill="$petalMid" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C -12 -38, 6 -66, 24 -72 C 30 -44, 18 -18, 0 0 Z" fill="$petalLight" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C 34 -10, 62 4, 68 24 C 42 28, 18 18, 0 0 Z" fill="$petalLight" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C 16 32, 10 66, -8 82 C -18 56, -12 24, 0 0 Z" fill="$petalLight" stroke="$stroke" stroke-width="$sw"/>
    <path d="M0 0 C -34 6, -62 -6, -68 -26 C -44 -28, -22 -14, 0 0 Z" fill="$petalLight" stroke="$stroke" stroke-width="$sw"/>
    <circle cx="0" cy="0" r="6.5" fill="$sub"/>
    <path d="M0 0 L28 -22 M0 0 L38 -2 M0 0 L24 26 M0 0 L-24 -18" stroke="$stroke" stroke-width="1.3"/>
    <rect x="26" y="-25" width="8" height="3.8" transform="rotate(-24 26 -25)" fill="$accent"/>
    <rect x="36" y="-4" width="8" height="3.8" transform="rotate(8 36 -4)" fill="$accent"/>
    <rect x="22" y="24" width="8" height="3.8" transform="rotate(44 22 24)" fill="$accent"/>
    <rect x="-28" y="-20" width="8" height="3.8" transform="rotate(24 -28 -20)" fill="$accent"/>
  </g>
  <path d="M54 134 L58 142 L66 146 L58 150 L54 158 L50 150 L42 146 L50 142 Z" fill="$accent"/>
  <path d="M244 102 L247 109 L254 112 L247 115 L244 122 L241 115 L234 112 L241 109 Z" fill="$accent"/>
</svg>
''';
  }

  static String _hex(Color c) {
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }
}
