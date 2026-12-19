import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart';

/// 播放器内核统一快照（屏蔽底层 libmpv 与模拟引擎差异，供计时状态机与播放页订阅）
@immutable
class ReelPlaybackSnapshot {
  const ReelPlaybackSnapshot({
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.rate = 1.0,
    this.hasActiveStream = false,
    this.streamUrl,
    this.errorMessage,
  });

  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double rate;

  /// 是否已挂载真实 media_kit 视频流（false 表示处于剧场海报预览放映态）
  final bool hasActiveStream;
  final String? streamUrl;
  final String? errorMessage;

  /// 是否处于精确计时状态机认可的「净有效放映中」状态
  bool get isActivelyCounting => isPlaying && !isBuffering;

  double get progressRatio {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  ReelPlaybackSnapshot copyWith({
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    double? rate,
    bool? hasActiveStream,
    String? streamUrl,
    bool clearStreamUrl = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ReelPlaybackSnapshot(
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      rate: rate ?? this.rate,
      hasActiveStream: hasActiveStream ?? this.hasActiveStream,
      streamUrl: clearStreamUrl ? null : (streamUrl ?? this.streamUrl),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// 放映室播放器内核抽象接口（便于在 Linux CI / 无硬件解码环境中注入可控测试替身）
abstract class ReelMediaEngine {
  ReelPlaybackSnapshot get snapshot;

  Stream<ReelPlaybackSnapshot> get stream;

  /// 打开真实媒体直链（m3u8 / mp4 / WebDAV / 本地文件），可指定起始进度以支持无缝切源
  Future<void> openStream(
    String url, {
    Duration? startAt,
    bool autoPlay = true,
  });

  /// 进入剧场预览放映态（在开源源尚未解析出直链时维持完整计时、进度、倍速与快门笔记体验）
  Future<void> startPreviewMode({
    Duration startAt = Duration.zero,
    Duration defaultDuration = const Duration(minutes: 24),
    bool autoPlay = true,
  });

  Future<void> play();

  Future<void> pause();

  Future<void> seek(Duration position);

  Future<void> setRate(double rate);

  /// 截取当前视频画面（供快门笔记可选本地留存；无画面或预览态返回 null）
  Future<Uint8List?> takeScreenshot();

  /// 构建视频画面渲染组件；预览态返回 null 由播放页呈现版画海报银幕
  Widget? buildVideoWidget({BoxFit fit = BoxFit.contain});

  Future<void> dispose();
}

/// 生产环境 media_kit (libmpv) 播放内核封装
///
/// 采用按需惰性创建 `mk.Player` 与 `VideoController`：
/// - 打开真实直链时通过 libmpv 硬解播放并实时输出 `playing`/`buffering`/`position`/`duration`/`rate` 流；
/// - 若当前影片尚未绑定直链或运行于无 libmpv 动态库的测试宿主，自动平滑运行于预览态而不崩溃。
class MediaKitReelEngine implements ReelMediaEngine {
  MediaKitReelEngine();

  final StreamController<ReelPlaybackSnapshot> _controller =
      StreamController<ReelPlaybackSnapshot>.broadcast();
  final List<StreamSubscription<dynamic>> _subs =
      <StreamSubscription<dynamic>>[];

  mk.Player? _player;
  VideoController? _videoController;
  Timer? _previewTimer;
  bool _disposed = false;
  ReelPlaybackSnapshot _snapshot = const ReelPlaybackSnapshot();

  @override
  ReelPlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<ReelPlaybackSnapshot> get stream => _controller.stream;

  void _emit(ReelPlaybackSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  bool _ensureNativePlayer() {
    if (_player != null && _videoController != null) return true;
    try {
      final player = mk.Player(
        configuration: const mk.PlayerConfiguration(title: '放映室 ReelLog'),
      );
      final videoController = VideoController(player);
      _player = player;
      _videoController = videoController;
      // 没有清晰度切换，默认拉最高码率
      try {
        final dynamic platform = player.platform;
        unawaited(platform?.setProperty('hls-bitrate', 'max') as Future<void>?);
      } catch (_) {}

      _subs.addAll(<StreamSubscription<dynamic>>[
        player.stream.playing.listen((playing) {
          _emit(_snapshot.copyWith(isPlaying: playing));
        }),
        player.stream.buffering.listen((buffering) {
          _emit(_snapshot.copyWith(isBuffering: buffering));
        }),
        player.stream.position.listen((position) {
          _emit(_snapshot.copyWith(position: position));
        }),
        player.stream.duration.listen((duration) {
          if (duration > Duration.zero) {
            _emit(_snapshot.copyWith(duration: duration));
          }
        }),
        player.stream.rate.listen((rate) {
          if (rate > 0) {
            _emit(_snapshot.copyWith(rate: rate));
          }
        }),
        player.stream.error.listen((error) {
          if (error.trim().isNotEmpty) {
            _emit(_snapshot.copyWith(errorMessage: error));
          }
        }),
      ]);
      return true;
    } catch (err) {
      _emit(_snapshot.copyWith(errorMessage: 'MPV 内核未就绪，已切换至预览放映：$err'));
      return false;
    }
  }

  void _stopPreviewTimer() {
    _previewTimer?.cancel();
    _previewTimer = null;
  }

  void _startPreviewTicker() {
    _stopPreviewTimer();
    _previewTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _snapshot.hasActiveStream) return;
      if (!_snapshot.isActivelyCounting) return;
      final stepMs = (1000 * _snapshot.rate).round();
      final nextPos = _snapshot.position + Duration(milliseconds: stepMs);
      final maxDur = _snapshot.duration;
      final clamped = (maxDur > Duration.zero && nextPos > maxDur)
          ? maxDur
          : nextPos;
      _emit(_snapshot.copyWith(position: clamped));
    });
  }

  @override
  Future<void> openStream(
    String url, {
    Duration? startAt,
    bool autoPlay = true,
  }) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      await startPreviewMode(
        startAt: startAt ?? _snapshot.position,
        defaultDuration: _snapshot.duration > Duration.zero
            ? _snapshot.duration
            : const Duration(minutes: 24),
        autoPlay: autoPlay,
      );
      return;
    }

    final targetPos = startAt ?? _snapshot.position;
    final preservedRate = _snapshot.rate;

    if (!_ensureNativePlayer()) {
      await startPreviewMode(
        startAt: targetPos,
        defaultDuration: _snapshot.duration > Duration.zero
            ? _snapshot.duration
            : const Duration(minutes: 24),
        autoPlay: autoPlay,
      );
      return;
    }

    _stopPreviewTimer();
    _emit(
      _snapshot.copyWith(
        hasActiveStream: true,
        streamUrl: trimmed,
        isBuffering: true,
        position: targetPos,
        clearError: true,
      ),
    );

    try {
      final media = mk.Media(
        trimmed,
        start: targetPos > Duration.zero ? targetPos : null,
      );
      await _player!.open(media, play: autoPlay);
      // ponytail: libmpv 的 buffering 流在首帧后不一定再发 false，open 完成即解除乐观缓冲标记，避免永远不计时
      _emit(_snapshot.copyWith(isPlaying: autoPlay, isBuffering: false));
      if (preservedRate != 1.0) {
        await _player!.setRate(preservedRate);
      }
      if (targetPos > Duration.zero) {
        await _player!.seek(targetPos);
      }
    } catch (err) {
      _emit(
        _snapshot.copyWith(
          hasActiveStream: false,
          isBuffering: false,
          errorMessage: '流地址打开失败：$err',
        ),
      );
    }
  }

  @override
  Future<void> startPreviewMode({
    Duration startAt = Duration.zero,
    Duration defaultDuration = const Duration(minutes: 24),
    bool autoPlay = true,
  }) async {
    if (_player != null) {
      try {
        await _player!.pause();
      } catch (_) {}
    }
    _emit(
      _snapshot.copyWith(
        hasActiveStream: false,
        clearStreamUrl: true,
        isPlaying: autoPlay,
        isBuffering: false,
        position: startAt,
        duration: defaultDuration,
        clearError: true,
      ),
    );
    _startPreviewTicker();
  }

  @override
  Future<void> play() async {
    if (_snapshot.hasActiveStream && _player != null) {
      await _player!.play();
      return;
    }
    _emit(_snapshot.copyWith(isPlaying: true, isBuffering: false));
    _startPreviewTicker();
  }

  @override
  Future<void> pause() async {
    if (_snapshot.hasActiveStream && _player != null) {
      await _player!.pause();
      return;
    }
    _emit(_snapshot.copyWith(isPlaying: false));
  }

  @override
  Future<void> seek(Duration position) async {
    final safePos = position < Duration.zero ? Duration.zero : position;
    if (_snapshot.hasActiveStream && _player != null) {
      await _player!.seek(safePos);
      _emit(_snapshot.copyWith(position: safePos));
      return;
    }
    final maxDur = _snapshot.duration;
    final clamped = (maxDur > Duration.zero && safePos > maxDur)
        ? maxDur
        : safePos;
    _emit(_snapshot.copyWith(position: clamped));
  }

  @override
  Future<void> setRate(double rate) async {
    final safeRate = rate.clamp(0.5, 4.0);
    if (_snapshot.hasActiveStream && _player != null) {
      await _player!.setRate(safeRate);
    }
    _emit(_snapshot.copyWith(rate: safeRate));
  }

  @override
  Future<Uint8List?> takeScreenshot() async {
    if (!_snapshot.hasActiveStream || _player == null) return null;
    try {
      return await _player!.screenshot();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget? buildVideoWidget({BoxFit fit = BoxFit.contain}) {
    if (!_snapshot.hasActiveStream || _videoController == null) {
      return null;
    }
    return Video(
      controller: _videoController!,
      controls: NoVideoControls,
      fit: fit,
      fill: const Color(0xFF080A0B),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _stopPreviewTimer();
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    if (_player != null) {
      try {
        await _player!.dispose();
      } catch (_) {}
      _player = null;
      _videoController = null;
    }
    await _controller.close();
  }
}

/// 可完全控制与断言的模拟播放内核（用于 headless 单元/组件测试）
class SimulatedReelMediaEngine implements ReelMediaEngine {
  SimulatedReelMediaEngine({
    ReelPlaybackSnapshot initial = const ReelPlaybackSnapshot(),
  }) : _snapshot = initial;

  final StreamController<ReelPlaybackSnapshot> _controller =
      StreamController<ReelPlaybackSnapshot>.broadcast();

  final List<String> openedUrls = <String>[];
  final List<Duration> seekHistory = <Duration>[];
  bool _disposed = false;
  ReelPlaybackSnapshot _snapshot;

  @override
  ReelPlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<ReelPlaybackSnapshot> get stream => _controller.stream;

  void _emit(ReelPlaybackSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  void setBuffering(bool buffering) {
    _emit(_snapshot.copyWith(isBuffering: buffering));
  }

  void advancePosition(Duration delta) {
    final next = _snapshot.position + delta;
    _emit(_snapshot.copyWith(position: next));
  }

  @override
  Future<void> openStream(
    String url, {
    Duration? startAt,
    bool autoPlay = true,
  }) async {
    openedUrls.add(url);
    final pos = startAt ?? _snapshot.position;
    if (startAt != null) {
      seekHistory.add(startAt);
    }
    _emit(
      _snapshot.copyWith(
        hasActiveStream: true,
        streamUrl: url,
        position: pos,
        duration: _snapshot.duration > Duration.zero
            ? _snapshot.duration
            : const Duration(minutes: 24),
        isPlaying: autoPlay,
        isBuffering: false,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> startPreviewMode({
    Duration startAt = Duration.zero,
    Duration defaultDuration = const Duration(minutes: 24),
    bool autoPlay = true,
  }) async {
    _emit(
      _snapshot.copyWith(
        hasActiveStream: false,
        clearStreamUrl: true,
        position: startAt,
        duration: defaultDuration,
        isPlaying: autoPlay,
        isBuffering: false,
        clearError: true,
      ),
    );
  }

  @override
  Future<void> play() async {
    _emit(_snapshot.copyWith(isPlaying: true));
  }

  @override
  Future<void> pause() async {
    _emit(_snapshot.copyWith(isPlaying: false));
  }

  @override
  Future<void> seek(Duration position) async {
    seekHistory.add(position);
    _emit(_snapshot.copyWith(position: position));
  }

  @override
  Future<void> setRate(double rate) async {
    _emit(_snapshot.copyWith(rate: rate));
  }

  @override
  Future<Uint8List?> takeScreenshot() async => null;

  @override
  Widget? buildVideoWidget({BoxFit fit = BoxFit.contain}) => null;

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _controller.close();
  }
}

/// 播放器内核工厂 Provider（测试中可 override 为 SimulatedReelMediaEngine）
final reelMediaEngineFactoryProvider = Provider<ReelMediaEngine Function()>(
  (ref) => MediaKitReelEngine.new,
);
