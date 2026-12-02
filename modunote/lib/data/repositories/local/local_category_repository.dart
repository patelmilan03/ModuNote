import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart' show debugPrint;

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../datasources/file/audio_file_storage.dart';
import '../../datasources/local/app_database.dart';
import '../../models/category.dart';
import '../interfaces/i_category_repository.dart';

/// Local Drift implementation of [ICategoryRepository].
///
/// Folders live in the `categories` table (adjacency list, `parentId`).
/// Hierarchy constraints enforced here:
/// - Max depth of 5 (top level = depth 1) for the folder AND its subtree.
///   Checked by [_assertFits] before any insert or move.
/// - No cycles (a folder cannot be moved into its own subtree) —
///   [_assertNoCycle].
///
/// Deletion policy (2026-11-30, supersedes PD-01 re-parenting): deleting a
/// folder deletes its whole subtree — every subfolder and every note in them,
/// audio recordings included. The UI asks for confirmation first.
class LocalCategoryRepository implements ICategoryRepository {
  final CategoriesDao _categoriesDao;
  final NotesDao _notesDao;
  final AudioFileStorage _audioStorage;

  /// Maximum nesting depth (top level counts as depth 1).
  static const int _maxDepth = AppConstants.maxCategoryDepth;

  /// [audioStorage] removes recordings' files when notes are deleted along
  /// with a folder; defaults to the real storage and is only passed in tests.
  LocalCategoryRepository(this._categoriesDao, this._notesDao,
      {AudioFileStorage? audioStorage})
      : _audioStorage = audioStorage ?? AudioFileStorage();

  // ── Watch streams ──────────────────────────────────────────────────────────

  @override
  Stream<List<Category>> watchAll() {
    return _categoriesDao
        .watchAll()
        .map((rows) => rows.map(_rowToCategory).toList());
  }

  // ── Single-shot reads ──────────────────────────────────────────────────────

  @override
  Future<List<Category>> findChildren(String parentId) async {
    try {
      final rows = await _categoriesDao.findChildren(parentId);
      return rows.map(_rowToCategory).toList();
    } on Exception catch (e) {
      throw DatabaseException(
        'Failed to find children of folder: $parentId',
        cause: e,
      );
    }
  }

  @override
  Future<List<Category>> findRoots() async {
    try {
      final rows = await _categoriesDao.findRoots();
      return rows.map(_rowToCategory).toList();
    } on Exception catch (e) {
      throw DatabaseException('Failed to find top-level folders', cause: e);
    }
  }

  @override
  Future<Category?> findById(String id) async {
    try {
      final row = await _categoriesDao.findById(id);
      return row == null ? null : _rowToCategory(row);
    } on Exception catch (e) {
      throw DatabaseException('Failed to find folder by id: $id', cause: e);
    }
  }

  @override
  Future<({int folders, int notes})> countContents(String id) async {
    try {
      final subtree = await _subtreeIds(id);
      final noteIds = await _notesDao.findNoteIdsByCategoryIds(subtree);
      return (folders: subtree.length - 1, notes: noteIds.length);
    } on Exception catch (e) {
      throw DatabaseException('Failed to count folder contents: $id',
          cause: e);
    }
  }

  // ── Mutations ──────────────────────────────────────────────────────────────

  @override
  Future<Category> insert({
    required String name,
    String? parentId,
    int sortOrder = 0,
  }) async {
    if (name.trim().isEmpty) {
      throw const ValidationException('Folder name cannot be blank');
    }

    try {
      if (parentId != null) {
        await _assertFits(parentId: parentId, subtreeHeight: 1);
      }
      final now = DateTime.now().toUtc();
      final category = Category(
        id: UuidGenerator.generate(),
        name: name.trim(),
        parentId: parentId,
        sortOrder: sortOrder,
        createdAt: now,
      );
      await _categoriesDao.insertCategory(
        CategoriesTableCompanion.insert(
          id: category.id,
          name: category.name,
          parentId: parentId != null
              ? drift.Value(parentId)
              : const drift.Value.absent(),
          sortOrder: category.sortOrder == 0
              ? const drift.Value.absent()
              : drift.Value(category.sortOrder),
          createdAt: category.createdAt,
          updatedAt: drift.Value(now),
        ),
      );
      return category;
    } on ValidationException {
      rethrow;
    } on Exception catch (e) {
      throw DatabaseException(
        'Failed to insert folder: "$name"',
        cause: e,
      );
    }
  }

  @override
  Future<Category> update(Category category) async {
    if (category.name.trim().isEmpty) {
      throw const ValidationException('Folder name cannot be blank');
    }

    try {
      final now = DateTime.now().toUtc();
      await _categoriesDao.updateCategory(
        CategoriesTableCompanion(
          id: drift.Value(category.id),
          name: drift.Value(category.name.trim()),
          sortOrder: drift.Value(category.sortOrder),
          updatedAt: drift.Value(now),
        ),
      );
      return category.copyWith(name: category.name.trim(), updatedAt: now);
    } on Exception catch (e) {
      throw DatabaseException(
        'Failed to update folder: ${category.id}',
        cause: e,
      );
    }
  }

  /// Deletes the folder, its subfolders and all their notes.
  ///
  /// Database rows go first, in one transaction, so a failure leaves
  /// everything intact. Audio files are removed afterwards, best effort — a
  /// clip that cannot be deleted must not make the folder undeletable.
  @override
  Future<FolderDeletion> delete(String id) async {
    final List<String> folderIds;
    final List<String> noteIds;
    final List<String> audioPaths = [];
    try {
      final target = await _categoriesDao.findById(id);
      if (target == null) return const FolderDeletion();

      folderIds = (await _subtreeIds(id)).toList();
      noteIds = await _notesDao.findNoteIdsByCategoryIds(folderIds);

      await _categoriesDao.db.transaction(() async {
        for (final noteId in noteIds) {
          audioPaths.addAll(await _notesDao.deleteNoteWithAudioRecords(noteId));
        }
        // Join rows have no FK cascade; drop them so the tags are no longer
        // held alive by deleted notes (the UI then prunes orphan tags).
        final db = _categoriesDao.db;
        await (db.delete(db.noteTagsTable)
              ..where((t) => t.noteId.isIn(noteIds)))
            .go();
        await _categoriesDao.deleteCategories(folderIds);
      });
    } on Exception catch (e) {
      throw DatabaseException('Failed to delete folder: $id', cause: e);
    }

    for (final path in audioPaths) {
      try {
        await _audioStorage.deleteFile(path);
      } on Exception catch (e) {
        debugPrint('Could not delete audio file $path for folder $id: $e');
      }
    }
    return FolderDeletion(folderIds: folderIds, noteIds: noteIds);
  }

  @override
  Future<void> move(String id, String? newParentId) async {
    if (newParentId == id) {
      throw const ValidationException('Cannot move a folder into itself.');
    }
    try {
      if (newParentId != null) {
        await _assertNoCycle(id, newParentId);
        await _assertFits(
          parentId: newParentId,
          subtreeHeight: await _subtreeHeight(id),
        );
      }
      await _categoriesDao.moveCategory(id, newParentId,
          updatedAt: DateTime.now().toUtc());
    } on ValidationException {
      rethrow;
    } on Exception catch (e) {
      throw DatabaseException(
        'Failed to move folder $id to parent $newParentId',
        cause: e,
      );
    }
  }

  @override
  Future<void> updateSortOrder(String id, int sortOrder) async {
    try {
      await _categoriesDao.updateSortOrder(id, sortOrder);
    } on Exception catch (e) {
      throw DatabaseException(
        'Failed to update sort order for folder: $id',
        cause: e,
      );
    }
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<Map<String?, List<String>>> _childrenIndex() async {
    final index = <String?, List<String>>{};
    for (final row in await _categoriesDao.findAll()) {
      (index[row.parentId] ??= []).add(row.id);
    }
    return index;
  }

  /// [id] plus every descendant id (BFS; cycle-safe).
  Future<Set<String>> _subtreeIds(String id) async {
    final index = await _childrenIndex();
    final result = <String>{id};
    final queue = <String>[id];
    while (queue.isNotEmpty) {
      for (final child in index[queue.removeAt(0)] ?? const <String>[]) {
        if (result.add(child)) queue.add(child);
      }
    }
    return result;
  }

  /// Number of levels in the subtree rooted at [id] (a leaf is 1).
  Future<int> _subtreeHeight(String id) async {
    final index = await _childrenIndex();
    var height = 0;
    var level = <String>[id];
    final seen = <String>{id};
    while (level.isNotEmpty) {
      height++;
      final next = <String>[];
      for (final node in level) {
        for (final child in index[node] ?? const <String>[]) {
          if (seen.add(child)) next.add(child);
        }
      }
      level = next;
    }
    return height;
  }

  /// Throws if a subtree of [subtreeHeight] levels placed under [parentId]
  /// would be deeper than [_maxDepth].
  Future<void> _assertFits(
      {required String parentId, required int subtreeHeight}) async {
    int parentDepth = 0;
    String? current = parentId;
    final seen = <String>{};
    while (current != null && seen.add(current)) {
      final row = await _categoriesDao.findById(current);
      if (row == null) break;
      parentDepth++;
      current = row.parentId;
    }
    if (parentDepth + subtreeHeight > _maxDepth) {
      throw const ValidationException(
        'Maximum folder nesting depth ($_maxDepth) reached.',
      );
    }
  }

  /// Ensures [newParentId] is not [id] or one of its descendants.
  Future<void> _assertNoCycle(String id, String newParentId) async {
    if ((await _subtreeIds(id)).contains(newParentId)) {
      throw const ValidationException(
        'Cannot move a folder into one of its own subfolders.',
      );
    }
  }

  // ── Mapping ────────────────────────────────────────────────────────────────

  Category _rowToCategory(CategoryRow row) => Category(
        id: row.id,
        name: row.name,
        parentId: row.parentId,
        sortOrder: row.sortOrder,
        createdAt: row.createdAt,
        // Rows from before v3 (or a bad restore) may carry the 0 default.
        updatedAt: row.updatedAt.millisecondsSinceEpoch == 0
            ? row.createdAt
            : row.updatedAt,
      );
}
