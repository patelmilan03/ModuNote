import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/extensions/quill_extensions.dart';
import '../../data/datasources/local/database_providers.dart';
import '../../data/models/note.dart';
import '../../services/remote/remote_note_service_provider.dart';
import 'rag_settings_view_model.dart';

part 'rag_reindex_view_model.g.dart';

/// Stable content signature of the parts of a note the RAG index depends on.
/// FNV-1a (32-bit) over title, plain text and sorted tag names — stable across
/// runs, unlike `Object.hash`. 32 bits is plenty to notice an edit.
String ragSignature(String title, String content, List<String> tagNames) {
  final sortedTags = [...tagNames]..sort();
  final input = '$title\u0000$content\u0000${sortedTags.join(',')}';
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16);
}

/// Bulk indexer for RAG (Phase 12 Stage 2). Pushes notes that carry a current
/// scope tag to the backend so the user doesn't have to reopen each note one
/// by one after changing the scope or fixing connectivity.
///
/// Two entry points:
///  * [reindexAll] — the Settings button: forces every in-scope note.
///  * [syncChanged] — automatic runs (leaving Settings, app sent to the
///    background): only pushes notes whose content/tags changed since they
///    were last indexed, and deindexes notes that left the scope. Cheap when
///    nothing changed (no network calls).
///
/// What the backend holds is tracked in a SharedPreferences ledger
/// (`noteId -> signature`). State = whether a run is in progress (drives the
/// Settings button spinner). `keepAlive` so a run started as Settings closes
/// still finishes.
@Riverpod(keepAlive: true)
class RagReindex extends _$RagReindex {
  /// Give up on a pass after this many failures in a row (offline / signed out
  /// / backend down) instead of timing out on every remaining note.
  static const _maxConsecutiveFailures = 3;

  @override
  bool build() => false;

  /// Force-indexes every active note whose tags intersect the current scope
  /// set. Notes with no scope tag are skipped. Per-note failures are tolerated
  /// and counted. Returns `(ok, fail)` — `(0, 0)` means nothing matched.
  Future<({int ok, int fail})> reindexAll() => _run(force: true);

  /// Incremental sync: indexes in-scope notes that changed since their last
  /// index and deindexes previously-indexed notes that no longer qualify
  /// (tag removed from the note or the scope, note archived or deleted).
  Future<({int ok, int fail})> syncChanged() => _run(force: false);

  /// Records that [noteId] was just indexed with [signature] (called by the
  /// note editor's save-close hook so the next automatic sync skips it).
  Future<void> recordIndexed(String noteId, String signature) async {
    final ledger = await _loadLedger();
    ledger[noteId] = signature;
    await _saveLedger(ledger);
  }

  /// Records that [noteId] is no longer in the index.
  Future<void> recordRemoved(String noteId) async {
    final ledger = await _loadLedger();
    if (ledger.remove(noteId) != null) await _saveLedger(ledger);
  }

  Future<({int ok, int fail})> _run({required bool force}) async {
    if (state) return (ok: 0, fail: 0);
    state = true;
    var ok = 0;
    var fail = 0;
    try {
      await ref.read(ragIndexTagsProvider.notifier).ensureLoaded();
      final notes = await ref.read(noteRepositoryProvider).watchAll().first;
      // One-shot read from the repo (not the auto-dispose VM) so tag resolution
      // works regardless of which screen is currently watching the tag list.
      final allTags = await ref.read(tagRepositoryProvider).watchAll().first;
      final nameById = {for (final t in allTags) t.id: t.name};
      final triggerTags = ref.read(ragIndexTagsProvider);
      final service = ref.read(remoteNoteServiceProvider);
      final ledger = await _loadLedger();

      final inScopeIds = <String>{};
      var consecutiveFailures = 0;
      var aborted = false;

      for (final Note note in notes) {
        final names = [
          for (final id in note.tagIds)
            if (nameById[id] != null) nameById[id]!,
        ];
        if (!names.any(triggerTags.contains)) continue;
        inScopeIds.add(note.id);

        final content = plainTextFromDelta(note.content);
        final signature = ragSignature(note.title, content, names);
        if (!force && ledger[note.id] == signature) continue;
        if (aborted) {
          fail++;
          continue;
        }
        try {
          await service.indexNote(
            noteId: note.id,
            title: note.title,
            content: content,
            tags: names,
          );
          ledger[note.id] = signature;
          ok++;
          consecutiveFailures = 0;
        } catch (_) {
          fail++;
          if (++consecutiveFailures >= _maxConsecutiveFailures) aborted = true;
        }
      }

      // Notes we indexed earlier that no longer qualify: pull them out of the
      // index. Failures stay in the ledger and are retried on the next pass.
      if (!force && !aborted) {
        final stale = ledger.keys.where((id) => !inScopeIds.contains(id));
        for (final id in stale.toList()) {
          try {
            await service.deindexNote(noteId: id);
            ledger.remove(id);
          } catch (_) {
            break; // Likely offline — don't hammer; retry next pass.
          }
        }
      }

      await _saveLedger(ledger);
    } finally {
      state = false;
    }
    return (ok: ok, fail: fail);
  }

  Future<Map<String, String>> _loadLedger() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppConstants.prefRagIndexLedger);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final e in decoded.entries) e.key as String: e.value as String,
        };
      }
    } catch (_) {
      // Corrupt ledger — treat as empty; the next pass re-indexes (idempotent).
    }
    return {};
  }

  Future<void> _saveLedger(Map<String, String> ledger) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefRagIndexLedger, jsonEncode(ledger));
  }
}
