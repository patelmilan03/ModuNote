import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modunote/core/errors/app_exception.dart';
import 'package:modunote/data/datasources/file/audio_file_storage.dart';
import 'package:modunote/data/datasources/local/app_database.dart';
import 'package:modunote/data/models/category.dart';
import 'package:modunote/data/repositories/local/local_category_repository.dart';

import '../../util/sqlite3_test_setup.dart';

/// Records deletes instead of touching the disk.
class _RecordingAudioStorage extends AudioFileStorage {
  final deleted = <String>[];

  @override
  Future<void> deleteFile(String filePath) async => deleted.add(filePath);
}

void main() {
  late bool sqliteReady;
  setUpAll(() async => sqliteReady = await ensureSqlite3());

  late AppDatabase db;
  late LocalCategoryRepository repo;
  late _RecordingAudioStorage storage;

  setUp(() {
    if (!sqliteReady) return;
    db = AppDatabase(NativeDatabase.memory());
    storage = _RecordingAudioStorage();
    repo = LocalCategoryRepository(db.categoriesDao, db.notesDao,
        audioStorage: storage);
  });
  tearDown(() async {
    if (sqliteReady) await db.close();
  });

  /// Builds a chain root → … of [depth] categories; returns the deepest one.
  Future<Category> chain(int depth) async {
    Category? parent;
    for (var i = 1; i <= depth; i++) {
      parent = await repo.insert(name: 'level $i', parentId: parent?.id);
    }
    return parent!;
  }

  group('LocalCategoryRepository nesting depth (max 5, root = 1)', () {
    test('a child of a depth-4 category (depth 5) is allowed', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final level4 = await chain(4);

      final level5 = await repo.insert(name: 'level 5', parentId: level4.id);

      expect(level5.parentId, level4.id);
    });

    test('a child of a depth-5 category (depth 6) is rejected', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final level5 = await chain(5);

      await expectLater(
        repo.insert(name: 'level 6', parentId: level5.id),
        throwsA(isA<ValidationException>()),
      );
    });

    test('move enforces the same limit', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final level4 = await chain(4);
      final level5 = await repo.insert(name: 'level 5', parentId: level4.id);
      final loose = await repo.insert(name: 'loose');

      await repo.move(loose.id, level4.id); // becomes depth 5 — allowed
      await expectLater(
        repo.move(loose.id, level5.id), // would become depth 6
        throwsA(isA<ValidationException>()),
      );
    });
  });

  /// Inserts a bare note filed under [folderId] (null = no folder).
  Future<void> addNote(String id, String? folderId,
      {bool archived = false}) async {
    await db.into(db.notesTable).insert(NotesTableCompanion.insert(
          id: id,
          title: id,
          content: const {'ops': []},
          categoryId: Value(folderId),
          isArchived: Value(archived),
          createdAt: DateTime.utc(2024),
          updatedAt: DateTime.utc(2024),
        ));
  }

  group('LocalCategoryRepository.move', () {
    test('null parent promotes a subfolder back to the top level', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final parent = await repo.insert(name: 'parent');
      final child = await repo.insert(name: 'child', parentId: parent.id);

      await repo.move(child.id, null);

      expect((await repo.findById(child.id))!.parentId, isNull);
    });

    test('moving a folder checks the depth of its whole subtree', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final level3 = await chain(3);
      // a → b → c : height 3. Under a depth-3 folder it would reach depth 6.
      final a = await repo.insert(name: 'a');
      final b = await repo.insert(name: 'b', parentId: a.id);
      await repo.insert(name: 'c', parentId: b.id);

      await expectLater(
        repo.move(a.id, level3.id),
        throwsA(isA<ValidationException>()),
      );
      // Under a depth-2 folder it reaches depth 5 — allowed.
      final level2 = await repo.insert(name: 'l2 root');
      final l2child = await repo.insert(name: 'l2 child', parentId: level2.id);
      await repo.move(a.id, l2child.id);
      expect((await repo.findById(a.id))!.parentId, l2child.id);
    });

    test('a folder cannot move into itself or its own subfolder', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final a = await repo.insert(name: 'a');
      final b = await repo.insert(name: 'b', parentId: a.id);

      await expectLater(
          repo.move(a.id, a.id), throwsA(isA<ValidationException>()));
      await expectLater(
          repo.move(a.id, b.id), throwsA(isA<ValidationException>()));
    });

    test('move and rename bump updatedAt', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final a = await repo.insert(name: 'a');
      final b = await repo.insert(name: 'b');
      final before = (await repo.findById(a.id))!.updatedAt;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      await repo.move(a.id, b.id);
      final moved = (await repo.findById(a.id))!;
      expect(moved.updatedAt.isAfter(before), isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 5));
      final renamed = await repo.update(moved.copyWith(name: ' renamed '));
      expect(renamed.name, 'renamed');
      expect((await repo.findById(a.id))!.updatedAt.isAfter(moved.updatedAt),
          isTrue);
    });
  });

  group('LocalCategoryRepository.delete (folder + everything inside)', () {
    test('removes subfolders, their notes (archived too) and audio', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final root = await repo.insert(name: 'root');
      final sub = await repo.insert(name: 'sub', parentId: root.id);
      final other = await repo.insert(name: 'other');
      await addNote('in-root', root.id);
      await addNote('in-sub', sub.id);
      await addNote('archived-in-sub', sub.id, archived: true);
      await addNote('elsewhere', other.id);
      await addNote('loose', null);
      await db.into(db.audioRecordsTable).insert(
            AudioRecordsTableCompanion.insert(
              id: 'a1',
              noteId: 'in-sub',
              filePath: '/tmp/a1.aac',
              durationMs: 1,
              fileSizeBytes: 1,
              createdAt: DateTime.utc(2024),
            ),
          );
      await db.into(db.noteTagsTable).insert(
          NoteTagsTableCompanion.insert(noteId: 'in-sub', tagId: 't1'));
      await db.into(db.noteTagsTable).insert(
          NoteTagsTableCompanion.insert(noteId: 'elsewhere', tagId: 't1'));

      final result = await repo.delete(root.id);

      expect(result.folderIds, unorderedEquals([root.id, sub.id]));
      expect(result.noteIds,
          unorderedEquals(['in-root', 'in-sub', 'archived-in-sub']));
      expect((await db.select(db.categoriesTable).get()).map((c) => c.id),
          [other.id]);
      expect((await db.select(db.notesTable).get()).map((n) => n.id),
          unorderedEquals(['elsewhere', 'loose']));
      expect(await db.select(db.audioRecordsTable).get(), isEmpty);
      expect(storage.deleted, ['/tmp/a1.aac']);
      final joins = await db.select(db.noteTagsTable).get();
      expect(joins.map((j) => j.noteId), ['elsewhere']);
    });

    test('deleting an unknown folder is a no-op', () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final result = await repo.delete('nope');
      expect(result.isEmpty, isTrue);
    });

    test('countContents reports subfolders and notes, archived included',
        () async {
      if (!sqliteReady) return markTestSkipped('sqlite3 unavailable');
      final root = await repo.insert(name: 'root');
      final sub = await repo.insert(name: 'sub', parentId: root.id);
      await addNote('a', root.id);
      await addNote('b', sub.id, archived: true);

      final counts = await repo.countContents(root.id);

      expect(counts.folders, 1);
      expect(counts.notes, 2);
    });
  });
}
