import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../viewmodels/note_list_view_model.dart';
import '../../../viewmodels/tag_list_view_model.dart';

/// Horizontal filter chip bar: "All" + one chip per tag. (Folders are not
/// filters — they live in the Home grid and have their own screen.)
class FilterChipBar extends ConsumerWidget {
  const FilterChipBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(noteFilterNotifierProvider);
    final tagsAsync = ref.watch(tagListViewModelProvider);

    final tags = tagsAsync.valueOrNull ?? [];

    if (tags.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final chipBg = isDark ? AppColors.darkChipBg : AppColors.lightChipBg;
    final chipText = isDark ? AppColors.darkChipText : AppColors.lightChipText;

    final isAll = filter.type == NoteFilterType.all;

    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          // "All" chip
          _FilterChip(
            label: 'All',
            isSelected: isAll,
            selectedBg: cs.primary,
            selectedFg: cs.onPrimary,
            defaultBg: chipBg,
            defaultFg: chipText,
            onTap: () =>
                ref.read(noteFilterNotifierProvider.notifier).setAll(),
          ),
          const SizedBox(width: 6),
          if (tags.isNotEmpty) ...[
            for (final tag in tags) ...[
              _FilterChip(
                label: '#${tag.name}',
                isSelected: filter.type == NoteFilterType.tag &&
                    filter.id == tag.id,
                selectedBg: cs.primary,
                selectedFg: cs.onPrimary,
                defaultBg: chipBg,
                defaultFg: chipText,
                onTap: () => ref
                    .read(noteFilterNotifierProvider.notifier)
                    .setTag(tag.id, tag.name),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.selectedBg,
    required this.selectedFg,
    required this.defaultBg,
    required this.defaultFg,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final Color selectedBg;
  final Color selectedFg;
  final Color defaultBg;
  final Color defaultFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isSelected ? selectedBg : defaultBg;
    final fg = isSelected ? selectedFg : defaultFg;

    return GestureDetector(
      onTap: onTap,
      // Selected chip fills with ink (cream in dark), 150 ms.
      child: AnimatedContainer(
        duration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
