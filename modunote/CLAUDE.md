# CLAUDE.md — ModuNote AI Agent Context

> This file is the single source of truth for any AI agent (Claude or otherwise) working on this codebase.
> Read this before writing, editing, or reviewing any file in this project.
> Keep this file updated at the end of every phase.

---

## Project Overview

**App name**: ModuNote
**Purpose**: Quick-capture ideation tool for a solo YouTube/Instagram content creator.
**Platform**: Android (Flutter). iOS deferred.
**Developer profile**: Junior Flutter developer. Background in Python / FastAPI / PostgreSQL. Has prior Flutter MVVM experience (VocalNote app).

---

## Architecture at a Glance

| Layer | Pattern | Key tech |
|---|---|---|
| State management | MVVM + Riverpod 2 | `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` |
| Local DB | Repository pattern | `drift` v2, `drift_flutter`, `drift_dev` |
| Navigation | Declarative + ShellRoute | `go_router` v14 |
| Floating bottom bar | Hide-on-scroll + scroll-to-top | `flutter_floating_bottom_bar` ^2.0.0 |
| Rich text | Delta JSON | `flutter_quill` v10 |
| Audio | Record + playback | `flutter_sound` v9 (AAC 32kbps mono 16kHz) |
| Voice-to-text | On-device | `speech_to_text` v7 |
| Theme persistence | SharedPreferences | `shared_preferences` ^2.3.0 |
| Fonts | Google Fonts | Bricolage Grotesque (headings, `AppTypography.heading()`) + Inter (body) — UI revamp 2026-11 |
| Motion | Page + container transitions | `animations` ^2.2.0 — `router/route_transitions.dart` (fade-through tabs, shared axis, card/capture reveal) |
| UUID | v4 | `uuid` v4 |
| Remote API client | HTTP wrapper | `http` ^1.2.0 — `RemoteNoteService` |
| Toasts | App-wide overlay | `toastification` ^3.2.0 — global `rootNavigatorKey` + `core/utils/app_toast.dart` |
| Skeleton loaders | Shimmer placeholders | `skeletonizer` — `presentation/widgets/mn_skeletons.dart` (Tags/Search/Archive/editor loading states) |

**Rule**: ViewModels (`AsyncNotifier` / `Notifier`) depend on repository **interfaces** only — never on Drift DAOs directly. Views (`ConsumerWidget`) depend on ViewModels only.

---

## Folder Structure

```
lib/
├── main.dart                          # Entry — ProviderScope + WidgetsFlutterBinding
├── app.dart                           # MaterialApp.router — watches routerProvider + themeModeProvider
│
├── core/
│   ├── constants/app_constants.dart   # Magic numbers, string keys, audio config
│   ├── errors/app_exception.dart      # Sealed AppException hierarchy
│   ├── extensions/string_extensions.dart
│   ├── utils/uuid_generator.dart      # UuidGenerator.generate()
│   └── theme/
│       ├── app_colors.dart            # All design tokens (light + dark)
│       ├── app_typography.dart        # Bricolage Grotesque (heading) + Inter helpers
│       └── app_theme.dart             # AppTheme.light() / AppTheme.dark()
│
├── data/
│   ├── models/                        # Plain immutable classes + Equatable
│   │   ├── note.dart                  # Note, SyncStatus enum
│   │   ├── tag.dart
│   │   ├── category.dart
│   │   └── audio_record.dart
│   ├── repositories/
│   │   ├── interfaces/                # Abstract contracts (INoteRepository etc.)
│   │   ├── local/                     # Drift implementations (Phase 2)
│   │   ├── remote/                    # Firebase stubs (Phase 10) — FirebaseNoteRepository
│   │   └── synced/                    # Sync wrapper (Phase 10) — SyncedNoteRepository
│   └── datasources/
│       ├── local/                     # Drift DAOs + AppDatabase (Phase 2)
│       └── file/                      # AudioFileStorage (Phase W — conditional export)
│           ├── audio_file_storage.dart          # 2-line conditional export shim
│           ├── audio_file_storage_native.dart   # dart:io implementation (native)
│           └── audio_file_storage_web.dart      # no-op / throw stub (web)
│
├── services/
│   ├── speech/speech_to_text_service.dart   # Phase 6
│   ├── audio/audio_recording_service.dart   # Phase 6
│   ├── auth/firebase_auth_service.dart      # Phase 10ext — silent anonymous sign-in
│   └── remote/remote_note_service.dart      # Phase 11 — HTTP client for FastAPI backend
│
└── presentation/
    ├── viewmodels/                    # AsyncNotifier classes (Phase 3+)
    ├── views/
    │   ├── note_list/note_list_screen.dart       # Screen + _DataBody only (split 2026-07-08)
    │   ├── note_list/widgets/             # swipeable_note_card, filter_chip_bar, app_bar_section (+ProfileAvatar, showAccountSheet), section_header, note_list_states
    │   ├── note_editor/note_editor_screen.dart   # Screen + state only (split 2026-07-08)
    │   ├── note_editor/widgets/           # Extracted editor widgets: voice_panel, editor_app_bar, recording_overlay, note_options_sheet (+OptionsRow, shared w/ AI sheet), tag_suggest_banner, ai_tools_sheet, tag_input_sheet
    │   ├── search/search_screen.dart
    │   ├── tags/tags_screen.dart
    │   ├── settings/settings_screen.dart          # Screen only (split 2026-07-08)
    │   └── settings/widgets/              # rag_tags_card (+_TagPickerSheet), appearance_card, voice_notes_card, settings_app_bar, archive_card
    ├── widgets/                       # Shared widgets — mn_note_card.dart, mn_editor_toolbar.dart, mn_tag_row.dart, mn_category_picker_sheet.dart, mn_bottom_nav.dart, mn_capture_button.dart, mn_empty_badge.dart
    └── router/
        ├── app_router.dart            # GoRouter config, ShellRoute, _AppShell (ConsumerStatefulWidget+WidgetsBindingObserver), routerProvider, ThemeModeNotifier
        └── app_router.g.dart          # Generated — run `dart run build_runner build`
```

---

## Design System

**Reference file**: `MODUNOTE_UI_REFERENCE.md` (project root — copy from Claude project). The **UI revamp (2026-11, branch `ui-revamp`)** section at the top of that file supersedes the older token tables below it.

"Tangerine Pop" palette (UI revamp, 2026-11):

| Token | Light | Dark |
|---|---|---|
| Primary (ink / cream) | `#211B2E` | `#F4EEE2` |
| Accent — coral (capture button, CTA) | `#FF5C3A` | `#FF7A5C` |
| Background (paper / night) | `#FBF6EC` | `#16131F` |
| Card | `#FFFFFF` | `#221E2F` |
| Dock | `#211B2E` | `#2B2639` |
| Record red | `#E5484D` | `#FF6369` |

Note and folder-card tints (peach, mint, lilac, butter, sky) come from the note's/folder's **root folder (category)** via `categoryTintIndexProvider`; use `AppColors.tintOf(context, i)`, `accentOf(context)`, `cardOf`, `mutedOf`, `dockOf` rather than picking light/dark constants by hand.
Fonts: `Bricolage Grotesque` (headings, weight 700–800, `AppTypography.heading()`) + `Inter` (body, weight 400–600).
All raw token values are in `lib/core/theme/app_colors.dart`. Motion must collapse to instant when `MediaQuery.disableAnimations` is true.

---

## Data Models (summary)

### Note
```dart
// id, title, content (Quill Delta Map), categoryId?, tagIds[],
// isPinned, isArchived, createdAt, updatedAt, syncStatus
```

### Tag
```dart
// id, name (lowercase), createdAt
// Many-to-many with Note via join table (Phase 2)
```

### Category (= Folder)
```dart
// id, name, parentId? (null = top level), sortOrder, createdAt, updatedAt
// Adjacency-list hierarchy. Max depth: 5. Product name is "folder"; the code,
// table and Firestore collection keep the name `categories` (D14.1).
// A note is in at most one folder (Note.categoryId). Deleting a folder deletes
// its subfolders and all their notes (D14.4).
```

### AudioRecord
```dart
// id, noteId, filePath, durationMs, fileSizeBytes,
// codec ('aac'), transcribedText?, createdAt
```

---

## Audio Spec
- Format: AAC
- Bitrate: 32 kbps
- Channels: mono (1)
- Sample rate: 16 kHz
- Expected size: ~0.24 MB/min
- Storage dir: `AppConstants.audioSubDir` = `'audio_notes'` under `getApplicationDocumentsDirectory()`

---

## Navigation Routes

| Route | Screen | Shell? |
|---|---|---|
| `/` | NoteListScreen (folders + loose notes; tag filter) | ✅ ShellRoute tab 0 (Notes) |
| `/qna` | QnaScreen (RAG QnA) | ✅ ShellRoute tab 1 (Ask) — UI revamp |
| `/search` | SearchScreen | ✅ ShellRoute tab 2 |
| `/tags` | TagsScreen | ✅ ShellRoute tab 3 |
| `/settings` | SettingsScreen | ❌ Full-screen push from the Home avatar — UI revamp |
| `/note/new` | NoteEditorScreen (new; `?start=voice\|checklist` from the capture menu) | ❌ Full-screen push |
| `/note/:id` | NoteEditorScreen (edit) | ❌ Full-screen push |
| `/archive` | ArchivedNotesScreen | ❌ Full-screen push (from Settings) |
| `/folder/:id` | FolderScreen (one folder level; `/note/new?folder=<id>` files a new note there) | ❌ Full-screen push (from Home / Tags / parent folder) |

The four shell tabs share a persistent `MNBottomNav` dock plus the separate `MNCaptureButton`, both rendered by `_AppShell` in `app_router.dart`. Pushes to the editor pass `RevealOrigin(...).toExtra()` as GoRouter `extra` so the editor grows from the tapped card / capture button. Tab screens return body content only — no `Scaffold` or `SafeArea`. Note Editor routes are outside the shell and pushed via `context.push`.

---

## Testing

Automated tests live in `test/` (mirrors `lib/`) and `../modunote-api/tests/`. Run `flutter test` (Flutter) and `python -m pytest` (backend, deps from `requirements-dev.txt`). See `UI_POLISH_PLAN.md` item 3 / `STATUS.md` "Test suite" for the full inventory.

- **Mocking**: `mocktail` (dev-dep). Shared repo/service doubles in `test/util/mocks.dart`. View-models are tested via `ProviderContainer` + `overrideWithValue` of the repo/service providers; auto-dispose providers are kept alive with a `container.listen(...)` whose subscription is closed in `addTearDown`.
- **Local repos**: tested against in-memory Drift — `AppDatabase(NativeDatabase.memory())`.
- **sqlite3 on Windows**: `flutter test` needs a host sqlite3 lib (none preinstalled on Windows). `test/util/sqlite3_test_setup.dart` `ensureSqlite3()` probes for one, else downloads the official `sqlite3.dll` once into the **gitignored** `test/.cache/`; repo tests `markTestSkipped` if it can't be obtained (other layers still run). Test-only dev-deps: `sqlite3`, `archive`.
- **RemoteNoteService**: tested with `http`'s `runWithClient` + `MockClient` — no production-class refactor.
- **Backend**: the service layer (Groq/Jina/Postgres) is always mocked/monkeypatched — no live network or DB. Endpoints use FastAPI `TestClient` with `verify_token` + `get_session` dependency-overridden (`tests/conftest.py`).

---

## Code Generation

Any time you add or modify a `@riverpod` annotated function or a Drift table, run:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Generated files (`*.g.dart`) are in `.gitignore` — never edit them manually.
The pre-generated stub `app_router.g.dart` in Phase 1 must be replaced by running build_runner after `flutter pub get`.

---

## Development Phase Status

| Phase | Title | Status |
|---|---|---|
| 1 | Project setup & folder structure | ✅ Complete |
| 2 | Data layer (Drift schema, DAOs, Repositories) | ✅ Complete |
| 3 | State management (Riverpod providers, base ViewModels) | ✅ Complete |
| 4 | Note list screen | ✅ Complete |
| 5 | Note editor screen (Quill) | ✅ Complete |
| 6 | Voice-to-text + audio recording/playback | ✅ Complete |
| 7 | Tags (freeform + autocomplete) | ✅ Complete |
| 8 | Categories (hierarchical folder tree) | ✅ Complete |
| 9 | Navigation + theming (GoRouter shell, M3 bottom nav) | ✅ Complete |
| 10 | Firebase preparation + live sync (anon auth, Firestore writes, SyncStatus badge, AppLifecycle) | ✅ Complete |
| 11 | Backend API scaffolding (FastAPI stubs) | ✅ Complete |
| 11.5 | Bug fixes + UX features (swipe cards, note options, system theme, archive screen, filter bar) | ✅ Complete |
| W | Web Portfolio Preview — Flutter Web + WASM SQLite + phone-frame landing page + Firebase Hosting | ✅ Complete |
| 11.6 | Bug fixes (hierarchical category filtering, filter-bar empty state, editor category sync, tag browsing) | ✅ Complete |
| 12 | AI features — Groq writing assistant → RAG QnA → observability → deployment (4-stage roadmap, via FastAPI) | 🟡 In progress |

> Chronological order: 11.5 → W → 11.6 → 12. See `STATUS.md` for the canonical status and next-phase scope, and `DECISIONS.md` Phase 12 for the AI roadmap.

---

## Key Conventions

- **All screen widgets** extend `ConsumerWidget` or `ConsumerStatefulWidget` — never `StatelessWidget`/`StatefulWidget` directly (Riverpod can be watched everywhere). Use `ConsumerStatefulWidget` when the screen needs `initState`/`dispose` lifecycle (e.g. `NoteEditorScreen` owns `QuillController`).
- **Providers** use `@riverpod` annotation + code-gen. No manual `Provider(...)` declarations.
- **Models** are immutable plain Dart classes with `Equatable`. `copyWith` on every model.
- **Repository interfaces** live in `data/repositories/interfaces/`. ViewModels import the interface, not the implementation.
- **Errors** are wrapped in `AppException` subtypes before surfacing to the ViewModel layer.
- **Tag names** are always stored and compared lowercase. Use `StringExtensions.normalised`.
- **UUIDs** always go through `UuidGenerator.generate()` — never call `Uuid().v4()` directly.
- **Drift companion naming** — Companions are named after the **table class**, not the data class: `NotesTableCompanion` (not `NoteRowCompanion`), `TagsTableCompanion`, `NoteTagsTableCompanion`, `CategoriesTableCompanion`, `AudioRecordsTableCompanion`.
- **DatabaseException** constructor signature is `DatabaseException(String message, {Object? cause})` — there is no `originalError` or `stackTrace` parameter.
- **No git operations** — Claude may create and edit files on the local machine freely. Claude must never run `git commit`, `git push`, `git pull`, `git reset`, or any other git command that changes repository state or interacts with GitHub. All commits and pushes are handled exclusively by the developer using GitHub Desktop.

- 📌 **ALL WORK LANDS ON `main`, NO MATTER WHICH BRANCH OR WORKTREE THE SESSION WAS LAUNCHED FROM — ABSOLUTE RULE.**

  Claude Code worktrees are created by the harness and are **inevitable** — a session may open in `modunote/.claude/worktrees/<name>` on a `claude/*` branch with no say in the matter. **Do not refuse to work because of this, and do not stall.** A worktree is an acceptable *scratch working directory*; it is never an acceptable place to *store work*.

  - **The main tree is the one source of truth on disk:** `C:\Milan\Code\resume projects\ModuNote`, with `main` checked out. **Every project file you READ and every project file you WRITE must be addressed by absolute path into that tree**, regardless of your cwd. All file tools (`Read`, `Write`, `Edit`, `Glob`, `Grep`) accept absolute paths — use them. This needs **no git commands at all**: writing into the main tree's working copy is a plain file write, so the change shows up on `main` in GitHub Desktop exactly like a hand edit, and Milan commits it as usual.
  - **Never READ a project file from inside `.claude/worktrees/...`.** A worktree is a snapshot taken when it was created, so it drifts behind `main`, and it is **missing every gitignored file** — `firebase_options.dart`, all `*.g.dart`, `NEXT_THREAD.md`, `session_context.md`, `TECH_STACK.md`, and the entire `modunote-api/` backend. Reading from it yields confidently wrong answers about the current state of the project.
  - **Never WRITE a project file into the worktree.** Those edits land on a throwaway `claude/*` branch that never appears in GitHub Desktop — the developer will never see them, so they are effectively lost.
  - **Run every gate from the main tree.** `cd "C:\Milan\Code\resume projects\ModuNote\modunote"` first, then `flutter analyze` / `dart run custom_lint` / `flutter test` / `dart run build_runner build`. Run from a worktree they either fail on missing generated code or — worse — pass against stale sources and report a green that means nothing.
  - **Stay current with `main` before you start.** At session start, check the main tree, not your cwd:
    ```bash
    git -C "C:/Milan/Code/resume projects/ModuNote" status --porcelain
    git -C "C:/Milan/Code/resume projects/ModuNote" log --oneline -3
    ```
    Uncommitted changes there are **real, current work from a previous session** that the worktree will not contain. Reason about that state, not the worktree's. If it conflicts with what you were about to do, ask before overwriting.
  - **Still no git state changes.** Do not run `commit` / `push` / `pull` / `reset` / `checkout` / `merge` / `rebase` / `rm --cached` — including any attempt to "sync" a `claude/*` branch onto `main`. Landing work on `main` is achieved purely by *where you write the file*, never by a git operation. Reading git (`status`, `log`, `diff`, `ls-files`, `check-ignore`, `worktree list`) is fine.
  - **Never opt *into* a worktree yourself:** no `git worktree add`, and never pass `isolation: "worktree"` to an `Agent` or `Workflow` call. Parallelise multi-agent work by **exclusive file ownership** — each agent gets a disjoint set of files inside the main tree (see `NEXT_THREAD.md` → "PARALLEL EXECUTION CHARTER"). Being *placed* in a worktree by the harness is fine; *choosing* another one is not.
  - **Concurrency caution:** if several sessions write into the main tree at once, two of them touching one file will clobber each other silently. Prefer disjoint files, and always state which files you touched.
  - **Exception — branch `ui-revamp` (2026-11-24, MN-74; closed — merged via PR #24 the same day):** Milan explicitly asked for the UI revamp to be built on a separate branch, pushed to the public repo, and merged into `main` only after he approves it on a device (via a draft PR — never merged without him). Work for MN-74 is committed and pushed on `ui-revamp` from a cloud session; this does **not** relax the rule for any other work.
  - **Why:** as of 2026-07-25 the harness had produced **2 worktrees and 10 `claude/*` branches, every one with 0 unique commits** — all the actual work had correctly landed on `main`. That is the desired end state: the branches are harmless noise, and the work is where the developer can see it. Periodic pruning is backlog **MN-70** (developer-run: `git worktree remove <path>` → `git worktree prune` → `git branch -D <claude/*>`; Claude only prints these).

---

## Important Files Quick Reference

| File | What it does |
|---|---|
| `pubspec.yaml` | All package versions |
| `build.yaml` | Code-gen config for Riverpod + Drift |
| `analysis_options.yaml` | Linting rules + custom_lint plugin |
| `lib/core/theme/app_colors.dart` | Every design token |
| `lib/core/constants/app_constants.dart` | Magic numbers and string keys |
| `lib/presentation/widgets/mn_bottom_nav.dart` | Floating ink dock (UI revamp) — 4 tabs Notes/Ask/Search/Tags; active tab is a cream pill with icon + label that grows in; `context.go` tab switching |
| `lib/presentation/widgets/mn_capture_button.dart` | Coral capture button beside the dock — OverlayPortal menu (Voice / Text / Checklist) over an ink scrim; `onCapture(kind, originRect)` |
| `lib/presentation/router/route_transitions.dart` | `fadeThroughPage` (tabs), `sharedAxisPage` (Settings/Archive), `revealPage` + `RevealOrigin` (editor grows from card / capture button) |
| `lib/presentation/router/app_router.dart` | GoRouter config, `ShellRoute`, `_AppShell` (uses `BottomBar` for hide-on-scroll + coral scroll-to-top icon; renders dock + capture button), `ThemeModeNotifier` |
| `lib/data/datasources/local/app_database.dart` | `@DriftDatabase` — 5 tables, 4 DAOs, FTS5, migrations |
| `lib/data/datasources/local/database_providers.dart` | 6 `keepAlive` providers: `appDatabase`, `syncedNoteRepository` (typed `SyncedNoteRepository`), `noteRepository` (typed `INoteRepository`, delegates to synced), `tagRepository`, `categoryRepository`, `audioRecordRepository` |
| `lib/data/datasources/file/audio_file_storage.dart` | File I/O for audio recordings (create dir, generate path, delete, size) |
| `lib/services/audio/audio_recording_service.dart` | flutter_sound wrapper — record AAC, stream amplitude, playback |
| `lib/services/speech/speech_to_text_service.dart` | speech_to_text wrapper — live dictation with Android timeout recovery |
| `lib/services/auth/firebase_auth_service.dart` | Singleton — `signInWithGoogle()` (google_sign_in → Firebase credential), `signInAnonymously()` (escape hatch), `signOut()`, `authStateChanges`. The app is auth-gated on native (login screen); web bypasses the gate (`kIsWeb`). |
| `lib/services/sync/cloud_sync_service.dart` | `@riverpod` keepAlive — durable cloud backup+restore of notes/tags/categories to Firestore (`/users/{uid}/...`). `backupToCloud()` (chunked ≤450/batch, on app-background) + `restoreFromCloud()` (atomic Drift txn on sign-in: categories→tags→notes→join; tags de-duped by NAME + id remap; note overwrite only when cloud `updatedAt` newer). |
| `lib/presentation/views/auth/login_screen.dart` | Branded Google Sign-In gate + "Continue without an account" (anonymous) escape hatch. Shown by the router when signed out (native only). |
| `lib/core/demo/demo_seeder.dart` | `demoNotes` (6 content-creator demo notes+tags) + `demoSeed` `@riverpod` — seeds them into local Drift **on web only** (watched in `app.dart`) so the login-free portfolio demo shows content. KEEP IN SYNC with `../modunote-api/scripts/seed_demo.py`. |
| `lib/services/remote/remote_note_service.dart` | HTTP client for the FastAPI backend — Stage 1: `suggestTags()` / `summariseNote()` / `assist()` / `transcribe()`; Stage 2 RAG: `indexNote()` / `deindexNote()` / `ask()` (returns `QnaAnswer`). Sends `Authorization: Bearer <Firebase ID token>` (per-user RAG scoping); `ask()` hits the public `/qna/demo` on web. Non-200s throw via `_httpFailure()` → `RemoteServiceException` with `statusCode` + backend `detail` (FastAPI error body) so the UI can name the failing source (QnA `_ErrorContent`). Default base URL `http://10.0.2.2:8000/api/v1`; prod via `--dart-define API_BASE_URL`. |
| `lib/firebase_options.dart` | Real Firebase config — **Android-only (no web config)**, so the web build runs Firebase-free by design (auth bypassed, sync off). Gitignored; re-run `flutterfire configure` on a fresh clone. |
| `supabase/schema.sql` | Supabase tables (notes/tags/categories) + owner-only RLS — drafted for the Supabase migration (`SUPABASE_MIGRATION_PLAN.md`), not yet applied. |
| `lib/data/models/qna_answer.dart` | `QnaAnswer` + `Citation` immutable models (Equatable) for RAG QnA responses (Phase 12 Stage 2). |
| `lib/presentation/viewmodels/qna_view_model.dart` | `QnaViewModel` (`@riverpod`, auto-dispose) — holds `List<QnaTurn>` (question + `AsyncValue<QnaAnswer>`); `ask()` / `clear()`. |
| `lib/presentation/viewmodels/rag_settings_view_model.dart` | `RagIndexTags` (`@riverpod`, keepAlive) — user-editable, SharedPreferences-persisted set of RAG trigger tags (key `rag_index_tags`), default `AppConstants.ragIndexTags`. Read by the editor's `_scheduleRagSync`; edited in Settings ("Ask your notes — scope" card). |
| `lib/presentation/viewmodels/rag_reindex_view_model.dart` | `RagReindex` (`@riverpod`) — bulk re-indexer; `reindexAll()` pushes every active note whose tags ∈ scope to the backend, returns `(ok, fail)`. State = isRunning (Settings button spinner). |
| `lib/core/utils/app_toast.dart` | Global toast helper — `rootNavigatorKey` (passed to GoRouter; app wrapped in `ToastificationWrapper` in `app.dart`) + `showSuccessToast`/`showErrorToast`/`showInfoToast` (via `toastification`). Lets background ops (RAG sync, re-index) toast app-wide with no screen `BuildContext`. core→ imports flutter+toastification+core/theme only. |
| `lib/presentation/views/qna/qna_screen.dart` | `QnaScreen` (`ConsumerStatefulWidget`) — chat-style RAG QnA: question/answer bubbles, "Searching your notes…" loading, citation chips deep-linking to `/note/:id`, empty state, input bar. Pushed from the Home "Ask your notes" card. |
| `lib/firebase_options.dart` | Real Firebase config (gitignored) — `flutterfire configure` already run for project `modunote-ba654`. A fresh clone on a new machine must re-run `flutterfire configure`. |
| `lib/data/datasources/local/converters/type_converters.dart` | `QuillDeltaConverter`, `DateTimeConverter`, `StringListConverter` |
| `lib/data/repositories/remote/firebase_note_repository.dart` | Live Firestore write impl — `insert`/`update`/`archive`/`unarchive`/`delete`/`togglePin` via Firestore set. Reads remain `UnimplementedError`. |
| `lib/data/repositories/synced/synced_note_repository.dart` | Sync wrapper — all standard ops delegate to local; `syncNote(id)` + `syncAllPending()` push to Firestore |
| `firestore.rules` | Firestore security rules (deploy manually in Firebase Console) |
| `lib/presentation/viewmodels/note_list_view_model.dart` | `NoteFilterNotifier` (holds `NoteFilter` — all/category/tag); `NoteListViewModel` watches filter + switches repo stream |
| `lib/presentation/viewmodels/archived_notes_view_model.dart` | `ArchivedNotesViewModel` — `watchArchived()` stream + `restore(id)` + `delete(id)` |
| `lib/presentation/views/archive/archived_notes_screen.dart` | Archive screen — full-screen outside ShellRoute, swipe right = restore, swipe left = delete |
| `web/index.html` | Phone-frame landing page — dark navy, CSS phone bezel, loading overlay, tech chips, GitHub link |
| `web/flutter_bootstrap.js` | Custom Flutter bootstrap — mounts app into `#flutter-host` (phone frame div) via `hostElement` |
| `web/drift_worker.dart` | Drift WASM web worker entry point (`WasmDatabase.workerMainForOpen()`) |
| `web/drift_worker.js` | Compiled JS worker (from `dart compile js -O2 web/drift_worker.dart`) |
| `web/sqlite3.wasm` | Pre-compiled SQLite WASM module (sqlite3-2.9.4, 714 KB) |
| `firebase.json` | Firebase config — `hosting` section: `build/web`, SPA rewrite, WASM MIME, COOP/COEP headers |
| `.firebaserc` | Firebase project alias — `default → modunote-ba654` |
| `MODUNOTE_UI_REFERENCE.md` | Full pixel-level UI spec from Claude Design |
| `STATUS.md` | Project status + handoff — phase log, current state, next-phase scope (former `progress.md` + `THREAD_HANDOFF.md`, merged) |
| `BACKLOG.md` | Historical ledger of planned work with the stable `MN-##` ids. **Superseded 2026-12-09 by the GitHub Project (https://github.com/users/patelmilan03/projects/3); do not add new work here.** |
| `BUGS.md` | Permanent known-bug ledger (canonical for bug *detail*; `BACKLOG.md` ranks them and links here). Seeded by the 2026-07-18 audit — 17 pre-existing bugs w/ location, repro, fix, and fix-order. |
| `PHASE_12_PLAN.md` | Detailed Phase 12 AI build spec — all 4 stages with per-stage task checklists. The standing plan any thread follows. |
| `TESTING.md` | Manual testing checklist — 40 sections, ~175+ checks. Quick smoke test (~50 🔴 critical checks, ~20 min) + full regression (~175+ checks, ~1.5 hr). Section 40 = Firebase sync checks. |
| `TECH_STACK.md` | Portfolio/interview reference — every implemented technology with how-we-used-it, why-over-alternatives, and likely interview Q&A. Implemented tech only (no roadmap items). |
| `UI_POLISH_PLAN.md` | Standing plan for the post-Stage-2 UI polish queue: skeleton loaders (done) → voice panel redesign → splash + onboarding → test suite. One item at a time, mockup before coding. |
| `SUPABASE_MIGRATION_PLAN.md` | **PROPOSED (awaiting approval)** — consolidate Firebase (Auth+Firestore) → Supabase (Auth + Postgres + RLS) so per-user isolation is DB-enforced (RLS) instead of manual `WHERE user_id`. Phased S1–S4; not started. |

---

## Session Context Log (`session_context.md`)

`session_context.md` lives in the project root and is a **running log for the current session**. It is gitignored — never committed.

**Rule: append to `session_context.md` immediately whenever the user asks you to implement, update, remove, or diagnose/fix a malfunctioning feature or any other change that modifies project functionality.** Record the exact wording of the request plus the date/time. Do not paraphrase.

Format each entry as:

```
[YYYY-MM-DD HH:MM] <exact user request verbatim>
```

Do not wipe or truncate `session_context.md` at any point — entries accumulate across the session so the full request history is available if the context window is compressed.

**Rule: once the user accepts/confirms a feature or change, append the relevant knowledge from that work into the appropriate permanent `.md` file(s).** Use the session_context.md entry for that request as the source of truth for what was done. Target files:

| What was built / decided | Append to |
|---|---|
| New architectural decision or trade-off | `DECISIONS.md` |
| Phase completion or feature milestone | `STATUS.md` |
| Key facts the next session must know | `STATUS.md` ("Current Status & Next Phase" section) |
| New manual test steps for the feature | `TESTING.md` |
| New package, route, folder, or convention | `CLAUDE.md` itself |
| Proposed/potential feature, future-work idea, bug, cleanup, or ops chore | A GitHub issue in patelmilan03/ModuNote, added to the GitHub Project (https://github.com/users/patelmilan03/projects/3) — the ONLY place planned work is recorded (rule below) |

Write only what is new — do not duplicate content already in the target file. Keep entries concise and factual (no session-specific wording like "in this session we…").

**Rule (2026-12-09, supersedes the 2026-07-21 BACKLOG.md rule): the GitHub Project "ModuNote Tracker" (https://github.com/users/patelmilan03/projects/3) is the single source of truth for ALL planned work** — features, bugs, cleanup, ops chores, and open decisions.
- **Proposing anything new (idea / change / bug):** open ONE GitHub issue in `patelmilan03/ModuNote`, titled `MN-## · <short title>` with the next free `MN-##` id (highest existing id + 1; never reuse or renumber), then add it to the Project and set Status, Priority (P0 Crucial / P1 High / P2 Normal / P3 Low), Owner (Milan / Agent / Both), Area and Issue Type. Do NOT also write it into README, STATUS, BACKLOG, BOARD or any other doc. Agent sessions that cannot reach user-level Projects APIs open the issue and tell Milan it needs adding to the Project.
- **Priority rule (Milan, 2026-12-09):** no new features until the P0/P1 items are done.
- **`BACKLOG.md` and `BOARD.md` are frozen historical ledgers**; the README "Roadmap" section points at the Project. The spec docs (`PHASE_12_PLAN.md`, `UI_POLISH_PLAN.md`, `SUPABASE_MIGRATION_PLAN.md`) hold the *how*; bug repro/fix detail stays in `BUGS.md`. Reference them from the issue; never duplicate.
- **When an item ships:** close the issue (PR body `Closes #n`), set its Project Status to Done by hand (the "item closed" workflow is not enabled), THEN update the permanent docs (`STATUS.md` milestone, `DECISIONS.md` decision, `CLAUDE.md` convention, `BUGS.md` bug ledger, `TESTING.md` steps).
- **After completing any task, remind the user of pending work** — surface the top 2–3 open P0/P1 items from the Project so nothing stalls silently.

### `BOARD.md` — frozen kanban snapshot (superseded 2026-12-09 by the GitHub Project; the maintenance steps below are historical)

`modunote/BOARD.md` is a plain-Markdown Kanban board (Obsidian Kanban format) following the cross-project convention shared with Pitwall and every future project. It is the **at-a-glance working view**; `BACKLOG.md` stays the **deep, exhaustive ranked list + parked tail**. Same `MN-##` ids across both — an item is never renumbered when it moves between them.

- **Columns:** 🧊 Backlog · 📋 To Do · 🔵 In Progress · ⛔ Blocked · ❓ Needs Decision · ✅ Done. Card order within a column = priority (top = first).
- **Card format (mandatory, identical in every project):** `- [ ] <MN-##> · <short title>  @owner  #tag`. Owners: `@milan` (human-only), `@agent` (Claude executor), `@both`. Tags: one of `#bug #feature #techdebt #cleanup #docs #ops #devops #security`. Check the box `- [x]` only in ✅ Done and append ` — <YYYY-MM-DD>`.
- **Maintenance:**
  1. New idea/bug/task → add ONE card to `BOARD.md` in the right column with the next free `MN-##` (and, for anything beyond a quick card, its full row in `BACKLOG.md`). Never scatter it into README/STATUS.
  2. When work starts → move the card to **In Progress**; when it stalls → move to **Blocked** and write what it's waiting on and who.
  3. When it ships → move to **Done**, check the box, add the date; keep ~last 10 Done, then prune. Mirror the status in `BACKLOG.md` and update the permanent docs as the existing rule above requires.
  4. After finishing any task, tell Milan the top 2–3 **To Do** cards so nothing stalls.
  5. `BOARD.md` is plain Markdown — edit it directly, never via an API/MCP/external tool. Do NOT duplicate an open item's full detail into both files; the board card is a pointer, the backlog row (or `BUGS.md`) holds the detail.
- **Cross-project index:** `../PROJECTS.md` (parent of all project folders) has one row per project — update ModuNote's row whenever `BOARD.md`'s top In Progress / Blocked card changes.

---

## Context Window Management

A standing rule for long sessions so work survives context exhaustion and thread switches. The handoff lives in `STATUS.md` ("Current Status & Next Phase") + `session_context.md` + the ticked checklists in `PHASE_12_PLAN.md`.

> **Exception (2026-07-21):** when a multi-task execution plan is active, `STATUS.md` opens with an **"🚦 ACTIVE EXECUTION PLAN"** block that points to **`ModuNote/NEXT_THREAD.md`** (outer repo root) for the per-task briefs. That file is **gitignored** — invisible to `git ls-files` and absent from a fresh clone — so read it by explicit path. Onboarding step 2 covers this; do not start work on a listed task without reading its brief.

- Self-assess remaining context at each major step. You do **not** have a precise live token gauge (Claude Code shows the *developer* a context meter), so err early. Treat **~15% remaining** as the trigger — and honour it immediately if the developer says context is low.
- **When context is low (≈15% or below):**
  1. Stop before starting any new tool call or file read.
  2. Write the structured handoff into `STATUS.md` → "Current Status & Next Phase" and append to `session_context.md`, covering:
     - What has been completed so far (tick the relevant `PHASE_12_PLAN.md` checklist boxes)
     - What step is next
     - Any open decisions or unresolved blockers
     - Files currently in scope
  3. Tell the developer context is low and await confirmation before continuing.
- **On resuming (after compaction or in a new thread):**
  1. Read the handoff first — `STATUS.md` "Current Status & Next Phase" + the latest `session_context.md` entries + the active stage's checklist in `PHASE_12_PLAN.md` — before doing anything else.
  2. Confirm your understanding of the remaining steps with the developer before proceeding.
  3. Do not repeat already-completed steps. The ticked checklists are authoritative.

---

## On-boarding Checklist (new dev / new AI session)

0. **Check for `session_context.md`** in the project root. If it exists and is non-empty, read it FIRST before any other file — it contains the verbatim log of every feature/fix request made in the current in-progress session and overrides or extends the permanent docs.
1. Read `CLAUDE.md` (this file) — understand the architecture.
2. Read `STATUS.md` — current state, phase status, what's been built, and next-phase scope (the merged progress + handoff log).
3. Read `DECISIONS.md` — all architectural decisions and their rationale.
4. Read `MODUNOTE_UI_REFERENCE.md` — before touching any UI file.
5. Read `session_context.md` if present (also flagged in step 0) — verbatim in-session request log; overrides/extends the permanent docs.
6. Run `flutter pub get` then `dart run build_runner build --delete-conflicting-outputs`. (`shared_preferences` added in Phase 9, `flutter_floating_bottom_bar ^2.0.0` added post-Phase-9, `firebase_core` + `cloud_firestore` + `firebase_auth` added Phase 10, `http ^1.2.0` added Phase 11 — always re-run after a new package.) **Phase 10ext**: run `flutterfire configure` first if `lib/firebase_options.dart` is still the placeholder stub.
7. Run `flutter analyze` — must report 0 issues before writing any code.
8. Run `flutter run` — boots to NoteListScreen with persistent floating nav; amber `+` FAB in nav center taps to open Note Editor; scrolling content hides nav and shows amber up-arrow scroll-to-top; tap mic → recording overlay; tap Tags tab → Tags screen with density bars; tap Settings tab → theme tiles.
9. Ask the developer which phase to proceed with before writing any code.
10. After completing a phase, run the smoke test checks in `TESTING.md` before committing.
11. After completing a phase, run the **Security Pre-Commit Checklist** below before staging anything.

---

## Security Pre-Commit Checklist

Run every item before staging files for commit at the end of any phase or significant change set.

### S1 — Gitignored secrets present on disk (never commit these)
- [ ] `lib/firebase_options.dart` exists locally but is NOT staged (`git ls-files lib/firebase_options.dart` returns nothing)
- [ ] `android/app/google-services.json` exists locally but is NOT staged
- [ ] `android/key.properties` is NOT staged (signing config)
- [ ] `*.jks` / `*.keystore` files are NOT staged
- [ ] No `.env` or `.env.*` files are staged
- [ ] `session_context.md` is NOT staged

### S2 — No hardcoded secrets in source files
- [ ] Run: `git diff --staged | grep -iE "AIza|apiKey|api_key|secretKey|secret_key|private_key|password|bearer |token"` — output must be empty (false positives for field names like `apiKeyProvider` are OK; actual string literals are not)
- [ ] Run: `git ls-files "*.dart" | xargs grep -l "AIza"` — must return no files (Firebase Web API key pattern)
- [ ] No hardcoded base URLs pointing to production servers in committed code (use `AppConstants` or environment variables)

### S3 — Firebase config files
- [ ] `firebase.json` contains only hosting config, COOP/COEP headers, and rewrites — no API keys (App IDs like `1:xxx:android:xxx` are public identifiers, not secrets; acceptable to commit)
- [ ] `.firebaserc` contains only project aliases — acceptable to commit
- [ ] `.firebase/` directory is gitignored (cache/build artifacts — `git ls-files .firebase/` must return nothing after this phase's work)

### S4 — Firestore security rules
- [ ] `firestore.rules` enforces `request.auth != null && request.auth.uid == userId` for user data paths
- [ ] `firestore.rules` has a catch-all `allow read, write: if false` at the bottom
- [ ] Rules have been deployed (manually in Firebase Console or via `firebase deploy --only firestore:rules`)

### S5 — Android signing
- [ ] `android/key.properties` is gitignored — verify `git ls-files android/key.properties` returns nothing
- [ ] No release keystore passwords appear in any `build.gradle` or `build.gradle.kts` file

### S6 — Repository hygiene
- [ ] `build/` directory is NOT staged (Flutter build output)
- [ ] `**/*.g.dart` generated files are NOT staged (Riverpod/Drift code-gen)
- [ ] No large binary files (`.apk`, `.aab`, `.ipa`) are staged
- [ ] `web/sqlite3.wasm` being tracked is acceptable (it is a pre-compiled public binary, not a secret)

### S7 — README / docs
- [ ] No API keys, tokens, or passwords appear in any `.md` file that will be committed
- [ ] Live URLs in READMEs (e.g. Firebase Hosting URL) are intentional and public-safe

**If any S1–S7 item fails: do not commit. Fix the issue first (add to .gitignore, remove from staging, rotate the key if it was already pushed).**

---

SPAWN A VERIFICATION SUBAGENT AFTER THE MAIN TASK FINISHES. SCOPE IT TO ONLY THE DART SOURCE FILES (lib/**/*.dart) THAT WERE ACTUALLY EDITED IN THE CURRENT SESSION — DO NOT PASS ANY .md FILES. THE SUBAGENT MUST READ EACH SCOPED FILE FRESH AND CHECK EACH MANDATORY RULE LINE BY LINE. IT MUST PRODUCE A CHECKLIST TABLE WITH ONE ROW PER RULE, A PASS OR FAIL STATUS, AND EXACT EVIDENCE (QUOTE + LINE NUMBER) FOR EACH ITEM. BLOCK TASK COMPLETION ON ANY FAIL RESULT. RESTRICT THE SUBAGENT TO READ-ONLY TOOLS SO IT CANNOT CHANGE ANYTHING WHILE AUDITING.