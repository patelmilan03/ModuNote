import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_toast.dart';
import '../../router/app_router.dart';
import '../../viewmodels/rag_reindex_view_model.dart';
import '../../viewmodels/audio_pref_view_model.dart';
import 'widgets/account_card.dart';
import 'widgets/appearance_card.dart';
import 'widgets/archive_card.dart';
import 'widgets/rag_tags_card.dart';
import 'widgets/settings_app_bar.dart';
import 'widgets/voice_notes_card.dart';

/// Settings screen — account, appearance, archive, voice notes, Ask scope.
/// Pushed from the Home avatar (UI revamp); the route wraps it in a
/// Scaffold + SafeArea, so this returns body content only.
/// Spec: MODUNOTE_UI_REFERENCE.md § 3.6 | Decision: D9.5
///
/// Leaving the screen (back button, gesture, any navigation) syncs the "Ask
/// your notes" scope to the AI index automatically, so the manual re-index
/// button is optional.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Captured up front: `ref` is unusable once this State is disposed. The
  // notifier is keepAlive, so the sync below outlives the screen.
  late final RagReindex _reindex;

  @override
  void initState() {
    super.initState();
    _reindex = ref.read(ragReindexProvider.notifier);
  }

  @override
  void dispose() {
    _syncScopeOnClose();
    super.dispose();
  }

  /// Incremental sync of the current scope. Cheap when nothing changed (no
  /// network calls). Only reports when something was pushed or failed.
  Future<void> _syncScopeOnClose() async {
    final ({int ok, int fail}) result;
    try {
      result = await _reindex.syncChanged();
    } catch (_) {
      return; // Closing Settings must never throw (e.g. provider scope gone).
    }
    if (result.fail > 0) {
      showErrorToast(
        '${result.ok} indexed, ${result.fail} failed — check connection.',
        dedupeKey: 'rag-settings-close-sync',
        cooldown: const Duration(seconds: 30),
      );
    } else if (result.ok > 0) {
      showSuccessToast(
        'Indexed ${result.ok} note${result.ok == 1 ? '' : 's'} for AI search.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeNotifierProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        SettingsAppBar(isDark: isDark),
        const SizedBox(height: 8),
        const AccountCard(),
        const SizedBox(height: 16),
        AppearanceCard(
          themeMode: themeMode,
          isDark: isDark,
          onSelectLight: () =>
              ref.read(themeModeNotifierProvider.notifier).setLight(),
          onSelectDark: () =>
              ref.read(themeModeNotifierProvider.notifier).setDark(),
          onSelectSystem: () =>
              ref.read(themeModeNotifierProvider.notifier).setSystem(),
        ),
        const SizedBox(height: 16),
        ArchiveCard(isDark: isDark),
        const SizedBox(height: 16),
        VoiceNotesCard(
          isDark: isDark,
          confirmDelete: ref.watch(audioDeleteConfirmProvider),
          onChanged: (v) =>
              ref.read(audioDeleteConfirmProvider.notifier).setAsk(v),
        ),
        const SizedBox(height: 16),
        RagTagsCard(isDark: isDark),
      ],
    );
  }
}
