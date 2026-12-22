# QA Findings Fix — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix 9 QA findings (1 High, 5 Medium, 3 Low) across Flutter app, web frontend, and backend.

**Architecture:** Targeted fixes per finding, no refactoring. Each fix is isolated and independently testable. Flutter fixes follow existing BLoC patterns; web fixes follow existing component patterns.

**Tech Stack:** Flutter/Dart (mobile), React + TanStack Router (web), Elysia.js (backend)

**Spec:** QA Report 2026-10-16 (`~/workspace/your_files/laporan-qa-cuan/laporan-qa-cuan.pdf`)

## Global Constraints

- Do NOT build APK (user rule — only on explicit instruction)
- Web builds must include `VITE_API_URL=https://cuan-core.akudong85.workers.dev` (via .env temp override, revert after)
- `flutter analyze` must be clean after each Flutter task
- Existing tests must pass (`flutter test`, backend `bun test`)
- Commit per task with conventional message

## Review Focus

- Cookie migration: ensure existing sessions aren't broken for logged-in users
- Controller lifecycle: ensure no memory leaks from moved controllers
- Delete account: verify cascade behavior for transactions linked to deleted account

---

## Task 1: [HIGH] Flutter — Encrypt session cookie storage

**Finding QA-002:** Session cookie stored plaintext via `PersistCookieJar` + `FileStorage`.

**Files:**
- `~/workspace/cuan-mobile/pubspec.yaml` — add `flutter_secure_storage: ^9.2.2`
- `~/workspace/cuan-mobile/lib/core/api/cuan_api.dart` — migrate cookie storage

**Approach:** Replace `FileStorage` with a custom `Storage` implementation backed by `flutter_secure_storage`. The `cookie_jar` package accepts any `Storage` interface.

**Steps:**
- [ ] Add `flutter_secure_storage` to pubspec.yaml, run `flutter pub get`
- [ ] Write failing test: cookie persists across `CuanApi` re-init (or verify manually)
- [ ] Implement `SecureCookieStorage implements Storage` using FlutterSecureStorage
- [ ] Replace `FileStorage('${dir.path}/cookies')` with `SecureCookieStorage()`
- [ ] Handle migration: if old cookie file exists, import then delete it
- [ ] Run `flutter analyze` — must be clean
- [ ] Run `flutter test` — must pass
- [ ] Commit: `fix(flutter): encrypt session cookie with flutter_secure_storage`

---

## Task 2: [MEDIUM] Flutter — Fix TextEditingController in build()

**Finding QA-003:** Controllers created in `build()` lose user input on rebuild.

**Files:**
- `lib/features/recurring/presentation/recurring_page.dart` (lines 220-221)
- `lib/features/savings/presentation/savings_page.dart` (lines 210-211, 295)
- `lib/features/debts/presentation/debts_page.dart` (lines 197-199, 312)

**Approach:** Convert affected widgets to StatefulWidget, create controllers in `initState`, dispose in `dispose`.

**Steps:**
- [ ] Fix `recurring_page.dart` — convert to StatefulWidget
- [ ] Fix `savings_page.dart` — convert to StatefulWidget (2 locations)
- [ ] Fix `debts_page.dart` — convert to StatefulWidget (2 locations)
- [ ] Run `flutter analyze` — must be clean
- [ ] Manual verify: type text → trigger rebuild → text persists
- [ ] Commit: `fix(flutter): preserve form input on rebuild (recurring, savings, debts)`

---

## Task 3: [MEDIUM] Flutter — Add client-side login validation

**Finding QA-004:** No validation before network call.

**Files:**
- `lib/features/auth/presentation/login_page.dart` (`_submit` method)

**Steps:**
- [ ] Add email format check (regex) — show error if invalid
- [ ] Add non-empty check for all fields
- [ ] Add min password length (8) for register mode
- [ ] Show validation errors inline (existing error UI pattern)
- [ ] Run `flutter analyze` — must be clean
- [ ] Commit: `feat(flutter): client-side validation on login/register form`

---

## Task 4: [MEDIUM] Flutter — Log swallowed errors

**Finding QA-005:** Empty `catch (_) {}` hides failures.

**Files:**
- `lib/core/api/cuan_api.dart` (lines 64, 77)

**Steps:**
- [ ] Add `debugPrint` in catch blocks (debug mode only)
- [ ] Consider: report to crash service if configured (check for existing)
- [ ] Run `flutter analyze` — must be clean
- [ ] Commit: `fix(flutter): log errors in signOut/unregisterFcmToken`

---

## Task 5: [LOW] Flutter — Fix login page overflow risk

**Finding QA-006:** `Column` + `Spacer` without scroll view.

**Files:**
- `lib/features/auth/presentation/login_page.dart` (lines 56-62)

**Steps:**
- [ ] Wrap content in `SingleChildScrollView`
- [ ] Run `flutter analyze` — must be clean
- [ ] Commit: `fix(flutter): prevent login overflow on small screens`

---

## Task 6: [LOW] Flutter — Cache login status

**Finding QA-007:** `isLoggedIn` hits network every app start.

**Files:**
- `lib/core/api/cuan_api.dart` (lines 36-41)

**Steps:**
- [ ] Cache login status in SharedPreferences after successful auth
- [ ] Clear cache on signOut
- [ ] Lazy re-validate on first authenticated API call failure (401)
- [ ] Run `flutter analyze` + `flutter test` — must pass
- [ ] Commit: `perf(flutter): cache login status locally`

---

## Task 7: [MEDIUM] Web — Guide user when no accounts exist

**Finding QA-008:** Generic "Something went wrong" when saving transaction with zero accounts.

**Files:**
- `~/workspace/cuan/web/src/modules/tx/components/create-transaction-form.tsx`

**Approach:** If `accounts` is empty, show inline guidance instead of empty dropdown.

**Steps:**
- [ ] Detect empty accounts list in form
- [ ] Show message: "Buat akun terlebih dahulu" + button linking to `/accounts`
- [ ] Disable submit while no accounts exist
- [ ] Add/update i18n strings (id + en)
- [ ] Build web (with VITE_API_URL) — must succeed
- [ ] Commit: `fix(web): guide user to create account before transaction`

---

## Task 8: [INFO] Web — Verify delete account discoverability

**Finding QA-009:** QA tester reported no delete option, but code HAS delete (`account-card.tsx` has `showDeleteModal` + `useDeleteAccountMutation`).

**Investigation needed:**
- [ ] Check if delete button renders correctly (may be hidden by CSS or conditional)
- [ ] Check `t('accounts.deleteAccount')` i18n key exists in id.json + en.json
- [ ] If button exists but hard to find → improve visibility (not a bug, UX note)
- [ ] If button broken → fix it
- [ ] Verify the leftover "QA test account" can now be deleted
- [ ] Commit if fix needed, otherwise close as false positive with note

---

## Task 9: [LOW] Backend — Sanitize HTML in text fields

**Finding QA-001:** API stores `<script>` tags verbatim (defense-in-depth).

**Files:**
- `~/workspace/cuan/core/src/modules/transaction/` (service or DTO validation)

**Approach:** Strip HTML tags from free-text fields (description, etc.) at the service layer.

**Steps:**
- [ ] Identify all free-text input fields (description, names, notes)
- [ ] Add sanitization helper (strip `<[^>]*>`)
- [ ] Apply in transaction service (create + update)
- [ ] Add unit test: `<script>alert(1)</script>` → `alert(1)`
- [ ] Run `bun test` — must pass
- [ ] Commit: `fix(api): strip HTML tags from free-text fields`

---

## Execution Order

1. Task 8 (investigation — may change QA-009 status)
2. Task 1 (High priority)
3. Tasks 2, 3, 4 (Flutter Medium)
4. Task 7 (Web Medium)
5. Tasks 5, 6 (Flutter Low)
6. Task 9 (Backend Low)

## Verification

- [ ] `flutter analyze` clean
- [ ] `flutter test` 5/5 pass
- [ ] Web `bun run build` succeeds
- [ ] Backend `bun test` passes
- [ ] No APK built (per user rule)
