import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/db_provider.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
import 'package:reellog/features/settings/services/data_export_service.dart';
import 'package:reellog/features/sync/providers/sync_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockVpsAdapter implements HttpClientAdapter {
  _MockVpsAdapter({
    required this.expectedToken,
  });

  final String expectedToken;
  bool failNetwork = false;
  int serverVersion = 0;
  Map<String, dynamic>? lastPushBody;
  final List<Map<String, dynamic>> remoteExtraSessions = <Map<String, dynamic>>[];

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

    final token = options.headers['X-ReelLog-Token'];
    if (token != expectedToken) {
      return ResponseBody.fromString(
        jsonEncode(<String, String>{'detail': 'Unauthorized'}),
        401,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>['application/json'],
        },
      );
    }

    if (options.path.endsWith('/api/sync/version')) {
      return _ok(<String, Object?>{
        'version': serverVersion,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }

    if (options.path.endsWith('/api/sync/pull')) {
      return _ok(<String, Object?>{
        'version': serverVersion,
        'media_items': const <Object>[],
        'watch_sessions': remoteExtraSessions,
        'reviews': const <Object>[],
        'timestamp_notes': const <Object>[],
        'video_sources': const <Object>[],
      });
    }

    if (options.path.endsWith('/api/sync/push')) {
      final chunks = <int>[];
      if (requestStream != null) {
        await for (final c in requestStream) {
          chunks.addAll(c);
        }
      }
      final decoded = jsonDecode(utf8.decode(chunks)) as Map<String, dynamic>;
      lastPushBody = decoded;
      serverVersion += 1;
      return _ok(<String, Object?>{
        'version': serverVersion,
        'applied': <String, int>{
          'media_items': (decoded['media_items'] as List).length,
          'watch_sessions': (decoded['watch_sessions'] as List).length,
        },
      });
    }

    return ResponseBody.fromString('{}', 404);
  }

  ResponseBody _ok(Map<String, Object?> json) => ResponseBody.fromString(
        jsonEncode(json),
        200,
        headers: const <String, List<String>>{
          Headers.contentTypeHeader: <String>['application/json'],
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  group('VpsSyncController & VpsSyncService', () {
    test('pulls remote watch_sessions, pushes local state without snapshot_path, and queues offline retries', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await DemoSeedService.seedIfEmpty(db);

      // 添加一条含本地截图路径的快门笔记，验证推送时永不上传 snapshot_path
      await db.noteDao.addNote(
        TimestampNotesCompanion.insert(
          noteId: 'note-local-snap',
          mediaId: 'bgm_frieren',
          mediaTimestampSec: 120,
          noteText: '星象构图镜头',
          snapshotPath: const Value('/local/private/snap.png'),
          createdAt: DateTime.now().toUtc(),
        ),
      );

      final adapter = _MockVpsAdapter(expectedToken: 'my-secret-token');
      adapter.serverVersion = 2;
      adapter.remoteExtraSessions.add(<String, dynamic>{
        'session_id': 'ipad-remote-session-01',
        'media_id': 'bgm_frieren',
        'episode_num': 9,
        'episode_title': '断头台阿乌拉',
        'start_time': '2026-12-18T11:00:00Z',
        'end_time': '2026-12-18T11:24:00Z',
        'wall_duration_sec': 1440,
        'media_duration_sec': 1440,
        'playback_speed': 1.0,
        'rewatch_count': 1,
        'device_type': ReelDeviceType.ipad.dbValue,
        'is_manual': false,
        'created_at': '2026-12-18T11:24:00Z',
      });

      final dio = Dio()..httpClientAdapter = adapter;

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
          reellogDioProvider.overrideWithValue(dio),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(vpsSyncControllerProvider.notifier);
      await controller.saveVpsCredentials(
        endpoint: 'https://sync.reellog.test/',
        token: 'my-secret-token',
      );

      // 1. 断网状态下产生变更 -> 进入本地离线队列
      adapter.failNetwork = true;
      await controller.markDirtyAndSilentPush('offline_change');
      expect(container.read(vpsSyncControllerProvider).pendingChanges, greaterThan(0));

      // 2. 恢复网络后同步 -> 拉取 iPad 场次、推送本地快照并清空离线队列
      adapter.failNetwork = false;
      final res = await controller.syncNow(forcePush: true);
      expect(res.success, isTrue);
      expect(res.pulledCount, 1);
      expect(res.newVersion, 3);
      expect(container.read(vpsSyncControllerProvider).pendingChanges, 0);

      // 验证远端拉取的 iPad 场次已合并入 Drift
      final pulledSession =
          await db.sessionDao.getById('ipad-remote-session-01');
      expect(pulledSession, isNotNull);
      expect(pulledSession!.wallDurationSec, 1440);

      // 验证推送报文不含 snapshot_path 字段
      final pushedNotes = adapter.lastPushBody!['timestamp_notes'] as List;
      expect(pushedNotes.length, 1);
      final firstNote = pushedNotes.first as Map<String, dynamic>;
      expect(firstNote.containsKey('snapshot_path'), isFalse);
      expect(firstNote['note_text'], '星象构图镜头');
    });
  });

  group('DataExportService (JSON + CSV)', () {
    test('exports full JSON backup and UTF-8 BOM CSV sessions to local files', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await DemoSeedService.seedIfEmpty(db);

      final tempDir = await Directory.systemTemp.createTemp('reellog_export_test_');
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
      expect(csvRes.content.startsWith('\uFEFFsession_id,media_id,title'), isTrue);
      expect(csvRes.content, contains('葬送的芙莉莲'));
      expect(csvRes.recordCount, 3);
    });
  });
}
