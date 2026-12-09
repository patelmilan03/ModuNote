---
project: ModuNote
updated: 2026-11-30
source: BACKLOG.md (deep, full ranked list — this board holds the active/near-term view)
---

# ModuNote — Board

> **⚠️ Superseded 2026-12-09:** the live tracker is now the GitHub Project **[ModuNote Tracker](https://github.com/users/patelmilan03/projects/3)** (issues #1–#136 plus PRs; fields Status, Priority, Owner, Area, Issue Type). This file is kept as the historical ledger and as the source of the `MN-##` ids, which also appear in the issue titles. **Do not add new work here; open a GitHub issue and add it to the Project.**

> Card order within a column = priority (top = do first). `BACKLOG.md` remains the
> exhaustive ranked list + parked tail; low-priority long tails below are single
> pointer cards, not one-per-row, to keep this board scannable.

## 🧊 Backlog

- [ ] MN-27 · Delete 22 dead symbols (verify 0 callers each)  @agent #techdebt
- [ ] MN-28 · Wire up unused validation constants + `AppConstants` usages  @agent #techdebt
- [ ] MN-29 · Extract 6-way duplicate bottom-sheet grabber → `MNSheetGrabber`  @agent #cleanup
- [ ] MN-30 · Merge `_AddTagChip` + `_AddTriggerTagChip` → `MNAddChip`  @agent #cleanup
- [ ] MN-31 · Fix 3 stale comments (tags_dao, i_category_repo, i_note_repo)  @agent #cleanup
- [ ] MN-32 · Zero-risk dependency bumps (equatable/path_provider/uuid/…)  @agent #techdebt
- [ ] MN-33 · Wire `dart run custom_lint` into pre-commit + fix `TECH_STACK.md:171`  @both #devops
- [ ] MN-34 · Startup UX — native splash + first-run onboarding carousel  @agent #feature
- [ ] MN-35 · Stage 3 remainder — Langfuse tracing → RAGAS baseline → guardrails  @both #feature
- [ ] MN-36 · Deploy hardening — tighten `ALLOWED_ORIGINS` + scheduled `pg_dump`  @both #feature
- [ ] MN-37 · Supabase consolidation S1–S4 — one Postgres, RLS, removes Firebase  @both #feature
- [ ] MN-40 · Repair GitHub issue mojibake (`fix_issue_encoding.py --apply`)  @milan #ops
- [ ] MN-42 · File bug 17 (MN-11) as a GitHub issue  @milan #ops
- [ ] MN-43 · Resume `.tex` — fill GitHub URL + decide the "Live" link  @milan #ops
- [ ] MN-44 · Demo video  @milan #ops
- [ ] MN-70 · Periodic prune of harness worktrees + spent `claude/*` branches  @milan #ops
- [ ] MN-60→MN-68 · Parked ideas (web audio, realtime sync, iOS, major dep upgrades…) — see `BACKLOG.md` → Parked  @both #feature

## 📋 To Do (next up)

- [ ] MN-72 · Render env: set `GROQ_MODEL=openai/gpt-oss-120b` (70B moved to Enterprise tier → QnA 502) + regenerate expired local Groq key in `.env`; then re-test `/api/v1/qna/demo`  @milan #ops
- [ ] MN-73 · Supabase free-tier auto-pause (7 idle days) — add a daily GitHub Actions ping that runs a real `SELECT 1` through the API (keep-warm only hits `/health`, which never touches the DB)  @agent #devops
- [ ] MN-04a · Verify Google Sign-In in installed release APK — closes MN-04 acceptance  @milan #devops
- [ ] MN-03 · Docs truth audit (status docs) + apply approved fixes  @agent #docs
- [ ] MN-69 · Cloud restore fails after `applicationId` change (notes not restored)  @both #bug
- [ ] MN-02 · Activate Sentry in prod — set `SENTRY_DSN` in Render + verify  @both #ops
- [ ] MN-07 · Untrack `.firebase/hosting.*.cache` (`git rm --cached`)  @milan #cleanup
- [ ] MN-08 · Untrack `web/drift_worker.js.map` + `.deps` (`git rm --cached`; ignore rules already added)  @both #cleanup

## 🔵 In Progress

- [ ] MN-76 · Folders on Home (categories become folders) — PR open, waiting for Milan's on-device check  @both #feature

## ⛔ Blocked

_(nothing blocked)_

## ❓ Needs Decision

- [ ] MN-54 · Bug-fix state-mgmt convention: apply across ALL viewmodels + document in `CLAUDE.md`, or only flagged sites? (MN-12/13/16 were fixed site-by-site on 2026-11-27; the convention-wide question is still open)  @milan #techdebt
- [ ] MN-71 · `SUPABASE_MIGRATION_PLAN.md` is tracked AND gitignored — untrack (private) or drop the ignore line (public)?  @both #docs
- [ ] MN-50 · `AppColors.darkPinTint` unused → pinned notes may be identical in dark mode. Wire up or delete?  @milan #cleanup
- [ ] MN-51 · `SyncStatus.conflict` never written/compared. Keep for planned conflict resolution or delete?  @milan #techdebt
- [ ] MN-52 · `ITagRepository.findById` — 0 `lib/` callers but exercised by a test. Keep or delete method + test?  @milan #techdebt
- [ ] MN-53 · `Milan_Patel_LinkedIn_Profile_Update.md` tracked on public repo. Showcase or remove?  @milan #docs

## ✅ Done

- [x] MN-77 · Temporary launcher icon (Tangerine Pop coral tile + ink M) for Android + web — 2026-12-09  @agent #feature
- [x] MN-11 · Deleting a note now removes its voice recordings (rows + files); orphans from before the fix are not swept — PR #57 — 2026-11-27  @agent #bug
- [x] MN-10, MN-12–MN-18, MN-20–MN-24, MN-26 · Bug sweep: 14 bugs fixed, one PR each (#39–#52); MN-12 was not reproducible so #40 only adds regression tests — 2026-11-27  @agent #bug
- [x] MN-19, MN-25 · Closed as not planned (issues #12 obsolete, #17 practically unreachable) — 2026-11-27  @agent #bug
- [x] MN-74 · UI revamp (Tangerine Pop, Nav A dock, tints, dark mode, motion) — merged via PR #24 after on-device review — 2026-11-24  @both #feature
- [x] Supabase `modunote` restored from PAUSED (docs=8, chunks=8, pgvector ok); Groq default model switched to `openai/gpt-oss-120b` in `config.py`/`.env*`/`render.yaml` — 2026-09-11  @agent #ops
- [x] CI hardening · release-notes 5000-char cap + shell-injection fix in `ci.yml` (3 steps) — 2026-07-31  @agent #devops
- [x] MN-04 · CI/CD pipeline green end-to-end — signed APK built + distributed via Firebase App Distribution — 2026-07-25  @both #devops
- [x] MN-05 · `modunote/.gitignore` rewritten clean UTF-8 (was binary, 16 NUL bytes) — 2026-07-26  @agent #cleanup
- [x] MN-06 · Delete dead `string_extensions.dart` re-export shim (0 importers) — 2026-07-26  @agent #cleanup
- [x] MN-09 · Delete 4 stale `.gitkeep` + stray `{android` brace dir — 2026-07-26  @agent #cleanup
- [x] MN-01 · `python-jose` 3.3.0 → 3.4.0 (CVE-2024-33663/-33664) — 2026-07-24  @agent #security
- [x] Phase12-S2 · RAG QnA end-to-end (pgvector + Jina + Groq, citations) — 2026-06-27  @agent #feature
- [x] Phase12-S1 · Groq AI writing assistant (improve/paraphrase/summarise, tag-aware) — 2026-06-22  @agent #feature

%% kanban:settings
```
{"kanban-plugin":"board","new-card-insertion-method":"prepend","show-checkboxes":false}
```
%%
