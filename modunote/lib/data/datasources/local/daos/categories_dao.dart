import 'package:drift/drift.dart';

import '../app_database.dart';

part 'categories_dao.g.dart';

@DriftAccessor(tables: [CategoriesTable])
class CategoriesDao extends DatabaseAccessor<AppDatabase>
    with _$CategoriesDaoMixin {
  CategoriesDao(super.db);

  // ── Watch queries ──────────────────────────────────────────────────────────

  Stream<List<CategoryRow>> watchAll() {
    return (select(categoriesTable)
          ..orderBy([
            (t) => OrderingTerm.asc(t.sortOrder),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  // ── Single-shot queries ────────────────────────────────────────────────────

  Future<List<CategoryRow>> findChildren(String parentId) {
    return (select(categoriesTable)
          ..where((t) => t.parentId.equals(parentId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<List<CategoryRow>> findRoots() {
    return (select(categoriesTable)
          ..where((t) => t.parentId.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  Future<CategoryRow?> findById(String id) {
    return (select(categoriesTable)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  // ── Mutations ──────────────────────────────────────────────────────────────

  Future<void> insertCategory(CategoriesTableCompanion c) async {
    await into(categoriesTable).insert(c);
  }

  Future<bool> updateCategory(CategoriesTableCompanion c) async {
    final count = await (update(categoriesTable)
          ..where((t) => t.id.equals(c.id.value)))
        .write(c);
    return count > 0;
  }

  Future<int> deleteCategory(String id) {
    return (delete(categoriesTable)..where((t) => t.id.equals(id))).go();
  }

  /// Re-parents [id]. A null [newParentId] promotes it to the top level (the
  /// column is explicitly written to NULL — `Value.absent()` would leave the
  /// old parent in place).
  Future<void> moveCategory(String id, String? newParentId,
      {required DateTime updatedAt}) async {
    await (update(categoriesTable)..where((t) => t.id.equals(id))).write(
      CategoriesTableCompanion(
        parentId: Value(newParentId),
        updatedAt: Value(updatedAt),
      ),
    );
  }

  /// Hard-deletes every category whose id is in [ids].
  Future<int> deleteCategories(Iterable<String> ids) {
    return (delete(categoriesTable)..where((t) => t.id.isIn(ids))).go();
  }

  Future<List<CategoryRow>> findAll() => select(categoriesTable).get();

  Future<void> updateSortOrder(String id, int sortOrder) async {
    await (update(categoriesTable)..where((t) => t.id.equals(id))).write(
      CategoriesTableCompanion(sortOrder: Value(sortOrder)),
    );
  }
}
