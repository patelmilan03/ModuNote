import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modunote/data/datasources/local/app_database.dart';

import '../../util/sqlite3_test_setup.dart';

void main() {
  late bool sqliteReady;
  setUpAll(() async => sqliteReady = await ensureSqlite3());

  test('v2 → v3 adds categories.updated_at, backfilled from created_at',
      () async {
    if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');

    // A v2 database: `categories` without `updated_at`, one existing folder.
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      raw.execute('''
        CREATE TABLE categories (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          parent_id TEXT NULL,
          sort_order INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )
      ''');
      raw.execute("INSERT INTO categories (id, name, created_at) "
          "VALUES ('f1', 'YouTube', 1700000000000)");
      raw.execute('PRAGMA user_version = 2');
    }));
    addTearDown(db.close);

    final rows = await db.select(db.categoriesTable).get();

    expect(rows, hasLength(1));
    expect(rows.single.createdAt.millisecondsSinceEpoch, 1700000000000);
    expect(rows.single.updatedAt.millisecondsSinceEpoch, 1700000000000);
  });
}
