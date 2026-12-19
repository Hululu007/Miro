import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/theme/theme_controller.dart';
import 'data/db/app_database.dart';
import 'data/db/db_provider.dart';
import 'data/db/seed/builtin_source_seeder.dart';
import 'data/db/seed/demo_seed_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase();
  await DemoSeedService.seedIfEmpty(db);
  await BuiltInSourceSeeder.seedIfNeeded(db, prefs);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: const ReelLogApp(),
    ),
  );
}
