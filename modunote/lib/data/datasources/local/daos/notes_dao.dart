import 'package:drift/drift.dart';

import '../app_database.dart';

part 'notes_dao.g.dart';

/// DAO responsible for all [NotesTable] and FTS5 search operations.
///
/// [NoteTagsTable] is included so JOIN-based tag-filter queries can be
/// expressed without crossing DAO boundaries.
@DriftAccessor(tables: [NotesTable, NoteTagsTable])
class NotesDao extends DatabaseAccessor<AppDatabase> with _$NotesDaoMixin {
  NotesDao(super.db);

  // ── Watch queries ──────────────────────────────────────────────────────────

  /// Streams all non-archived notes ordered by pin status then recency.
  Stream<List<NoteRow>> watchAll() {
    return (select(notesTable)
          ..where((t) => t.isArchived.equals(false))
          ..orderBy([
            (t) => OrderingTerm(expression: t.isPinned, mode: OrderingMode.desc),
            (t) => OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Streams non-archived notes that carry [tagId] via [NoteTagsTable].
  Stream<List<NoteRow>> watchByTag(String tagId) {
    final query = select(notesTable).join([
      innerJoin(
        noteTagsTable,
        noteTagsTable.noteId.equalsExp(notesTable.id),
      ),
    ])
      ..where(noteTagsTable.tagId.equals(tagId))
      ..where(notesTable.isArchived.equals(false))
      ..orderBy([
        OrderingTerm(expression: notesTable.isPinned, mode: OrderingMode.desc),
        OrderingTerm(
            expression: notesTable.updatedAt, mode: OrderingMode.desc),
      ]);
    return query.map((row) => row.readTable(notesTable)).watch();
  }

  /// Streams non-archived notes belonging to [categoryId].
  Stream<List<NoteRow>> watchByCategory(String categoryId) {
    return (select(notesTable)
          ..where((t) =>
              t.categoryId.equals(categoryId) & t.isArchived.equals(false))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.isPinned, mode: OrderingMode.desc),
            (t) => OrderingTerm(
                expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Streams non-archived notes belonging to any of [categoryIds] (inclusive).
  Stream<List<NoteRow>> watchByCategoryIds(List<String> categoryIds) {
    if (categoryIds.isEmpty) return Stream.value([]);
    return (select(notesTable)
          ..where((t) =>
              t.categoryId.isIn(categoryIds) & t.isArchived.equals(false))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.isPinned, mode: OrderingMode.desc),
            (t) => OrderingTerm(
                expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Streams all archived notes ordered by recency.
  Stream<List<NoteRow>> watchArchived() {
    return (select(notesTable)
          ..where((t) => t.isArchived.equals(true))
          ..orderBy([
            (t) => OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  // ── Single-row queries ─────────────────────────────────────────────────────

  /// Returns the note with the given [id], or null if not found.
  Future<NoteRow?> findById(String id) {
    return (select(notesTable)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  // ── FTS5 search ───────────────────────────────────────────────────────────

  /// Full-text searches non-archived notes using the FTS5 [notes_fts] virtual
  /// table (created in [AppDatabase.migration]).
  ///
  /// [query] is reduced to its word tokens (Unicode letters, marks, digits and
  /// `_` — everything else is punctuation to FTS5's tokenizer anyway). Each
  /// token is double-quoted so FTS5 never sees an operator or syntax character
  /// (`AND`/`OR`/`NOT`/`NEAR`, `^`, `.`, `'`, `{`, …), and the last token gets
  /// a trailing `*` for prefix matching. Returns an empty list if no word
  /// tokens remain.
  Future<List<NoteRow>> search(String query) async {
    final tokens = RegExp(r'[\p{L}\p{M}\p{N}_]+', unicode: true)
        .allMatches(query)
        .map((m) => m.group(0)!)
        .toList();
    if (tokens.isEmpty) return [];

    // "tokyo" "vlo"* — prefix match on the word being typed, so "tokyo vlo"
    // finds "Tokyo vlog".
    final ftsQuery = [
      for (var i = 0; i < tokens.length; i++)
        i == tokens.length - 1 ? '"${tokens[i]}"*' : '"${tokens[i]}"',
    ].join(' ');

    final rows = await customSelect(
      'SELECT n.* FROM notes n '
      'INNER JOIN notes_fts ON notes_fts.rowid = n.rowid '
      'WHERE notes_fts MATCH ? '
      'AND n.is_archived = 0 '
      'ORDER BY notes_fts.rank',
      variables: [Variable.withString(ftsQuery)],
      readsFrom: {notesTable},
    ).get();

    return rows.map((row) => notesTable.map(row.data)).toList();
  }

  // ── Mutations ──────────────────────────────────────────────────────────────

  /// Inserts a new note row. Throws if [id] already exists.
  Future<void> insertNote(NotesTableCompanion companion) async {
    await into(notesTable).insert(companion);
  }

  /// Updates an existing note row. Returns true if a row was updated.
  Future<bool> updateNote(NotesTableCompanion companion) async {
    final count = await (update(notesTable)
          ..where((t) => t.id.equals(companion.id.value)))
        .write(companion);
    return count > 0;
  }

  /// Sets [isArchived] = true and clears the pin on the note with [id].
  Future<void> archiveNote(String id) async {
    await (update(notesTable)..where((t) => t.id.equals(id))).write(
      const NotesTableCompanion(
        isArchived: Value(true),
        isPinned: Value(false),
      ),
    );
  }

  /// Restores the note with [id] by setting [isArchived] = false.
  Future<void> unarchiveNote(String id) async {
    await (update(notesTable)..where((t) => t.id.equals(id))).write(
      const NotesTableCompanion(isArchived: Value(false)),
    );
  }

  /// Hard-deletes the note with [id]. Returns the number of rows deleted.
  Future<int> deleteNote(String id) async {
    return (delete(notesTable)..where((t) => t.id.equals(id))).go();
  }

  /// Hard-deletes the note with [id] together with its `audio_records` rows,
  /// in one transaction, and returns the file paths of the deleted records.
  ///
  /// `audio_records` has no foreign key (and `foreign_keys` is off), so the
  /// rows must be removed explicitly. The caller owns deleting the files on
  /// disk, which cannot be part of the transaction.
  Future<List<String>> deleteNoteWithAudioRecords(String id) {
    return db.transaction(() async {
      final audio = await (db.select(db.audioRecordsTable)
            ..where((t) => t.noteId.equals(id)))
          .get();
      await (db.delete(db.audioRecordsTable)
            ..where((t) => t.noteId.equals(id)))
          .go();
      await deleteNote(id);
      return [for (final record in audio) record.filePath];
    });
  }

  /// Sets the pinned state of the note with [id] to [pinned].
  Future<void> togglePin(String id, {required bool pinned}) async {
    await (update(notesTable)..where((t) => t.id.equals(id))).write(
      NotesTableCompanion(isPinned: Value(pinned)),
    );
  }

  /// Updates the denormalised [tagIds] JSON column for [id].
  ///
  /// Called exclusively by [TagsDao._syncDenormalisedTagIds] inside a
  /// transaction — callers should not invoke this directly.
  Future<void> updateTagIds(String id, List<String> tagIds) async {
    await (update(notesTable)..where((t) => t.id.equals(id))).write(
      NotesTableCompanion(tagIds: Value(tagIds)),
    );
  }

  /// Ids of every note (archived ones included) filed under any of
  /// [categoryIds]. Used to delete a folder's contents with the folder.
  Future<List<String>> findNoteIdsByCategoryIds(
      Iterable<String> categoryIds) async {
    final rows = await (select(notesTable)
          ..where((t) => t.categoryId.isIn(categoryIds)))
        .get();
    return [for (final r in rows) r.id];
  }

  /// Sets [categoryId] to null on every note that currently belongs to
  /// [categoryId]. Called by [LocalCategoryRepository.delete] before the
  /// category row is removed so no note is left referencing a deleted category.
  Future<void> clearCategoryFromNotes(String categoryId) async {
    await (update(notesTable)
          ..where((t) => t.categoryId.equals(categoryId)))
        .write(const NotesTableCompanion(categoryId: Value(null)));
  }
}
