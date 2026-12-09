import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'rag_reindex_view_model.dart';

part 'rag_auto_sync_provider.g.dart';

/// Runs the incremental RAG sync ([RagReindex.syncChanged]) whenever the app
/// goes to the background — the "default indexing when the app is closed" pass.
///
/// Android gives an app only a short window after `paused` (and may kill the
/// process afterwards), so this is best-effort: the sync is fire-and-forget,
/// silent, and resumes on the next pass because the ledger only records notes
/// that actually reached the backend. No-op on web (the demo has no auth, so
/// indexing would only 401).
///
/// Watched once from `ModuNoteApp` to keep the observer registered.
@Riverpod(keepAlive: true)
void ragAutoSync(Ref ref) {
  if (kIsWeb) return;
  final observer = _RagLifecycleObserver(
    () => ref.read(ragReindexProvider.notifier).syncChanged().ignore(),
  );
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
}

class _RagLifecycleObserver with WidgetsBindingObserver {
  _RagLifecycleObserver(this._onBackground);

  final VoidCallback _onBackground;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _onBackground();
  }
}
