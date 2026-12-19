import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reellog/data/db/app_database.dart';
import 'package:reellog/data/db/seed/demo_seed_service.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('局部 companion 更新已有剧目时只覆盖给定字段', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await DemoSeedService.seedIfEmpty(db);
    final before = await (db.select(db.mediaItems)..limit(1)).getSingle();

    await db.mediaDao.upsertMedia(
      MediaItemsCompanion(
        id: Value(before.id),
        title: const Value('改过的标题'),
      ),
    );

    final after = await db.mediaDao.getById(before.id);
    expect(after, isNotNull);
    expect(after!.title, '改过的标题');
    expect(after.category, before.category);
    expect(after.status, before.status);
    expect(after.metaJson, before.metaJson);
  });
}
