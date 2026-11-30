import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/note.dart';
import '../../viewmodels/category_tree_view_model.dart';
import '../../viewmodels/folder_level_view_model.dart';
import '../../viewmodels/note_list_view_model.dart';
import '../../viewmodels/tag_list_view_model.dart';
import '../../widgets/folder_dialogs.dart';
import 'widgets/app_bar_section.dart';
import 'widgets/filter_chip_bar.dart';
import 'widgets/level_sections.dart';
import 'widgets/level_toolbar.dart';
import 'widgets/masonry_grid.dart';
import 'widgets/note_list_states.dart';
import 'widgets/section_header.dart';
import 'widgets/swipeable_note_card.dart';

/// Home screen (UI revamp + folders). With no filter it shows folders and
/// loose notes together — notes filed in a folder live inside that folder —
/// pinned notes first, ordered by the chosen sort. Picking a tag chip switches
/// to a flat list of every note with that tag, folders included.
class NoteListScreen extends ConsumerWidget {
  const NoteListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(noteFilterNotifierProvider);
    if (filter.type == NoteFilterType.all) return const _HomeLevelBody();
    return const _TagFilteredBody();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Home: folders + loose notes
// ─────────────────────────────────────────────────────────────────────────────

class _HomeLevelBody extends ConsumerWidget {
  const _HomeLevelBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levelAsync = ref.watch(folderLevelProvider(parentId: null));

    return levelAsync.when(
      data: (level) {
        if (level.isEmpty) {
          return EmptyState(
            onNewFolder: () => createFolder(context, ref),
          );
        }
        return ListView(
          padding: const EdgeInsets.only(bottom: 150),
          children: [
            const AppBarSection(),
            const SizedBox(height: 14),
            const FilterChipBar(),
            LevelToolbar(onNewFolder: () => createFolder(context, ref)),
            LevelSections(level: level),
          ],
        );
      },
      loading: () => const LoadingBody(),
      error: (_, __) => ErrorBody(
        onRetry: () => ref.invalidate(folderLevelProvider(parentId: null)),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Tag filter: flat Pinned + Recent, every matching note wherever it is filed
// ─────────────────────────────────────────────────────────────────────────────

class _TagFilteredBody extends ConsumerWidget {
  const _TagFilteredBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(noteListViewModelProvider);
    final tagsAsync = ref.watch(tagListViewModelProvider);

    // Build id→name lookup; empty map while tags are loading/errored.
    final tagMap = tagsAsync.maybeWhen(
      data: (tags) => {for (final t in tags) t.id: t.name},
      orElse: () => <String, String>{},
    );

    return notesAsync.when(
      data: (notes) {
        final pinned = notes.where((n) => n.isPinned).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        final recent = notes.where((n) => !n.isPinned).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return _TagFilteredList(pinned: pinned, recent: recent, tagMap: tagMap);
      },
      loading: () => const LoadingBody(),
      error: (_, __) => ErrorBody(
        onRetry: () => ref.invalidate(noteListViewModelProvider),
      ),
    );
  }
}

class _TagFilteredList extends ConsumerWidget {
  const _TagFilteredList({
    required this.pinned,
    required this.recent,
    required this.tagMap,
  });

  final List<Note> pinned;
  final List<Note> recent;
  final Map<String, String> tagMap;

  List<String> _tagNames(List<String> ids) =>
      ids.map((id) => tagMap[id]).whereType<String>().toList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pinned.isEmpty && recent.isEmpty) return const FilteredEmptyState();

    final tintIndex = ref.watch(categoryTintIndexProvider);

    MasonryItem tile(Note note) => MasonryItem(
          estimate: noteCardEstimate(note),
          child: SwipeableNoteCard(
            note: note,
            tagNames: _tagNames(note.tagIds),
            tintIndex:
                note.categoryId == null ? null : tintIndex[note.categoryId],
          ),
        );

    return ListView(
      padding: const EdgeInsets.only(bottom: 150),
      children: [
        const AppBarSection(),
        const SizedBox(height: 14),
        const FilterChipBar(),
        const SizedBox(height: 4),
        if (pinned.isNotEmpty) ...[
          const SectionHeader(title: 'PINNED'),
          MasonryGrid(items: [for (final n in pinned) tile(n)]),
        ],
        if (recent.isNotEmpty) ...[
          const SectionHeader(title: 'RECENT'),
          MasonryGrid(items: [for (final n in recent) tile(n)]),
        ],
      ],
    );
  }
}
