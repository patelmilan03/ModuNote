import 'package:flutter/foundation.dart' show debugPrint;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../core/utils/app_toast.dart';
import '../../data/datasources/local/database_providers.dart';
import '../../data/models/note.dart';

part 'note_list_view_model.g.dart';

/// Home filter. Folders are no longer a filter — they are browsed on their
/// own screen (`/folder/:id`); only tags filter the Home list.
enum NoteFilterType { all, tag }

class NoteFilter {
  const NoteFilter({
    this.type = NoteFilterType.all,
    this.id,
    this.name,
  });
  final NoteFilterType type;
  final String? id;
  final String? name;
}

/// Kept alive: the Tags tab sets the filter and then navigates to Home, and
/// nothing watches it in between — an auto-disposed provider would reset to
/// "all" before Home mounts.
@Riverpod(keepAlive: true)
class NoteFilterNotifier extends _$NoteFilterNotifier {
  @override
  NoteFilter build() => const NoteFilter();

  void setAll() => state = const NoteFilter();

  void setTag(String id, String name) =>
      state = NoteFilter(type: NoteFilterType.tag, id: id, name: name);
}

@riverpod
class NoteListViewModel extends _$NoteListViewModel {
  @override
  Stream<List<Note>> build() {
    final filter = ref.watch(noteFilterNotifierProvider);
    final repo = ref.watch(noteRepositoryProvider);

    switch (filter.type) {
      case NoteFilterType.all:
        return repo.watchAll();
      case NoteFilterType.tag:
        return repo.watchByTag(filter.id!);
    }
  }

  Future<void> archive(String id) async {
    try {
      await ref.read(noteRepositoryProvider).archive(id);
    } catch (e) {
      _reportFailure("Couldn't archive the note.", e);
    }
  }

  Future<void> delete(String id) async {
    try {
      await ref.read(noteRepositoryProvider).delete(id);
    } catch (e) {
      _reportFailure("Couldn't delete the note.", e);
    }
  }

  /// Files the note under [folderId] (null = back to Home, no folder).
  Future<void> moveToFolder(String noteId, String? folderId) async {
    try {
      final repo = ref.read(noteRepositoryProvider);
      final note = await repo.findById(noteId);
      if (note == null || note.categoryId == folderId) return;
      await repo.update(note.inFolder(folderId));
    } catch (e) {
      _reportFailure("Couldn't move the note.", e);
    }
  }

  Future<void> togglePin(String id) async {
    try {
      await ref.read(noteRepositoryProvider).togglePin(id);
    } catch (e) {
      _reportFailure("Couldn't pin or unpin the note.", e);
    }
  }

  /// A failed mutation made no DB change, so no stream re-emission would ever
  /// replace an error state — keep the list on screen and tell the user.
  void _reportFailure(String message, Object error) {
    debugPrint('NoteListViewModel: $message — $error');
    showErrorToast(message, dedupeKey: 'note-list-mutation');
  }
}
