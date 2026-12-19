import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../data/db/models/db_enums.dart';
import '../../../../data/db/models/stats_models.dart';
import 'stats_card_shell.dart';

/// 1. 28 天月相观影热力图（LUNAR HEATMAP · 新月到满月 5 阶盈亏）
class LunarHeatmapCard extends StatefulWidget {
  const LunarHeatmapCard({super.key, required this.buckets});

  final List<DailyHeatmapBucket> buckets;

  @override
  State<LunarHeatmapCard> createState() => _LunarHeatmapCardState();
}

class _LunarHeatmapCardState extends State<LunarHeatmapCard> {
  int? _selectedIdx;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final selected =
        (_selectedIdx != null &&
            _selectedIdx! >= 0 &&
            _selectedIdx! < widget.buckets.length)
        ? widget.buckets[_selectedIdx!]
        : null;

    final trailingText = selected == null
        ? 'PHASES'
        : '${selected.date.month}.${selected.date.day} · '
              '${selected.wallDurationSec > 0 ? DurationFormatter.formatCompact(selected.wallDurationSec) : '休映'}';

    return StatsLedgerCard(
      key: const Key('stats-card-moon'),
      title: 'LUNAR HEATMAP · 28天月相热力图',
      trailing: trailingText,
      trailingAccent: selected != null && selected.wallDurationSec > 0,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.buckets.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisSpacing: 8,
          crossAxisSpacing: 6,
          childAspectRatio: 0.9,
        ),
        itemBuilder: (context, index) {
          final bucket = widget.buckets[index];
          final isSelected = _selectedIdx == index;
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedIdx = isSelected ? null : index;
              });
            },
            child: Container(
              decoration: isSelected
                  ? BoxDecoration(
                      border: Border.all(color: palette.accent, width: 1),
                      color: palette.surfaceAlt,
                    )
                  : null,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CustomPaint(
                      painter: _MoonPhasePainter(
                        level: bucket.moonPhaseLevel,
                        inkColor: palette.text,
                        accentColor: palette.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${bucket.date.day}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 8.5,
                      color: isSelected ? palette.accent : palette.textMuted,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w400,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MoonPhasePainter extends CustomPainter {
  const _MoonPhasePainter({
    required this.level,
    required this.inkColor,
    required this.accentColor,
  });

  final int level;
  final Color inkColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.35;

    if (level <= 0) {
      final stroke = Paint()
        ..color = inkColor.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, r, stroke);
      return;
    }

    if (level == 1) {
      // 蛾眉月
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      final path = Path()
        ..moveTo(center.dx, center.dy - r)
        ..arcToPoint(
          Offset(center.dx, center.dy + r),
          radius: Radius.circular(r),
          clockwise: true,
        )
        ..arcToPoint(
          Offset(center.dx, center.dy - r),
          radius: Radius.elliptical(r * 0.52, r),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, Paint()..color = inkColor);
      return;
    }

    if (level == 2) {
      // 上弦月
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      final rect = Rect.fromCircle(center: center, radius: r);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi,
        true,
        Paint()..color = inkColor,
      );
      return;
    }

    if (level == 3) {
      // 盈满月
      canvas.drawCircle(center, r, Paint()..color = inkColor);
      return;
    }

    // level >= 4：主题红满月 + 虚线星环（对齐 prototype.html buildMoonSvg(4)）
    canvas.drawCircle(center, r, Paint()..color = accentColor);
    final ringR = size.width * 0.46;
    final ringPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    const segments = 16;
    for (var i = 0; i < segments; i++) {
      final start = (i * 2 * math.pi) / segments;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringR),
        start,
        (2 * math.pi / segments) * 0.48,
        false,
        ringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_MoonPhasePainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.inkColor != inkColor ||
      oldDelegate.accentColor != accentColor;
}

/// 2. 24 小时星象作息盘（ASTRONOMICAL DIAL · 暗房星盘 + 24 时段放射刻度）
class AstronomicalDialCard extends StatelessWidget {
  const AstronomicalDialCard({
    super.key,
    required this.hourly,
    required this.personaLabel,
  });

  final List<HourlyDistributionBucket> hourly;
  final String personaLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return StatsLedgerCard(
      key: const Key('stats-card-dial'),
      title: 'ASTRONOMICAL DIAL · 24H 星象作息盘',
      trailing: personaLabel,
      darkDialStyle: true,
      child: Center(
        child: SizedBox(
          width: 184,
          height: 184,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: _AstroDialPainter(
                    hourly: hourly,
                    accentColor: palette.accent,
                    bronzeColor: palette.bronze,
                  ),
                ),
              ),
              // 原生 Flutter Text 刻度标签（避免 flutter_svg 渲染文字不一致）
              const Positioned(
                top: 2,
                child: Text(
                  '00H·0°',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    color: Color(0xFFEAE5DA),
                  ),
                ),
              ),
              const Positioned(
                right: 2,
                child: Text(
                  '06H',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    color: Color(0xFFEAE5DA),
                  ),
                ),
              ),
              const Positioned(
                bottom: 2,
                child: Text(
                  '12H·180°',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    color: Color(0xFFEAE5DA),
                  ),
                ),
              ),
              Positioned(
                left: 2,
                child: Text(
                  '18H',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: palette.accent,
                  ),
                ),
              ),
              Text(
                '24H DIAL',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9,
                  letterSpacing: 1.0,
                  color: palette.bronze,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AstroDialPainter extends CustomPainter {
  const _AstroDialPainter({
    required this.hourly,
    required this.accentColor,
    required this.bronzeColor,
  });

  final List<HourlyDistributionBucket> hourly;
  final Color accentColor;
  final Color bronzeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.40;
    final innerR = size.width * 0.20;
    const paper = Color(0xFFEAE5DA);

    // 外圈虚线星轨
    final dashedPaint = Paint()
      ..color = bronzeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    const dashCount = 48;
    for (var i = 0; i < dashCount; i++) {
      final start = (i * 2 * math.pi) / dashCount;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: outerR),
        start,
        (2 * math.pi / dashCount) * 0.5,
        false,
        dashedPaint,
      );
    }

    // 内圈实线表盘
    canvas.drawCircle(
      center,
      innerR,
      Paint()
        ..color = paper
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 十字象限标线
    final crossPaint = Paint()
      ..color = paper.withValues(alpha: 0.35)
      ..strokeWidth = 0.5;
    canvas.drawLine(
      Offset(center.dx, center.dy - outerR),
      Offset(center.dx, center.dy + outerR),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx - outerR, center.dy),
      Offset(center.dx + outerR, center.dy),
      crossPaint,
    );

    // 24 小时放射柱
    var maxWall = 0;
    for (final b in hourly) {
      if (b.wallDurationSec > maxWall) maxWall = b.wallDurationSec;
    }

    final maxSpikeLen = outerR - innerR - 4;
    for (var i = 0; i < 24; i++) {
      final wall = i < hourly.length ? hourly[i].wallDurationSec : 0;
      final norm = maxWall > 0 ? (wall / maxWall).clamp(0.0, 1.0) : 0.0;
      final spikeLen = wall > 0 ? (6.0 + norm * (maxSpikeLen - 6.0)) : 3.0;
      final angle = (i * 15 - 90) * math.pi / 180;
      final p1 = Offset(
        center.dx + math.cos(angle) * innerR,
        center.dy + math.sin(angle) * innerR,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * (innerR + spikeLen),
        center.dy + math.sin(angle) * (innerR + spikeLen),
      );
      final isHot = norm >= 0.72 && wall > 0;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = isHot
              ? accentColor
              : (wall > 0 ? paper : paper.withValues(alpha: 0.25))
          ..strokeWidth = isHot ? 2.5 : 1.3,
      );
    }
  }

  @override
  bool shouldRepaint(_AstroDialPainter oldDelegate) =>
      oldDelegate.hourly != hourly ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.bronzeColor != bronzeColor;
}

/// 3. 黑胶分区偏好（VINYL GENRE · 唱片环形图 + 分区占比）
class VinylGenreCard extends StatelessWidget {
  const VinylGenreCard({super.key, required this.items});

  final List<CategorySplitItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final totalSec = items.fold<int>(0, (s, e) => s + e.wallDurationSec);
    final colors = <Color>[
      palette.text,
      palette.accent,
      palette.secondary,
      palette.bronze,
      palette.textMuted,
    ];

    final topTag = (items.isNotEmpty && totalSec > 0)
        ? '${((items.first.wallDurationSec / totalSec) * 100).round()}% ${items.first.category}'
        : 'VINYL';

    return StatsLedgerCard(
      key: const Key('stats-card-split'),
      title: 'VINYL GENRE · 黑胶分区偏好',
      trailing: topTag,
      child: items.isEmpty || totalSec <= 0
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '当前维度暂无分区观影数据。',
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              ),
            )
          : Row(
              children: <Widget>[
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CustomPaint(
                    painter: _VinylDonutPainter(
                      ratios: items
                          .map((e) => e.wallDurationSec / totalSec)
                          .toList(growable: false),
                      colors: colors,
                      centerBg: palette.bg,
                      spindleColor: palette.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: List<Widget>.generate(items.length, (i) {
                      final item = items[i];
                      final pct = ((item.wallDurationSec / totalSec) * 100)
                          .round();
                      final color = colors[i % colors.length];
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: i == items.length - 1 ? 0 : 5,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  Container(width: 7, height: 7, color: color),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      item.category,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '$pct%',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.text,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
    );
  }
}

class _VinylDonutPainter extends CustomPainter {
  const _VinylDonutPainter({
    required this.ratios,
    required this.colors,
    required this.centerBg,
    required this.spindleColor,
  });

  final List<double> ratios;
  final List<Color> colors;
  final Color centerBg;
  final Color spindleColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.40;
    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;
    for (var i = 0; i < ratios.length; i++) {
      final sweep = ratios[i] * 2 * math.pi;
      if (sweep <= 0) continue;
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12,
      );
      startAngle += sweep;
    }

    canvas.drawCircle(center, 14, Paint()..color = centerBg);
    canvas.drawCircle(center, 4, Paint()..color = spindleColor);
  }

  @override
  bool shouldRepaint(_VinylDonutPainter oldDelegate) =>
      oldDelegate.ratios != ratios ||
      oldDelegate.centerBg != centerBg ||
      oldDelegate.spindleColor != spindleColor;
}

/// 4. 手机 vs iPad 设备对比（DUAL DEVICE）
class DualDeviceCard extends StatelessWidget {
  const DualDeviceCard({super.key, required this.items});

  final List<DeviceSplitItem> items;

  String _formatHours(int sec) {
    if (sec <= 0) return '0m';
    if (sec < 3600) return '${(sec / 60).round()}m';
    return '${(sec / 3600.0).toStringAsFixed(1)}h';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final ipadSec = items
        .where((e) => e.deviceType == ReelDeviceType.ipad.dbValue)
        .fold<int>(0, (s, e) => s + e.wallDurationSec);
    final phoneSec = items
        .where((e) => e.deviceType == ReelDeviceType.androidPhone.dbValue)
        .fold<int>(0, (s, e) => s + e.wallDurationSec);
    final total = ipadSec + phoneSec;
    final ipadRatio = total > 0 ? ipadSec / total : 0.0;
    final phoneRatio = total > 0 ? phoneSec / total : 0.0;

    return StatsLedgerCard(
      key: const Key('stats-card-device'),
      title: 'DUAL DEVICE · 手机 vs iPad 分布',
      trailing: 'VPS 聚合',
      child: Column(
        children: <Widget>[
          _DeviceBarRow(
            label: 'iPad 沉浸观影',
            trailing:
                '${(ipadRatio * 100).round()}% · ${_formatHours(ipadSec)}',
            ratio: ipadRatio,
            fillColor: palette.accent,
            accentText: true,
          ),
          const SizedBox(height: 10),
          _DeviceBarRow(
            label: 'Android 碎片时间',
            trailing:
                '${(phoneRatio * 100).round()}% · ${_formatHours(phoneSec)}',
            ratio: phoneRatio,
            fillColor: palette.text,
            accentText: false,
          ),
        ],
      ),
    );
  }
}

class _DeviceBarRow extends StatelessWidget {
  const _DeviceBarRow({
    required this.label,
    required this.trailing,
    required this.ratio,
    required this.fillColor,
    required this.accentText,
  });

  final String label;
  final String trailing;
  final double ratio;
  final Color fillColor;
  final bool accentText;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: palette.text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              trailing,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accentText ? palette.accent : palette.text,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 6,
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            border: Border.all(color: palette.line, width: 1),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: ratio.clamp(0.0, 1.0),
            child: ColoredBox(color: fillColor),
          ),
        ),
      ],
    );
  }
}
