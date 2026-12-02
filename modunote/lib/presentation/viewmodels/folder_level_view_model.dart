import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/datasources/local/database_providers.dart';
import '../../data/models/category.dart';
import '../../data/models/note.dart';
import 'category_tree_view_model.dart';

part 'folder_level_view_model.g.dart';

/// How a folder level (Home or a folder screen) is ordered, like a file
/// manager's "sort by": last updated, or by type (folders first).
enum FolderSort { updated, type }

/// Kept alive so the choice survives switching tabs and opening folders.
@Riverpod(keepAlive: true)
class FolderSortNotifier extends _$FolderSortNotifier {
  @override
  FolderSort build() => FolderSort.updated;

  void set(FolderSort sort) => state = sort;
}

/// What a folder card shows.
class FolderStats {
  const FolderStats({
    required this.noteCount,
    required this.subfolderCount,
    required this.activity,
  });

  /// Active (non-archived) notes in the folder and ALL of its subfolders.
  final int noteCount;

  /// Direct subfolders.
  final int subfolderCount;

  /// "Last updated" of the folder: the newest of its own rename/move and any
  /// note or subfolder inside it.
  final DateTime activity;
}

/// One level of the folder tree: the folders directly under [parentId] and the
/// notes filed directly in it (`parentId == null` = Home: top-level folders and
/// notes with no folder).
class FolderLevel {
  const FolderLevel({
    required this.parentId,
    required this.folders,
    required this.notes,
    required this.stats,
  });

  final String? parentId;
  final List<Category> folders;
  final List<Note> notes;
  final Map<String, FolderStats> stats;

  List<Note> get pinnedNotes => [for (final n in notes) if (n.isPinned) n];
  List<Note> get unpinnedNotes => [for (final n in notes) if (!n.isPinned) n];
  bool get isEmpty => folders.isEmpty && notes.isEmpty;
}

/// Row of the mixed folders-and-notes list.
sealed class LevelItem {
  const LevelItem();
}

class FolderItem extends LevelItem {
  const FolderItem(this.folder, this.stats);
  final Category folder;
  final FolderStats stats;
}

class NoteItem extends LevelItem {
  const NoteItem(this.note);
  final Note note;
}

/// Pure builder behind [folderLevel] — exposed for tests.
///
/// [notes] must be the active (non-archived) notes. A note whose folder no
/// longer exists is treated as having no folder, so it can never vanish.
FolderLevel buildFolderLevel(
  List<Category> cats,
  List<Note> notes,
  String? parentId,
) {
  final byId = {for (final c in cats) c.id: c};

  final noteCount = <String, int>{};
  final activity = <String, DateTime>{for (final c in cats) c.id: c.updatedAt};

  // Every ancestor of [start] (inclusive) gets [count] notes and [when].
  void bubble(String? start, int count, DateTime when) {
    var cur = start == null ? null : byId[start];
    var guard = 0; // max depth is 5; also guards a corrupt cycle
    while (cur != null && guard++ < 10) {
      noteCount[cur.id] = (noteCount[cur.id] ?? 0) + count;
      final seen = activity[cur.id]!;
      if (when.isAfter(seen)) activity[cur.id] = when;
      cur = cur.parentId == null ? null : byId[cur.parentId];
    }
  }

  for (final n in notes) {
    bubble(n.categoryId, 1, n.updatedAt);
  }
  // A recently renamed/moved subfolder also counts as activity in its parents.
  for (final c in cats) {
    if (c.parentId != null) bubble(c.parentId, 0, c.updatedAt);
  }

  final folders = [
    for (final c in cats)
      if (c.parentId == parentId ||
          (parentId == null && c.parentId != null && !byId.containsKey(c.parentId)))
        c,
  ]..sort((a, b) {
      final o = a.sortOrder.compareTo(b.sortOrder);
      return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
    });

  final levelNotes = [
    for (final n in notes)
      if (parentId == null
          ? (n.categoryId == null || !byId.containsKey(n.categoryId))
          : n.categoryId == parentId)
        n,
  ];

  final subfolderCount = <String, int>{};
  for (final c in cats) {
    if (c.parentId != null) {
      subfolderCount[c.parentId!] = (subfolderCount[c.parentId!] ?? 0) + 1;
    }
  }

  return FolderLevel(
    parentId: parentId,
    folders: folders,
    notes: levelNotes,
    stats: {
      for (final c in cats)
        c.id: FolderStats(
          noteCount: noteCount[c.id] ?? 0,
          subfolderCount: subfolderCount[c.id] ?? 0,
          activity: activity[c.id]!,
        ),
    },
  );
}

/// Orders the folders and UNPINNED notes of [level] into one list (pinned
/// notes get their own section above it).
///
/// - [FolderSort.updated]: newest activity first, folders and notes mixed.
/// - [FolderSort.type]: folders first (A→Z), then notes newest first.
List<LevelItem> orderLevel(FolderLevel level, FolderSort sort) {
  final folderItems = [
    for (final f in level.folders)
      if (level.stats[f.id] != null) FolderItem(f, level.stats[f.id]!),
  ];
  final noteItems = [for (final n in level.unpinnedNotes) NoteItem(n)];

  switch (sort) {
    case FolderSort.updated:
      DateTime when(LevelItem i) => switch (i) {
            FolderItem(:final stats) => stats.activity,
            NoteItem(:final note) => note.updatedAt,
          };
      return [...folderItems, ...noteItems]
        ..sort((a, b) => when(b).compareTo(when(a)));
    case FolderSort.type:
      folderItems.sort((a, b) => a.folder.name
          .toLowerCase()
          .compareTo(b.folder.name.toLowerCase()));
      noteItems.sort((a, b) => b.note.updatedAt.compareTo(a.note.updatedAt));
      return [...folderItems, ...noteItems];
  }
}

/// Live [FolderLevel] for [parentId] (null = Home). Waits for the folder list
/// so notes are never mis-filed as "no folder" while it is still loading.
@riverpod
Stream<FolderLevel> folderLevel(Ref ref, {String? parentId}) async* {
  final cats = await ref.watch(categoryTreeViewModelProvider.future);
  yield* ref
      .watch(noteRepositoryProvider)
      .watchAll()
      .map((notes) => buildFolderLevel(cats, notes, parentId));
}
