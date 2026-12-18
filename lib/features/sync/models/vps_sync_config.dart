import 'package:material_ui/material_ui.dart';

/// VPS 私有云同步与元数据 API 密钥状态
@immutable
class VpsSyncState {
  const VpsSyncState({
    this.endpoint = '',
    this.token = '',
    this.lastSyncedVersion = 0,
    this.lastSyncedAt,
    this.pendingChanges = 0,
    this.isSyncing = false,
    this.lastMessage,
    this.lastError,
    this.tmdbApiKey = '',
    this.bangumiToken = '',
  });

  final String endpoint;
  final String token;
  final int lastSyncedVersion;
  final DateTime? lastSyncedAt;
  final int pendingChanges;
  final bool isSyncing;
  final String? lastMessage;
  final String? lastError;
  final String tmdbApiKey;
  final String bangumiToken;

  bool get isConfigured =>
      endpoint.trim().isNotEmpty && token.trim().isNotEmpty;

  String get normalizedEndpoint {
    final trimmed = endpoint.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// 脱敏展示 Token（例如 `rl_•••••••9f`）
  String get maskedToken {
    final t = token.trim();
    if (t.isEmpty) return '未配置';
    if (t.length <= 6) return '••••••';
    return '${t.substring(0, 3)}••••••${t.substring(t.length - 2)}';
  }

  VpsSyncState copyWith({
    String? endpoint,
    String? token,
    int? lastSyncedVersion,
    DateTime? lastSyncedAt,
    int? pendingChanges,
    bool? isSyncing,
    String? lastMessage,
    bool clearLastMessage = false,
    String? lastError,
    bool clearLastError = false,
    String? tmdbApiKey,
    String? bangumiToken,
  }) {
    return VpsSyncState(
      endpoint: endpoint ?? this.endpoint,
      token: token ?? this.token,
      lastSyncedVersion: lastSyncedVersion ?? this.lastSyncedVersion,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      pendingChanges: pendingChanges ?? this.pendingChanges,
      isSyncing: isSyncing ?? this.isSyncing,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      tmdbApiKey: tmdbApiKey ?? this.tmdbApiKey,
      bangumiToken: bangumiToken ?? this.bangumiToken,
    );
  }
}

/// 单次同步执行结果
@immutable
class VpsSyncResult {
  const VpsSyncResult({
    required this.success,
    required this.previousVersion,
    required this.newVersion,
    required this.pulledCount,
    required this.pushedCount,
    required this.message,
    this.queuedOffline = false,
  });

  final bool success;
  final int previousVersion;
  final int newVersion;
  final int pulledCount;
  final int pushedCount;
  final String message;
  final bool queuedOffline;
}
