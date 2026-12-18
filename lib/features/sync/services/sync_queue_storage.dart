import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 断网增量同步本地待推送队列（持久化在 SharedPreferences）
///
/// 每次本地发生写操作（退出播放归档、手动补录、保存影评、增删影视源、添加影库）
/// 均入队标记；若当前无网或推送失败则保留队列，待下次联网/切回前台自动补传。
class SyncQueueStorage {
  SyncQueueStorage(this._prefs);

  static const String _queueKey = 'reellog.sync.pending_queue.v1';

  final SharedPreferences _prefs;

  List<String> readPendingTags() {
    final raw = _prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) return const <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toList(growable: false);
      }
    } catch (_) {}
    return const <String>[];
  }

  int get pendingCount => readPendingTags().length;

  bool get hasPending => pendingCount > 0;

  Future<int> enqueue(String tag) async {
    final current = List<String>.from(readPendingTags());
    if (!current.contains(tag)) {
      current.add(tag);
      await _prefs.setString(_queueKey, jsonEncode(current));
    }
    return current.length;
  }

  Future<void> clear() async {
    await _prefs.remove(_queueKey);
  }
}
