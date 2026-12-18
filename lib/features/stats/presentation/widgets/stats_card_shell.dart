import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';

/// 统计中心统一版画档案卡片容器（严格对齐 docs/prototype.html `.ledger-card` 与 `.ledger-card.dial-card`）
class StatsLedgerCard extends StatelessWidget {
  const StatsLedgerCard({
    super.key,
    required this.title,
    required this.trailing,
    required this.child,
    this.trailingAccent = false,
    this.darkDialStyle = false,
  });

  final String title;
  final String trailing;
  final Widget child;
  final bool trailingAccent;
  final bool darkDialStyle;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final bg = darkDialStyle ? const Color(0xFF0E1315) : palette.surface;
    final borderColor = darkDialStyle ? palette.bronze : palette.borderStrong;
    final shadowColor = darkDialStyle ? palette.accent : palette.shadowHard;
    final lineColor = darkDialStyle
        ? const Color(0xFFEAE5DA).withValues(alpha: 0.22)
        : palette.line;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: shadowColor,
            offset: const Offset(3, 3),
            blurRadius: 0,
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.only(bottom: 8),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: lineColor, width: 1)),
            ),
            child: Row(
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
                      letterSpacing: 1.3,
                      color: palette.bronze,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  trailing,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    fontWeight: trailingAccent
                        ? FontWeight.w700
                        : FontWeight.w500,
                    letterSpacing: 1.0,
                    color: trailingAccent ? palette.accent : palette.bronze,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}
