import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/db_provider.dart';
import '../../library/services/metadata_service.dart';
import '../../settings/services/data_export_service.dart';
import '../../sources/services/source_aggregator_service.dart';
import '../models/cloud_sync_config.dart';
import '../services/cloud_sync_service.dart';
import '../services/snapshot_sync_service.dart';
import '../services/sync_crypto_service.dart';
import '../services/sync_queue_storage.dart';

/// 可在测试中覆写的共享 Dio 实例
final reellogDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 12),
    ),
  );
});

final syncCryptoServiceProvider = Provider<SyncCryptoService>((ref) {
  return SyncCryptoService();
});

final syncQueueStorageProvider = Provider<SyncQueueStorage>((ref) {
  return SyncQueueStorage(ref.watch(sharedPreferencesProvider));
});

final snapshotQueueStorageProvider = Provider<SnapshotQueueStorage>((ref) {
  return SnapshotQueueStorage(ref.watch(sharedPreferencesProvider));
});

final snapshotSyncServiceProvider = Provider<SnapshotSyncService>((ref) {
  return SnapshotSyncService(
    db: ref.watch(appDatabaseProvider),
    crypto: ref.watch(syncCryptoServiceProvider),
    queueStorage: ref.watch(snapshotQueueStorageProvider),
    dio: ref.watch(reellogDioProvider),
  );
});

final cloudSyncServiceProvider = Provider<CloudSyncService>((ref) {
  return CloudSyncService(
    db: ref.watch(appDatabaseProvider),
    crypto: ref.watch(syncCryptoServiceProvider),
    snapshotQueue: ref.watch(snapshotQueueStorageProvider),
    dio: ref.watch(reellogDioProvider),
  );
});

final cloudSyncControllerProvider =
    NotifierProvider<CloudSyncController, CloudSyncState>(
      CloudSyncController.new,
    );

/// Cloudflare Workers + R2 无账号放映密钥云同步控制器
///
/// - 自动生成或绑定用户自定义长密码放映密钥，本地派生 SHA-256 前 32 位 `user_hash`；
/// - 文本数据走增量队列静默同步；
/// - 剧照截图走独立异步压缩加密队列（受 `仅 Wi-Fi / 始终 / 关闭` 流量策略控制）与按需下载缓存。
class CloudSyncController extends Notifier<CloudSyncState> {
  static const String _keyEnabled = 'reellog.cloud.enabled';
  static const String _keyEndpoint = 'reellog.cloud.worker_endpoint';
  static const String _keySyncCode = 'reellog.cloud.sync_code';
  static const String _keyUserHash = 'reellog.cloud.user_hash';
  static const String _keySnapshotPolicy = 'reellog.cloud.snapshot_policy';
  static const String _keyVersion = 'reellog.cloud.version';
  static const String _keyLastSyncedAt = 'reellog.cloud.last_synced_at';
  static const String _keyTmdbKey = 'reellog.meta.tmdb_api_key';
  static const String _keyBangumiToken = 'reellog.meta.bangumi_token';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  SyncQueueStorage get _queue => ref.read(syncQueueStorageProvider);
  SnapshotQueueStorage get _snapshotQueue =>
      ref.read(snapshotQueueStorageProvider);

  @override
  CloudSyncState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final queue = ref.watch(syncQueueStorageProvider);
    final snapQueue = ref.watch(snapshotQueueStorageProvider);
    final lastIso = prefs.getString(_keyLastSyncedAt);
    return CloudSyncState(
      enabled: prefs.getBool(_keyEnabled) ?? false,
      workerEndpoint:
          prefs.getString(_keyEndpoint) ?? CloudSyncState.defaultWorkerEndpoint,
      syncCode: prefs.getString(_keySyncCode) ?? '',
      userHash: prefs.getString(_keyUserHash) ?? '',
      snapshotPolicy: SnapshotSyncPolicy.fromStorage(
        prefs.getString(_keySnapshotPolicy),
      ),
      lastSyncedVersion: prefs.getInt(_keyVersion) ?? 0,
      lastSyncedAt: lastIso != null ? DateTime.tryParse(lastIso) : null,
      pendingChanges: queue.pendingCount,
      pendingSnapshots: snapQueue.pendingCount,
      tmdbApiKey: prefs.getString(_keyTmdbKey) ?? '',
      bangumiToken: prefs.getString(_keyBangumiToken) ?? '',
    );
  }

  /// 一键开启/关闭云同步；首次开启且无密钥时自动生成高强度随机放映密钥
  Future<String> setCloudSyncEnabled(bool enabled) async {
    String code = state.syncCode.trim();
    String hash = state.userHash;
    if (enabled && code.isEmpty) {
      code = SyncCryptoService.generateSyncCode();
      hash = await ref.read(syncCryptoServiceProvider).deriveUserHash(code);
      await _prefs.setString(_keySyncCode, code);
      await _prefs.setString(_keyUserHash, hash);
    }
    await _prefs.setBool(_keyEnabled, enabled);
    state = state.copyWith(
      enabled: enabled,
      syncCode: code,
      userHash: hash,
      clearLastError: true,
    );
    return code;
  }

  /// 生成全新随机放映密钥（或绑定用户输入的自定义长密码 / 另一台设备的放映密钥）
  Future<void> configureCloudSync({
    required String syncCode,
    String? workerEndpoint,
    bool enableNow = true,
  }) async {
    final cleanCode = syncCode.trim();
    final cleanEndpoint =
        (workerEndpoint ?? state.workerEndpoint).trim().isEmpty
        ? CloudSyncState.defaultWorkerEndpoint
        : (workerEndpoint ?? state.workerEndpoint).trim();

    String nextHash = '';
    if (cleanCode.isNotEmpty) {
      nextHash = await ref
          .read(syncCryptoServiceProvider)
          .deriveUserHash(cleanCode);
    }

    final hashChanged = nextHash != state.userHash;
    final nextVersion = hashChanged ? 0 : state.lastSyncedVersion;

    await _prefs.setBool(_keyEnabled, enableNow && cleanCode.isNotEmpty);
    await _prefs.setString(_keyEndpoint, cleanEndpoint);
    await _prefs.setString(_keySyncCode, cleanCode);
    await _prefs.setString(_keyUserHash, nextHash);
    if (hashChanged) {
      await _prefs.setInt(_keyVersion, 0);
    }

    state = state.copyWith(
      enabled: enableNow && cleanCode.isNotEmpty,
      workerEndpoint: cleanEndpoint,
      syncCode: cleanCode,
      userHash: nextHash,
      lastSyncedVersion: nextVersion,
      clearLastError: true,
    );
  }

  /// 随机重新生成一串高强度放映密钥
  Future<String> regenerateSyncCode() async {
    final newCode = SyncCryptoService.generateSyncCode();
    await configureCloudSync(syncCode: newCode, enableNow: true);
    return newCode;
  }

  /// 切换时间戳截图同步策略（仅 Wi-Fi / 始终 / 关闭）
  Future<void> setSnapshotPolicy(SnapshotSyncPolicy policy) async {
    await _prefs.setString(_keySnapshotPolicy, policy.storageValue);
    state = state.copyWith(snapshotPolicy: policy);
    if (policy != SnapshotSyncPolicy.off && state.isConfigured) {
      unawaited(flushSnapshotQueueAsync());
    }
  }

  Future<void> saveMetadataKeys({
    required String tmdbApiKey,
    required String bangumiToken,
  }) async {
    final cleanTmdb = tmdbApiKey.trim();
    final cleanBgm = bangumiToken.trim();
    await _prefs.setString(_keyTmdbKey, cleanTmdb);
    await _prefs.setString(_keyBangumiToken, cleanBgm);
    state = state.copyWith(tmdbApiKey: cleanTmdb, bangumiToken: cleanBgm);
  }

  /// 登记文本变更并尝试静默加密推送（退出播放页、保存影评、手动补录、状态变更时调用）
  Future<void> markDirtyAndSilentPush(String reasonTag) async {
    final count = await _queue.enqueue(reasonTag);
    state = state.copyWith(pendingChanges: count);
    if (!state.isConfigured) return;
    await syncNow(forcePush: true, silent: true);
  }

  /// 将新拍摄的快门笔记截图加入独立异步压缩加密队列（不阻塞文本同步）
  Future<void> enqueueSnapshotUpload({
    required String noteId,
    required String localPath,
  }) async {
    final pending = await _snapshotQueue.enqueueUpload(noteId, localPath);
    state = state.copyWith(pendingSnapshots: pending);
    if (state.isConfigured && state.snapshotPolicy != SnapshotSyncPolicy.off) {
      unawaited(flushSnapshotQueueAsync());
    }
  }

  /// 独立异步冲刷截图上传队列（压缩为 <=1080px WebP q75 -> AES-256-GCM 加密 -> PUT 至 R2）
  Future<int> flushSnapshotQueueAsync() async {
    if (!state.isConfigured ||
        state.isUploadingSnapshots ||
        state.snapshotPolicy == SnapshotSyncPolicy.off) {
      return 0;
    }
    state = state.copyWith(isUploadingSnapshots: true);
    try {
      final uploaded = await ref
          .read(snapshotSyncServiceProvider)
          .flushUploadQueue(
            endpoint: state.normalizedEndpoint,
            syncCode: state.syncCode.trim(),
            policy: state.snapshotPolicy,
          );
      state = state.copyWith(
        isUploadingSnapshots: false,
        pendingSnapshots: _snapshotQueue.pendingCount,
      );
      return uploaded;
    } catch (_) {
      state = state.copyWith(
        isUploadingSnapshots: false,
        pendingSnapshots: _snapshotQueue.pendingCount,
      );
      return 0;
    }
  }

  /// 按需获取/下载并解密指定快门笔记的剧照截帧
  Future<File?> fetchNoteSnapshotOnDemand(TimestampNote note) {
    return ref
        .read(snapshotSyncServiceProvider)
        .fetchOrLoadSnapshot(
          note: note,
          endpoint: state.normalizedEndpoint,
          syncCode: state.syncCode.trim(),
          cloudEnabled: state.isConfigured,
        );
  }

  /// 判断某条快门笔记是否已有本地截帧或云端加密截帧可供按需查看
  bool noteHasAvailableSnapshot(TimestampNote note) {
    if (note.snapshotPath != null && note.snapshotPath!.trim().isNotEmpty) {
      return true;
    }
    return _snapshotQueue.hasCloudSnapshot(note.noteId);
  }

  /// 冷启动或切回前台极速校验版本（若本地有离线队列则顺带补传，并尝试异步冲刷截图队列）
  Future<void> checkOnLaunchOrResume() async {
    if (!state.isConfigured || state.isSyncing) return;
    await syncNow(forcePush: _queue.hasPending, silent: true);
    unawaited(flushSnapshotQueueAsync());
  }

  /// 切后台时（AppLifecycleState.paused）静默推送挂起文本变更
  Future<void> syncOnBackground() async {
    if (!state.isConfigured || state.isSyncing) return;
    if (!_queue.hasPending) return;
    await syncNow(forcePush: true, silent: true);
  }

  /// 执行一次完整的零知识加密同步校验、拉取解密合并与推送
  Future<CloudSyncResult> syncNow({
    bool forcePush = true,
    bool silent = false,
  }) async {
    if (!state.isConfigured) {
      return CloudSyncResult(
        success: false,
        previousVersion: state.lastSyncedVersion,
        newVersion: state.lastSyncedVersion,
        pulledCount: 0,
        pushedCount: 0,
        message: '请先在设置中开启云同步并配置放映密钥',
      );
    }
    if (state.isSyncing) {
      return CloudSyncResult(
        success: false,
        previousVersion: state.lastSyncedVersion,
        newVersion: state.lastSyncedVersion,
        pulledCount: 0,
        pushedCount: 0,
        message: '正在执行加密同步…',
      );
    }

    final prevVer = state.lastSyncedVersion;
    state = state.copyWith(isSyncing: true, clearLastError: true);

    try {
      final service = ref.read(cloudSyncServiceProvider);
      final result = await service.synchronize(
        endpoint: state.normalizedEndpoint,
        syncCode: state.syncCode.trim(),
        localVersion: prevVer,
        shouldPush: forcePush || _queue.hasPending,
      );

      await _queue.clear();
      final now = DateTime.now().toUtc();
      await _prefs.setInt(_keyVersion, result.newVersion);
      await _prefs.setString(_keyLastSyncedAt, now.toIso8601String());

      state = state.copyWith(
        isSyncing: false,
        lastSyncedVersion: result.newVersion,
        lastSyncedAt: now,
        pendingChanges: 0,
        pendingSnapshots: _snapshotQueue.pendingCount,
        lastMessage: result.message,
        clearLastError: true,
      );

      // 文本同步成功后，在后台独立冲刷符合流量策略的截图队列
      if (state.snapshotPolicy != SnapshotSyncPolicy.off &&
          _snapshotQueue.pendingCount > 0) {
        unawaited(flushSnapshotQueueAsync());
      }

      return result;
    } catch (err) {
      final pending = await _queue.enqueue(
        'retry_${DateTime.now().millisecondsSinceEpoch}',
      );
      final errMsg = _formatSyncError(err);
      state = state.copyWith(
        isSyncing: false,
        pendingChanges: pending,
        lastError: silent ? state.lastError : errMsg,
      );
      return CloudSyncResult(
        success: false,
        previousVersion: prevVer,
        newVersion: prevVer,
        pulledCount: 0,
        pushedCount: 0,
        message: '暂离线或密钥校验失败，已暂存本地队列（$errMsg）',
        queuedOffline: true,
      );
    }
  }

  static String _formatSyncError(Object err) {
    if (err is SyncCryptoException) {
      return err.message;
    }
    if (err is DioException) {
      final code = err.response?.statusCode;
      if (code == 413) return '数据包超过体积限制 (413)';
      if (code != null) return 'HTTP $code';
      return '网络不可达';
    }
    return err.toString();
  }
}

final metadataServiceProvider = Provider<MetadataService>((ref) {
  final sync = ref.watch(cloudSyncControllerProvider);
  return MetadataService(
    dio: ref.watch(reellogDioProvider),
    tmdbApiKey: sync.tmdbApiKey,
    bangumiToken: sync.bangumiToken,
  );
});

final sourceAggregatorProvider = Provider<SourceAggregatorService>((ref) {
  return SourceAggregatorService(
    sourceDao: ref.watch(sourceDaoProvider),
    dio: ref.watch(reellogDioProvider),
  );
});

final dataExportServiceProvider = Provider<DataExportService>((ref) {
  return DataExportService(db: ref.watch(appDatabaseProvider));
});
