import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reellog/app/app.dart';
import 'package:reellog/core/theme/reel_theme.dart';
import 'package:reellog/features/home/presentation/home_screen.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/db_provider.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
import 'package:reellog/features/player/engine/reel_media_engine.dart';
import 'package:reellog/features/player/engine/sleep_guard_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late SharedPreferences prefs;
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    await DemoSeedService.seedIfEmpty(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> unmountAndFlushDriftTimers(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets(
    'Auto ACTION clapperboard -> Player telemetry -> speed/source switch -> shutter note -> archive',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late SimulatedReelMediaEngine fakeEngine;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            reelMediaEngineFactoryProvider.overrideWithValue(() {
              fakeEngine = SimulatedReelMediaEngine();
              return fakeEngine;
            }),
          ],
          // 首页已改为片库，这里直接挂旧版轮播首页验证打板→放映流程
          child: const _HomeHarness(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Tap ACTION button on home screen
      await tester.tap(find.byKey(const Key('home-action-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      // Clapperboard OverlayEntry should be visible with live metadata
      expect(find.byKey(const Key('action-clapper-overlay')), findsOneWidget);
      expect(find.byKey(const Key('action-clapper-title')), findsOneWidget);
      expect(find.text('TAKE · 1'), findsOneWidget);
      expect(find.text('[ 自动打板中 · 点击可立即入画 ]'), findsOneWidget);

      // Let auto clapper animation (~1.0s) complete into player screen
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('action-clapper-overlay')), findsNothing);
      expect(find.byKey(const Key('reel-player-screen')), findsOneWidget);
      expect(find.byKey(const Key('player-rec-badge')), findsOneWidget);

      // Advance 3 seconds of active playback -> physical elapsed increases by 3s
      int elapsedSec() {
        final raw = tester
            .widget<Text>(find.byKey(const Key('player-elapsed-val')))
            .data!;
        final parts = raw.split(':').map(int.parse).toList();
        return parts[0] * 3600 + parts[1] * 60 + parts[2];
      }

      final beforeElapsed = elapsedSec();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      final afterElapsed = elapsedSec();
      expect(afterElapsed - beforeElapsed, 3);
      final pausedTarget = tester
          .widget<Text>(find.byKey(const Key('player-elapsed-val')))
          .data!;

      // Pause playback -> advancing 2s must NOT increment physical elapsed
      await tester.tap(find.byKey(const Key('player-pause-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(
        tester.widget<Text>(find.byKey(const Key('player-elapsed-val'))).data,
        pausedTarget,
      );
      expect(find.text('已暂停 · 计时挂起'), findsOneWidget);

      // Resume & cycle speed to 1.25x
      await tester.tap(find.byKey(const Key('player-pause-button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('player-speed-button')));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('player-speed-val'))).data,
        '1.25x',
      );

      // Seamless source switch with custom direct stream URL preserves position (980s)
      await tester.tap(find.byKey(const Key('player-source-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('source-switcher-dialog')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('source-direct-url-input')),
        'https://example.invalid/frieren_ep08.m3u8',
      );
      await tester.tap(find.byKey(const Key('source-direct-url-apply')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(fakeEngine.openedUrls, [
        'https://example.invalid/frieren_ep08.m3u8',
      ]);
      expect(fakeEngine.seekHistory.last, const Duration(seconds: 980));

      // Capture shutter timestamp note
      await tester.tap(find.byKey(const Key('player-shutter-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('shutter-note-dialog')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('shutter-note-input')),
        '芙莉莲抬头望向星空的构图绝美',
      );
      await tester.tap(find.byKey(const Key('shutter-note-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final notes = await db.noteDao.getByMediaId('bgm_frieren');
      expect(notes.length, 1);
      expect(notes.first.mediaTimestampSec, 980);
      expect(notes.first.noteText, '芙莉莲抬头望向星空的构图绝美');

      // Advance 12 more seconds (>= min record 10s) then finish & archive
      await tester.pump(const Duration(seconds: 12));
      await tester.tap(find.byKey(const Key('player-finish-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('reel-player-screen')), findsNothing);
      final sessions = await db.sessionDao.getByMediaId('bgm_frieren');
      // 1 seeded session + 1 newly archived session
      expect(sessions.length, 2);
      final newest = sessions.first;
      expect(newest.wallDurationSec, greaterThanOrEqualTo(10));

      await unmountAndFlushDriftTimers(tester);
    },
  );

  testWidgets(
    'Manual clapperboard mode holds until user drags/taps clapper bar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Enable manual clapper mode via persisted setting
      SharedPreferences.setMockInitialValues(<String, Object>{
        'reellog.appearance.manual_clapper': true,
      });
      prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            reelMediaEngineFactoryProvider.overrideWithValue(
              SimulatedReelMediaEngine.new,
            ),
          ],
          child: const _HomeHarness(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const Key('home-action-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Wait 2 seconds -> manual mode MUST still hold the clapperboard
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('action-clapper-overlay')), findsOneWidget);
      expect(find.text('[ 手动打板模式：点击或下滑打板条啪一声合上入画 ]'), findsOneWidget);
      expect(find.byKey(const Key('reel-player-screen')), findsNothing);

      // Drag downward to snap the clapper bar shut
      await tester.drag(
        find.byKey(const Key('action-clapper-overlay')),
        const Offset(0, 90),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('action-clapper-overlay')), findsNothing);
      expect(find.byKey(const Key('reel-player-screen')), findsOneWidget);

      await tester.tap(find.byKey(const Key('player-finish-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await unmountAndFlushDriftTimers(tester);
    },
  );

  testWidgets(
    'Pending anti-sleep guard record triggers correction dialog on next app launch',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final startUtc = DateTime.utc(2026, 12, 17, 15, 0, 0);
      final lastTouchUtc = startUtc.add(const Duration(minutes: 45));
      final recordedEndUtc = startUtc.add(
        const Duration(hours: 3, minutes: 15),
      );

      await db.sessionDao.appendSession(
        WatchSessionsCompanion.insert(
          sessionId: 'sleep-check-session',
          mediaId: 'bgm_frieren',
          episodeNum: const Value(8),
          episodeTitle: const Value('葬送的芙莉莲'),
          startTime: startUtc,
          endTime: recordedEndUtc,
          wallDurationSec: 11700,
          mediaDurationSec: 11700,
          deviceType: ReelDeviceType.androidPhone.dbValue,
          createdAt: recordedEndUtc,
        ),
      );

      final storage = SleepGuardStorage(prefs);
      await storage.savePending(
        PendingSleepGuard(
          sessionId: 'sleep-check-session',
          mediaId: 'bgm_frieren',
          mediaTitle: '葬送的芙莉莲',
          episodeLabel: 'EP.08',
          startTimeUtc: startUtc,
          lastInteractionUtc: lastTouchUtc,
          recordedEndTimeUtc: recordedEndUtc,
          wallDurationSec: 11700,
          playbackSpeed: 1.0,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
            reelMediaEngineFactoryProvider.overrideWithValue(
              SimulatedReelMediaEngine.new,
            ),
          ],
          child: const ReelLogApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Anti-sleep modal must appear automatically on startup
      expect(find.byKey(const Key('sleep-guard-dialog')), findsOneWidget);
      expect(find.text('核对放映结束时间'), findsOneWidget);

      // Tap apply correction by last touch time (45m = 2700s)
      await tester.tap(find.byKey(const Key('sleep-guard-apply-last-touch')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('sleep-guard-dialog')), findsNothing);
      expect(storage.readPending(), isNull);

      final corrected = await db.sessionDao.getById('sleep-check-session');
      expect(corrected, isNotNull);
      expect(corrected!.wallDurationSec, 2700);
      expect(corrected.mediaDurationSec, 2700);

      await unmountAndFlushDriftTimers(tester);
    },
  );
}

class _HomeHarness extends ConsumerWidget {
  const _HomeHarness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceControllerProvider);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ReelTheme.build(
        themeType: appearance.themeType,
        brightness: Brightness.dark,
      ),
      home: const Scaffold(body: HomeScreen()),
    );
  }
}
