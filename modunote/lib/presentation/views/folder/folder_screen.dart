import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/category.dart';
import '../../router/app_router.dart';
import '../../router/route_transitions.dart';
import '../../viewmodels/category_tree_view_model.dart';
import '../../viewmodels/folder_level_view_model.dart';
import '../../widgets/folder_dialogs.dart';
import '../../widgets/mn_capture_button.dart';
import '../../widgets/mn_empty_badge.dart';
import '../note_list/widgets/level_sections.dart';
import '../note_list/widgets/level_toolbar.dart';
import '../note_list/widgets/note_list_states.dart';

/// The contents of one folder: its subfolders and the notes filed directly in
/// it, laid out and sorted like Home. A coral capture button creates a note
/// straight into this folder. Pushed from Home, the Tags tab or a parent
/// folder; a folder's ⋯ menu offers rename / new subfolder / move / delete.
class FolderScreen extends ConsumerWidget {
  const FolderScreen({super.key, required this.folderId});

  final String folderId;

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catsAsync = ref.watch(categoryTreeViewModelProvider);
    final cats = catsAsync.valueOrNull;
    final folder = cats?.where((c) => c.id == folderId).firstOrNull;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: cats == null
            ? const LoadingBody()
            : folder == null
                ? _MissingFolder(onBack: () => _leave(context))
                : _FolderBody(
                    folder: folder,
                    cats: cats,
                    onBack: () => _leave(context),
                  ),
      ),
    );
  }
}

class _FolderBody extends ConsumerWidget {
  const _FolderBody({
    required this.folder,
    required this.cats,
    required this.onBack,
  });

  final Category folder;
  final List<Category> cats;
  final VoidCallback onBack;

  /// "Home › Videos › Scripts" for the folders above [folder].
  String _breadcrumb() {
    final byId = {for (final c in cats) c.id: c};
    final names = <String>[];
    var cur = folder.parentId == null ? null : byId[folder.parentId];
    var guard = 0;
    while (cur != null && guard++ < 10) {
      names.insert(0, cur.name);
      cur = cur.parentId == null ? null : byId[cur.parentId];
    }
    return ['Home', ...names].join('  ›  ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final levelAsync = ref.watch(folderLevelProvider(parentId: folder.id));

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: onBack,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _breadcrumb().toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: AppColors.mutedOf(context),
                  ),
                ),
                Text(
                  folder.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.heading(
                    fontSize: 28,
                    letterSpacing: -0.5,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Folder options',
            icon: const Icon(Icons.more_horiz_rounded),
            onPressed: () => showFolderActionsSheet(
              context,
              ref,
              folder,
              onDeleted: onBack,
            ),
          ),
        ],
      ),
    );

    Widget content = levelAsync.when(
      data: (level) => ListView(
        padding: const EdgeInsets.only(bottom: 150),
        children: [
          header,
          LevelToolbar(
            newFolderLabel: 'New subfolder',
            onNewFolder: () => createFolder(context, ref, parentId: folder.id),
          ),
          if (level.isEmpty)
            const _EmptyFolder()
          else
            LevelSections(level: level),
        ],
      ),
      loading: () => const LoadingBody(),
      error: (_, __) => ErrorBody(
        onRetry: () =>
            ref.invalidate(folderLevelProvider(parentId: folder.id)),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(child: content),
        Positioned(
          right: 20,
          bottom: 20,
          child: MNCaptureButton(
            onCapture: (kind, origin) => context.push(
              AppRoutes.newNoteAs(kind, folderId: folder.id),
              extra: origin == null
                  ? null
                  : RevealOrigin(origin, circle: true).toExtra(),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyFolder extends StatelessWidget {
  const _EmptyFolder();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 64),
      child: Column(
        children: [
          const MNEmptyBadge(icon: Icons.folder_open_rounded, tintIndex: 1),
          const SizedBox(height: 16),
          Text(
            'This folder is empty',
            style: AppTypography.heading(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap + to add a note here, or create a subfolder.',
            style: AppTypography.inter(
              fontSize: 13.5,
              color: AppColors.mutedOf(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissingFolder extends StatelessWidget {
  const _MissingFolder({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.folder_off_outlined, size: 48, color: cs.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            'Folder not found',
            style: AppTypography.heading(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onBack, child: const Text('Go back')),
        ],
      ),
    );
  }
}
