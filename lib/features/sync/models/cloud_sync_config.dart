import 'package:material_ui/material_ui.dart';

/// 时间戳笔记截图同步策略
enum SnapshotSyncPolicy {
  wifiOnly('wifi_only', '仅 Wi-Fi'),
  always('always', '始终'),
  off('off', '关闭');

  const SnapshotSyncPolicy(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static SnapshotSyncPolicy fromStorage(String? value) {
    for (final p in values) {
      if (p.storageValue == value) return p;
    }
    return SnapshotSyncPolicy.wifiOnly;
  }
}

/// Cloudflare Workers + R2 零知识加密云同步状态（无账号放映密钥模式）
@immutable
class CloudSyncState {
  const CloudSyncState({
    this.enabled = false,
    this.workerEndpoint = defaultWorkerEndpoint,
    this.syncCode = '',
    this.userHash = '',
    this.snapshotPolicy = SnapshotSyncPolicy.wifiOnly,
    this.lastSyncedVersion = 0,
    this.lastSyncedAt,
    this.pendingChanges = 0,
    this.pendingSnapshots = 0,
    this.isSyncing = false,
    this.isUploadingSnapshots = false,
    this.lastMessage,
    this.lastError,
    this.tmdbApiKey = '',
    this.bangumiToken = '',
  });

  /// 默认 Cloudflare Workers 端点占位（用户可在设置页一键替换为自己部署的 Workers 域名）
  static const String defaultWorkerEndpoint =
      'https://reellog-sync-worker.workers.dev';

  final bool enabled;
  final String workerEndpoint;
  final String syncCode;

  /// 客户端本地对 syncCode 计算 SHA-256 后取前 32 位作为云端目录前缀
  final String userHash;

  final SnapshotSyncPolicy snapshotPolicy;
  final int lastSyncedVersion;
  final DateTime? lastSyncedAt;
  final int pendingChanges;
  final int pendingSnapshots;
  final bool isSyncing;
  final bool isUploadingSnapshots;
  final String? lastMessage;
  final String? lastError;
  final String tmdbApiKey;
  final String bangumiToken;

  bool get isConfigured =>
      enabled &&
      workerEndpoint.trim().isNotEmpty &&
      syncCode.trim().isNotEmpty &&
      userHash.length == 32;

  String get normalizedEndpoint {
    final trimmed = workerEndpoint.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// 脱敏展示放映密钥（保留前缀与末 4 位，如 `REEL-••••-••••-7E1D`）
  String get maskedSyncCode {
    final code = syncCode.trim();
    if (code.isEmpty) return '未生成';
    if (code.length <= 8) return '••••••••';
    if (code.startsWith('REEL-') && code.length >= 14) {
      return 'REEL-••••-••••-${code.substring(code.length - 4)}';
    }
    return '${code.substring(0, 3)}••••••${code.substring(code.length - 3)}';
  }

  /// 脱敏展示 SHA-256 目录前缀
  String get shortUserHash {
    if (userHash.length < 12) return '未派生';
    return '${userHash.substring(0, 8)}…${userHash.substring(userHash.length - 4)}';
  }

  CloudSyncState copyWith({
    bool? enabled,
    String? workerEndpoint,
    String? syncCode,
    String? userHash,
    SnapshotSyncPolicy? snapshotPolicy,
    int? lastSyncedVersion,
    DateTime? lastSyncedAt,
    int? pendingChanges,
    int? pendingSnapshots,
    bool? isSyncing,
    bool? isUploadingSnapshots,
    String? lastMessage,
    bool clearLastMessage = false,
    String? lastError,
    bool clearLastError = false,
    String? tmdbApiKey,
    String? bangumiToken,
  }) {
    return CloudSyncState(
      enabled: enabled ?? this.enabled,
      workerEndpoint: workerEndpoint ?? this.workerEndpoint,
      syncCode: syncCode ?? this.syncCode,
      userHash: userHash ?? this.userHash,
      snapshotPolicy: snapshotPolicy ?? this.snapshotPolicy,
      lastSyncedVersion: lastSyncedVersion ?? this.lastSyncedVersion,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      pendingChanges: pendingChanges ?? this.pendingChanges,
      pendingSnapshots: pendingSnapshots ?? this.pendingSnapshots,
      isSyncing: isSyncing ?? this.isSyncing,
      isUploadingSnapshots: isUploadingSnapshots ?? this.isUploadingSnapshots,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      tmdbApiKey: tmdbApiKey ?? this.tmdbApiKey,
      bangumiToken: bangumiToken ?? this.bangumiToken,
    );
  }
}

/// 单次加密云同步结果
@immutable
class CloudSyncResult {
  const CloudSyncResult({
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
