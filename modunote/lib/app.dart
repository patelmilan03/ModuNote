import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:toastification/toastification.dart';

import 'core/demo/demo_seeder.dart';
import 'core/theme/app_theme.dart';
import 'presentation/router/app_router.dart';
import 'presentation/viewmodels/rag_auto_sync_provider.dart';

// Watches the router and theme mode from Riverpod so the whole app
// reactively rebuilds when either changes.
// ThemeMode is read directly from ThemeModeNotifier — no wrapper provider needed.
class ModuNoteApp extends ConsumerWidget {
  const ModuNoteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeNotifierProvider);
    // Seeds the read-only demo dataset on the web build (no-op on native).
    ref.watch(demoSeedProvider);
    // Indexes changed notes for AI search whenever the app is backgrounded.
    ref.watch(ragAutoSyncProvider);

    return ToastificationWrapper(
      child: MaterialApp.router(
        title: 'ModuNote',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        // Light ↔ dark switch: a 300 ms crossfade of every themed colour.
        themeAnimationDuration: const Duration(milliseconds: 300),
        themeAnimationCurve: Curves.easeInOut,
        routerConfig: router,
      ),
    );
  }
}
