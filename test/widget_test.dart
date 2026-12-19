import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reellog/app/app.dart';
import 'package:reellog/core/theme/reel_palette.dart';
import 'package:reellog/core/theme/reel_theme_type.dart';
import 'package:reellog/core/theme/theme_controller.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/db_provider.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';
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

  testWidgets('Phone layout shows 5-icon nav with home then library', (
    WidgetTester tester,
  ) async {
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

    // Phone uses bottom 5-icon bar, NOT iPad rail
    expect(find.byKey(const Key('phone-bottom-nav')), findsOneWidget);
    expect(find.byKey(const Key('ipad-nav-rail')), findsNothing);

    // 首页是个人放映台（最近观看/待看），第二个入口才是馆藏
    expect(find.byKey(const Key('nav-tab-library')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-tab-library')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('馆藏剧目'), findsOneWidget);
    expect(find.byKey(const Key('library-mode-bilibili')), findsOneWidget);

    // Switch to Settings tab via pure-vector icon & switch to Day + Cobalt
    await tester.tap(find.byKey(const Key('nav-tab-settings')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('暗房设置'), findsOneWidget);

    await tester.tap(find.text('☀ 日间骨白'));
    await tester.pump();
    await tester.tap(find.text(ReelThemeType.cobalt.displayName));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, ReelPalette.cobaltLight.bg);

    await unmountAndFlushDriftTimers(tester);
  });

  testWidgets('iPad landscape switches automatically to left Navigation Rail', (
    WidgetTester tester,
  ) async {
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

    expect(find.byKey(const Key('ipad-nav-rail')), findsOneWidget);
    expect(find.byKey(const Key('phone-bottom-nav')), findsNothing);
    expect(find.text('映'), findsOneWidget);
    expect(find.text('VPS·SYNC'), findsOneWidget);

    // 第二个入口是馆藏 on iPad too
    await tester.tap(find.byKey(const Key('rail-tab-library')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('馆藏剧目'), findsOneWidget);

    await unmountAndFlushDriftTimers(tester);
  });
}
