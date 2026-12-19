import 'package:material_ui/material_ui.dart';

import 'reel_palette.dart';
import 'reel_theme_type.dart';

/// 真实海报版画统一滤镜（5×4 颜色矩阵）
///
/// 通过低饱和 + 高反差 + 主题油墨微调，将真实影视海报融入剧场丝网版画界面。
class PosterPrintFilter {
  const PosterPrintFilter._();

  /// 构建指定主题对应的 5×4 颜色矩阵（长度固定为 20）
  static List<double> matrixFor(ReelPalette palette) {
    // 1. 降饱和至版画低彩度 (saturation = 0.22，暗房默片降至 0.08)
    final double sat = palette.themeType == ReelThemeType.silent ? 0.08 : 0.22;
    const double lumR = 0.2126;
    const double lumG = 0.7152;
    const double lumB = 0.0722;

    final double sr = (1 - sat) * lumR;
    final double sg = (1 - sat) * lumG;
    final double sb = (1 - sat) * lumB;

    // 2. 版画高反差系数与偏移
    const double contrast = 1.28;
    final double baseTranslate = 128.0 * (1.0 - contrast);

    // 3. 主题微染色通道增益（向当前主题主色与骨白纸面轻微收敛）
    final (
      double rGain,
      double gGain,
      double bGain,
      double rBias,
      double gBias,
      double bBias,
    ) = switch (palette.themeType) {
      ReelThemeType.rusty => (1.04, 0.99, 0.94, 4.0, 1.0, -3.0),
      ReelThemeType.cobalt => (0.96, 0.99, 1.07, -2.0, 0.0, 6.0),
      ReelThemeType.silent => (1.01, 1.00, 0.98, 2.0, 1.0, 0.0),
    };

    return <double>[
      (sr + sat) * contrast * rGain,
      sg * contrast * rGain,
      sb * contrast * rGain,
      0,
      baseTranslate + rBias,
      sr * contrast * gGain,
      (sg + sat) * contrast * gGain,
      sb * contrast * gGain,
      0,
      baseTranslate + gBias,
      sr * contrast * bGain,
      sg * contrast * bGain,
      (sb + sat) * contrast * bGain,
      0,
      baseTranslate + bBias,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  static ColorFilter colorFilterFor(ReelPalette palette) {
    return ColorFilter.matrix(matrixFor(palette));
  }
}

/// 便捷海报版画滤镜包装组件
class PosterPrintFiltered extends StatelessWidget {
  const PosterPrintFiltered({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final palette = context.reelPalette;
    return ColorFiltered(
      colorFilter: PosterPrintFilter.colorFilterFor(palette),
      child: child,
    );
  }
}
