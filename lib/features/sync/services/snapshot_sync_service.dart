import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/db/app_database.dart';
import '../models/cloud_sync_config.dart';
import 'sync_crypto_service.dart';

/// 可注入的图片压缩函数签名（便于无头测试替换原生平台通道）
typedef SnapshotCompressor = Future<Uint8List> Function(
  Uint8List rawBytes, {
  required int maxDimension,
  required int quality,
});

/// 可注入的网络连接检测函数签名（便于测试 Wi-Fi / 蜂窝 / 离线策略）
typedef ConnectivityChecker = Future<List<ConnectivityResult>> Function();

/// 截图上传异步队列与云端可用截图索引（持久化于 SharedPreferences）
class SnapshotQueueStorage {
  SnapshotQueueStorage(this._prefs);

  static const String _uploadQueueKey = 'reellog.sync.snapshot_upload_queue.v1';
  static const String _cloudIndexKey = 'reellog.sync.cloud_snapshot_ids.v1';

  final SharedPreferences _prefs;

  /// 读取待上传的截图映射表：`noteId -> localPath`
  Map<String, String> readUploadQueue() {
    final raw = _prefs.getString(_uploadQueueKey);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      }
    } catch (_) {}
    return <String, String>{};
  }

  int get pendingCount => readUploadQueue().length;

  Future<int> enqueueUpload(String noteId, String localPath) async {
    final map = readUploadQueue();
    map[noteId] = localPath;
    await _prefs.setString(_uploadQueueKey, jsonEncode(map));
    return map.length;
  }

  Future<int> removeFromUploadQueue(String noteId) async {
    final map = readUploadQueue();
    map.remove(noteId);
    if (map.isEmpty) {
      await _prefs.remove(_uploadQueueKey);
    } else {
      await _prefs.setString(_uploadQueueKey, jsonEncode(map));
    }
    return map.length;
  }

  Future<void> clearUploadQueue() async {
    await _prefs.remove(_uploadQueueKey);
  }

  /// 已知云端 R2 存在加密截帧的 `noteId` 集合（供多端按需下载展示 `[截帧]` 入口）
  Set<String> readCloudSnapshotIds() {
    final raw = _prefs.getString(_cloudIndexKey);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  bool hasCloudSnapshot(String noteId) => readCloudSnapshotIds().contains(noteId);

  Future<void> markCloudSnapshotAvailable(String noteId) async {
    final ids = readCloudSnapshotIds();
    if (ids.add(noteId)) {
      await _prefs.setString(_cloudIndexKey, jsonEncode(ids.toList()));
    }
  }

  Future<void> markCloudSnapshotsAvailable(Iterable<String> noteIds) async {
    final ids = readCloudSnapshotIds();
    final before = ids.length;
    ids.addAll(noteIds);
    if (ids.length != before) {
      await _prefs.setString(_cloudIndexKey, jsonEncode(ids.toList()));
    }
  }
}

/// 时间戳笔记截图压缩、加密上传与按需解密缓存服务
///
/// - 压缩规格：最大边长 `1080px`、**WebP (`quality: 75`)**，单张体积控在 `60~100 KB`，
///   加密后硬限制 `<= 500 KB`（与 Cloudflare Worker 500 KB 防滥用上限严格对齐）；
/// - 独立异步上传队列：受设置页「同步时间戳截图（仅 Wi-Fi / 始终 / 关闭）」流量控制；
/// - 按需下载：另一台设备仅在点开对应影评/快门笔记时才下载 `.enc` 并解密缓存至本地。
class SnapshotSyncService {
  SnapshotSyncService({
    required this.db,
    required this.crypto,
    required this.queueStorage,
    Dio? dio,
    SnapshotCompressor? compressor,
    ConnectivityChecker? connectivityChecker,
    Future<Directory> Function()? cacheDirectoryResolver,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 15),
              ),
            ),
        _compressor = compressor ?? defaultWebpCompressor,
        _connectivityChecker =
            connectivityChecker ?? (() => Connectivity().checkConnectivity()),
        _cacheDirectoryResolver =
            cacheDirectoryResolver ?? getApplicationDocumentsDirectory;

  /// 与 Cloudflare Worker 单文件硬限制一致：500 KB
  static const int maxEncryptedBytes = 500 * 1024;
  static const int targetMaxDimension = 1080;
  static const int targetWebpQuality = 75;

  final AppDatabase db;
  final SyncCryptoService crypto;
  final SnapshotQueueStorage queueStorage;
  final Dio _dio;
  final SnapshotCompressor _compressor;
  final ConnectivityChecker _connectivityChecker;
  final Future<Directory> Function() _cacheDirectoryResolver;

  /// 默认压缩实现：移动端调用 `flutter_image_compress` 转 WebP (1080px / q75)，
  /// 桌面/不支持原生通道的环境降级返回原字节以确保无崩溃。
  static Future<Uint8List> defaultWebpCompressor(
    Uint8List rawBytes, {
    required int maxDimension,
    required int quality,
  }) async {
    final supportsNative = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);
    if (!supportsNative) return rawBytes;
    try {
      final result = await FlutterImageCompress.compressWithList(
        rawBytes,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality,
        format: CompressFormat.webp,
      );
      return result.isNotEmpty ? result : rawBytes;
    } catch (_) {
      return rawBytes;
    }
  }

  /// 将截图字节压缩为 WebP（必要时二次降质以保证加密后 <= 500 KB）
  Future<Uint8List> compressForCloud(Uint8List rawBytes) async {
    var compressed = await _compressor(
      rawBytes,
      maxDimension: targetMaxDimension,
      quality: targetWebpQuality,
    );
    // 为 AES-GCM 32 字节头/nonce/MAC 留出余量
    const safePlainCeiling = maxEncryptedBytes - 64;
    if (compressed.length > safePlainCeiling) {
      compressed = await _compressor(
        compressed,
        maxDimension: 900,
        quality: 55,
      );
    }
    if (compressed.length > safePlainCeiling) {
      compressed = await _compressor(
        compressed,
        maxDimension: 720,
        quality: 42,
      );
    }
    return compressed;
  }

  /// 检查当前网络状态是否满足用户的截图流量控制策略
  Future<bool> isUploadAllowedByPolicy(SnapshotSyncPolicy policy) async {
    if (policy == SnapshotSyncPolicy.off) return false;
    final results = await _connectivityChecker();
    if (results.isEmpty ||
        results.every((r) => r == ConnectivityResult.none)) {
      return false;
    }
    if (policy == SnapshotSyncPolicy.always) return true;
    return results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
  }

  /// 异步冲刷独立截图上传队列（压缩 -> AES-256-GCM 加密为 `.enc` -> PUT 至 Cloudflare R2）
  Future<int> flushUploadQueue({
    required String endpoint,
    required String syncCode,
    required SnapshotSyncPolicy policy,
  }) async {
    if (!await isUploadAllowedByPolicy(policy)) return 0;

    final queue = queueStorage.readUploadQueue();
    if (queue.isEmpty) return 0;

    final userHash = await crypto.deriveUserHash(syncCode);
    int uploaded = 0;

    for (final entry in queue.entries) {
      final noteId = entry.key;
      final localPath = entry.value;
      final file = File(localPath);
      if (!file.existsSync()) {
        await queueStorage.removeFromUploadQueue(noteId);
        continue;
      }

      try {
        final rawBytes = await file.readAsBytes();
        final webpBytes = await compressForCloud(rawBytes);
        final encrypted = await crypto.encryptMediaBytes(
          syncCode: syncCode,
          plainBytes: webpBytes,
        );
        if (encrypted.length > maxEncryptedBytes) {
          // 即使二次压缩仍超 500 KB，避免无限阻塞队列，跳过该张
          await queueStorage.removeFromUploadQueue(noteId);
          continue;
        }

        await _dio.put<dynamic>(
          '$endpoint/api/sync/$userHash/media/$noteId',
          data: Stream<List<int>>.fromIterable(<List<int>>[encrypted]),
          options: Options(
            headers: <String, Object>{
              'Content-Type': 'application/octet-stream',
              'Content-Length': encrypted.length,
            },
          ),
        );

        await queueStorage.removeFromUploadQueue(noteId);
        await queueStorage.markCloudSnapshotAvailable(noteId);
        uploaded++;
      } catch (_) {
        // 断网或服务端暂时不可用，留在队列中等下次重试
      }
    }

    return uploaded;
  }

  /// 按需加载并解密笔记截图：优先读本地缓存，缺失时再从 R2 拉取 `.enc` 解密落盘
  Future<File?> fetchOrLoadSnapshot({
    required TimestampNote note,
    required String endpoint,
    required String syncCode,
    required bool cloudEnabled,
  }) async {
    // 1. 优先命中已有本地文件
    if (note.snapshotPath != null && note.snapshotPath!.trim().isNotEmpty) {
      final local = File(note.snapshotPath!.trim());
      if (local.existsSync()) return local;
    }

    final cacheDir = await _resolveSnapshotCacheDir();
    final cachedFile = File(p.join(cacheDir.path, '${note.noteId}.webp'));
    if (cachedFile.existsSync()) {
      await _updateLocalSnapshotPath(note.noteId, cachedFile.path);
      return cachedFile;
    }

    if (!cloudEnabled ||
        endpoint.trim().isEmpty ||
        syncCode.trim().isEmpty) {
      return null;
    }

    // 2. 按需从 Cloudflare R2 下载 `.enc` 密文并本地解密缓存
    final userHash = await crypto.deriveUserHash(syncCode);
    final resp = await _dio.get<List<int>>(
      '$endpoint/api/sync/$userHash/media/${note.noteId}',
      options: Options(responseType: ResponseType.bytes),
    );
    final raw = resp.data;
    if (raw == null || raw.isEmpty) return null;

    final plainWebp = await crypto.decryptMediaBytes(
      syncCode: syncCode,
      encryptedBytes: Uint8List.fromList(raw),
    );

    if (!cacheDir.existsSync()) {
      await cacheDir.create(recursive: true);
    }
    await cachedFile.writeAsBytes(plainWebp, flush: true);
    await _updateLocalSnapshotPath(note.noteId, cachedFile.path);
    await queueStorage.markCloudSnapshotAvailable(note.noteId);
    return cachedFile;
  }

  Future<Directory> _resolveSnapshotCacheDir() async {
    final base = await _cacheDirectoryResolver();
    return Directory(p.join(base.path, 'reellog_snapshots'));
  }

  Future<void> _updateLocalSnapshotPath(String noteId, String path) async {
    await (db.update(db.timestampNotes)
          ..where((t) => t.noteId.equals(noteId)))
        .write(TimestampNotesCompanion(snapshotPath: Value(path)));
  }
}
