import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/utils/duration_formatter.dart';

/// 场记板过场元数据（动态写入片名、集数、TAKE 遍数与精确开拍时间）
@immutable
class ActionClapperData {
  const ActionClapperData({
    required this.title,
    required this.episodeBadge,
    this.episodeTitle,
    required this.takeCount,
    required this.startTime,
  });

  final String title;
  final String episodeBadge;
  final String? episodeTitle;
  final int takeCount;
  final DateTime startTime;

  String get formattedEpisode {
    if (episodeTitle != null && episodeTitle!.trim().isNotEmpty) {
      return '$episodeBadge · ${episodeTitle!.trim()}';
    }
    return episodeBadge;
  }

  String get formattedTake => 'TAKE · ${takeCount < 1 ? 1 : takeCount}';

  String get formattedStartTime => DurationFormatter.formatClockTime(startTime);
}

/// 全局「ACTION」先锋版画场记板 OverlayEntry 控制器
///
/// 视觉与交互严格对齐 `docs/prototype.html` lines 1368–1415 & 1503–1538 与 SPEC 3.2：
/// - 自动打板模式：约 0.95s 总时长（460ms 展示 -> 打板条砸下 + heavyImpact + 斜切红幕扫屏 -> 幕布拉开进入播放页）
/// - 手动打板模式：停留等待用户点击场记板或向下滑动打板条，手动合上触发震动后入画
class ActionClapperOverlay {
  const ActionClapperOverlay._();

  static OverlayEntry? _activeEntry;

  static bool get isShowing => _activeEntry != null;

  /// 插入全屏场记板 OverlayEntry；返回 `true` 表示已打板开拍，`false` 表示用户取消
  static Future<bool> show({
    required BuildContext context,
    required ActionClapperData data,
    required bool manualClapper,
    VoidCallback? onCurtainClosed,
    Duration autoHoldDuration = const Duration(milliseconds: 460),
    Duration snapDuration = const Duration(milliseconds: 180),
    Duration wipeDuration = const Duration(milliseconds: 240),
    Duration curtainFadeDuration = const Duration(milliseconds: 180),
  }) {
    if (_activeEntry != null) {
      return Future<bool>.value(false);
    }

    final overlay = Overlay.of(context, rootOverlay: true);
    final palette = context.reelPalette;
    final completer = Completer<bool>();

    late final OverlayEntry entry;
    void removeEntry(bool snapped) {
      if (_activeEntry == entry) {
        _activeEntry = null;
      }
      if (entry.mounted) {
        entry.remove();
      }
      if (!completer.isCompleted) {
        completer.complete(snapped);
      }
    }

    entry = OverlayEntry(
      builder: (_) => _ActionClapperStage(
        data: data,
        palette: palette,
        manualClapper: manualClapper,
        autoHoldDuration: autoHoldDuration,
        snapDuration: snapDuration,
        wipeDuration: wipeDuration,
        curtainFadeDuration: curtainFadeDuration,
        onCurtainClosed: onCurtainClosed,
        onFinished: () => removeEntry(true),
        onCancelled: () => removeEntry(false),
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    return completer.future;
  }
}

class _ActionClapperStage extends StatefulWidget {
  const _ActionClapperStage({
    required this.data,
    required this.palette,
    required this.manualClapper,
    required this.autoHoldDuration,
    required this.snapDuration,
    required this.wipeDuration,
    required this.curtainFadeDuration,
    this.onCurtainClosed,
    required this.onFinished,
    required this.onCancelled,
  });

  final ActionClapperData data;
  final ReelPalette palette;
  final bool manualClapper;
  final Duration autoHoldDuration;
  final Duration snapDuration;
  final Duration wipeDuration;
  final Duration curtainFadeDuration;
  final VoidCallback? onCurtainClosed;
  final VoidCallback onFinished;
  final VoidCallback onCancelled;

  @override
  State<_ActionClapperStage> createState() => _ActionClapperStageState();
}

class _ActionClapperStageState extends State<_ActionClapperStage>
    with TickerProviderStateMixin {
  static const double _openAngleRad = -28 * math.pi / 180;
  static const Color _stageInk = Color(0xFF0D1113);
  static const Color _paper = Color(0xFFEAE5DA);

  late final AnimationController _snapController;
  late final AnimationController _wipeController;
  late final AnimationController _fadeOutController;

  Timer? _autoTimer;
  Timer? _openPlayerTimer;
  Timer? _finishTimer;

  bool _snapped = false;
  double _dragProgress = 0.0; // 0 = -28deg open, 1 = 0deg closed

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: widget.snapDuration,
    );
    _wipeController = AnimationController(
      vsync: this,
      duration: widget.wipeDuration,
    );
    _fadeOutController = AnimationController(
      vsync: this,
      duration: widget.curtainFadeDuration,
      value: 1.0,
    );

    if (!widget.manualClapper) {
      _autoTimer = Timer(widget.autoHoldDuration, _triggerSnap);
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _openPlayerTimer?.cancel();
    _finishTimer?.cancel();
    _snapController.dispose();
    _wipeController.dispose();
    _fadeOutController.dispose();
    super.dispose();
  }

  void _triggerSnap() {
    if (_snapped || !mounted) return;
    _snapped = true;
    _autoTimer?.cancel();

    // 触发剧场打板清脆重击震动
    HapticFeedback.heavyImpact();

    _snapController.value = _dragProgress.clamp(0.0, 1.0);
    _snapController.animateTo(1.0, curve: const Cubic(0.22, 1, 0.36, 1));
    _wipeController.animateTo(1.0, curve: const Cubic(0.22, 1, 0.36, 1));

    final wipeHoldMs =
        math.max(
          widget.snapDuration.inMilliseconds,
          widget.wipeDuration.inMilliseconds,
        ) +
        60;
    _openPlayerTimer = Timer(Duration(milliseconds: wipeHoldMs), () {
      if (!mounted) return;
      widget.onCurtainClosed?.call();
      _fadeOutController.reverse();
      _finishTimer = Timer(widget.curtainFadeDuration, () {
        if (!mounted) return;
        widget.onFinished();
      });
    });
    setState(() {});
  }

  void _handleClapperDragUpdate(DragUpdateDetails details) {
    if (_snapped) return;
    final next = (_dragProgress + details.delta.dy / 72.0).clamp(0.0, 1.0);
    setState(() {
      _dragProgress = next;
    });
    if (_dragProgress >= 0.85) {
      _triggerSnap();
    }
  }

  void _handleClapperDragEnd(DragEndDetails details) {
    if (_snapped) return;
    final velocityY = details.primaryVelocity ?? 0.0;
    if (_dragProgress >= 0.35 || velocityY > 280) {
      _triggerSnap();
    } else {
      setState(() {
        _dragProgress = 0.0;
      });
    }
  }

  String _buildBackgroundGeometrySvg(Color accent) {
    final hex = accent
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2);
    return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 360 220" preserveAspectRatio="xMidYMid slice">
  <line x1="0" y1="36" x2="360" y2="36" stroke="#EAE5DA" stroke-width="0.6" stroke-dasharray="4 4"/>
  <line x1="0" y1="184" x2="360" y2="184" stroke="#EAE5DA" stroke-width="0.6" stroke-dasharray="4 4"/>
  <circle cx="180" cy="110" r="88" stroke="#EAE5DA" stroke-width="0.7" stroke-dasharray="2 5" fill="none"/>
  <path d="M52 74 Q64 62 72 72 Q82 60 92 70 Q76 76 70 86 Q64 76 52 74 Z" fill="#$hex"/>
  <path d="M304 128 L307 136 L315 139 L307 142 L304 150 L301 142 L293 139 L301 136 Z" fill="#$hex"/>
</svg>
''';
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.palette.accent;
    final bronze = widget.palette.bronze;
    final size = MediaQuery.sizeOf(context);

    return FadeTransition(
      opacity: _fadeOutController,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          key: const Key('action-clapper-overlay'),
          behavior: HitTestBehavior.opaque,
          onTap: _triggerSnap,
          onVerticalDragUpdate: widget.manualClapper
              ? _handleClapperDragUpdate
              : null,
          onVerticalDragEnd: widget.manualClapper
              ? _handleClapperDragEnd
              : null,
          child: ColoredBox(
            color: _stageInk,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. -14° 斜切主题红幕扫屏（对齐 prototype.html `.shutter-wipe`）
                AnimatedBuilder(
                  animation: _wipeController,
                  builder: (context, child) {
                    final travelY = -1.25 * (1.0 - _wipeController.value);
                    return Transform.rotate(
                      angle: -14 * math.pi / 180,
                      child: FractionalTranslation(
                        translation: Offset(0, travelY),
                        child: OverflowBox(
                          maxWidth: size.width * 1.9,
                          maxHeight: size.height * 1.9,
                          child: SizedBox(
                            width: size.width * 1.85,
                            height: size.height * 1.85,
                            child: ColoredBox(color: accent),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // 2. 神秘学几何星象虚线与版画飞鸟背景（纯 SVG 几何，不含文字）
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.45,
                      child: SvgPicture.string(
                        _buildBackgroundGeometrySvg(accent),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),

                // 3. 居中复古场记板主体
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 296),
                          child: Container(
                            key: const Key('action-clapper-unit'),
                            decoration: BoxDecoration(
                              color: _stageInk,
                              border: Border.all(color: _paper, width: 2),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: accent,
                                  offset: const Offset(8, 8),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                // 顶部铰链斜纹打板条（抬起 -28° -> 0° 砸下）
                                AnimatedBuilder(
                                  animation: _snapController,
                                  builder: (context, child) {
                                    final progress = _snapped
                                        ? _snapController.value
                                        : _dragProgress;
                                    final angle =
                                        _openAngleRad * (1.0 - progress);
                                    return Transform.rotate(
                                      angle: angle,
                                      alignment: Alignment.bottomLeft,
                                      child: child,
                                    );
                                  },
                                  child: Container(
                                    key: const Key('action-clapper-bar'),
                                    height: 32,
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: _paper,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                    child: const CustomPaint(
                                      painter: _ClapperStripesPainter(
                                        lightColor: _paper,
                                        darkColor: _stageInk,
                                      ),
                                    ),
                                  ),
                                ),

                                // 场记板元数据区
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      Container(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        margin: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: _paper.withValues(
                                                alpha: 0.25,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: <Widget>[
                                            Expanded(
                                              child: Text(
                                                '✦ ACTION · ROLLING',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 1.4,
                                                  color: accent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              widget.data.formattedTake,
                                              key: const Key(
                                                'action-clapper-take',
                                              ),
                                              style: TextStyle(
                                                fontFamily: 'monospace',
                                                fontSize: 10,
                                                color: bronze,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'PROD. / 作品',
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 9,
                                          letterSpacing: 1.4,
                                          color: bronze,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.data.title,
                                        key: const Key('action-clapper-title'),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          color: _paper,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.only(top: 8),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            top: BorderSide(
                                              color: _paper.withValues(
                                                alpha: 0.2,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Text(
                                                    'EPISODE',
                                                    style: TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 8,
                                                      color: bronze,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    widget
                                                        .data
                                                        .formattedEpisode,
                                                    key: const Key(
                                                      'action-clapper-episode',
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 11,
                                                      color: _paper,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: <Widget>[
                                                  Text(
                                                    'START TIME',
                                                    style: TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 8,
                                                      color: bronze,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    widget
                                                        .data
                                                        .formattedStartTime,
                                                    key: const Key(
                                                      'action-clapper-time',
                                                    ),
                                                    style: TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: accent,
                                                      fontFeatures:
                                                          const <FontFeature>[
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.manualClapper
                              ? '[ 手动打板模式：点击或下滑打板条啪一声合上入画 ]'
                              : '[ 自动打板中 · 点击可立即入画 ]',
                          key: const Key('action-clapper-hint'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            letterSpacing: 1.4,
                            color: bronze,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 4. 手动打板模式下右上角提供退出入口，避免误触困在过场中
                if (widget.manualClapper && !_snapped)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 14,
                    right: 16,
                    child: GestureDetector(
                      key: const Key('action-clapper-cancel'),
                      onTap: widget.onCancelled,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _stageInk,
                          border: Border.all(
                            color: _paper.withValues(alpha: 0.45),
                            width: 1,
                          ),
                        ),
                        child: const Text(
                          '取消打板',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            letterSpacing: 1.0,
                            color: _paper,
                          ),
                        ),
                      ),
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

class _ClapperStripesPainter extends CustomPainter {
  const _ClapperStripesPainter({
    required this.lightColor,
    required this.darkColor,
  });

  final Color lightColor;
  final Color darkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = darkColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    final stripePaint = Paint()..color = lightColor;
    const double stripeWidth = 12;
    const double period = 24;
    // -45° 斜纹平行四边形（对齐 prototype.html `repeating-linear-gradient(-45deg, ... 12px, ... 24px)`）
    for (double x = -size.height; x < size.width + size.height; x += period) {
      final path = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + stripeWidth, size.height)
        ..lineTo(x + stripeWidth + size.height, 0)
        ..lineTo(x + size.height, 0)
        ..close();
      canvas.drawPath(path, stripePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClapperStripesPainter oldDelegate) =>
      oldDelegate.lightColor != lightColor ||
      oldDelegate.darkColor != darkColor;
}
