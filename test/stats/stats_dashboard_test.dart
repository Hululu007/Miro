import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reellog/app/app.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/db_provider.dart';
import 'package:reellog/data/db/models/db_enums.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
import 'package:reellog/features/stats/models/reel_badges.dart';
import 'package:reellog/features/stats/models/stats_module_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('StatsLayoutController & ReelBadgesCatalog unit tests', () {
    test(
      'StatsLayoutController persists module visibility and drag-reorder',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(statsLayoutControllerProvider.notifier);
        expect(
          container.read(statsLayoutControllerProvider).order.first,
          StatsModuleId.summary,
        );

        // Hide chronicle & move badges to index 0
        await ctrl.setModuleVisible(StatsModuleId.chronicle, false);
        await ctrl.reorder(2, 0);

        final updated = container.read(statsLayoutControllerProvider);
        expect(updated.isVisible(StatsModuleId.chronicle), isFalse);
        expect(updated.order.first, StatsModuleId.badges);

        // Reload in fresh container -> persisted state restored
        final restoredContainer = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(restoredContainer.dispose);
        final restored = restoredContainer.read(statsLayoutControllerProvider);
        expect(restored.isVisible(StatsModuleId.chronicle), isFalse);
        expect(restored.order.first, StatsModuleId.badges);

        await restoredContainer
            .read(statsLayoutControllerProvider.notifier)
            .resetDefaults();
        expect(
          restoredContainer.read(statsLayoutControllerProvider).order.first,
          StatsModuleId.summary,
        );
      },
    );

    test('ReelBadgesCatalog has 24 regular + 6 hidden badges with pure geometric SVG and live DB evaluation', () async {
      expect(ReelBadgesCatalog.all.length, 30);
      expect(ReelBadgesCatalog.all.where((b) => !b.hidden).length, 24);
      expect(ReelBadgesCatalog.all.where((b) => b.hidden).length, 6);

      for (final spec in ReelBadgesCatalog.all) {
        final svg = ReelBadgesCatalog.buildArtSvg(spec.artIndex);
        expect(svg, contains('<svg'));
        expect(svg, isNot(contains('<text')));
      }
      expect(ReelBadgesCatalog.sealedBadgeSvg, isNot(contains('<text')));

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await DemoSeedService.seedIfEmpty(db);

      // Add a 03:33 local-time session to unlock hidden badge h01 (锈湖回响)
      final secretTime = DateTime(2026, 12, 18, 3, 33, 0);
      await db.sessionDao.appendSession(
        WatchSessionsCompanion.insert(
          sessionId: 'secret-0333',
          mediaId: 'bgm_frieren',
          startTime: secretTime.toUtc(),
          endTime: secretTime.add(const Duration(minutes: 24)).toUtc(),
          wallDurationSec: 1440,
          mediaDurationSec: 1440,
          deviceType: ReelDeviceType.ipad.dbValue,
          createdAt: secretTime.toUtc(),
        ),
      );

      final allMedia = await db.select(db.mediaItems).get();
      final allSessions = await db.sessionDao.getInRange();
      final reviews = await db.reviewDao.getActiveReviews();
      final notes = await db.select(db.timestampNotes).get();

      final evaluated = ReelBadgesCatalog.evaluate(
        allMedia: allMedia,
        allSessions: allSessions,
        activeReviews: reviews,
        allNotes: notes,
      );

      final b01 = evaluated.firstWhere((e) => e.spec.id == 'b01');
      final b07 = evaluated.firstWhere((e) => e.spec.id == 'b07');
      final h01 = evaluated.firstWhere((e) => e.spec.id == 'h01');
      expect(b01.unlocked, isTrue);
      expect(b07.unlocked, isTrue);
      expect(h01.unlocked, isTrue);
    });
  });

  group('StatsScreen widget tests (Phone & iPad)', () {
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
      'Phone StatsScreen renders modules, switches periods, opens badge detail & manages modules',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
            ],
            child: const ReelLogApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Switch to Stats tab
        await tester.tap(find.byKey(const Key('nav-tab-stats')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('stats-screen')), findsOneWidget);
        expect(find.byKey(const Key('stats-card-summary')), findsOneWidget);
        expect(find.byKey(const Key('stats-card-chronicle')), findsOneWidget);
        expect(find.byKey(const Key('stats-card-badges')), findsOneWidget);

        // Switch period from 月 to 全部
        await tester.tap(find.byKey(const Key('stats-period-all')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('全部维档案'), findsOneWidget);

        // Open badge detail modal for b01 (初映留影)
        await tester.ensureVisible(find.byKey(const Key('badge-item-b01')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('badge-item-b01')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byKey(const Key('badge-detail-dialog')), findsOneWidget);
        expect(find.text('初映留影'), findsWidgets);

        await tester.tap(find.byKey(const Key('badge-detail-close')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // Filter hidden badges & reveal hidden
        await tester.drag(
          find.byKey(const Key('stats-screen')),
          const Offset(0, 120),
        );
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('badge-filter-hidden')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('badge-filter-hidden')));
        await tester.pump();
        expect(find.text('？？？'), findsWidgets);

        await tester.tap(find.byKey(const Key('badge-reveal-hidden')));
        await tester.pump();
        expect(find.text('锈湖回响'), findsOneWidget);

        // Scroll back to top and open Module Manager to hide chronicle
        await tester.drag(
          find.byKey(const Key('stats-screen')),
          const Offset(0, 600),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('stats-module-manager-btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        expect(
          find.byKey(const Key('stats-module-manager-dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('module-toggle-chronicle')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('module-manager-close')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.byKey(const Key('stats-card-chronicle')), findsNothing);

        await unmountAndFlushDriftTimers(tester);
      },
    );

    testWidgets(
      'iPad landscape renders StatsScreen in two-column grid with dial & vinyl cards',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appDatabaseProvider.overrideWithValue(db),
            ],
            child: const ReelLogApp(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.byKey(const Key('rail-tab-stats')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('stats-ipad-two-col')), findsOneWidget);
        expect(find.byKey(const Key('stats-card-summary')), findsOneWidget);
        expect(find.byKey(const Key('stats-card-dial')), findsOneWidget);

        await unmountAndFlushDriftTimers(tester);
      },
    );
  });
}
