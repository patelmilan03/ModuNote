import 'package:flutter_test/flutter_test.dart';
import 'package:modunote/data/models/category.dart';
import 'package:modunote/data/models/note.dart';
import 'package:modunote/presentation/viewmodels/folder_level_view_model.dart';

void main() {
  Category folder(String id, {String? parent, int day = 1, String? name}) =>
      Category(
        id: id,
        name: name ?? id,
        parentId: parent,
        createdAt: DateTime.utc(2024, 1, day),
      );

  Note note(String id, {String? folder, int day = 1, bool pinned = false}) =>
      Note(
        id: id,
        title: id,
        content: const {'ops': []},
        categoryId: folder,
        isPinned: pinned,
        createdAt: DateTime.utc(2024, 1, 1),
        updatedAt: DateTime.utc(2024, 2, day),
      );

  group('buildFolderLevel', () {
    final cats = [
      folder('videos'),
      folder('scripts', parent: 'videos'),
      folder('ideas'),
    ];
    final notes = [
      note('loose'),
      note('in-videos', folder: 'videos', day: 5),
      note('in-scripts', folder: 'scripts', day: 9),
      note('orphan', folder: 'deleted-folder'),
    ];

    test('Home shows top-level folders and notes with no folder', () {
      final level = buildFolderLevel(cats, notes, null);

      expect(level.folders.map((f) => f.id), ['videos', 'ideas']);
      // The orphan's folder is gone, so it is treated as loose, never lost.
      expect(level.notes.map((n) => n.id), unorderedEquals(['loose', 'orphan']));
    });

    test('a folder shows only its direct subfolders and notes', () {
      final level = buildFolderLevel(cats, notes, 'videos');

      expect(level.folders.map((f) => f.id), ['scripts']);
      expect(level.notes.map((n) => n.id), ['in-videos']);
    });

    test('stats count the whole subtree and bubble activity upwards', () {
      final level = buildFolderLevel(cats, notes, null);

      final videos = level.stats['videos']!;
      expect(videos.noteCount, 2); // in-videos + in-scripts
      expect(videos.subfolderCount, 1);
      // Newest thing inside (note on Feb 9) beats the folder's own date.
      expect(videos.activity, DateTime.utc(2024, 2, 9));
      expect(level.stats['ideas']!.noteCount, 0);
      expect(level.stats['ideas']!.activity, DateTime.utc(2024, 1, 1));
    });

    test('a folder whose parent no longer exists surfaces on Home', () {
      final level =
          buildFolderLevel([folder('lost', parent: 'gone')], const [], null);
      expect(level.folders.map((f) => f.id), ['lost']);
    });
  });

  group('orderLevel', () {
    final cats = [
      folder('b-folder', name: 'Beta'),
      folder('a-folder', name: 'alpha', day: 2),
    ];
    final notes = [
      note('old', day: 1),
      note('new', day: 20),
      note('pinned', day: 30, pinned: true),
      note('in-beta', folder: 'b-folder', day: 15),
    ];
    final level = buildFolderLevel(cats, notes, null);

    List<String> ids(List<LevelItem> items) => [
          for (final i in items)
            switch (i) {
              FolderItem(:final folder) => folder.id,
              NoteItem(:final note) => note.id,
            },
        ];

    test('by last updated mixes folders and notes, newest first', () {
      final order = ids(orderLevel(level, FolderSort.updated));
      // new (Feb 20) > b-folder (activity Feb 15) > old (Feb 1);
      // a-folder is only Jan 2. Pinned notes get their own section.
      expect(order, ['new', 'b-folder', 'old', 'a-folder']);
    });

    test('by type lists folders first (A→Z), then notes newest first', () {
      final order = ids(orderLevel(level, FolderSort.type));
      expect(order, ['a-folder', 'b-folder', 'new', 'old']);
    });

    test('pinned notes are kept out of the mixed list', () {
      expect(level.pinnedNotes.map((n) => n.id), ['pinned']);
      expect(ids(orderLevel(level, FolderSort.updated)),
          isNot(contains('pinned')));
    });
  });
}
