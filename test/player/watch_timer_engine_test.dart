import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/features/player/engine/sleep_guard_storage.dart';
import 'package:reellog/features/player/engine/watch_timer_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('WatchTimerEngine precise timing state machine (SPEC 4.2)', () {
    test('counts only when playing == true && buffering == false, tracks speed independently', () {
      var now = DateTime.utc(2026, 12, 18, 20, 0, 0);
      var idSeq = 0;
      final engine = WatchTimerEngine(
        mediaId: 'bgm_frieren',
        mediaTitle: '葬送的芙莉莲',
        episodeNum: 8,
        episodeLabel: 'EP.08',
        episodeTitle: '葬送的芙莉莲',
        rewatchCount: 1,
        deviceType: ReelDeviceType.androidPhone,
        clock: () => now,
        idGenerator: () => 'uuid-${++idSeq}',
      );

      // Paused initially -> ticks MUST NOT count
      for (var i = 0; i < 5; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.totalWallDurationSec, 0);
      expect(engine.state.totalMediaDurationSec, 0);

      // Playing but buffering -> ticks MUST NOT count
      engine.updatePlaybackState(playing: true, buffering: true);
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.totalWallDurationSec, 0);
      expect(engine.state.totalMediaDurationSec, 0);

      // Playing & not buffering at 1.0x for 10s
      engine.updatePlaybackState(playing: true, buffering: false);
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.totalWallDurationSec, 10);
      expect(engine.state.totalMediaDurationSec, 10);

      // Switch to 1.5x for 10s -> wall +10, media +15
      engine.setPlaybackSpeed(1.5);
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.totalWallDurationSec, 20);
      expect(engine.state.totalMediaDurationSec, 25);

      // Buffering mid-playback pauses counting cleanly
      engine.updatePlaybackState(playing: true, buffering: true);
      for (var i = 0; i < 3; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.totalWallDurationSec, 20);
      expect(engine.state.totalMediaDurationSec, 25);

      final finalSlice = engine.finishAndSettle();
      expect(finalSlice, isNotNull);
      expect(finalSlice!.sessionId, 'uuid-1');
      expect(finalSlice.wallDurationSec, 20);
      expect(finalSlice.mediaDurationSec, 25);
      expect(finalSlice.playbackSpeed, 1.25);
    });

    test('pause < 10 minutes keeps same UUID; pause >= 10 minutes auto-slices and creates new UUID', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      var now = DateTime.utc(2026, 12, 18, 21, 0, 0);
      var idSeq = 0;
      final settled = <WatchSessionSlice>[];

      final engine = WatchTimerEngine(
        mediaId: 'bgm_frieren',
        mediaTitle: '葬送的芙莉莲',
        episodeNum: 8,
        episodeLabel: 'EP.08',
        rewatchCount: 1,
        deviceType: ReelDeviceType.ipad,
        clock: () => now,
        idGenerator: () => 'sess-${++idSeq}',
        onSliceSettled: settled.add,
      );

      // Watch 30s
      engine.updatePlaybackState(playing: true, buffering: false);
      for (var i = 0; i < 30; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.activeSessionId, 'sess-1');

      // Pause for 9 minutes 59 seconds -> MUST NOT slice
      engine.updatePlaybackState(playing: false, buffering: false);
      now = now.add(const Duration(minutes: 9, seconds: 59));
      expect(engine.checkIdleSlice(), isNull);
      engine.updatePlaybackState(playing: true, buffering: false);
      expect(settled, isEmpty);
      expect(engine.state.activeSessionId, 'sess-1');

      // Watch 10 more seconds (total 40s in sess-1)
      for (var i = 0; i < 10; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(engine.state.segmentWallDurationSec, 40);

      // Pause for 10 minutes 1 second -> MUST auto-slice sess-1
      engine.updatePlaybackState(playing: false, buffering: false);
      now = now.add(const Duration(minutes: 10, seconds: 1));
      final autoSlice = engine.onTick();
      expect(autoSlice, isNotNull);
      expect(autoSlice!.sessionId, 'sess-1');
      expect(autoSlice.wallDurationSec, 40);
      expect(settled.length, 1);

      // Additional paused ticks must NOT emit duplicate slices
      now = now.add(const Duration(seconds: 5));
      expect(engine.onTick(), isNull);
      expect(settled.length, 1);

      // Resume -> MUST allocate a brand-new UUID (sess-2)
      engine.updatePlaybackState(playing: true, buffering: false);
      expect(engine.state.activeSessionId, 'sess-2');

      for (var i = 0; i < 15; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      final secondSlice = engine.finishAndSettle();
      expect(secondSlice, isNotNull);
      expect(secondSlice!.sessionId, 'sess-2');
      expect(secondSlice.wallDurationSec, 15);
      expect(settled.length, 2);

      // Persist both slices via append-only SessionDao
      for (final s in settled) {
        await db.sessionDao.appendSession(s.toCompanion());
      }
      final rows = await db.sessionDao.getByMediaId('bgm_frieren');
      expect(rows.length, 2);
      expect(rows.map((r) => r.sessionId).toSet(), {'sess-1', 'sess-2'});
    });

    test(
      'backgrounding >= 10 minutes auto-slices and opens new UUID on resume',
      () {
        var now = DateTime.utc(2026, 12, 18, 22, 0, 0);
        var idSeq = 0;
        final settled = <WatchSessionSlice>[];

        final engine = WatchTimerEngine(
          mediaId: 'bgm_ghost',
          mediaTitle: '攻壳机动队',
          episodeNum: 14,
          episodeLabel: 'EP.14',
          rewatchCount: 2,
          deviceType: ReelDeviceType.androidPhone,
          clock: () => now,
          idGenerator: () => 'bg-uuid-${++idSeq}',
          onSliceSettled: settled.add,
        );

        engine.updatePlaybackState(playing: true, buffering: false);
        for (var i = 0; i < 25; i++) {
          now = now.add(const Duration(seconds: 1));
          engine.onTick();
        }

        // Send app to background for 11 minutes
        engine.onAppLifecycleChanged(AppLifecycleState.paused);
        now = now.add(const Duration(minutes: 11));
        final bgSlice = engine.onAppLifecycleChanged(AppLifecycleState.resumed);

        expect(bgSlice, isNotNull);
        expect(bgSlice!.sessionId, 'bg-uuid-1');
        expect(bgSlice.wallDurationSec, 25);
        expect(engine.state.activeSessionId, 'bg-uuid-2');

        // Continue watching for 12s under the new session ID (min record = 10s)
        for (var i = 0; i < 12; i++) {
          now = now.add(const Duration(seconds: 1));
          engine.onTick();
        }
        final tail = engine.finishAndSettle();
        expect(tail, isNotNull);
        expect(tail!.sessionId, 'bg-uuid-2');
        expect(tail.wallDurationSec, 12);
      },
    );

    test('anti-sleep detection triggers after continuous unattended playback and resets on touch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final storage = SleepGuardStorage(prefs);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      var now = DateTime.utc(2026, 12, 18, 23, 0, 0);
      PendingSleepGuard? detected;

      final engine = WatchTimerEngine(
        mediaId: 'tmdb_season',
        mediaTitle: '漫长的季节',
        episodeNum: 6,
        episodeLabel: 'EP.06',
        rewatchCount: 1,
        deviceType: ReelDeviceType.ipad,
        sleepDetectionThreshold: const Duration(minutes: 150),
        clock: () => now,
        idGenerator: () => 'sleep-uuid-1',
        onSleepSuspected: (record) {
          detected = record;
        },
      );

      engine.updatePlaybackState(playing: true, buffering: false);

      // Watch 60 minutes, then user touches screen -> resets unattended counter
      for (var i = 0; i < 3600; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(detected, isNull);
      engine.recordUserInteraction();
      final lastTouchTime = now;
      expect(engine.state.unattendedActiveSec, 0);

      // Watch 149m59s unattended -> still below 2.5h threshold
      for (var i = 0; i < 8999; i++) {
        now = now.add(const Duration(seconds: 1));
        engine.onTick();
      }
      expect(detected, isNull);

      // 1 more second reaches 9000s (2.5h) -> triggers anti-sleep guard
      now = now.add(const Duration(seconds: 1));
      engine.onTick();
      expect(detected, isNotNull);
      expect(engine.state.sleepSuspected, isTrue);
      expect(detected!.sessionId, 'sleep-uuid-1');
      expect(detected!.lastInteractionUtc, lastTouchTime);
      expect(detected!.suggestedWallDurationSec, 3600);

      final slice = engine.finishAndSettle();
      expect(slice, isNotNull);
      expect(slice!.triggeredSleepGuard, isTrue);
      await db.sessionDao.appendSession(slice.toCompanion());

      // Persist & reload PendingSleepGuard
      await storage.savePending(detected!);
      final restored = storage.readPending();
      expect(restored, isNotNull);
      expect(restored!.sessionId, 'sleep-uuid-1');

      // Apply correction in SessionDao
      await db.sessionDao.correctSessionEndTime(
        sessionId: restored.sessionId,
        correctedEndTime: restored.suggestedEndTimeUtc,
        correctedWallDurationSec: restored.suggestedWallDurationSec,
        correctedMediaDurationSec: restored.suggestedMediaDurationSec,
      );
      final updatedRow = await db.sessionDao.getById('sleep-uuid-1');
      expect(updatedRow, isNotNull);
      expect(updatedRow!.wallDurationSec, 3600);
    });
  });
}
