import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../viewmodels/folder_level_view_model.dart';

/// "Sort by" menu (last updated / folders first) plus a "New folder" pill —
/// the file-manager toolbar above a folder level (Home and folder screens).
class LevelToolbar extends ConsumerWidget {
  const LevelToolbar({
    super.key,
    required this.onNewFolder,
    this.newFolderLabel = 'New folder',
  });

  final VoidCallback onNewFolder;
  final String newFolderLabel;

  static String _label(FolderSort s) => switch (s) {
        FolderSort.updated => 'Last updated',
        FolderSort.type => 'Folders first',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(folderSortNotifierProvider);
    final cs = Theme.of(context).colorScheme;
    final muted = AppColors.mutedOf(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Row(
        children: [
          PopupMenuButton<FolderSort>(
            tooltip: 'Sort by',
            initialValue: sort,
            onSelected: (s) =>
                ref.read(folderSortNotifierProvider.notifier).set(s),
            itemBuilder: (_) => [
              for (final s in FolderSort.values)
                PopupMenuItem(value: s, child: Text(_label(s))),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded, size: 18, color: muted),
                  const SizedBox(width: 6),
                  Text(
                    _label(sort),
                    style: AppTypography.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  Icon(Icons.arrow_drop_down_rounded, size: 20, color: muted),
                ],
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onNewFolder,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.cardOf(context),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: cs.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.create_new_folder_outlined,
                      size: 16, color: cs.onSurface),
                  const SizedBox(width: 6),
                  Text(
                    newFolderLabel,
                    style: AppTypography.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
