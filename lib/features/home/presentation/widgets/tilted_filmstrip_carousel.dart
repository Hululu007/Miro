import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../../../core/widgets/print_poster_art.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/db/models/media_meta.dart';

/// 斜穿屏幕 -14° 的 35mm 物理胶卷轮播组件
///
/// - 整条胶卷（上下齿孔 + 2:3 电影海报画幅）物理联动平移
/// - 支持手势拖拽惯性吸附、点击非选中帧居中、点击选中帧触发播放，以及左右步进箭头
/// - 实时对外回调拖拽偏移量，驱动前景白百合视差摇曳
class TiltedFilmstripCarousel extends StatefulWidget {
  const TiltedFilmstripCarousel({
    super.key,
    required this.items,
    required this.activeIndex,
    required this.applyPrintFilter,
    required this.onActiveIndexChanged,
    required this.onLaunchMedia,
    required this.onParallaxChanged,
  });

  final List<MediaItem> items;
  final int activeIndex;
  final bool applyPrintFilter;
  final ValueChanged<int> onActiveIndexChanged;
  final ValueChanged<MediaItem> onLaunchMedia;
  final void Function(double dragDeltaPx, bool snap) onParallaxChanged;

  static const double cellWidth = 114.0;
  static const double cellHeight = 171.0; // 严格 2:3 竖版电影长方形比例
  static const double cellGap = 14.0;
  static const double frameStep = cellWidth + cellGap; // 128px
  static const double tiltDegrees = -14.0;

  @override
  State<TiltedFilmstripCarousel> createState() =>
      _TiltedFilmstripCarouselState();
}

class _TiltedFilmstripCarouselState extends State<TiltedFilmstripCarousel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _snapController;
  Animation<double>? _snapAnim;

  /// 当前胶卷逻辑位置（以帧索引浮点值表示，0.0 表示第 0 帧居中）
  double _scrollIndex = 0.0;
  double _dragStartScrollIndex = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _scrollIndex = widget.activeIndex.toDouble();
    _snapController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 480),
        )..addListener(() {
          final anim = _snapAnim;
          if (anim != null) {
            setState(() {
              _scrollIndex = anim.value;
            });
          }
        });
  }

  @override
  void didUpdateWidget(covariant TiltedFilmstripCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.isEmpty) return;
    final clamped = widget.activeIndex.clamp(0, widget.items.length - 1);
    if (!_isDragging && oldWidget.activeIndex != clamped) {
      _animateToIndex(clamped);
    } else if (_scrollIndex > widget.items.length - 1) {
      _scrollIndex = (widget.items.length - 1).toDouble();
    }
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _animateToIndex(int target) {
    if (widget.items.isEmpty) return;
    final clamped = target.clamp(0, widget.items.length - 1);
    _snapController.stop();
    _snapAnim = Tween<double>(begin: _scrollIndex, end: clamped.toDouble())
        .animate(
          CurvedAnimation(
            parent: _snapController,
            curve: const Cubic(0.22, 1, 0.36, 1),
          ),
        );
    _snapController.forward(from: 0);
    widget.onParallaxChanged(0, true);
  }

  void _stepTo(int target) {
    if (widget.items.isEmpty) return;
    final clamped = target.clamp(0, widget.items.length - 1);
    if (clamped != widget.activeIndex) {
      widget.onActiveIndexChanged(clamped);
    }
    _animateToIndex(clamped);
  }

  void _onDragStart(DragStartDetails details) {
    _snapController.stop();
    _isDragging = true;
    _dragStartScrollIndex = _scrollIndex;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (widget.items.isEmpty) return;
    final dx = details.delta.dx;
    final nextIndex =
        _scrollIndex - (dx * 1.05) / TiltedFilmstripCarousel.frameStep;
    final maxIdx = (widget.items.length - 1).toDouble();
    // 边界处阻尼回弹
    final clamped = nextIndex < 0
        ? nextIndex * 0.35
        : (nextIndex > maxIdx
              ? maxIdx + (nextIndex - maxIdx) * 0.35
              : nextIndex);
    setState(() {
      _scrollIndex = clamped;
    });
    final dragDeltaPx =
        (_dragStartScrollIndex - _scrollIndex) *
        TiltedFilmstripCarousel.frameStep;
    widget.onParallaxChanged(dragDeltaPx, false);
  }

  void _onDragEnd(DragEndDetails details) {
    _isDragging = false;
    if (widget.items.isEmpty) return;

    final velocityX = details.primaryVelocity ?? 0.0;
    final deltaFrames = _scrollIndex - _dragStartScrollIndex;
    int target = widget.activeIndex;

    if (velocityX < -280 || deltaFrames > 0.27) {
      target = (_scrollIndex + 0.35).round();
    } else if (velocityX > 280 || deltaFrames < -0.27) {
      target = (_scrollIndex - 0.35).round();
    } else {
      target = _scrollIndex.round();
    }

    _stepTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    if (widget.items.isEmpty) {
      return const SizedBox(height: 245);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final ribbonWidth = viewportWidth * 1.56;
        const sidePad = 420.0;
        final totalRowWidth =
            sidePad * 2 +
            widget.items.length * TiltedFilmstripCarousel.cellWidth +
            math.max(0, widget.items.length - 1) *
                TiltedFilmstripCarousel.cellGap;

        final activeCenter =
            sidePad +
            _scrollIndex * TiltedFilmstripCarousel.frameStep +
            TiltedFilmstripCarousel.cellWidth / 2;
        final translateX = (ribbonWidth / 2) - activeCenter;

        return SizedBox(
          key: const Key('filmstrip-zone'),
          height: 256,
          width: viewportWidth,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: _onDragStart,
                onHorizontalDragUpdate: _onDragUpdate,
                onHorizontalDragEnd: _onDragEnd,
                child: OverflowBox(
                  maxWidth: ribbonWidth,
                  minWidth: ribbonWidth,
                  maxHeight: 270,
                  child: Transform.rotate(
                    angle:
                        TiltedFilmstripCarousel.tiltDegrees * math.pi / 180.0,
                    child: Container(
                      width: ribbonWidth,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D1113),
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: palette.paper,
                            width: 2.0,
                          ),
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x8F000000),
                            offset: Offset(0, 18),
                            blurRadius: 34,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: ribbonWidth,
                        height: 242,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Positioned(
                              left: translateX,
                              top: 0,
                              width: totalRowWidth,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  _SprocketStrip(
                                    width: totalRowWidth,
                                    holeColor: palette.paper,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: sidePad,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: List<Widget>.generate(
                                        widget.items.length,
                                        (index) {
                                          final item = widget.items[index];
                                          final isActive =
                                              index == widget.activeIndex;
                                          return Padding(
                                            padding: EdgeInsets.only(
                                              right:
                                                  index ==
                                                      widget.items.length - 1
                                                  ? 0
                                                  : TiltedFilmstripCarousel
                                                        .cellGap,
                                            ),
                                            child: _FilmCell(
                                              item: item,
                                              isActive: isActive,
                                              applyPrintFilter:
                                                  widget.applyPrintFilter,
                                              onTap: () {
                                                if (isActive) {
                                                  widget.onLaunchMedia(item);
                                                } else {
                                                  _stepTo(index);
                                                }
                                              },
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  _SprocketStrip(
                                    width: totalRowWidth,
                                    holeColor: palette.paper,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // 左切换箭头
              Positioned(
                left: 10,
                child: _FilmNavArrow(
                  key: const Key('film-arrow-prev'),
                  symbol: '‹',
                  enabled: widget.activeIndex > 0,
                  onTap: () => _stepTo(widget.activeIndex - 1),
                ),
              ),
              // 右切换箭头
              Positioned(
                right: 10,
                child: _FilmNavArrow(
                  key: const Key('film-arrow-next'),
                  symbol: '›',
                  enabled: widget.activeIndex < widget.items.length - 1,
                  onTap: () => _stepTo(widget.activeIndex + 1),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SprocketStrip extends StatelessWidget {
  const _SprocketStrip({required this.width, required this.holeColor});

  final double width;
  final Color holeColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, 14),
      painter: _SprocketPainter(holeColor: holeColor.withValues(alpha: 0.85)),
    );
  }
}

class _SprocketPainter extends CustomPainter {
  const _SprocketPainter({required this.holeColor});

  final Color holeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFF0D1113);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final holePaint = Paint()..color = holeColor;
    const step = 22.0;
    const holeWidth = 8.0;
    const holeHeight = 6.0;
    final top = (size.height - holeHeight) / 2;

    for (double x = 6.0; x < size.width; x += step) {
      canvas.drawRect(Rect.fromLTWH(x, top, holeWidth, holeHeight), holePaint);
    }
  }

  @override
  bool shouldRepaint(_SprocketPainter oldDelegate) =>
      oldDelegate.holeColor != holeColor;
}

class _FilmCell extends StatelessWidget {
  const _FilmCell({
    required this.item,
    required this.isActive,
    required this.applyPrintFilter,
    required this.onTap,
  });

  final MediaItem item;
  final bool isActive;
  final bool applyPrintFilter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final meta = MediaMeta.parse(item.metaJson);
    final epBadge = meta.resolveEpisodeBadge(item.currentEpisode);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: isActive ? 1.0 : 0.66,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 250),
          curve: const Cubic(0.22, 1, 0.36, 1),
          scale: isActive ? 1.04 : 1.0,
          child: SizedBox(
            width: TiltedFilmstripCarousel.cellWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          'KODAK 5219',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 7.5,
                            letterSpacing: 0.5,
                            color: palette.bronze,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '✦ · ✦',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 7.5,
                          letterSpacing: 0.5,
                          color: palette.bronze,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: TiltedFilmstripCarousel.cellWidth,
                  height: TiltedFilmstripCarousel.cellHeight,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1113),
                    border: Border.all(
                      color: isActive
                          ? palette.accent
                          : palette.paper.withValues(alpha: 0.42),
                      width: isActive ? 2.0 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      PrintPosterArt(
                        title: item.title,
                        subtitle: meta.year.isNotEmpty
                            ? '${item.category} · ${meta.year}'
                            : item.category,
                        posterUrl: item.posterUrl,
                        posterKey: meta.posterKey,
                        applyPrintFilter: applyPrintFilter,
                      ),
                      if (isActive)
                        IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: CustomPaint(
                              painter: _TargetCrosshairPainter(
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          '◆ ${item.category}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 7.5,
                            letterSpacing: 0.5,
                            color: palette.bronze,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        epBadge,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 7.5,
                          letterSpacing: 0.5,
                          color: palette.bronze,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TargetCrosshairPainter extends CustomPainter {
  const _TargetCrosshairPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;

    const len = 14.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, 0)
      ..lineTo(len, 0)
      ..moveTo(w - len, 0)
      ..lineTo(w, 0)
      ..lineTo(w, len)
      ..moveTo(w, h - len)
      ..lineTo(w, h)
      ..lineTo(w - len, h)
      ..moveTo(len, h)
      ..lineTo(0, h)
      ..lineTo(0, h - len);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TargetCrosshairPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FilmNavArrow extends StatelessWidget {
  const _FilmNavArrow({
    super.key,
    required this.symbol,
    required this.enabled,
    required this.onTap,
  });

  final String symbol;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Opacity(
      opacity: enabled ? 1.0 : 0.35,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xE00E1315),
            border: Border.all(color: palette.paper, width: 1),
          ),
          child: Text(
            symbol,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              color: palette.paper,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}
