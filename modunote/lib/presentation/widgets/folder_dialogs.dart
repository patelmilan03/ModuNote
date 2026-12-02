import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/app_toast.dart';
import '../../data/models/category.dart';
import '../viewmodels/category_tree_view_model.dart';
import 'mn_category_picker_sheet.dart';

/// Shared folder actions used by Home, the folder screen and the Tags tab:
/// create, rename, move and delete — each with its own dialog / sheet.

/// Asks for a folder name. Returns the trimmed name, or null if cancelled.
Future<String?> showFolderNameDialog(
  BuildContext context, {
  required String title,
  String? initial,
  String confirmLabel = 'Save',
  String? hint,
}) {
  return showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _FolderNameDialog(
      title: title,
      initial: initial,
      confirmLabel: confirmLabel,
      hint: hint,
    ),
  );
}

/// Owns its [TextEditingController] so it is disposed with the dialog's
/// element, after the route's exit animation (disposing on pop would crash).
class _FolderNameDialog extends StatefulWidget {
  const _FolderNameDialog({
    required this.title,
    required this.confirmLabel,
    this.initial,
    this.hint,
  });

  final String title;
  final String? initial;
  final String confirmLabel;
  final String? hint;

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
    final initial = widget.initial;
    if (initial != null) {
      _ctrl.selection =
          TextSelection(baseOffset: 0, extentOffset: initial.length);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _ctrl.text.trim();
    Navigator.of(context).pop(name.isEmpty ? null : name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.title,
        style: AppTypography.heading(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: AppConstants.categoryNameMaxLength,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint ?? 'Folder name'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

/// "New folder" flow: asks for a name, creates the folder under [parentId]
/// (null = Home) and returns it, or null if cancelled / rejected (depth limit).
Future<Category?> createFolder(
  BuildContext context,
  WidgetRef ref, {
  String? parentId,
}) async {
  final name = await showFolderNameDialog(
    context,
    title: parentId == null ? 'New folder' : 'New subfolder',
    confirmLabel: 'Create',
  );
  if (name == null) return null;
  try {
    return await ref
        .read(categoryTreeViewModelProvider.notifier)
        .insert(name: name, parentId: parentId);
  } on ValidationException catch (e) {
    showErrorToast(e.message, dedupeKey: 'folder-create');
  } catch (_) {
    showErrorToast("Couldn't create the folder.", dedupeKey: 'folder-create');
  }
  return null;
}

Future<void> renameFolder(
  BuildContext context,
  WidgetRef ref,
  Category folder,
) async {
  final name = await showFolderNameDialog(
    context,
    title: 'Rename folder',
    initial: folder.name,
  );
  if (name == null || name == folder.name) return;
  try {
    await ref
        .read(categoryTreeViewModelProvider.notifier)
        .rename(folder.id, name);
  } on ValidationException catch (e) {
    showErrorToast(e.message, dedupeKey: 'folder-rename');
  } catch (_) {
    showErrorToast("Couldn't rename the folder.", dedupeKey: 'folder-rename');
  }
}

/// Picks a new parent for [folder] and moves it. The folder and its subfolders
/// are hidden from the picker; "Top level" moves it out to Home.
Future<void> moveFolder(
  BuildContext context,
  WidgetRef ref,
  Category folder,
) async {
  final result = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MNCategoryPickerSheet(
      currentCategoryId: folder.parentId,
      title: 'Move folder',
      subtitle: 'Choose where "${folder.name}" should live',
      noneLabel: 'Top level (Home)',
      excludeId: folder.id,
    ),
  );
  if (result == null) return; // dismissed
  final newParent = result.isEmpty ? null : result;
  if (newParent == folder.parentId) return;
  await ref
      .read(categoryTreeViewModelProvider.notifier)
      .move(folder.id, newParent);
}

/// Asks for confirmation (stating how much goes with it) and deletes [folder]
/// with everything inside. Returns true if it was deleted.
Future<bool> confirmDeleteFolder(
  BuildContext context,
  WidgetRef ref,
  Category folder,
) async {
  final vm = ref.read(categoryTreeViewModelProvider.notifier);
  ({int folders, int notes}) counts;
  try {
    counts = await vm.countContents(folder.id);
  } catch (_) {
    counts = (folders: 0, notes: 0);
  }
  if (!context.mounted) return false;

  final detail = _deleteDetail(counts);
  final confirmed = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: Text('Delete "${folder.name}"?'),
      content: Text('$detail This cannot be undone.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Delete',
            style: TextStyle(color: Theme.of(ctx).colorScheme.error),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  return vm.delete(folder.id);
}

/// "The folder and 3 notes in it (plus 2 subfolders) will be deleted."
String _deleteDetail(({int folders, int notes}) c) {
  String plural(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';
  if (c.notes == 0 && c.folders == 0) return 'This empty folder will be deleted.';
  final parts = <String>[];
  if (c.notes > 0) parts.add('${plural(c.notes, 'note')} in it');
  if (c.folders > 0) parts.add(plural(c.folders, 'subfolder'));
  return 'The folder and ${parts.join(' and ')} will be permanently deleted'
      '${c.notes > 0 ? ' (archived notes included)' : ''}.';
}

/// Bottom sheet with the folder's actions. [onDeleted] runs after a delete —
/// the folder screen uses it to leave the (now gone) folder.
Future<void> showFolderActionsSheet(
  BuildContext context,
  WidgetRef ref,
  Category folder, {
  VoidCallback? onDeleted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Home sits in the shell's nested navigator; the dock is drawn outside it.
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final cs = Theme.of(sheetContext).colorScheme;

      Widget tile(IconData icon, String label, VoidCallback onTap,
          {Color? color}) {
        return ListTile(
          leading: Icon(icon, color: color ?? cs.onSurfaceVariant),
          title: Text(
            label,
            style: AppTypography.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color ?? cs.onSurface,
            ),
          ),
          onTap: () {
            Navigator.of(sheetContext).pop();
            onTap();
          },
        );
      }

      return Container(
        decoration: BoxDecoration(
          color: AppColors.cardOf(sheetContext),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkOutlineStrong
                        : AppColors.lightOutlineStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text(
                  folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.heading(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
              ),
              const Divider(height: 1),
              tile(Icons.edit_outlined, 'Rename',
                  () => renameFolder(context, ref, folder)),
              tile(Icons.create_new_folder_outlined, 'New subfolder',
                  () => createFolder(context, ref, parentId: folder.id)),
              tile(Icons.drive_file_move_outlined, 'Move to…',
                  () => moveFolder(context, ref, folder)),
              tile(Icons.delete_outline, 'Delete folder', () async {
                final deleted = await confirmDeleteFolder(context, ref, folder);
                if (deleted) onDeleted?.call();
              }, color: cs.error),
              const SizedBox(height: 12),
            ],
          ),
        ),
      );
    },
  );
}
