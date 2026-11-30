import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/models/category.dart';
import '../../../router/route_transitions.dart';
import '../../../viewmodels/folder_level_view_model.dart';
import '../../../widgets/mn_note_card.dart';

/// Folder tile for the Home / folder grids: a card in the folder family's tint
/// with a folder badge, the name, how much is inside and when it last changed.
/// Tap opens the folder; long-press (or the ⋯ button) opens its actions.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.folder,
    required this.stats,
    required this.onOpen,
    required this.onMenu,
    this.tintIndex,
  });

  /// Rough height for the masonry layout.
  static double estimate(Category folder) =>
      104.0 + (folder.name.length ~/ 16).clamp(0, 2) * 20.0;

  final Category folder;
  final FolderStats stats;
  final int? tintIndex;

  /// Called with the GoRouter `extra` that makes the folder screen grow out of
  /// this card.
  final void Function(Object? extra) onOpen;
  final VoidCallback onMenu;

  String _contents() {
    final notes = stats.noteCount == 1 ? '1 note' : '${stats.noteCount} notes';
    if (stats.subfolderCount == 0) return notes;
    final folders = stats.subfolderCount == 1
        ? '1 folder'
        : '${stats.subfolderCount} folders';
    return '$notes · $folders';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tint =
        tintIndex == null ? null : AppColors.tintOf(context, tintIndex!);
    final bg = tint ?? AppColors.cardOf(context);
    final meta = tint != null ? cs.onSurfaceVariant : AppColors.mutedOf(context);
    final badge = (tint == null ? cs.surfaceContainer : cs.surface)
        .withValues(alpha: tint == null ? 1 : 0.55);

    return Semantics(
      button: true,
      label: 'Folder ${folder.name}, ${_contents()}',
      child: GestureDetector(
        onTap: () => onOpen(RevealOrigin.of(context)?.toExtra()),
        onLongPress: onMenu,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(22),
            border: tint == null ? Border.all(color: cs.outline) : null,
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: badge,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(Icons.folder_rounded,
                        size: 21, color: cs.onSurface),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Folder options',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.more_horiz_rounded, size: 20, color: meta),
                    onPressed: onMenu,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  folder.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.heading(
                    fontSize: 16.5,
                    letterSpacing: -0.3,
                    height: 1.2,
                    color: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  '${_contents()} · ${noteTimestamp(stats.activity)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: meta,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
