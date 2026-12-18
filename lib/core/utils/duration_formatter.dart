/// 放映室时间与时长格式化工具（与等宽数字 tabular-nums 配合使用）
class DurationFormatter {
  const DurationFormatter._();

  static String _pad2(int n) => n.toString().padLeft(2, '0');

  /// 格式化为 HH:mm:ss（例如 01:24:09）
  static String formatHms(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    return '${_pad2(hours)}:${_pad2(minutes)}:${_pad2(seconds)}';
  }

  /// 格式化为紧凑人类可读时长（例如 11h 20m / 48m 13s / 45s）
  static String formatCompact(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }

  /// 格式化时间点为 HH:mm:ss
  static String formatClockTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    return '${_pad2(local.hour)}:${_pad2(local.minute)}:${_pad2(local.second)}';
  }
}
