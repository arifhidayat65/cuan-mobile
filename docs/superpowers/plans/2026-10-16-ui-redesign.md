# UI Redesign Implementation Plan — Startup-Grade Visual Overhaul

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign visual total aplikasi Cuan (Flutter Android + web) selayaknya startup fintech modern: hierarki teks profesional tanpa teks tosca, design tokens selaras, Magic UI dipakai dengan disiplin.

**Architecture:** Token-first overhaul. Task 0–2 memfinalkan fondasi (audit commit 77e1685, token teks Flutter, Magic UI + token web). Task 3–4 adalah Milestone 1 (home mobile + dashboard web) dengan gate review visual Arif. Task 5–10 menyebar ke layar lain per grup. Task 11+ adalah bug-fix Android dari laporan QA audit (diisi setelah audit selesai).

**Tech Stack:** Flutter 3.38 (hand-built animations, tanpa package baru), React 19 + Tailwind v4 + Magic UI (via shadcn CLI, di-custom), bun.

**Spec:** `docs/superpowers/specs/2026-10-16-ui-redesign-design.md`

## Global Constraints

- Backend tidak disentuh: tidak ada perubahan API, tidak ada migrasi DB.
- Struktur navigasi / IA tidak diubah — hanya bahasa visual.
- Chart colors dan hijau/merah income-expense tidak diubah (konvensi finansial).
- Komponen Magic UI yang noisy (particle, globe, rainbow, spotlight dekoratif) dilarang; hanya yang fungsional (number-ticker, blur-fade/shimmer loading, border-beam khusus ikon AI).
- i18n id/en wajib tetap jalan — tidak ada string hardcoded baru.
- Kontras teks memenuhi WCAG AA di dark dan light mode.
- Flutter: JANGAN tambah package pub baru (build VM rapuh); animasi hand-built.
- Setiap task Flutter diakhiri `flutter analyze` bersih; setiap task web diakhiri `bun run build` + `moon check --all` bersih dan `bun run lint` (oxlint) bersih.
- Commit per task dengan conventional commits; scope mengikuti repo: `feat(web):` / `fix(web):` / `style(ui):` untuk repo cuan, `feat(flutter):` / `fix(flutter):` untuk repo cuan-mobile.
- Format kode: Biome (2 spasi, 100 kolom, single quote, trailing comma) untuk repo cuan.

## Review Focus

- Teks aksen (teal) yang masih dipakai untuk konten baca (bukan link/aksi) — harusnya netral.
- Kontras teks sekunder/muted di light mode — paling rawan gagal WCAG AA.
- Magic UI yang dipasang tapi tidak di-custom (token default Magic UI bocor ke tampilan).
- Inkonsistensi radius/spacing antar layar dalam satu platform.
- String Indonesia/Inggris yang tercecer (hardcoded, tidak lewat i18n).

---

### Task 0: Audit commit 77e1685 terhadap aturan hierarki doc

**Files:**
- Read: `~/workspace/cuan-mobile/lib/features/accounts/presentation/accounts_page.dart`, `~/workspace/cuan-mobile/lib/features/splitbill/presentation/split_bill_page.dart`, `~/workspace/cuan-mobile/lib/features/home/presentation/home_page.dart`
- Modify: file yang sama jika ada penyimpangan (tulis ulang seperlunya)
- Test: tidak ada test baru; verifikasi via analyze

**Interfaces:**
- Consumes: aturan hierarki teks di spec (display/headline/body/caption; aksen hanya untuk link/aksi interaktif dan angka penekanan status)
- Produces: 3 file dinyatakan selaras dengan spec (acuan untuk task berikutnya)

- [ ] **Step 1: Baca diff commit 77e1685 dan bandingkan dengan aturan hierarki di spec**
- [ ] **Step 2: Perbaiki penyimpangan jika ada** (contoh: teks yang seharusnya netral tapi masih aksen, atau sebaliknya link yang kehilangan affordance)
- [ ] **Step 3: Verifikasi** — Run: `cd ~/workspace/cuan-mobile && flutter analyze` — Expected: No issues found
- [ ] **Step 4: Commit** — `git add` file yang diubah; `git commit -m "fix(flutter): selaraskan warna teks dengan hierarki design doc"` (skip jika tidak ada perubahan)

---

### Task 1: Finalisasi token hierarki teks Flutter

**Files:**
- Modify: `~/workspace/cuan-mobile/lib/core/theme/ledger_theme.dart`
- Test: `~/workspace/cuan-mobile/test/theme_hierarchy_test.dart` (baru)

**Interfaces:**
- Consumes: nilai warna existing di `ledger_theme.dart` (text `#F2F5F3`/`#141817`, muted `#A8B3AD`/`#5C6663`, accent `#5EEAD4`)
- Produces: `LedgerTheme.displayLarge`, `.headlineMedium`, `.bodyLarge`, `.bodyMedium`, `.caption` — TextStyle getters siap pakai yang dipakai Task 3+

- [ ] **Step 1: Tulis test yang gagal** — `test/theme_hierarchy_test.dart`: assert setiap getter mengembalikan warna yang benar untuk dark & light (display/headline/body → text primer; caption → muted; tidak ada yang memakai accent), dan `tabularFigures` aktif untuk displayLarge
- [ ] **Step 2: Run test** — Run: `flutter test test/theme_hierarchy_test.dart` — Expected: FAIL (getter belum ada)
- [ ] **Step 3: Implementasikan 5 TextStyle getters** di `ledger_theme.dart` memakai token warna existing
- [ ] **Step 4: Run test** — Expected: PASS semua
- [ ] **Step 5: Analyze + commit** — `flutter analyze` bersih; commit `feat(flutter): tambah token hierarki teks display/headline/body/caption`

---

### Task 2: Install Magic UI (custom) + timpa token web

**Files:**
- Modify: `~/workspace/cuan/web/package.json` (dependency baru), `~/workspace/cuan/packages/ui/src/index.css` (timpa token), `~/workspace/cuan/web/src/components/magicui/` (baru, hasil shadcn CLI)
- Test: build web

**Interfaces:**
- Consumes: token Flutter dari Task 1 (hex values)
- Produces: komponen `NumberTicker`, `BlurFade`, (opsional `ShimmerButton`, `BorderBeam`) ter-install dan ter-custom; CSS vars web selaras dengan Flutter

- [ ] **Step 1: Install komponen Magic UI via shadcn CLI** — Run: `cd ~/workspace/cuan/web && npx shadcn@latest add "https://magicui.design/r/number-ticker.json" "https://magicui.design/r/blur-fade.json"` — Expected: file ter-generate di `src/components/magicui/`, tidak ada error peer-dependency (React 19 + Tailwind v4)
- [ ] **Step 2: Jika Step 1 gagal karena network/kompatibilitas**, fallback: hand-build `NumberTicker` + `BlurFade` minimal di `packages/ui/src/` mengikuti API yang sama — catat keputusan di commit message
- [ ] **Step 3: Timpa token di `packages/ui/src/index.css`** — petakan nilai Flutter ke sistem 4-tier web: `--background` → `#0B0F0E`, `--workspace` → `#141A17`, `--card` → `#1C2420`, `--card-foreground`/text primer → `#F2F5F3`, muted → `#A8B3AD`, accent → `#5EEAD4` (dark mode; light mode disesuaikan dengan aturan kontras WCAG AA). Radius diselaraskan ke 24/20/16/12. Jangan menambah token paralel — timpa yang ada (keputusan Arif).
- [ ] **Step 4: Verifikasi** — Run: `cd ~/workspace/cuan/web && bun run build` — Expected: build sukses; tidak ada error typecheck
- [ ] **Step 5: Commit** — `feat(web): install Magic UI (custom) dan selaraskan design tokens`

---

### Task 3: MILESTONE 1a — Redesign home (Flutter)

**Files:**
- Modify: `~/workspace/cuan-mobile/lib/features/home/presentation/home_page.dart` (+ widget kecil terkait di folder yang sama bila perlu)
- Test: `flutter analyze`; checklist visual manual

**Interfaces:**
- Consumes: `LedgerTheme.displayLarge/headlineMedium/bodyLarge/bodyMedium/caption` dari Task 1
- Produces: home sebagai referensi visual untuk Task 5–7

- [ ] **Step 1: Terapkan hierarki teks** — angka saldo hero → displayLarge; judul section → headlineMedium; label/nilai → body; caption/muted untuk sekunder. Tidak ada teks baca berwarna accent.
- [ ] **Step 2: Terapkan tokens** — radius/spacing konsisten 24/20/16/12; kartu memakai surface theme
- [ ] **Step 3: Tambah motion purposeful** — staggered entrance halus (≤300ms) untuk kartu KPI; angka saldo beranimasi (hand-built, tanpa package baru)
- [ ] **Step 4: Verifikasi** — `flutter analyze` bersih; `flutter test` pass
- [ ] **Step 5: Commit** — `feat(flutter): redesign home ala startup (hierarki teks + motion)`

---

### Task 4: MILESTONE 1b — Redesign dashboard (web)

**Files:**
- Modify: `~/workspace/cuan/web/src/routes/index.tsx` (+ komponen dashboard terkait)
- Test: `bun run build` + typecheck

**Interfaces:**
- Consumes: token CSS dari Task 2; komponen Magic UI dari Task 2
- Produces: dashboard sebagai referensi visual untuk Task 8–10

- [ ] **Step 1: Terapkan hierarki teks** — samakan dengan aturan Task 3 (display untuk angka hero, headline/body/caption berjenjang, tanpa teks baca aksen)
- [ ] **Step 2: Terapkan tokens + Magic UI** — NumberTicker untuk angka KPI; BlurFade entrance halus; radius/spacing konsisten
- [ ] **Step 3: Verifikasi** — `bun run build` sukses; tidak ada string hardcoded baru (cek i18n)
- [ ] **Step 4: Commit** — `feat(web): redesign dashboard ala startup (hierarki teks + Magic UI)`

---

### GATE 1 — Review visual Arif (manual, bukan task agent)

Setelah Task 3–4 selesai: kirim screenshot/deskripsi home (mobile) + dashboard (web) ke Arif. Lanjut ke Task 5–10 hanya setelah Arif approve arah visual. Jika ada revisi, kerjakan sebagai task revisi sebelum lanjut.

---

### Task 5: Flutter — activity + assistant (chat)

**Files:**
- Modify: `~/workspace/cuan-mobile/lib/features/activity/presentation/activity_page.dart`, `~/workspace/cuan-mobile/lib/features/assistant/presentation/assistant_page.dart`
- Test: `flutter analyze` + `flutter test`

**Interfaces:**
- Consumes: token hierarki Task 1; pola visual Task 3 (Milestone 1, sudah di-approve)
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** ke kedua layar mengikuti pola Milestone 1
- [ ] **Step 2: Chat** — BorderBeam hanya di ikon AI (signature feature, sesuai spec); bubble chat memakai surface theme; input area konsisten dengan home
- [ ] **Step 3: Empty/loading state** — activity kosong dan chat loading dirancang (bukan default)
- [ ] **Step 4: Verifikasi** — analyze bersih, test pass
- [ ] **Step 5: Commit** — `feat(flutter): redesign activity + assistant`

---

### Task 6: Flutter — layar finansial (budgets, recurring, savings, debts, splitbill)

**Files:**
- Modify: `~/workspace/cuan-mobile/lib/features/{budgets,recurring,savings,debts,splitbill}/presentation/`
- Test: `flutter analyze` + `flutter test`

**Interfaces:**
- Consumes: pola Milestone 1
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** ke semua layar grup ini (kartu progres, angka, label konsisten)
- [ ] **Step 2: Progress bar budget** — tetap memakai warna semantik yang ada; pastikan label memakai body/caption netral
- [ ] **Step 3: Empty/loading/error state** untuk tiap layar
- [ ] **Step 4: Verifikasi** — analyze bersih, test pass
- [ ] **Step 5: Commit** — `feat(flutter): redesign layar finansial`

---

### Task 7: Flutter — layar sistem (accounts, settings, onboarding, auth, lock)

**Files:**
- Modify: `~/workspace/cuan-mobile/lib/features/{accounts,settings,onboarding,auth}/presentation/`
- Test: `flutter analyze` + `flutter test`

**Interfaces:**
- Consumes: pola Milestone 1
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** (termasuk login/register form, app lock screen, onboarding)
- [ ] **Step 2: Verifikasi** — analyze bersih, test pass (termasuk `test/biometric_lock_test.dart`)
- [ ] **Step 3: Commit** — `feat(flutter): redesign layar sistem`

---

### Task 8: Web — transactions + accounts

**Files:**
- Modify: `~/workspace/cuan/web/src/routes/transactions.tsx`, `~/workspace/cuan/web/src/routes/accounts*.tsx`
- Test: `bun run build` + typecheck

**Interfaces:**
- Consumes: token CSS + Magic UI Task 2; pola Milestone 1 (Task 4, sudah di-approve)
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** mengikuti pola dashboard
- [ ] **Step 2: Tabel transaksi** — angka tabular, baris konsisten, empty state dirancang
- [ ] **Step 3: Verifikasi** — build sukses, i18n utuh
- [ ] **Step 4: Commit** — `feat(web): redesign transactions + accounts`

---

### Task 9: Web — budgets, recurring, debts, savings-goals, split-bill

**Files:**
- Modify: `~/workspace/cuan/web/src/routes/{budgets,recurring,debts,savings-goals,split-bill}.tsx`
- Test: `bun run build` + typecheck

**Interfaces:**
- Consumes: pola Milestone 1
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** ke semua layar grup ini
- [ ] **Step 2: Verifikasi** — build sukses, i18n utuh
- [ ] **Step 3: Commit** — `feat(web): redesign layar finansial`

---

### Task 10: Web — chat, profile, auth

**Files:**
- Modify: `~/workspace/cuan/web/src/routes/{chat,profile,login,register}.tsx`
- Test: `bun run build` + typecheck

**Interfaces:**
- Consumes: pola Milestone 1
- Produces: —

- [ ] **Step 1: Terapkan hierarki teks + tokens** (termasuk form login/register)
- [ ] **Step 2: Chat** — BorderBeam hanya di ikon AI signature; konsistensi dengan mobile
- [ ] **Step 3: Verifikasi** — build sukses, i18n utuh
- [ ] **Step 4: Commit** — `feat(web): redesign chat + profile + auth`

---

### Task 11+: Bug-fix Android dari QA audit

Laporan QA audit: `~/workspace/cuan-mobile/docs/android-bug-audit.md` (selesai 2026-10-16). Kabar baik: semua 27 endpoint API cocok dengan backend, AndroidManifest sudah benar. Temuan yang menjadi task:

**Task 11 [HIGH]: Tampilkan error state di semua halaman** — 7 halaman (home, activity, budgets, accounts, recurring, savings, debts) cubit-nya sudah emit `*.error` tapi presentation tidak menanganinya; user melihat data kosong tanpa pesan/retry. Pola per task: tulis test yang mereproduksi (cubit emit error → pastikan UI menampilkan pesan + tombol retry) → implementasikan → verifikasi → commit `fix(flutter): tampilkan error state di <halaman>`.

**Task 12 [HIGH]: Perbaiki "Backup data"** — `settings_page.dart:410`: JSON dibuang setelah download, hanya snackbar "Backup siap" (fitur placebo). Implementasikan penyimpanan/sharing file yang benar (share sheet Android).

**Task 13 [MEDIUM]: Input transaksi manual** — `api.createTransaction` adalah dead code; satu-satunya cara tambah transaksi di HP adalah via AI chat. Tambahkan form tambah transaksi manual.

**Task 14 [MEDIUM]: Halaman Accounts bisa tambah/hapus akun** — backend endpoint ada tapi tidak dipanggil dari HP.

**Task 15 [MEDIUM]: Toggle notifikasi push & tombol mic** — toggle push saat ini placebo (tidak di-persist); tombol mic diam tanpa feedback jika speech recognition tidak tersedia. Beri feedback yang benar.

**Task 16 [LOW]: Split bill & health score** — hasil kalkulator split bill tidak tersimpan (putuskan: simpan atau tandai jelas sebagai kalkulator); health score card yang hilang diam-diam saat error diberi penjelasan.

---

### Final: Whole-branch review

Setelah semua task selesai: satu reviewer independen memeriksa seluruh branch (kedua repo) terhadap spec dan Review Focus di atas, lalu laporan akhir ke Arif.

---

## Self-Review

1. **Spec coverage:** hierarki teks (Task 0,1,3–10) ✓; tokens selaras (Task 1,2) ✓; Magic UI custom disiplin (Task 2,4,10) ✓; empty/loading/error state (Task 3,5,6,8) ✓; anti-goals tercermin di constraints ✓.
2. **Step scan:** setiap step menghasilkan satu hal yang jelas; verifikasi selalu berupa command + expected output.
3. **Type consistency:** `LedgerTheme.displayLarge` didefinisikan di Task 1, dipakai di Task 3,5,6,7 dengan nama yang sama ✓.
4. **Review Focus:** tiap baris tercakup — teks aksen (Task 0,3), kontras light mode (constraint WCAG AA + Task 2,3), Magic UI tak ter-custom (Task 2 Step 2/3), inkonsistensi radius (Task 3 Step 2), i18n tercecer (Task 4,8,9,10 Step verifikasi) ✓.
5. **Proportion:** plan lebih ringkas dari spec; code block hanya untuk test dan command ✓.
