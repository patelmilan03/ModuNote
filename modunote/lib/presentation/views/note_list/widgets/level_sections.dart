import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../data/models/note.dart';
import '../../../router/app_router.dart';
import '../../../viewmodels/category_tree_view_model.dart';
import '../../../viewmodels/folder_level_view_model.dart';
import '../../../viewmodels/tag_list_view_model.dart';
import '../../../widgets/folder_dialogs.dart';
import 'folder_card.dart';
import 'masonry_grid.dart';
import 'section_header.dart';
import 'swipeable_note_card.dart';

/// Rough card height for the masonry layout (title / preview length, tags).
double noteCardEstimate(Note n) {
  var h = 70.0; // padding + meta row + one title line
  h += (n.title.length ~/ 18).clamp(0, 2) * 20.0;
  final hasBody = (n.content['ops'] as List?)?.length.clamp(0, 1) ?? 0;
  h += hasBody * 40.0;
  if (n.tagIds.isNotEmpty) h += 34;
  return h;
}

/// The body of one folder level (Home or a folder screen): pinned notes, then
/// folders and notes in one grid ordered by the active [FolderSort].
///
/// - Last updated: a single "RECENT" grid, folders and notes mixed.
/// - Folders first: a "FOLDERS" grid, then a "NOTES" grid.
class LevelSections extends ConsumerWidget {
  const LevelSections({super.key, required this.level});

  final FolderLevel level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(folderSortNotifierProvider);
    final tintIndex = ref.watch(categoryTintIndexProvider);
    final tags = ref.watch(tagListViewModelProvider).valueOrNull ?? const [];
    final tagNames = {for (final t in tags) t.id: t.name};

    MasonryItem noteTile(Note n) => MasonryItem(
          estimate: noteCardEstimate(n),
          child: SwipeableNoteCard(
            note: n,
            tagNames: [
              for (final id in n.tagIds)
                if (tagNames[id] != null) tagNames[id]!,
            ],
            tintIndex: n.categoryId == null ? null : tintIndex[n.categoryId],
          ),
        );

    MasonryItem folderTile(FolderItem item) => MasonryItem(
          estimate: FolderCard.estimate(item.folder),
          child: FolderCard(
            key: ValueKey('folder-${item.folder.id}'),
            folder: item.folder,
            stats: item.stats,
            tintIndex: tintIndex[item.folder.id],
            onOpen: (extra) => context.push(
              AppRoutes.folderPath(item.folder.id),
              extra: extra,
            ),
            onMenu: () => showFolderActionsSheet(context, ref, item.folder),
          ),
        );

    MasonryItem tile(LevelItem i) => switch (i) {
          FolderItem() => folderTile(i),
          NoteItem(:final note) => noteTile(note),
        };

    final pinned = level.pinnedNotes
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final items = orderLevel(level, sort);
    final folders = items.whereType<FolderItem>().toList();
    final notes = items.whereType<NoteItem>().toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pinned.isNotEmpty) ...[
          const SectionHeader(title: 'PINNED'),
          MasonryGrid(items: [for (final n in pinned) noteTile(n)]),
        ],
        if (sort == FolderSort.updated && items.isNotEmpty) ...[
          const SectionHeader(title: 'RECENT'),
          MasonryGrid(items: [for (final i in items) tile(i)]),
        ],
        if (sort == FolderSort.type) ...[
          if (folders.isNotEmpty) ...[
            const SectionHeader(title: 'FOLDERS'),
            MasonryGrid(items: [for (final f in folders) tile(f)]),
          ],
          if (notes.isNotEmpty) ...[
            const SectionHeader(title: 'NOTES'),
            MasonryGrid(items: [for (final n in notes) tile(n)]),
          ],
        ],
      ],
    );
  }
}
