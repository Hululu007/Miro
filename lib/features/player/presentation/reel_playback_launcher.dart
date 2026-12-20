import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/media_meta.dart';
import '../../sources/models/source_models.dart';
import '../../sync/providers/sync_providers.dart';
import 'action_clapper_overlay.dart';
import 'reel_player_screen.dart';

/// 统一放映启动器：查询 TAKE 遍数 -> 弹出「ACTION」场记板 OverlayEntry -> 无缝幕布入画至播放页
class ReelPlaybackLauncher {
  const ReelPlaybackLauncher._();

  static Future<PlayerArchiveResult?> launch({
    required BuildContext context,
    required WidgetRef ref,
    required MediaItem item,
    String? initialStreamUrl,
    List<SourceEpisode> initialEpisodes = const <SourceEpisode>[],
    int initialEpisodeIndex = 0,
  }) async {
    if (ActionClapperOverlay.isShowing) return null;

    final sessionDao = ref.read(sessionDaoProvider);
    final manualClapper = ref.read(appearanceControllerProvider).manualClapper;
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final palette = context.reelPalette;

    final takeCount = await sessionDao.getLatestTakeCount(item.id);
    if (!context.mounted) return null;

    final meta = MediaMeta.parse(item.metaJson);
    final launchTime = DateTime.now();
    final data = ActionClapperData(
      title: item.title,
      episodeBadge: meta.resolveEpisodeBadge(item.currentEpisode),
      episodeTitle: item.currentEpTitle,
      takeCount: takeCount,
      startTime: launchTime,
    );

    Future<PlayerArchiveResult?>? routeFuture;
    final snapped = await ActionClapperOverlay.show(
      context: context,
      data: data,
      manualClapper: manualClapper,
      onCurtainClosed: () {
        if (!navigator.mounted) return;
        routeFuture = navigator.push<PlayerArchiveResult>(
          PageRouteBuilder<PlayerArchiveResult>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: const Duration(milliseconds: 180),
            pageBuilder: (_, _, _) => ReelPlayerScreen(
              mediaItem: item,
              takeCount: takeCount,
              launchTime: launchTime,
              initialStreamUrl: initialStreamUrl,
              initialEpisodes: initialEpisodes,
              initialEpisodeIndex: initialEpisodeIndex,
            ),
          ),
        );
      },
    );

    if (!snapped || routeFuture == null) return null;
    final result = await routeFuture;
    if (result != null) {
      unawaited(
        ref
            .read(cloudSyncControllerProvider.notifier)
            .markDirtyAndSilentPush('player_archive_${item.id}'),
      );
    }
    if (result != null && messenger != null && messenger.mounted) {
      final elapsedStr = DurationFormatter.formatHms(
        result.totalWallDurationSec,
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: palette.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
              side: BorderSide(color: palette.accent, width: 1.2),
            ),
            duration: const Duration(seconds: 3),
            content: Row(
              children: <Widget>[
                ReelStar(size: 11, color: palette.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.totalWallDurationSec > 0
                        ? '放映归档完成 ·《${result.mediaTitle}》物理耗时 $elapsedStr'
                        : '已退出《${result.mediaTitle}》放映 · 进度已同步',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: palette.paper,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
    return result;
  }
}
