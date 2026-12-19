import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../data/db/models/db_enums.dart';
import 'sleep_guard_storage.dart';

/// 单条已结算的精确观影场次切片
@immutable
class WatchSessionSlice {
  const WatchSessionSlice({
    required this.sessionId,
    required this.mediaId,
    required this.episodeNum,
    this.episodeTitle,
    required this.startTimeUtc,
    required this.endTimeUtc,
    required this.wallDurationSec,
    required this.mediaDurationSec,
    required this.playbackSpeed,
    required this.rewatchCount,
    required this.deviceType,
    this.isManual = false,
    this.triggeredSleepGuard = false,
  });

  final String sessionId;
  final String mediaId;
  final int episodeNum;
  final String? episodeTitle;
  final DateTime startTimeUtc;
  final DateTime endTimeUtc;
  final int wallDurationSec;
  final int mediaDurationSec;
  final double playbackSpeed;
  final int rewatchCount;
  final ReelDeviceType deviceType;
  final bool isManual;
  final bool triggeredSleepGuard;

  WatchSessionsCompanion toCompanion() {
    return WatchSessionsCompanion.insert(
      sessionId: sessionId,
      mediaId: mediaId,
      episodeNum: Value(episodeNum),
      episodeTitle: Value(episodeTitle),
      startTime: startTimeUtc.toUtc(),
      endTime: endTimeUtc.toUtc(),
      wallDurationSec: wallDurationSec,
      mediaDurationSec: mediaDurationSec,
      playbackSpeed: Value(playbackSpeed),
      rewatchCount: Value(rewatchCount),
      deviceType: deviceType.dbValue,
      isManual: Value(isManual),
      createdAt: endTimeUtc.toUtc(),
    );
  }
}

/// 精确计时状态机实时快照
@immutable
class WatchTimerState {
  const WatchTimerState({
    required this.activeSessionId,
    required this.segmentStartTimeUtc,
    required this.sessionOpenedAtUtc,
    required this.segmentWallDurationSec,
    required this.segmentMediaDurationSec,
    required this.totalWallDurationSec,
    required this.totalMediaDurationSec,
    required this.playbackSpeed,
    required this.isPlaying,
    required this.isBuffering,
    required this.isInBackground,
    required this.settledSlicesCount,
    required this.unattendedActiveSec,
    required this.sleepSuspected,
  });

  final String activeSessionId;
  final DateTime segmentStartTimeUtc;
  final DateTime sessionOpenedAtUtc;
  final int segmentWallDurationSec;
  final int segmentMediaDurationSec;
  final int totalWallDurationSec;
  final int totalMediaDurationSec;
  final double playbackSpeed;
  final bool isPlaying;
  final bool isBuffering;
  final bool isInBackground;
  final int settledSlicesCount;
  final int unattendedActiveSec;
  final bool sleepSuspected;

  /// 严格遵循 SPEC 4.2：仅在 playing == true && buffering == false（且前台）时处于有效计时
  bool get isCounting => isPlaying && !isBuffering && !isInBackground;
}

typedef WatchSliceCallback = void Function(WatchSessionSlice slice);
typedef SleepSuspectedCallback = void Function(PendingSleepGuard record);

/// 放映室精确计时引擎状态机（严格遵循 SPEC.md 4.2）
///
/// 核心规则：
/// 1. 仅在 `playing == true && buffering == false`（且前台活跃）时按秒累加 `wall_duration_sec` 与 `media_duration_sec`（按实时倍速换算）。
/// 2. 暂停或切后台超过 **10 分钟** 自动切片结算当前 `watch_session`，恢复播放时分配新的 UUID v4。
/// 3. **防睡着检测**：连续有效播放超阈值（默认 2.5 小时）且无任何屏幕触控，记录 `PendingSleepGuard` 供当下或下次打开 App 弹窗核对修正结束时间。
class WatchTimerEngine {
  WatchTimerEngine({
    required this.mediaId,
    required this.mediaTitle,
    required this.episodeNum,
    required this.episodeLabel,
    this.episodeTitle,
    required this.rewatchCount,
    required this.deviceType,
    double initialPlaybackSpeed = 1.0,
    this.sliceIdleThreshold = const Duration(minutes: 10),
    this.sleepDetectionThreshold = const Duration(minutes: 150),
    this.minRecordWallSec = 10,
    DateTime Function()? clock,
    String Function()? idGenerator,
    this.onSliceSettled,
    this.onSleepSuspected,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()),
       _idGenerator = idGenerator ?? (() => const Uuid().v4()),
       _playbackSpeed = initialPlaybackSpeed {
    final startedAt = _nowUtc();
    _sessionOpenedAtUtc = startedAt;
    _activeSessionId = _idGenerator();
    _segmentStartTimeUtc = startedAt;
    _lastInteractionUtc = startedAt;
  }

  final String mediaId;
  final String mediaTitle;
  final int episodeNum;
  final String episodeLabel;
  final String? episodeTitle;
  final int rewatchCount;
  final ReelDeviceType deviceType;

  /// 暂停或切后台自动切片阈值（默认 10 分钟）
  final Duration sliceIdleThreshold;

  /// 连续无触控防睡着检测阈值（默认 2.5 小时 = 150 分钟）
  final Duration sleepDetectionThreshold;

  /// 单段有效观看不足该秒数时不落库（防误触；默认 10 秒）
  final int minRecordWallSec;

  final DateTime Function() _clock;
  final String Function() _idGenerator;

  final WatchSliceCallback? onSliceSettled;
  final SleepSuspectedCallback? onSleepSuspected;

  late final DateTime _sessionOpenedAtUtc;
  late String _activeSessionId;
  late DateTime _segmentStartTimeUtc;
  late DateTime _lastInteractionUtc;

  DateTime? _lastActiveUtc;
  DateTime? _idleSinceUtc;
  DateTime? _backgroundSinceUtc;

  bool _isPlaying = false;
  bool _isBuffering = false;
  bool _isInBackground = false;
  bool _awaitingNewSegmentOnResume = false;
  bool _sleepAlertTriggeredForSegment = false;

  double _playbackSpeed;
  int _segmentWallSec = 0;
  double _segmentMediaSecAccum = 0.0;
  int _totalWallSec = 0;
  double _totalMediaSecAccum = 0.0;
  int _unattendedActiveSec = 0;

  final List<WatchSessionSlice> _settledSlices = <WatchSessionSlice>[];
  PendingSleepGuard? _latestSleepGuard;

  DateTime _nowUtc() => _clock().toUtc();

  List<WatchSessionSlice> get settledSlices =>
      List<WatchSessionSlice>.unmodifiable(_settledSlices);

  PendingSleepGuard? get latestSleepGuard => _latestSleepGuard;

  WatchTimerState get state => WatchTimerState(
    activeSessionId: _activeSessionId,
    segmentStartTimeUtc: _segmentStartTimeUtc,
    sessionOpenedAtUtc: _sessionOpenedAtUtc,
    segmentWallDurationSec: _segmentWallSec,
    segmentMediaDurationSec: _segmentMediaSecAccum.round(),
    totalWallDurationSec: _totalWallSec,
    totalMediaDurationSec: _totalMediaSecAccum.round(),
    playbackSpeed: _playbackSpeed,
    isPlaying: _isPlaying,
    isBuffering: _isBuffering,
    isInBackground: _isInBackground,
    settledSlicesCount: _settledSlices.length,
    unattendedActiveSec: _unattendedActiveSec,
    sleepSuspected: _sleepAlertTriggeredForSegment,
  );

  /// 记录任意用户屏幕触控或控制操作，清零防睡着无人值守计时
  void recordUserInteraction() {
    _lastInteractionUtc = _nowUtc();
    _unattendedActiveSec = 0;
  }

  /// 更新播放倍速（仅影响后续每秒推进的片内时长，物理耗时仍按真实秒累加）
  void setPlaybackSpeed(double speed) {
    final safe = speed.clamp(0.5, 4.0);
    _playbackSpeed = safe;
  }

  /// 同步底层播放器状态（playing / buffering），自动处理暂停超 10 分钟切片
  WatchSessionSlice? updatePlaybackState({
    required bool playing,
    required bool buffering,
  }) {
    final now = _nowUtc();
    final wasCounting = _isPlaying && !_isBuffering && !_isInBackground;

    _isPlaying = playing;
    _isBuffering = buffering;
    final nowCounting = _isPlaying && !_isBuffering && !_isInBackground;

    WatchSessionSlice? settled;

    if (!playing) {
      // 暂停态记录挂起起点
      _idleSinceUtc ??= now;
      if (wasCounting) {
        _lastActiveUtc = now;
      }
      settled = _settleIfIdleExceeded(now);
    } else if (nowCounting) {
      // 恢复有效播放前，检查挂起或切后台是否已超 10 分钟
      settled = _settleIfIdleExceeded(now);
      if (_awaitingNewSegmentOnResume) {
        _startFreshSegment(now);
      } else if (_segmentWallSec == 0 && _idleSinceUtc != null) {
        // 尚无有效观影秒数时，将开拍起点对齐到真正开始计时的时刻
        _segmentStartTimeUtc = now;
      }
      _idleSinceUtc = null;
    }

    return settled;
  }

  /// 同步 Flutter AppLifecycleState，切后台超 10 分钟自动切片结算并在回前台时开新 UUID
  WatchSessionSlice? onAppLifecycleChanged(AppLifecycleState lifecycleState) {
    final now = _nowUtc();
    switch (lifecycleState) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (!_isInBackground) {
          if (_isPlaying && !_isBuffering) {
            _lastActiveUtc = now;
          }
          _isInBackground = true;
          _backgroundSinceUtc ??= now;
          _idleSinceUtc ??= now;
        }
        return null;
      case AppLifecycleState.inactive:
        // 仅记录活跃边界，暂不直接判定离开前台（如系统控制中心下拉）
        return null;
      case AppLifecycleState.resumed:
        _isInBackground = false;
        final awaySince = _earliestIdleAnchor();
        WatchSessionSlice? settled;
        if (awaySince != null &&
            now.difference(awaySince) >= sliceIdleThreshold) {
          settled = _settleCurrentSegment(
            endTimeUtc: _lastActiveUtc ?? awaySince,
          );
          _awaitingNewSegmentOnResume = true;
        }
        _backgroundSinceUtc = null;
        if (_isPlaying && !_isBuffering) {
          if (_awaitingNewSegmentOnResume) {
            _startFreshSegment(now);
          }
          _idleSinceUtc = null;
        }
        return settled;
    }
  }

  /// 外部定时器每秒驱动一次；返回因超时切片而自动结算的场次（如有）
  WatchSessionSlice? onTick() {
    final now = _nowUtc();

    // 若处于暂停或后台，检查是否跨过 10 分钟切片线
    if (!_isPlaying || _isInBackground) {
      return _settleIfIdleExceeded(now);
    }

    // 若正在缓冲，严格不计入任何耗时（SPEC 4.2）
    if (_isBuffering) {
      return null;
    }

    // 若之前已挂起超过 10 分钟但尚未完成结算，先结算再开新片
    final settled = _settleIfIdleExceeded(now);
    if (_awaitingNewSegmentOnResume) {
      _startFreshSegment(now);
    }

    // 精确按秒累加：wall += 1s，media += 1s * speed
    if (_segmentWallSec == 0) {
      _segmentStartTimeUtc = now.subtract(const Duration(seconds: 1));
    }
    _segmentWallSec += 1;
    _segmentMediaSecAccum += _playbackSpeed;
    _totalWallSec += 1;
    _totalMediaSecAccum += _playbackSpeed;
    _lastActiveUtc = now;
    _idleSinceUtc = null;

    // 防睡着检测：连续有效放映且无任何屏幕触控达到阈值
    _unattendedActiveSec += 1;
    final thresholdSec = sleepDetectionThreshold.inSeconds;
    if (thresholdSec > 0 &&
        _unattendedActiveSec >= thresholdSec &&
        !_sleepAlertTriggeredForSegment) {
      _sleepAlertTriggeredForSegment = true;
      final guard = _buildSleepGuard(now);
      _latestSleepGuard = guard;
      onSleepSuspected?.call(guard);
    }

    return settled;
  }

  /// 显式检查当前挂起时间是否已超 10 分钟并触发自动切片
  WatchSessionSlice? checkIdleSlice() {
    return _settleIfIdleExceeded(_nowUtc());
  }

  /// 结束本次放映并结算尚未归档的当前切片
  WatchSessionSlice? finishAndSettle() {
    final now = _nowUtc();
    final endTime = _lastActiveUtc ?? now;
    final settled = _settleCurrentSegment(endTimeUtc: endTime);
    _isPlaying = false;
    _isBuffering = false;
    return settled;
  }

  DateTime? _earliestIdleAnchor() {
    if (_idleSinceUtc == null) return _backgroundSinceUtc;
    if (_backgroundSinceUtc == null) return _idleSinceUtc;
    return _idleSinceUtc!.isBefore(_backgroundSinceUtc!)
        ? _idleSinceUtc
        : _backgroundSinceUtc;
  }

  WatchSessionSlice? _settleIfIdleExceeded(DateTime now) {
    final anchor = _earliestIdleAnchor();
    if (anchor == null) return null;
    if (now.difference(anchor) < sliceIdleThreshold) return null;

    final settled = _settleCurrentSegment(endTimeUtc: _lastActiveUtc ?? anchor);
    _awaitingNewSegmentOnResume = true;
    return settled;
  }

  WatchSessionSlice? _settleCurrentSegment({required DateTime endTimeUtc}) {
    if (_segmentWallSec <= 0) {
      return null;
    }

    // ponytail: 不足最短有效观看秒数直接丢弃，不算「看过」也不写记录
    if (_segmentWallSec < minRecordWallSec) {
      _segmentWallSec = 0;
      _segmentMediaSecAccum = 0.0;
      _lastActiveUtc = null;
      _sleepAlertTriggeredForSegment = false;
      _awaitingNewSegmentOnResume = false;
      return null;
    }

    final safeEnd = endTimeUtc.isBefore(_segmentStartTimeUtc)
        ? _segmentStartTimeUtc.add(Duration(seconds: _segmentWallSec))
        : endTimeUtc;
    final mediaSec = _segmentMediaSecAccum.round().clamp(1, 8640000);
    final avgSpeed = double.parse(
      (mediaSec / _segmentWallSec).toStringAsFixed(2),
    );

    final slice = WatchSessionSlice(
      sessionId: _activeSessionId,
      mediaId: mediaId,
      episodeNum: episodeNum,
      episodeTitle: episodeTitle,
      startTimeUtc: _segmentStartTimeUtc,
      endTimeUtc: safeEnd,
      wallDurationSec: _segmentWallSec,
      mediaDurationSec: mediaSec,
      playbackSpeed: avgSpeed,
      rewatchCount: rewatchCount,
      deviceType: deviceType,
      triggeredSleepGuard: _sleepAlertTriggeredForSegment,
    );

    if (_sleepAlertTriggeredForSegment) {
      final updatedGuard = PendingSleepGuard(
        sessionId: slice.sessionId,
        mediaId: mediaId,
        mediaTitle: mediaTitle,
        episodeLabel: episodeLabel,
        startTimeUtc: slice.startTimeUtc,
        lastInteractionUtc: _lastInteractionUtc,
        recordedEndTimeUtc: slice.endTimeUtc,
        wallDurationSec: slice.wallDurationSec,
        playbackSpeed: slice.playbackSpeed,
      );
      _latestSleepGuard = updatedGuard;
      onSleepSuspected?.call(updatedGuard);
    }

    _settledSlices.add(slice);
    _segmentWallSec = 0;
    _segmentMediaSecAccum = 0.0;
    _lastActiveUtc = null;
    _sleepAlertTriggeredForSegment = false;

    onSliceSettled?.call(slice);
    return slice;
  }

  void _startFreshSegment(DateTime now) {
    _activeSessionId = _idGenerator();
    _segmentStartTimeUtc = now;
    _segmentWallSec = 0;
    _segmentMediaSecAccum = 0.0;
    _lastActiveUtc = null;
    _awaitingNewSegmentOnResume = false;
    _sleepAlertTriggeredForSegment = false;
    _unattendedActiveSec = 0;
    _lastInteractionUtc = now;
  }

  PendingSleepGuard _buildSleepGuard(DateTime now) {
    final avgSpeed = _segmentWallSec > 0
        ? double.parse(
            (_segmentMediaSecAccum / _segmentWallSec).toStringAsFixed(2),
          )
        : _playbackSpeed;
    return PendingSleepGuard(
      sessionId: _activeSessionId,
      mediaId: mediaId,
      mediaTitle: mediaTitle,
      episodeLabel: episodeLabel,
      startTimeUtc: _segmentStartTimeUtc,
      lastInteractionUtc: _lastInteractionUtc,
      recordedEndTimeUtc: now,
      wallDurationSec: _segmentWallSec,
      playbackSpeed: avgSpeed,
    );
  }
}
