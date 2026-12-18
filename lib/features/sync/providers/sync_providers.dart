import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../data/db/db_provider.dart';
import '../../library/services/metadata_service.dart';
import '../../settings/services/data_export_service.dart';
import '../../sources/services/source_aggregator_service.dart';
import '../models/vps_sync_config.dart';
import '../services/sync_queue_storage.dart';
import '../services/vps_sync_service.dart';

/// 可在测试中覆写的共享 Dio 实例
final reellogDioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 12),
    ),
  );
});

final syncQueueStorageProvider = Provider<SyncQueueStorage>((ref) {
  return SyncQueueStorage(ref.watch(sharedPreferencesProvider));
});

final vpsSyncServiceProvider = Provider<VpsSyncService>((ref) {
  return VpsSyncService(
    db: ref.watch(appDatabaseProvider),
    dio: ref.watch(reellogDioProvider),
  );
});

final vpsSyncControllerProvider =
    NotifierProvider<VpsSyncController, VpsSyncState>(VpsSyncController.new);

/// VPS 同步配置持久化、断网队列管理与静默同步控制器
class VpsSyncController extends Notifier<VpsSyncState> {
  static const String _keyEndpoint = 'reellog.vps.endpoint';
  static const String _keyToken = 'reellog.vps.token';
  static const String _keyVersion = 'reellog.vps.version';
  static const String _keyLastSyncedAt = 'reellog.vps.last_synced_at';
  static const String _keyTmdbKey = 'reellog.meta.tmdb_api_key';
  static const String _keyBangumiToken = 'reellog.meta.bangumi_token';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  SyncQueueStorage get _queue => ref.read(syncQueueStorageProvider);

  @override
  VpsSyncState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final queue = ref.watch(syncQueueStorageProvider);
    final lastIso = prefs.getString(_keyLastSyncedAt);
    return VpsSyncState(
      endpoint: prefs.getString(_keyEndpoint) ?? '',
      token: prefs.getString(_keyToken) ?? '',
      lastSyncedVersion: prefs.getInt(_keyVersion) ?? 0,
      lastSyncedAt: lastIso != null ? DateTime.tryParse(lastIso) : null,
      pendingChanges: queue.pendingCount,
      tmdbApiKey: prefs.getString(_keyTmdbKey) ?? '',
      bangumiToken: prefs.getString(_keyBangumiToken) ?? '',
    );
  }

  Future<void> saveVpsCredentials({
    required String endpoint,
    required String token,
  }) async {
    final cleanEndpoint = endpoint.trim();
    final cleanToken = token.trim();
    await _prefs.setString(_keyEndpoint, cleanEndpoint);
    await _prefs.setString(_keyToken, cleanToken);
    state = state.copyWith(
      endpoint: cleanEndpoint,
      token: cleanToken,
      clearLastError: true,
    );
  }

  Future<void> saveMetadataKeys({
    required String tmdbApiKey,
    required String bangumiToken,
  }) async {
    final cleanTmdb = tmdbApiKey.trim();
    final cleanBgm = bangumiToken.trim();
    await _prefs.setString(_keyTmdbKey, cleanTmdb);
    await _prefs.setString(_keyBangumiToken, cleanBgm);
    state = state.copyWith(
      tmdbApiKey: cleanTmdb,
      bangumiToken: cleanBgm,
    );
  }

  /// 登记本地变更并立即尝试静默推送（若未配置或断网则保留在离线队列中等待补传）
  Future<void> markDirtyAndSilentPush(String reasonTag) async {
    final count = await _queue.enqueue(reasonTag);
    state = state.copyWith(pendingChanges: count);
    if (!state.isConfigured) return;
    await syncNow(forcePush: true, silent: true);
  }

  /// 冷启动或切回前台极速校验版本（若本地有离线队列则顺带补传）
  Future<void> checkOnLaunchOrResume() async {
    if (!state.isConfigured || state.isSyncing) return;
    await syncNow(forcePush: _queue.hasPending, silent: true);
  }

  /// 切后台时（AppLifecycleState.paused）静默推送挂起变更
  Future<void> syncOnBackground() async {
    if (!state.isConfigured || state.isSyncing) return;
    if (!_queue.hasPending) return;
    await syncNow(forcePush: true, silent: true);
  }

  /// 手动或自动执行一次完整同步校验 + 增量拉取/推送
  Future<VpsSyncResult> syncNow({
    bool forcePush = true,
    bool silent = false,
  }) async {
    if (!state.isConfigured) {
      return VpsSyncResult(
        success: false,
        previousVersion: state.lastSyncedVersion,
        newVersion: state.lastSyncedVersion,
        pulledCount: 0,
        pushedCount: 0,
        message: '请先配置个人 VPS 地址与 X-ReelLog-Token',
      );
    }
    if (state.isSyncing) {
      return VpsSyncResult(
        success: false,
        previousVersion: state.lastSyncedVersion,
        newVersion: state.lastSyncedVersion,
        pulledCount: 0,
        pushedCount: 0,
        message: '同步正在进行中…',
      );
    }

    final prevVer = state.lastSyncedVersion;
    state = state.copyWith(isSyncing: true, clearLastError: true);

    try {
      final service = ref.read(vpsSyncServiceProvider);
      final result = await service.synchronize(
        endpoint: state.normalizedEndpoint,
        token: state.token.trim(),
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
        lastMessage: result.message,
        clearLastError: true,
      );
      return result;
    } catch (err) {
      final pending = await _queue.enqueue('retry_${DateTime.now().millisecondsSinceEpoch}');
      final errMsg = _formatSyncError(err);
      state = state.copyWith(
        isSyncing: false,
        pendingChanges: pending,
        lastError: silent ? state.lastError : errMsg,
      );
      return VpsSyncResult(
        success: false,
        previousVersion: prevVer,
        newVersion: prevVer,
        pulledCount: 0,
        pushedCount: 0,
        message: '暂离线，已进入本地补传队列（$errMsg）',
        queuedOffline: true,
      );
    }
  }

  static String _formatSyncError(Object err) {
    if (err is DioException) {
      final code = err.response?.statusCode;
      if (code == 401) return 'Token 校验失败 (401)';
      if (code != null) return 'HTTP $code';
      return '网络不可达';
    }
    return err.toString();
  }
}

final metadataServiceProvider = Provider<MetadataService>((ref) {
  final sync = ref.watch(vpsSyncControllerProvider);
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
