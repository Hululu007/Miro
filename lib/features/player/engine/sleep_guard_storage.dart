import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_controller.dart';

/// 待用户核对的「防睡着检测」异常长时放映记录
///
/// 当连续播放超过阈值（默认 2.5 小时）且全程无屏幕触控时持久化至本地，
/// 无论用户当下唤醒还是次日重新打开 App，均可弹出核对弹窗修正结束时间。
@immutable
class PendingSleepGuard {
  const PendingSleepGuard({
    required this.sessionId,
    required this.mediaId,
    required this.mediaTitle,
    required this.episodeLabel,
    required this.startTimeUtc,
    required this.lastInteractionUtc,
    required this.recordedEndTimeUtc,
    required this.wallDurationSec,
    required this.playbackSpeed,
  });

  final String sessionId;
  final String mediaId;
  final String mediaTitle;
  final String episodeLabel;
  final DateTime startTimeUtc;
  final DateTime lastInteractionUtc;
  final DateTime recordedEndTimeUtc;
  final int wallDurationSec;
  final double playbackSpeed;

  /// 按最后触控时间计算建议保留的真实观影秒数（至少 60 秒或原始时长）
  int get suggestedWallDurationSec {
    final diff = lastInteractionUtc.difference(startTimeUtc).inSeconds;
    if (diff <= 0) return wallDurationSec.clamp(1, 60);
    return diff.clamp(1, wallDurationSec);
  }

  /// 按最后触控时间计算建议的片内推进秒数
  int get suggestedMediaDurationSec =>
      (suggestedWallDurationSec * playbackSpeed).round().clamp(1, 864000);

  DateTime get suggestedEndTimeUtc =>
      startTimeUtc.add(Duration(seconds: suggestedWallDurationSec));

  Map<String, Object?> toJson() => <String, Object?>{
    'sessionId': sessionId,
    'mediaId': mediaId,
    'mediaTitle': mediaTitle,
    'episodeLabel': episodeLabel,
    'startTimeUtc': startTimeUtc.toUtc().toIso8601String(),
    'lastInteractionUtc': lastInteractionUtc.toUtc().toIso8601String(),
    'recordedEndTimeUtc': recordedEndTimeUtc.toUtc().toIso8601String(),
    'wallDurationSec': wallDurationSec,
    'playbackSpeed': playbackSpeed,
  };

  static PendingSleepGuard? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PendingSleepGuard(
        sessionId: decoded['sessionId'] as String,
        mediaId: decoded['mediaId'] as String,
        mediaTitle: decoded['mediaTitle'] as String,
        episodeLabel: (decoded['episodeLabel'] as String?) ?? '',
        startTimeUtc: DateTime.parse(decoded['startTimeUtc'] as String).toUtc(),
        lastInteractionUtc: DateTime.parse(
          decoded['lastInteractionUtc'] as String,
        ).toUtc(),
        recordedEndTimeUtc: DateTime.parse(
          decoded['recordedEndTimeUtc'] as String,
        ).toUtc(),
        wallDurationSec: (decoded['wallDurationSec'] as num).toInt(),
        playbackSpeed: (decoded['playbackSpeed'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// 防睡着待确认记录的本地持久化仓储
class SleepGuardStorage {
  const SleepGuardStorage(this._prefs);

  static const String storageKey = 'reellog.player.pending_sleep_guard';

  final SharedPreferences _prefs;

  PendingSleepGuard? readPending() {
    return PendingSleepGuard.tryParse(_prefs.getString(storageKey));
  }

  Future<void> savePending(PendingSleepGuard record) async {
    await _prefs.setString(storageKey, jsonEncode(record.toJson()));
  }

  Future<void> clearPending() async {
    await _prefs.remove(storageKey);
  }
}

final sleepGuardStorageProvider = Provider<SleepGuardStorage>((ref) {
  return SleepGuardStorage(ref.watch(sharedPreferencesProvider));
});
