import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/db_provider.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
import 'package:reellog/features/settings/services/data_export_service.dart';
import 'package:reellog/features/sync/providers/sync_providers.dart';
import 'package:reellog/features/sync/services/snapshot_sync_service.dart';
import 'package:reellog/features/sync/services/sync_crypto_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 内存态 Cloudflare Workers + R2 适配器（严格校验路径格式、密文不透明性与 500 KB 限制）
class _MockCfWorkerR2Adapter implements HttpClientAdapter {
  bool failNetwork = false;
  final Map<String, List<Map<String, Object?>>> deltasByUserHash =
      <String, List<Map<String, Object?>>>{};
  final Map<String, Uint8List> mediaObjects = <String, Uint8List>{};
  final List<String> seenRawPayloads = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (failNetwork) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'offline',
      );
    }

    final path = options.uri.path;

    // GET /api/sync/:user_hash/version
    final verMatch = RegExp(r'^/api/sync/([a-f0-9]{32})/version$')
        .firstMatch(path);
    if (verMatch != null && options.method == 'GET') {
      final hash = verMatch.group(1)!;
      final list = deltasByUserHash[hash] ?? const <Map<String, Object?>>[];
      return _jsonOk(<String, Object?>{
        'version': list.length,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }

    // GET /api/sync/:user_hash/pull?since=N
    final pullMatch = RegExp(r'^/api/sync/([a-f0-9]{32})/pull$')
        .firstMatch(path);
    if (pullMatch != null && options.method == 'GET') {
      final hash = pullMatch.group(1)!;
      final since =
          int.tryParse(options.uri.queryParameters['since'] ?? '0') ?? 0;
      final list = deltasByUserHash[hash] ?? const <Map<String, Object?>>[];
      final filtered = list
          .where((d) => (d['version'] as int) > since)
          .toList();
      return _jsonOk(<String, Object?>{
        'version': list.length,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'deltas': filtered,
      });
    }

    // POST /api/sync/:user_hash/push
    final pushMatch = RegExp(r'^/api/sync/([a-f0-9]{32})/push$')
        .firstMatch(path);
    if (pushMatch != null && options.method == 'POST') {
      final hash = pushMatch.group(1)!;
      final rawBytes = await _readStream(requestStream);
      final rawStr = utf8.decode(rawBytes);
      seenRawPayloads.add(rawStr);
      final body = jsonDecode(rawStr) as Map<String, dynamic>;
      final payload = body['payload'] as String;
      final list = deltasByUserHash.putIfAbsent(
        hash,
        () => <Map<String, Object?>>[],
      );
      final nextVer = list.length + 1;
      list.add(<String, Object?>{
        'version': nextVer,
        'payload': payload,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return _jsonOk(<String, Object?>{
        'version': nextVer,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }

    // PUT / GET /api/sync/:user_hash/media/:note_id
    final mediaMatch = RegExp(
      r'^/api/sync/([a-f0-9]{32})/media/([a-zA-Z0-9_-]+)$',
    ).firstMatch(path);
    if (mediaMatch != null) {
      final key = '${mediaMatch.group(1)}/${mediaMatch.group(2)}';
      if (options.method == 'PUT') {
        final rawBytes = await _readStream(requestStream);
        if (rawBytes.length > SnapshotSyncService.maxEncryptedBytes) {
          return ResponseBody.fromString('{"error":"too large"}', 413);
        }
        mediaObjects[key] = rawBytes;
        return _jsonOk(<String, Object?>{
          'ok': true,
          'note_id': mediaMatch.group(2),
          'size': rawBytes.length,
        });
      }
      if (options.method == 'GET') {
        final stored = mediaObjects[key];
        if (stored == null) {
          return ResponseBody.fromString('{"error":"not found"}', 404);
        }
        return ResponseBody.fromBytes(
          stored,
          200,
          headers: const <String, List<String>>{
            Headers.contentTypeHeader: <String>['application/octet-stream'],
          },
        );
      }
    }

    return ResponseBody.fromString('{"error":"not found"}', 404);
  }

  Future<Uint8List> _readStream(Stream<Uint8List>? stream) async {
    if (stream == null) return Uint8List(0);
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      builder.add(chunk);
    }
    return builder.toBytes();
  }

  ResponseBody _jsonOk(Map<String, Object?> json) => ResponseBody.fromString(
    jsonEncode(json),
    200,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json; charset=utf-8'],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SyncCryptoService (Zero-Knowledge SHA-256 + AES-256-GCM + Gzip)', () {
    test('generates Sync Code, derives 32-char SHA-256 user_hash, and encrypts/decrypts JSON & media', () async {
      final crypto = SyncCryptoService(pbkdf2Iterations: 1000);
      final code = SyncCryptoService.generateSyncCode();
      expect(
        code,
        matches(
          RegExp(r'^REEL-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}$'),
        ),
      );

      final hash = await crypto.deriveUserHash(code);
      expect(hash, matches(RegExp(r'^[a-f0-9]{32}$')));

      // Encrypt + decrypt JSON payload
      final plain = <String, Object?>{'title': '葬送的芙莉莲', 'note': '绝美构图 · 花田魔法'};
      final encrypted = await crypto.encryptJsonPayload(
        syncCode: code,
        payload: plain,
      );
      expect(encrypted, isNot(contains('葬送的芙莉莲')));
      expect(encrypted, isNot(contains(code)));

      final decrypted = await crypto.decryptJsonPayload(
        syncCode: code,
        encoded: encrypted,
      );
      expect(decrypted['title'], '葬送的芙莉莲');
      expect(decrypted['note'], '绝美构图 · 花田魔法');

      // Wrong Sync Code fails GCM authentication
      await expectLater(
        () => crypto.decryptJsonPayload(
          syncCode: 'REEL-WRONG-KEY-0000',
          encoded: encrypted,
        ),
        throwsA(isA<SyncCryptoException>()),
      );

      // Media bytes encryption & tamper detection
      final fakeWebp = Uint8List.fromList(
        utf8.encode('RIFF....WEBPVP8_DEMO_STILL'),
      );
      final encMedia = await crypto.encryptMediaBytes(
        syncCode: code,
        plainBytes: fakeWebp,
      );
      expect(utf8.decode(encMedia.sublist(0, 4)), 'RLM1');
      final decMedia = await crypto.decryptMediaBytes(
        syncCode: code,
        encryptedBytes: encMedia,
      );
      expect(decMedia, fakeWebp);
    });
  });

  group('Multi-Device CloudSyncController + SnapshotSyncService (Workers + R2)', () {
    test('syncs encrypted data across two devices, enforces Wi-Fi snapshot policy, and decrypts still on demand', () async {
      final r2Adapter = _MockCfWorkerR2Adapter();
      final sharedDio = Dio()..httpClientAdapter = r2Adapter;
      final sharedCrypto = SyncCryptoService(pbkdf2Iterations: 1000);
      const syncCode = 'REEL-8F9A-3C2B-7E1D';
      const workerUrl = 'https://reellog-sync-worker.workers.dev';

      // --- Device A: has seed data + a shutter note with local screenshot ---
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefsA = await SharedPreferences.getInstance();
      final dbA = AppDatabase(NativeDatabase.memory());
      addTearDown(dbA.close);
      await DemoSeedService.seedIfEmpty(dbA);

      final dirA = await Directory.systemTemp.createTemp('reellog_dev_a_');
      addTearDown(() => dirA.delete(recursive: true));
      final rawShotFile = File('${dirA.path}/shot_raw.png');
      final rawShotBytes = Uint8List.fromList(
        List<int>.generate(4096, (i) => (i * 31) % 256),
      );
      await rawShotFile.writeAsBytes(rawShotBytes);

      await dbA.noteDao.addNote(
        TimestampNotesCompanion.insert(
          noteId: 'note-frieren-still-1',
          mediaId: 'bgm_frieren',
          episodeNum: const Value(8),
          mediaTimestampSec: 642,
          noteText: '星象构图镜头',
          snapshotPath: Value(rawShotFile.path),
          createdAt: DateTime.now().toUtc(),
        ),
      );

      var currentNetwork = <ConnectivityResult>[ConnectivityResult.mobile];
      int compressInvocations = 0;
      final fakeWebpOut = Uint8List.fromList(
        utf8.encode('RIFF_COMPRESSED_WEBP_1080_Q75'),
      );

      final containerA = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefsA),
          appDatabaseProvider.overrideWithValue(dbA),
          reellogDioProvider.overrideWithValue(sharedDio),
          syncCryptoServiceProvider.overrideWithValue(sharedCrypto),
          snapshotSyncServiceProvider.overrideWith((ref) {
            return SnapshotSyncService(
              db: dbA,
              crypto: sharedCrypto,
              queueStorage: ref.watch(snapshotQueueStorageProvider),
              dio: sharedDio,
              connectivityChecker: () async => currentNetwork,
              cacheDirectoryResolver: () async => dirA,
              compressor:
                  (bytes, {required maxDimension, required quality}) async {
                    compressInvocations++;
                    expect(maxDimension, 1080);
                    expect(quality, 75);
                    return fakeWebpOut;
                  },
            );
          }),
        ],
      );
      addTearDown(containerA.dispose);

      final ctrlA = containerA.read(cloudSyncControllerProvider.notifier);
      await ctrlA.configureCloudSync(
        syncCode: syncCode,
        workerEndpoint: workerUrl,
        enableNow: true,
      );

      // 1. Offline push queues cleanly
      r2Adapter.failNetwork = true;
      await ctrlA.markDirtyAndSilentPush('offline_edit');
      expect(
        containerA.read(cloudSyncControllerProvider).pendingChanges,
        greaterThan(0),
      );

      // 2. Back online -> push encrypted text delta to R2
      r2Adapter.failNetwork = false;
      final pushRes = await ctrlA.syncNow(forcePush: true);
      expect(pushRes.success, isTrue);
      expect(pushRes.newVersion, 1);
      expect(containerA.read(cloudSyncControllerProvider).pendingChanges, 0);

      // Zero-knowledge assertion: server never received plaintext title or sync code
      expect(r2Adapter.seenRawPayloads.single, isNot(contains('葬送的芙莉莲')));
      expect(r2Adapter.seenRawPayloads.single, isNot(contains(syncCode)));

      // 3. Enqueue snapshot under Wi-Fi-only policy while on cellular -> stays queued!
      await ctrlA.enqueueSnapshotUpload(
        noteId: 'note-frieren-still-1',
        localPath: rawShotFile.path,
      );
      await ctrlA.flushSnapshotQueueAsync();
      expect(r2Adapter.mediaObjects, isEmpty);
      expect(containerA.read(cloudSyncControllerProvider).pendingSnapshots, 1);

      // 4. Switch to Wi-Fi -> compresses to WebP (1080px, q75), encrypts as .enc, uploads to R2
      currentNetwork = <ConnectivityResult>[ConnectivityResult.wifi];
      final uploaded = await ctrlA.flushSnapshotQueueAsync();
      expect(uploaded, 1);
      expect(compressInvocations, 1);
      expect(containerA.read(cloudSyncControllerProvider).pendingSnapshots, 0);
      expect(r2Adapter.mediaObjects.length, 1);
      // Verify stored R2 object is encrypted (.enc with RLM1 magic), NOT plaintext WebP
      final storedEnc = r2Adapter.mediaObjects.values.single;
      expect(utf8.decode(storedEnc.sublist(0, 4)), 'RLM1');
      expect(storedEnc, isNot(fakeWebpOut));

      // --- Device B: clean empty DB, enters the SAME Sync Code ---
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefsB = await SharedPreferences.getInstance();
      final dbB = AppDatabase(NativeDatabase.memory());
      addTearDown(dbB.close);
      final dirB = await Directory.systemTemp.createTemp('reellog_dev_b_');
      addTearDown(() => dirB.delete(recursive: true));

      final containerB = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefsB),
          appDatabaseProvider.overrideWithValue(dbB),
          reellogDioProvider.overrideWithValue(sharedDio),
          syncCryptoServiceProvider.overrideWithValue(sharedCrypto),
          snapshotSyncServiceProvider.overrideWith((ref) {
            return SnapshotSyncService(
              db: dbB,
              crypto: sharedCrypto,
              queueStorage: ref.watch(snapshotQueueStorageProvider),
              dio: sharedDio,
              connectivityChecker: () async => <ConnectivityResult>[
                ConnectivityResult.wifi,
              ],
              cacheDirectoryResolver: () async => dirB,
            );
          }),
        ],
      );
      addTearDown(containerB.dispose);

      final ctrlB = containerB.read(cloudSyncControllerProvider.notifier);
      await ctrlB.configureCloudSync(
        syncCode: syncCode,
        workerEndpoint: workerUrl,
        enableNow: true,
      );
      final pullRes = await ctrlB.syncNow(forcePush: false);
      expect(pullRes.success, isTrue);
      expect(pullRes.newVersion, 1);

      // Device B now has all 6 shows, 3 sessions, 2 reviews, and the note!
      final mediaB = await dbB.select(dbB.mediaItems).get();
      final sessionsB = await dbB.sessionDao.getInRange();
      final notesB = await dbB.noteDao.getByMediaId('bgm_frieren');
      expect(mediaB.length, 6);
      expect(sessionsB.length, 3);
      expect(notesB.length, 1);
      expect(notesB.first.noteText, '星象构图镜头');
      // Still frame is NOT downloaded eagerly; only marked available for on-demand fetch
      expect(notesB.first.snapshotPath, isNull);
      expect(ctrlB.noteHasAvailableSnapshot(notesB.first), isTrue);

      // 5. Device B opens the note -> on-demand download + AES-256-GCM decrypt + local WebP cache!
      final fetchedFile = await ctrlB.fetchNoteSnapshotOnDemand(notesB.first);
      expect(fetchedFile, isNotNull);
      expect(fetchedFile!.existsSync(), isTrue);
      expect(await fetchedFile.readAsBytes(), fakeWebpOut);

      // Local DB snapshotPath is now updated for instant subsequent reads
      final updatedNoteB = (await dbB.noteDao.getByMediaId('bgm_frieren'))
          .first;
      expect(updatedNoteB.snapshotPath, fetchedFile.path);
    });
  });

  group('DataExportService (JSON + CSV)', () {
    test(
      'exports full JSON backup and UTF-8 BOM CSV sessions to local files',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        await DemoSeedService.seedIfEmpty(db);

        final tempDir = await Directory.systemTemp.createTemp(
          'reellog_export_test_',
        );
        addTearDown(() => tempDir.delete(recursive: true));

        final exporter = DataExportService(
          db: db,
          directoryResolver: () async => tempDir,
        );

        final jsonRes = await exporter.exportJsonToFile(vpsVersion: 7);
        expect(File(jsonRes.filePath).existsSync(), isTrue);
        final parsed = jsonDecode(jsonRes.content) as Map<String, dynamic>;
        expect(parsed['app'], 'ReelLog');
        expect(parsed['vps_version'], 7);
        expect((parsed['media_items'] as List).length, 6);
        expect((parsed['watch_sessions'] as List).length, 3);

        final csvRes = await exporter.exportCsvToFile();
        expect(File(csvRes.filePath).existsSync(), isTrue);
        expect(
          csvRes.content.startsWith('\uFEFFsession_id,media_id,title'),
          isTrue,
        );
        expect(csvRes.content, contains('葬送的芙莉莲'));
        expect(csvRes.recordCount, 3);
      },
    );
  });
}
