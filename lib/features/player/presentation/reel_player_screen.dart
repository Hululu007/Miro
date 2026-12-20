import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../app/reel_shell.dart';
import '../../../core/theme/reel_palette.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/widgets/print_poster_art.dart';
import '../../../core/widgets/reel_star.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../../data/db/models/db_enums.dart';
import '../../../data/db/models/media_meta.dart';
import '../../sources/models/source_models.dart';
import '../../sources/presentation/webview_sniffer_screen.dart';
import '../../sync/providers/sync_providers.dart';
import '../engine/reel_media_engine.dart';
import '../engine/sleep_guard_storage.dart';
import '../engine/watch_timer_engine.dart';
import 'shutter_note_dialog.dart';
import 'sleep_guard_dialog.dart';
import 'source_switcher_dialog.dart';

/// 结束放映归档摘要（返回给调用方提示用户）
@immutable
class PlayerArchiveResult {
  const PlayerArchiveResult({
    required this.mediaTitle,
    required this.totalWallDurationSec,
    required this.totalMediaDurationSec,
    required this.settledSlicesCount,
    required this.lastPositionSec,
  });

  final String mediaTitle;
  final int totalWallDurationSec;
  final int totalMediaDurationSec;
  final int settledSlicesCount;
  final int lastPositionSec;
}

/// 放映室实时精确计时播放页
///
/// 视觉布局严格对齐 `docs/prototype.html` lines 1540–1599：
/// - 顶栏：呼吸闪烁 REC 红灯 + 剧目/集数 + 结束放映并归档按钮
/// - 主银幕：16:9 锐利边框（优先渲染 media_kit 视频画面，无直链时呈现剧场版画预览幕与可交互进度条）
/// - 三栏等宽遥测条：START 开拍时间 / PHYSICAL 物理耗时（含片内推进）/ SPEED 倍速
/// - 底栏：暂停/继续 + 切换倍速 + 无缝切源 + ✦ 快门笔记
class ReelPlayerScreen extends ConsumerStatefulWidget {
  const ReelPlayerScreen({
    super.key,
    required this.mediaItem,
    required this.takeCount,
    required this.launchTime,
    this.initialStreamUrl,
    this.initialEpisodes = const <SourceEpisode>[],
    this.initialEpisodeIndex = 0,
    this.sliceIdleThreshold = const Duration(minutes: 10),
    this.sleepDetectionThreshold = const Duration(minutes: 150),
  });

  final MediaItem mediaItem;
  final int takeCount;
  final DateTime launchTime;
  final String? initialStreamUrl;
  final List<SourceEpisode> initialEpisodes;
  final int initialEpisodeIndex;
  final Duration sliceIdleThreshold;
  final Duration sleepDetectionThreshold;

  @override
  ConsumerState<ReelPlayerScreen> createState() => _ReelPlayerScreenState();
}

class _ReelPlayerScreenState extends ConsumerState<ReelPlayerScreen>
    with WidgetsBindingObserver {
  static const List<double> _speedOptions = <double>[1.0, 1.25, 1.5, 2.0];
  static const Color _screenBg = Color(0xFF0C1012);
  static const Color _paper = Color(0xFFEAE5DA);

  late final ReelMediaEngine _engine;
  late final WatchTimerEngine _timerEngine;
  late final MediaMeta _meta;

  StreamSubscription<ReelPlaybackSnapshot>? _engineSub;
  Timer? _tickTimer;
  Timer? _shutterFlashTimer;

  ReelPlaybackSnapshot _snapshot = const ReelPlaybackSnapshot();
  List<VideoSource> _sources = const <VideoSource>[];
  String? _activeSourceId;
  String _activeSourceName = 'OPEN-SOURCE STREAM · MPV CORE';
  List<SourceEpisode> _episodes = const <SourceEpisode>[];
  int _episodeIndex = 0;

  bool _recBlinkOn = true;
  bool _shutterFlashVisible = false;
  bool _finishing = false;
  bool _notesExpanded = false;
  bool _sleepDialogOpen = false;
  bool _fullscreen = false;
  bool _fsControlsVisible = true;
  Timer? _fsHideTimer;
  int _speedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _meta = MediaMeta.parse(widget.mediaItem.metaJson);
    _engine = ref.read(reelMediaEngineFactoryProvider)();

    final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
    final logicalWidth = view != null
        ? view.physicalSize.width / view.devicePixelRatio
        : 390.0;
    final deviceType = logicalWidth >= ReelShell.ipadBreakpoint
        ? ReelDeviceType.ipad
        : ReelDeviceType.androidPhone;

    _timerEngine = WatchTimerEngine(
      mediaId: widget.mediaItem.id,
      mediaTitle: widget.mediaItem.title,
      episodeNum: widget.mediaItem.currentEpisode,
      episodeLabel: _meta.resolveEpisodeBadge(widget.mediaItem.currentEpisode),
      episodeTitle: widget.mediaItem.currentEpTitle,
      rewatchCount: widget.takeCount < 1 ? 1 : widget.takeCount,
      deviceType: deviceType,
      sliceIdleThreshold: widget.sliceIdleThreshold,
      sleepDetectionThreshold: widget.sleepDetectionThreshold,
      clock: () => DateTime.now().toUtc(),
      onSliceSettled: _persistSettledSlice,
      onSleepSuspected: _handleSleepSuspected,
    );

    _engineSub = _engine.stream.listen(_onEngineSnapshot);
    _initPlaybackAndSources();

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _timerEngine.onTick();
      setState(() {
        _recBlinkOn = _timerEngine.state.isCounting ? !_recBlinkOn : false;
      });
    });
  }

  Future<void> _initPlaybackAndSources() async {
    final startPos = Duration(
      seconds: widget.mediaItem.lastPositionSec.clamp(0, 86400),
    );
    final defaultDuration = _resolveFallbackDuration();

    try {
      final enabledSources = await ref
          .read(sourceDaoProvider)
          .getEnabledSources();
      if (mounted && enabledSources.isNotEmpty) {
        setState(() {
          _sources = enabledSources;
          _activeSourceId = enabledSources.first.sourceId;
          _activeSourceName = enabledSources.first.name;
        });
      }
    } catch (_) {}

    var url = widget.initialStreamUrl?.trim() ?? '';
    if (widget.initialEpisodes.isNotEmpty) {
      _episodes = widget.initialEpisodes;
      final idx = widget.initialEpisodeIndex;
      _episodeIndex = (idx >= 0 && idx < _episodes.length) ? idx : 0;
    } else if (_meta.episodes.isNotEmpty) {
      _episodes = _meta.episodes
          .map((e) => SourceEpisode(label: e.label, streamUrl: e.url))
          .toList(growable: false);
    }

    // 继续观看没有带直链：优先用上次看过的源与分集直链，没有再按片名现找
    if (url.isEmpty) {
      if (_episodes.isNotEmpty) {
        var idx = widget.mediaItem.currentEpisode - 1;
        if (idx < 0 || idx >= _episodes.length) idx = 0;
        _episodeIndex = idx;
        url = _episodes[idx].streamUrl;
        final meta = _meta;
        _activeSourceId = meta.sourceId;
        if (meta.sourceName != null && meta.sourceName!.isNotEmpty) {
          _activeSourceName = meta.sourceName!;
        }
      }
    }
    if (url.isEmpty) {
      final hit = await _resolveAutoSource();
      if (hit != null && mounted) {
        if (hit.episodes.isNotEmpty) {
          _episodes = hit.episodes;
          var idx = widget.mediaItem.currentEpisode - 1;
          if (idx < 0 || idx >= _episodes.length) idx = 0;
          _episodeIndex = idx;
          url = _episodes[idx].streamUrl;
        } else {
          url = hit.streamUrl?.trim() ?? '';
        }
        setState(() {
          _activeSourceId = hit.sourceId;
          _activeSourceName = hit.sourceName;
        });
        // 记住这次找到的源，下次继续观看直接复用
        final savedMeta = _meta.copyWith(
          sourceId: hit.sourceId,
          sourceName: hit.sourceName,
          episodes: hit.episodes.isNotEmpty
              ? hit.episodes
                    .map((e) => MediaEpisode(label: e.label, url: e.streamUrl))
                    .toList(growable: false)
              : <MediaEpisode>[
                  MediaEpisode(
                    label: hit.episodeLabel,
                    url: hit.streamUrl?.trim() ?? '',
                  ),
                ],
        );
        unawaited(
          ref
              .read(mediaDaoProvider)
              .upsertMedia(
                widget.mediaItem
                    .toCompanion(false)
                    .copyWith(
                      metaJson: Value(savedMeta.toJsonString()),
                      currentEpisode: Value(
                        _episodes.isNotEmpty ? _episodeIndex + 1 : 1,
                      ),
                      currentEpTitle: Value(
                        hit.episodes.isNotEmpty
                            ? hit.episodes[_episodeIndex].label
                            : widget.mediaItem.currentEpTitle,
                      ),
                      updatedAt: Value(DateTime.now().toUtc()),
                    ),
              ),
        );
      }
    }

    if (url.isNotEmpty) {
      await _engine.openStream(url, startAt: startPos, autoPlay: true);
    } else {
      await _engine.startPreviewMode(
        startAt: startPos,
        defaultDuration: defaultDuration,
        autoPlay: true,
      );
    }
  }

  /// 按片名自动找一条能直接起播的源（优先标题完全一致的直链/多集源）
  Future<SourceSearchResult?> _resolveAutoSource() async {
    try {
      final hits = await ref
          .read(sourceAggregatorProvider)
          .searchAllEnabled(widget.mediaItem.title);
      final playable = hits
          .where((h) => h.isDirectPlayable || h.episodes.isNotEmpty)
          .toList(growable: false);
      if (playable.isEmpty) return null;
      final exact = playable.where(
        (h) => h.title.trim() == widget.mediaItem.title.trim(),
      );
      return exact.isNotEmpty ? exact.first : playable.first;
    } catch (_) {
      return null;
    }
  }

  Future<void> _openEpisodePicker() async {
    _onUserTouch();
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: context.reelPalette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                '选集 · ${_episodes.length} 集',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: ctx.reelPalette.bronze,
                ),
              ),
            ),
            ...List<Widget>.generate(
              _episodes.length,
              (i) => ListTile(
                dense: true,
                selected: i == _episodeIndex,
                title: Text(
                  _episodes[i].label,
                  style: TextStyle(
                    color: i == _episodeIndex
                        ? ctx.reelPalette.accent
                        : ctx.reelPalette.text,
                    fontWeight: i == _episodeIndex
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(i),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || picked == _episodeIndex || !mounted) return;
    final ep = _episodes[picked];
    setState(() => _episodeIndex = picked);
    await _engine.openStream(
      ep.streamUrl,
      startAt: Duration.zero,
      autoPlay: true,
    );
    final dao = ref.read(mediaDaoProvider);
    final item = await dao.getById(widget.mediaItem.id);
    if (item != null) {
      await dao.upsertMedia(
        item
            .toCompanion(false)
            .copyWith(
              currentEpisode: Value(picked + 1),
              currentEpTitle: Value(ep.label),
              status: Value(MediaStatus.watching.dbValue),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
      );
    }
    if (mounted) _showBanner('已切到 ${ep.label}');
  }

  Duration _resolveFallbackDuration() {
    if (widget.mediaItem.category == MediaCategories.movie) {
      return const Duration(minutes: 90);
    }
    if (widget.mediaItem.category == MediaCategories.dramaCn) {
      return const Duration(minutes: 45);
    }
    return const Duration(minutes: 24);
  }

  void _onEngineSnapshot(ReelPlaybackSnapshot snap) {
    _timerEngine.setPlaybackSpeed(snap.rate);
    _timerEngine.updatePlaybackState(
      playing: snap.isPlaying,
      buffering: snap.isBuffering,
    );
    if (!mounted) return;
    setState(() {
      _snapshot = snap;
      if (!_timerEngine.state.isCounting) {
        _recBlinkOn = false;
      }
    });
  }

  Future<void> _toggleFullscreen() async {
    _onUserTouch();
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    if (next) {
      _fsControlsVisible = true;
      _startFsHideTimer();
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _fsHideTimer?.cancel();
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _startFsHideTimer() {
    _fsHideTimer?.cancel();
    _fsHideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _fullscreen) {
        setState(() => _fsControlsVisible = false);
      }
    });
  }

  /// 全屏下点一下：控件显示/隐藏切换（像普通播放器）
  void _onFsTap() {
    _onUserTouch();
    final nextVisible = !_fsControlsVisible;
    setState(() => _fsControlsVisible = nextVisible);
    if (nextVisible) _startFsHideTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timerEngine.onAppLifecycleChanged(state);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _persistSettledSlice(WatchSessionSlice slice) async {
    try {
      await ref.read(sessionDaoProvider).appendSession(slice.toCompanion());
      await _syncMediaProgress(positionSec: _snapshot.position.inSeconds);
    } catch (_) {}
  }

  Future<void> _handleSleepSuspected(PendingSleepGuard record) async {
    try {
      await ref.read(sleepGuardStorageProvider).savePending(record);
    } catch (_) {}
  }

  Future<void> _maybePromptSleepGuardOnWake() async {
    if (_sleepDialogOpen || !mounted) return;
    final storage = ref.read(sleepGuardStorageProvider);
    final pending = storage.readPending();
    if (pending == null || pending.mediaId != widget.mediaItem.id) return;

    // 仅在场次已落库或用户从疑似睡着状态唤醒触碰屏幕时核对
    final stored = await ref
        .read(sessionDaoProvider)
        .getById(pending.sessionId);
    if (stored == null || !mounted) return;

    _sleepDialogOpen = true;
    await SleepGuardDialog.show(
      context: context,
      record: pending,
      sessionDao: ref.read(sessionDaoProvider),
      storage: storage,
    );
    _sleepDialogOpen = false;
  }

  Future<void> _syncMediaProgress({required int positionSec}) async {
    final currentStatus = MediaStatus.fromDb(widget.mediaItem.status);
    final nextStatus =
        currentStatus == MediaStatus.wishlist ||
            currentStatus == MediaStatus.browsed
        ? MediaStatus.watching
        : null;
    await ref
        .read(mediaDaoProvider)
        .updatePlaybackProgress(
          mediaId: widget.mediaItem.id,
          currentEpisode: widget.mediaItem.currentEpisode,
          currentEpTitle: widget.mediaItem.currentEpTitle,
          lastPositionSec: positionSec < 0 ? 0 : positionSec,
          status: nextStatus,
        );
  }

  void _onUserTouch() {
    final wasSleepSuspected = _timerEngine.state.sleepSuspected;
    _timerEngine.recordUserInteraction();
    if (wasSleepSuspected) {
      _maybePromptSleepGuardOnWake();
    }
  }

  Future<void> _togglePlayPause() async {
    _onUserTouch();
    if (_snapshot.isPlaying) {
      await _engine.pause();
    } else {
      await _engine.play();
    }
  }

  Future<void> _cycleSpeed() async {
    _onUserTouch();
    _speedIndex = (_speedIndex + 1) % _speedOptions.length;
    final nextRate = _speedOptions[_speedIndex];
    await _engine.setRate(nextRate);
    _showBanner(
      '倍速 ${nextRate.toStringAsFixed(nextRate == 1.25 ? 2 : 1)}x · 物理耗时独立精确统计',
    );
  }

  Future<void> _openSourceSwitcher() async {
    _onUserTouch();
    final preservedPosition = _snapshot.position;
    final wasPlaying = _snapshot.isPlaying;

    final selection = await SourceSwitcherDialog.show(
      context: context,
      sources: _sources,
      activeSourceId: _activeSourceId,
      currentPositionSec: preservedPosition.inSeconds,
      currentStreamUrl: _snapshot.streamUrl,
      mediaTitle: widget.mediaItem.title,
      onSearchSources: () => ref
          .read(sourceAggregatorProvider)
          .searchAllEnabled(widget.mediaItem.title),
      onOpenSniffer: () => WebViewSnifferScreen.open(
        context: context,
        initialUrl:
            'https://www.google.com/search?q=${Uri.encodeQueryComponent(widget.mediaItem.title)}',
        title: widget.mediaItem.title,
      ),
      onSniffHit: (hit) async {
        final resolvedUrl = await ref
            .read(sourceAggregatorProvider)
            .resolvePlayPageForHit(hit);
        if (!mounted) return null;
        return WebViewSnifferScreen.open(
          context: context,
          initialUrl: resolvedUrl.isNotEmpty
              ? resolvedUrl
              : (hit.pageUrl ?? 'https://example.com'),
          title: hit.title,
          headers: hit.headers,
        );
      },
    );
    if (selection == null || !mounted) return;

    setState(() {
      _activeSourceId = selection.sourceId;
      _activeSourceName = selection.sourceName;
    });

    if (selection.streamUrl != null && selection.streamUrl!.trim().isNotEmpty) {
      await _engine.openStream(
        selection.streamUrl!,
        startAt: preservedPosition,
        autoPlay: wasPlaying,
      );
    } else {
      await _engine.startPreviewMode(
        startAt: preservedPosition,
        defaultDuration: _snapshot.duration > Duration.zero
            ? _snapshot.duration
            : _resolveFallbackDuration(),
        autoPlay: wasPlaying,
      );
    }
    _showBanner(
      '已切换至 ${selection.sourceName} · 保留进度 ${DurationFormatter.formatHms(preservedPosition.inSeconds)}',
    );
  }

  Future<void> _captureShutterNote() async {
    _onUserTouch();
    HapticFeedback.lightImpact();

    final frozenPositionSec = _snapshot.position.inSeconds;
    final episodeBadge = _meta.resolveEpisodeBadge(
      widget.mediaItem.currentEpisode,
    );

    // 触发剧场快门微闪反馈
    _shutterFlashTimer?.cancel();
    setState(() {
      _shutterFlashVisible = true;
    });
    _shutterFlashTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted) {
        setState(() {
          _shutterFlashVisible = false;
        });
      }
    });

    // 若已挂载真实视频流，截取画面并落盘，随后由独立异步队列压缩为 WebP (1080px/q75) 加密上传至 R2
    String? snapshotPath;
    final rawShot = await _engine.takeScreenshot();
    if (rawShot != null && rawShot.isNotEmpty) {
      snapshotPath = await _saveLocalSnapshot(rawShot);
    }

    if (!mounted) return;
    final noteText = await ShutterNoteDialog.show(
      context: context,
      mediaTitle: widget.mediaItem.title,
      episodeBadge: episodeBadge,
      mediaTimestampSec: frozenPositionSec,
      hasSnapshot: snapshotPath != null,
    );
    if (noteText == null || !mounted) return;

    final noteId = const Uuid().v4();
    await ref
        .read(noteDaoProvider)
        .addNote(
          TimestampNotesCompanion.insert(
            noteId: noteId,
            mediaId: widget.mediaItem.id,
            episodeNum: Value(widget.mediaItem.currentEpisode),
            mediaTimestampSec: frozenPositionSec,
            noteText: noteText,
            snapshotPath: Value(snapshotPath),
            createdAt: DateTime.now().toUtc(),
          ),
        );
    final syncController = ref.read(cloudSyncControllerProvider.notifier);
    unawaited(syncController.markDirtyAndSilentPush('note_$noteId'));
    if (snapshotPath != null) {
      unawaited(
        syncController.enqueueSnapshotUpload(
          noteId: noteId,
          localPath: snapshotPath,
        ),
      );
    }
    _showBanner(
      '已封存快门笔记 · 时间戳 ${DurationFormatter.formatHms(frozenPositionSec)}',
    );
  }

  Future<String?> _saveLocalSnapshot(Uint8List bytes) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final snapDir = Directory(p.join(dir.path, 'reellog_snapshots'));
      if (!await snapDir.exists()) {
        await snapDir.create(recursive: true);
      }
      final filePath = p.join(snapDir.path, 'shot_${const Uuid().v4()}.png');
      await File(filePath).writeAsBytes(bytes, flush: true);
      return filePath;
    } catch (_) {
      return null;
    }
  }

  Future<void> _finishAndArchive() async {
    if (_finishing) return;
    _finishing = true;
    _tickTimer?.cancel();

    try {
      await _engine.pause();
    } catch (_) {}

    final finalSlice = _timerEngine.finishAndSettle();
    if (finalSlice != null) {
      // onSliceSettled 已异步写入，此处等待一次显式幂等插入确保返回前落盘
      await ref
          .read(sessionDaoProvider)
          .appendSession(finalSlice.toCompanion());
    }
    final lastPosSec = _snapshot.position.inSeconds;
    await _syncMediaProgress(positionSec: lastPosSec);

    final timerState = _timerEngine.state;
    final result = PlayerArchiveResult(
      mediaTitle: widget.mediaItem.title,
      totalWallDurationSec: timerState.totalWallDurationSec,
      totalMediaDurationSec: timerState.totalMediaDurationSec,
      settledSlicesCount: timerState.settledSlicesCount,
      lastPositionSec: lastPosSec,
    );

    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  void _showBanner(String message) {
    if (!mounted) return;
    final palette = context.reelPalette;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF0E1315),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: palette.accent, width: 1.5),
          ),
          duration: const Duration(seconds: 2),
          content: Row(
            children: <Widget>[
              ReelStar(size: 11, color: palette.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: _paper,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  void dispose() {
    _fsHideTimer?.cancel();
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    WidgetsBinding.instance.removeObserver(this);
    _tickTimer?.cancel();
    _shutterFlashTimer?.cancel();
    _engineSub?.cancel();
    unawaited(_engine.dispose());
    super.dispose();
  }

  String _statusHeadline(WatchTimerState timerState) {
    if (timerState.isBuffering) return '缓冲中 · 计时暂停';
    if (!timerState.isPlaying) return '已暂停 · 计时挂起';
    return '放映中 · 精确计时运行';
  }

  String _formatRate(double rate) {
    if ((rate - 1.25).abs() < 0.01) return '1.25x';
    return '${rate.toStringAsFixed(1)}x';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.reelPalette;
    final appearance = ref.watch(appearanceControllerProvider);
    final notesAsync = ref.watch(_mediaNotesProvider(widget.mediaItem.id));
    final notes = notesAsync.value ?? const <TimestampNote>[];
    final timerState = _timerEngine.state;
    final epBadge = _meta.resolveEpisodeBadge(widget.mediaItem.currentEpisode);
    final epLine =
        widget.mediaItem.currentEpTitle != null &&
            widget.mediaItem.currentEpTitle!.trim().isNotEmpty
        ? '$epBadge · ${widget.mediaItem.currentEpTitle!.trim()}'
        : epBadge;
    final videoWidget = _engine.buildVideoWidget();
    final isWide = MediaQuery.sizeOf(context).width >= ReelShell.ipadBreakpoint;

    if (_fullscreen) {
      final fullVideo = _engine.buildVideoWidget();
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _toggleFullscreen();
        },
        child: Scaffold(
          key: const Key('reel-player-fullscreen'),
          backgroundColor: const Color(0xFF000000),
          body: GestureDetector(
            key: const Key('player-fullscreen-surface'),
            behavior: HitTestBehavior.opaque,
            onTap: _onFsTap,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child:
                      fullVideo ??
                      Center(
                        child: Text(
                          '当前为预览幕 · 请从找源选择可播放线路',
                          style: TextStyle(color: palette.bronze, fontSize: 12),
                        ),
                      ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !_fsControlsVisible,
                    child: AnimatedOpacity(
                      opacity: _fsControlsVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Stack(
                        children: <Widget>[
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.only(
                                top: 10,
                                bottom: 10,
                                left: 14,
                                right: 12,
                              ),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[
                                    Color(0x99000000),
                                    Color(0x00000000),
                                  ],
                                ),
                              ),
                              child: SafeArea(
                                bottom: false,
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        '${widget.mediaItem.title} · $epBadge',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: _paper,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      key: const Key('player-fullscreen-exit'),
                                      onTap: _toggleFullscreen,
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        color: const Color(0x660C1012),
                                        child: Icon(
                                          Icons.fullscreen_exit,
                                          size: 22,
                                          color: _paper,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.only(
                                left: 14,
                                right: 14,
                                bottom: 8,
                                top: 8,
                              ),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: <Color>[
                                    Color(0xB3000000),
                                    Color(0x00000000),
                                  ],
                                ),
                              ),
                              child: SafeArea(
                                top: false,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          DurationFormatter.formatHms(
                                            _snapshot.position.inSeconds,
                                          ),
                                          key: const Key(
                                            'player-fullscreen-position',
                                          ),
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            color: _paper,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _PlaybackProgressBar(
                                            position: _snapshot.position,
                                            duration: _snapshot.duration,
                                            notes: notes,
                                            accent: palette.accent,
                                            bronze: palette.bronze,
                                            onSeek: (target) {
                                              _onUserTouch();
                                              _engine.seek(target);
                                              _startFsHideTimer();
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          DurationFormatter.formatHms(
                                            _snapshot.duration.inSeconds,
                                          ),
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            color: _paper,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _finishAndArchive();
        }
      },
      child: Listener(
        onPointerDown: (_) => _onUserTouch(),
        child: Scaffold(
          key: const Key('reel-player-screen'),
          backgroundColor: _screenBg,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                // 1. 顶栏：REC 呼吸灯 + 片名集数 + 结束放映并归档
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _paper.withValues(alpha: 0.22),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      // REC 状态灯（严格对齐 prototype.html `.rec-lamp`）
                      Container(
                        key: const Key('player-rec-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: timerState.isCounting
                                ? palette.accent
                                : palette.bronze,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 120),
                              opacity: timerState.isCounting
                                  ? (_recBlinkOn ? 1.0 : 0.2)
                                  : 0.25,
                              child: Container(
                                key: const Key('player-rec-lamp'),
                                width: 8,
                                height: 8,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              timerState.isBuffering ? 'BUF' : 'REC',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: timerState.isCounting
                                    ? palette.accent
                                    : palette.bronze,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              widget.mediaItem.title,
                              key: const Key('player-title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'serif',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: _paper,
                              ),
                            ),
                            Text(
                              epLine,
                              key: const Key('player-episode'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                color: palette.bronze,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        key: const Key('player-finish-button'),
                        onTap: _finishAndArchive,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          color: palette.accent,
                          child: const Text(
                            '结束放映并归档',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: _paper,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. 主放映区 + 三栏精确遥测条 + 可展开笔记条
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 32 : 16,
                      vertical: 16,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isWide ? 680 : 520,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            // 16:9 银幕画框
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Container(
                                key: const Key('player-viewport'),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF080A0B),
                                  border: Border.all(
                                    color: _shutterFlashVisible
                                        ? palette.accent
                                        : _paper,
                                    width: 1.5,
                                  ),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: <Widget>[
                                    if (videoWidget != null)
                                      videoWidget
                                    else ...<Widget>[
                                      Opacity(
                                        opacity: 0.42,
                                        child: PrintPosterArt(
                                          title: widget.mediaItem.title,
                                          subtitle: epBadge,
                                          posterUrl: widget.mediaItem.posterUrl,
                                          posterKey: _meta.posterKey,
                                          applyPrintFilter:
                                              appearance.posterPrintFilter,
                                        ),
                                      ),
                                      Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xB30C1012,
                                                  ),
                                                  border: Border.all(
                                                    color: palette.bronze,
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Text(
                                                  _activeSourceName,
                                                  key: const Key(
                                                    'player-source-badge',
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 9,
                                                    letterSpacing: 1.2,
                                                    color: palette.bronze,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                _statusHeadline(timerState),
                                                key: const Key(
                                                  'player-status-text',
                                                ),
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontFamily: 'serif',
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w700,
                                                  color: _paper,
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              Text(
                                                '真实物理耗时与倍速影片进度双轨记录',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 10,
                                                  color: palette.bronze,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],

                                    // 快门按下瞬间白色极简边框闪光
                                    if (_shutterFlashVisible)
                                      IgnorePointer(
                                        child: ColoredBox(
                                          color: _paper.withValues(alpha: 0.16),
                                        ),
                                      ),

                                    // 底部片内时间进度条 + 快门笔记刻点
                                    // 全屏键
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: GestureDetector(
                                        key: const Key('player-fullscreen-btn'),
                                        onTap: _toggleFullscreen,
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          color: const Color(0xA60C1012),
                                          child: Icon(
                                            Icons.fullscreen,
                                            size: 20,
                                            color: _paper,
                                          ),
                                        ),
                                      ),
                                    ),

                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: _PlaybackProgressBar(
                                        position: _snapshot.position,
                                        duration: _snapshot.duration,
                                        notes: notes,
                                        accent: palette.accent,
                                        bronze: palette.bronze,
                                        onSeek: (target) {
                                          _onUserTouch();
                                          _engine.seek(target);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 14),

                            // 三栏等宽遥测条（精确对齐 prototype.html lines 1574–1587）
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: _paper.withValues(alpha: 0.28),
                                  width: 1,
                                ),
                              ),
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Expanded(
                                      child: _TelemetryCell(
                                        label: 'START · 开拍',
                                        value:
                                            DurationFormatter.formatClockTime(
                                              widget.launchTime,
                                            ),
                                        valueKey: const Key('player-start-val'),
                                        labelColor: palette.bronze,
                                        valueColor: _paper,
                                        rightBorder: true,
                                      ),
                                    ),
                                    Expanded(
                                      child: _TelemetryCell(
                                        label: 'PHYSICAL · 物理耗时',
                                        value: DurationFormatter.formatHms(
                                          timerState.totalWallDurationSec,
                                        ),
                                        subLabel:
                                            '片内 ${DurationFormatter.formatHms(timerState.totalMediaDurationSec)}',
                                        valueKey: const Key(
                                          'player-elapsed-val',
                                        ),
                                        labelColor: palette.accent,
                                        valueColor: _paper,
                                        background: palette.accent.withValues(
                                          alpha: 0.14,
                                        ),
                                        rightBorder: true,
                                      ),
                                    ),
                                    Expanded(
                                      child: _TelemetryCell(
                                        label: 'SPEED · 倍速',
                                        value: _formatRate(_snapshot.rate),
                                        subLabel:
                                            timerState.settledSlicesCount > 0
                                            ? '已切片 ${timerState.settledSlicesCount}'
                                            : 'TAKE · ${widget.takeCount}',
                                        valueKey: const Key('player-speed-val'),
                                        labelColor: palette.bronze,
                                        valueColor: palette.bronze,
                                        rightBorder: false,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            if (_snapshot.errorMessage != null) ...<Widget>[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.accent.withValues(alpha: 0.14),
                                  border: Border.all(
                                    color: palette.accent,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  _snapshot.errorMessage!,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10,
                                    color: _paper,
                                  ),
                                ),
                              ),
                            ],

                            // 本片快门笔记列表（无任何装饰序号，点击可跳回对应时间戳）
                            if (notes.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 14),
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: _paper.withValues(alpha: 0.22),
                                    width: 1,
                                  ),
                                  color: const Color(0xFF101518),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    GestureDetector(
                                      key: const Key('player-notes-toggle'),
                                      onTap: () {
                                        _onUserTouch();
                                        setState(() {
                                          _notesExpanded = !_notesExpanded;
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: <Widget>[
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                ReelStar(
                                                  size: 9,
                                                  color: palette.accent,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'SHUTTER NOTES · 快门笔记 (${notes.length})',
                                                  style: TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 10,
                                                    letterSpacing: 1.1,
                                                    color: palette.bronze,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Text(
                                              _notesExpanded ? '收起 ▲' : '展开 ▼',
                                              style: TextStyle(
                                                fontFamily: 'monospace',
                                                fontSize: 9.5,
                                                color: palette.bronze,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (_notesExpanded) ...<Widget>[
                                      Container(
                                        height: 1,
                                        color: _paper.withValues(alpha: 0.16),
                                      ),
                                      ...notes.map((note) {
                                        final ts = DurationFormatter.formatHms(
                                          note.mediaTimestampSec,
                                        );
                                        return GestureDetector(
                                          onTap: () {
                                            _onUserTouch();
                                            _engine.seek(
                                              Duration(
                                                seconds: note.mediaTimestampSec,
                                              ),
                                            );
                                            _showBanner('已定位至快门时间戳 $ts');
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: _paper.withValues(
                                                    alpha: 0.12,
                                                  ),
                                                  width: 1,
                                                ),
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 1.5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    border: Border.all(
                                                      color: palette.accent,
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    ts,
                                                    style: TextStyle(
                                                      fontFamily: 'monospace',
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: palette.accent,
                                                      fontFeatures:
                                                          const <FontFeature>[
                                                            FontFeature.tabularFigures(),
                                                          ],
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    note.noteText,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: _paper,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. 底栏控制条：暂停/继续 + 切换倍速 + 无缝切源 + ✦ 快门笔记
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: _paper.withValues(alpha: 0.22),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          GestureDetector(
                            key: const Key('player-pause-button'),
                            onTap: _togglePlayPause,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              color: _paper,
                              child: Text(
                                _snapshot.isPlaying ? '暂停放映' : '继续放映',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF111618),
                                ),
                              ),
                            ),
                          ),
                          if (_episodes.length > 1)
                            GestureDetector(
                              key: const Key('player-episode-button'),
                              onTap: _openEpisodePicker,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: _paper.withValues(alpha: 0.6),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '选集 · ${_episodes[_episodeIndex].label}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: _paper,
                                  ),
                                ),
                              ),
                            ),
                          GestureDetector(
                            key: const Key('player-speed-button'),
                            onTap: _cycleSpeed,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: _paper, width: 1),
                              ),
                              child: const Text(
                                '切换倍速',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: _paper,
                                ),
                              ),
                            ),
                          ),
                          GestureDetector(
                            key: const Key('player-source-button'),
                            onTap: _openSourceSwitcher,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: _paper.withValues(alpha: 0.6),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                '无缝切源',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: palette.bronze,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      GestureDetector(
                        key: const Key('player-shutter-button'),
                        onTap: _captureShutterNote,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: palette.accent,
                              width: 1.2,
                            ),
                            color: palette.accent.withValues(alpha: 0.16),
                          ),
                          child: Text(
                            notes.isEmpty
                                ? '✦ 快门笔记'
                                : '✦ 快门笔记 (${notes.length})',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _paper,
                            ),
                          ),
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

final _mediaNotesProvider = StreamProvider.autoDispose
    .family<List<TimestampNote>, String>(
      (ref, mediaId) => ref.watch(noteDaoProvider).watchByMediaId(mediaId),
    );

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({
    required this.label,
    required this.value,
    this.subLabel,
    required this.valueKey,
    required this.labelColor,
    required this.valueColor,
    this.background,
    required this.rightBorder,
  });

  final String label;
  final String value;
  final String? subLabel;
  final Key valueKey;
  final Color labelColor;
  final Color valueColor;
  final Color? background;
  final bool rightBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        border: rightBorder
            ? Border(
                right: BorderSide(
                  color: const Color(0xFFEAE5DA).withValues(alpha: 0.2),
                  width: 1,
                ),
              )
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 8.5,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: valueKey,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          if (subLabel != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              subLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 8.5,
                color: const Color(0xFFEAE5DA).withValues(alpha: 0.56),
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlaybackProgressBar extends StatelessWidget {
  const _PlaybackProgressBar({
    required this.position,
    required this.duration,
    required this.notes,
    required this.accent,
    required this.bronze,
    required this.onSeek,
  });

  final Duration position;
  final Duration duration;
  final List<TimestampNote> notes;
  final Color accent;
  final Color bronze;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final totalSec = duration.inSeconds;
    final ratio = totalSec > 0
        ? (position.inSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xE60E1315),
        border: Border(
          top: BorderSide(
            color: const Color(0xFFEAE5DA).withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = constraints.maxWidth;
              void handleTapAt(double dx) {
                if (totalSec <= 0 || trackWidth <= 0) return;
                final p = (dx / trackWidth).clamp(0.0, 1.0);
                onSeek(Duration(seconds: (p * totalSec).round()));
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => handleTapAt(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => handleTapAt(d.localPosition.dx),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SizedBox(
                    height: 6,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned.fill(
                          child: ColoredBox(
                            color: const Color(0xFFEAE5DA)
                                .withValues(alpha: 0.2),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: ratio,
                          child: ColoredBox(color: accent),
                        ),
                        if (totalSec > 0)
                          ...notes.map((n) {
                            final left =
                                ((n.mediaTimestampSec / totalSec).clamp(
                                          0.0,
                                          1.0,
                                        ) *
                                        trackWidth)
                                    .clamp(0.0, trackWidth - 3);
                            return Positioned(
                              left: left,
                              top: -2,
                              bottom: -2,
                              width: 3,
                              child: const ColoredBox(color: Color(0xFFEAE5DA)),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                DurationFormatter.formatHms(position.inSeconds),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9,
                  color: bronze,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              Text(
                DurationFormatter.formatHms(totalSec),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9,
                  color: bronze,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
