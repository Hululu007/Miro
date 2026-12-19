import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/reel_palette.dart';
import '../../models/reel_badges.dart';
import 'stats_card_shell.dart';

enum _BadgeFilter { all, unlocked, hidden }

/// 灰度滤镜矩阵（用于未解锁徽章降饱和，对应 prototype.html `grayscale(85%)`）
const List<double> _lockedGrayscaleMatrix = <double>[
  0.30,
  0.59,
  0.11,
  0,
  0,
  0.30,
  0.59,
  0.11,
  0,
  0,
  0.30,
  0.59,
  0.11,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

/// 观影徽章殿堂卡片（30 枚：24 常规 + 6 隐藏，支持筛选、揭晓隐藏与高清详情弹窗）
class BadgeHallCard extends StatefulWidget {
  const BadgeHallCard({super.key, required this.badges, required this.isWide});

  final List<EvaluatedBadge> badges;
  final bool isWide;

  @override
  State<BadgeHallCard> createState() => _BadgeHallCardState();
}

class _BadgeHallCardState extends State<BadgeHallCard> {
  _BadgeFilter _filter = _BadgeFilter.all;
  bool _revealHidden = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final unlockedTotal = widget.badges.where((b) => b.unlocked).length;
    final hiddenTotal = widget.badges.where((b) => b.spec.hidden).length;

    final filtered = widget.badges
        .where((b) {
          return switch (_filter) {
            _BadgeFilter.all => true,
            _BadgeFilter.unlocked => b.unlocked,
            _BadgeFilter.hidden => b.spec.hidden,
          };
        })
        .toList(growable: false);

    return StatsLedgerCard(
      key: const Key('stats-card-badges'),
      title: 'HALL OF BADGES · 观影徽章殿堂',
      trailing: '$unlockedTotal/${widget.badges.length} 已解锁',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 筛选与隐藏揭晓工具栏
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 6,
            spacing: 6,
            children: <Widget>[
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: <Widget>[
                  _FilterChipBtn(
                    key: const Key('badge-filter-all'),
                    label: '全部(${widget.badges.length})',
                    active: _filter == _BadgeFilter.all,
                    onTap: () => setState(() => _filter = _BadgeFilter.all),
                  ),
                  _FilterChipBtn(
                    key: const Key('badge-filter-unlocked'),
                    label: '已解锁',
                    active: _filter == _BadgeFilter.unlocked,
                    onTap: () =>
                        setState(() => _filter = _BadgeFilter.unlocked),
                  ),
                  _FilterChipBtn(
                    key: const Key('badge-filter-hidden'),
                    label: '隐藏($hiddenTotal)',
                    active: _filter == _BadgeFilter.hidden,
                    onTap: () => setState(() => _filter = _BadgeFilter.hidden),
                  ),
                ],
              ),
              _FilterChipBtn(
                key: const Key('badge-reveal-hidden'),
                label: _revealHidden ? '✦ 已揭晓隐藏' : '揭晓隐藏成就',
                active: _revealHidden,
                onTap: () => setState(() => _revealHidden = !_revealHidden),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                '当前筛选条件下暂无已解锁徽章，继续放映探索暗房成就吧。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: GridView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: widget.isWide ? 4 : 3,
                  crossAxisSpacing: 9,
                  mainAxisSpacing: 9,
                  childAspectRatio: 0.72,
                ),
                itemBuilder: (context, index) {
                  final badge = filtered[index];
                  final isSealed =
                      badge.spec.hidden && !badge.unlocked && !_revealHidden;
                  final isLockedVisual = !badge.unlocked && !isSealed;

                  Widget art = _BadgeArtworkFrame(
                    artIndex: badge.spec.artIndex,
                    isSealed: isSealed,
                  );
                  if (isLockedVisual) {
                    art = Opacity(
                      opacity: 0.52,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.matrix(
                          _lockedGrayscaleMatrix,
                        ),
                        child: art,
                      ),
                    );
                  }

                  return GestureDetector(
                    key: Key('badge-item-${badge.spec.id}'),
                    onTap: () => BadgeDetailDialog.show(
                      context: context,
                      badge: badge,
                      isSealed: isSealed,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        border: Border.all(color: palette.line, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(child: art),
                          const SizedBox(height: 5),
                          Text(
                            isSealed ? '？？？' : badge.spec.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isLockedVisual
                                  ? palette.textMuted
                                  : palette.text,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSealed
                                ? '隐藏档案'
                                : (badge.unlocked
                                      ? (badge.unlockedDateLabel ?? '已解锁')
                                      : '未解锁'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 8,
                              color: badge.spec.hidden
                                  ? palette.accent
                                  : (badge.unlocked
                                        ? palette.bronze
                                        : palette.textMuted),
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
            ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? palette.accent : Colors.transparent,
          border: Border.all(
            color: active ? palette.accent : palette.line,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? const Color(0xFFEAE5DA) : palette.textMuted,
          ),
        ),
      ),
    );
  }
}

class _BadgeArtworkFrame extends StatelessWidget {
  const _BadgeArtworkFrame({
    required this.artIndex,
    required this.isSealed,
    this.questionFontSize = 20,
  });

  final int artIndex;
  final bool isSealed;
  final double questionFontSize;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E1315),
        border: Border.all(color: palette.borderStrong, width: 1),
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            SvgPicture.string(
              isSealed
                  ? ReelBadgesCatalog.sealedBadgeSvg
                  : ReelBadgesCatalog.buildArtSvg(artIndex),
              fit: BoxFit.cover,
            ),
            if (isSealed)
              Center(
                child: Text(
                  '?',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: questionFontSize,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFEAE5DA),
                    height: 1.0,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 观影徽章高清典藏版画详情弹窗（对齐 docs/prototype.html lines 2889–2912）
class BadgeDetailDialog extends StatelessWidget {
  const BadgeDetailDialog({
    super.key,
    required this.badge,
    required this.isSealed,
  });

  final EvaluatedBadge badge;
  final bool isSealed;

  static Future<void> show({
    required BuildContext context,
    required EvaluatedBadge badge,
    required bool isSealed,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0xD607090A),
      builder: (_) => BadgeDetailDialog(badge: badge, isSealed: isSealed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final isLockedVisual = !badge.unlocked && !isSealed;

    Widget art = _BadgeArtworkFrame(
      artIndex: badge.spec.artIndex,
      isSealed: isSealed,
      questionFontSize: 42,
    );
    if (isLockedVisual) {
      art = Opacity(
        opacity: 0.65,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(_lockedGrayscaleMatrix),
          child: art,
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Container(
          key: const Key('badge-detail-dialog'),
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border.all(color: palette.borderStrong, width: 2),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.accent,
                offset: const Offset(6, 6),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: palette.borderStrong, width: 1.5),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        badge.spec.hidden ? '隐藏观影徽章 · 典藏版画' : '观影徽章 · 典藏版画',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const Key('badge-detail-close'),
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          '✕',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 196,
                      height: 196,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: palette.borderStrong,
                          width: 2,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: palette.accent,
                            offset: const Offset(5, 5),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: art,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isSealed ? '？？？ · 隐藏档案' : badge.spec.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSealed
                          ? 'SEALED · 神秘隐藏成就'
                          : (badge.unlocked
                                ? 'UNLOCKED · ${badge.unlockedDateLabel ?? '已解锁'}'
                                : 'LOCKED · 尚未达成'),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isSealed
                          ? (badge.spec.clue ?? '线索：继续探索放映室深处的秘密')
                          : badge.spec.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
