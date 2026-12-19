import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/daos/session_dao.dart';
import '../engine/sleep_guard_storage.dart';

/// 防睡着检测核对弹窗的结果
@immutable
class SleepGuardResolution {
  const SleepGuardResolution({
    required this.corrected,
    required this.finalWallDurationSec,
  });

  final bool corrected;
  final int finalWallDurationSec;
}

/// 防睡着检测核对弹窗（严格遵循版画风格：零圆角、2px 锐利边框、6px 主题色硬阴影）
class SleepGuardDialog extends StatelessWidget {
  const SleepGuardDialog({
    super.key,
    required this.record,
    required this.onApplyCorrection,
    required this.onKeepOriginal,
  });

  final PendingSleepGuard record;
  final ValueChanged<int> onApplyCorrection;
  final VoidCallback onKeepOriginal;

  static Future<SleepGuardResolution?> show({
    required BuildContext context,
    required PendingSleepGuard record,
    required SessionDao sessionDao,
    required SleepGuardStorage storage,
  }) {
    return showDialog<SleepGuardResolution>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xD607090A),
      builder: (dialogContext) {
        return SleepGuardDialog(
          record: record,
          onApplyCorrection: (targetWallSec) async {
            final safeWall = targetWallSec.clamp(1, record.wallDurationSec);
            final safeMedia = (safeWall * record.playbackSpeed).round().clamp(
              1,
              8640000,
            );
            final correctedEnd = record.startTimeUtc.add(
              Duration(seconds: safeWall),
            );
            await sessionDao.correctSessionEndTime(
              sessionId: record.sessionId,
              correctedEndTime: correctedEnd,
              correctedWallDurationSec: safeWall,
              correctedMediaDurationSec: safeMedia,
            );
            await storage.clearPending();
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop(
                SleepGuardResolution(
                  corrected: true,
                  finalWallDurationSec: safeWall,
                ),
              );
            }
          },
          onKeepOriginal: () async {
            await storage.clearPending();
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop(
                SleepGuardResolution(
                  corrected: false,
                  finalWallDurationSec: record.wallDurationSec,
                ),
              );
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final quickTrims = <int>[30, 60, 90]
        .where((min) => record.wallDurationSec > min * 60 + 60)
        .toList(growable: false);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          key: const Key('sleep-guard-dialog'),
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
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  ReelStar(size: 11, color: palette.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SLEEP GUARD · 防睡着检测',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '核对放映结束时间',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '检测到《${record.mediaTitle}》连续放映超过阈值且无任何屏幕触控，是否中途已入睡？',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  border: Border.all(color: palette.line, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _InfoLine(
                      label: '剧目 / 集数',
                      value: record.episodeLabel.isEmpty
                          ? record.mediaTitle
                          : '${record.mediaTitle} · ${record.episodeLabel}',
                    ),
                    const SizedBox(height: 4),
                    _InfoLine(
                      label: '已记录区间',
                      value:
                          '${DurationFormatter.formatClockTime(record.startTimeUtc)} - '
                          '${DurationFormatter.formatClockTime(record.recordedEndTimeUtc)}',
                    ),
                    const SizedBox(height: 4),
                    _InfoLine(
                      label: '已记录物理耗时',
                      value: DurationFormatter.formatHms(
                        record.wallDurationSec,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _InfoLine(
                      label: '最后触控时间',
                      value: DurationFormatter.formatClockTime(
                        record.lastInteractionUtc,
                      ),
                      accentValue: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                key: const Key('sleep-guard-apply-last-touch'),
                onTap: () => onApplyCorrection(record.suggestedWallDurationSec),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  color: palette.accent,
                  alignment: Alignment.center,
                  child: Text(
                    '按最后触控修正为 ${DurationFormatter.formatHms(record.suggestedWallDurationSec)}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFEAE5DA),
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (quickTrims.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  children: quickTrims
                      .map((minutes) {
                        final trimmed = record.wallDurationSec - minutes * 60;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: minutes == quickTrims.last ? 0 : 6,
                            ),
                            child: GestureDetector(
                              onTap: () => onApplyCorrection(trimmed),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: palette.borderStrong,
                                    width: 1,
                                  ),
                                  color: palette.bg,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '减去 ${minutes}m',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10.5,
                                    color: palette.text,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: 8),
              GestureDetector(
                key: const Key('sleep-guard-keep-original'),
                onTap: onKeepOriginal,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: palette.borderStrong, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '全程清醒 · 保留原纪录',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: palette.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.accentValue = false,
  });

  final String label;
  final String value;
  final bool accentValue;

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            color: palette.bronze,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accentValue ? palette.accent : palette.text,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
