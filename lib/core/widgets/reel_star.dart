import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/reel_palette.dart';

/// 四芒星矢量图标（对应 prototype.html 的 star4）
class ReelStar extends StatelessWidget {
  const ReelStar({
    super.key,
    this.size = 11,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.reelPalette.accent;
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    final hex = '#$r$g$b';

    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<path d="M12 1 L14.8 9.2 L23 12 L14.8 14.8 L12 23 L9.2 14.8 L1 12 L9.2 9.2 Z" fill="$hex"/>'
      '</svg>',
      width: size,
      height: size,
    );
  }
}

/// 剧场印章式细框标签（对应 prototype.html `.index-box`）
class ReelIndexBox extends StatelessWidget {
  const ReelIndexBox({
    super.key,
    required this.text,
    this.accent = false,
  });

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final borderColor = accent ? palette.accent : palette.borderStrong;
    final textColor = accent ? palette.accent : palette.text;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10,
          letterSpacing: 1.0,
          height: 1.25,
          color: textColor,
          fontWeight: accent ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}
