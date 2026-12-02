import '../../models/category.dart';

/// What a folder deletion removed — so callers can clean the same rows out of
/// the cloud copy.
class FolderDeletion {
  const FolderDeletion({this.folderIds = const [], this.noteIds = const []});

  /// The deleted folder and every subfolder of it.
  final List<String> folderIds;

  /// Every note (archived ones included) that was inside those folders.
  final List<String> noteIds;

  bool get isEmpty => folderIds.isEmpty && noteIds.isEmpty;
}

/// Contract for folder (stored as "category") persistence operations.
abstract interface class ICategoryRepository {
  /// Streams all folders. Consumers build the tree from the flat list.
  Stream<List<Category>> watchAll();

  /// Returns direct children of [parentId], ordered by sortOrder.
  Future<List<Category>> findChildren(String parentId);

  /// Returns top-level folders (parentId IS NULL), ordered by sortOrder.
  Future<List<Category>> findRoots();

  /// Returns a single folder by [id], or null.
  Future<Category?> findById(String id);

  /// Persists a new folder.
  Future<Category> insert({
    required String name,
    String? parentId,
    int sortOrder = 0,
  });

  /// Updates name and/or sortOrder of an existing folder (bumps `updatedAt`).
  Future<Category> update(Category category);

  /// Deletes a folder together with every subfolder and every note inside them
  /// (audio recordings included). Returns what was removed.
  Future<FolderDeletion> delete(String id);

  /// How much [delete] would remove: [folders] = subfolders (not counting the
  /// folder itself), [notes] = notes in the whole subtree, archived included.
  Future<({int folders, int notes})> countContents(String id);

  /// Moves [id] (with its subtree) under [newParentId] (null = top level).
  Future<void> move(String id, String? newParentId);

  /// Updates the [sortOrder] of the folder with [id].
  Future<void> updateSortOrder(String id, int sortOrder);
}
