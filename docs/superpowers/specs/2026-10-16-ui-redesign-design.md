# Cuan UI Redesign — Startup-Grade Visual Overhaul

**Status:** Menunggu persetujuan final Arif (4 pertanyaan reviewer sudah dijawab)
**Tanggal:** 2026-10-16
**Cakupan:** Flutter Android app (`cuan-mobile`) + Web frontend (`cuan/web`)

## Intent & Why

Arif menilai tampilan Cuan saat ini "ai banget" dan warna teks hijau tosca tidak
recommended secara UI/UX. Ia meminta redesign total selayaknya startup fintech
modern, memakai bahasa desain Magic UI, dengan metodologi Superpowers yang proper.

Redesign ini adalah **visual design system overhaul** — bukan penambahan fitur,
bukan perubahan API backend, bukan restrukturisasi navigasi. Tujuannya: aplikasi
terlihat seperti produk yang dirancang desainer profesional — sober, high-trust,
dan konsisten di kedua platform.

## Goals

1. Hierarki teks yang profesional: display / headline / body / caption dengan
   bobot dan warna yang jelas bedanya, di dark dan light mode.
2. Tidak ada lagi teks body berwarna aksen (tosca/teal) — teks memakai warna
   netral; warna aksen hanya untuk elemen interaktif (tombol, ikon aktif,
   indikator).
3. Design tokens konsisten di kedua platform: skala spacing, radius, dan
   tipografi yang selaras antara Flutter dan web.
4. Micro-interaction yang purposeful ala Magic UI (entrance halus, angka
   beranimasi, shimmer loading) — dipakai hemat, bukan dekorasi.
5. Empty state, loading state, dan error state yang terlihat dirancang, bukan
   default.

## Non-Goals

- Perubahan API backend atau skema database.
- Fitur baru (laporan PDF, pengingat jatuh tempo, scan struk, analitik tren,
  mode offline — itu proyek terpisah).
- Perubahan struktur navigasi / information architecture.
- Kerja spesifik iOS.

## Anti-Goals (kegagalan meski teknisnya jalan)

- Tampil "AI banget": gradien ungu/biru, glow dekoratif, partikel, efek rainbow.
- Animasi berlebihan yang mengganggu pemakaian harian.
- Teks aksen berwarna untuk konten baca (mengulang keluhan awal).
- Inkonsistensi: satu layar terlihat seperti aplikasi berbeda dari layar lain.

## Constraints

1. **Flutter build rapuh (network VM terbatas).** Hindari menambah package pub
   baru; komponen animasi dibuat manual (hand-built) mengikuti pola yang ada.
   Jika package baru tidak terhindarkan, harus diverifikasi bisa di-resolve
   offline dari cache yang ada.
2. **Identitas "Midnight Ledger" dipertahankan** (dark-first, serif balance hero
   di mobile) dan arah "Financial Dashboard" di web (serif headings, tabular
   numerals). Redesign mempertajam, bukan mengganti identitas.
3. **i18n id/en harus tetap jalan** — tidak ada string hardcoded baru tanpa
   terjemahan.
4. **Aksesibilitas minimal:** kontras teks memenuhi WCAG AA di kedua mode.
5. Perubahan teks warna (tosca → netral) yang sedang dikerjakan agent terpisah
   dianggap bagian dari redesign ini; hasil kerjanya diratifikasi di sini.

## Design Direction (diputuskan)

### Bahasa desain: "Magic UI, dipakai dengan disiplin"

Magic UI (magicui.design) adalah library komponen React dengan animasi yang
polished (BorderBeam, ShimmerButton, MagicCard, NumberTicker, BlurFade).
Karena tidak ada port Flutter-nya, pendekatannya adalah **mengadopsi bahasa
desainnya, bukan kodenya**:

- **Web:** install Magic UI sebagai dependency npm, tapi **di-custom** (keputusan
  Arif 2026-10-16): token warna/spacing/radius di-override mengikuti design
  tokens Cuan, hanya komponen fungsional yang dipakai (NumberTicker,
  BlurFade/Shimmer untuk loading, BorderBeam hanya untuk signature AI).
  Komponen yang noisy (particle, globe, rainbow, spotlight dekoratif) tetap
  dilarang sesuai disiplin anti-slop 2026-10-14.
- **Flutter:** bangun padanan manual yang ringan (animated number, staggered
  entrance, shimmer loading) tanpa package baru.

### Hierarki teks (startup fintech standard)

- Display (angka saldo hero): serif/solid, bobot tegas, warna primer netral.
- Headline (judul halaman/kartu): bobot medium-tegas, warna primer netral.
- Body: warna primer netral, bobot regular.
- Secondary/caption: warna muted netral, tidak pernah memakai warna aksen.
- Aksen (teal) hanya untuk: teks yang BISA diklik (link/aksi), angka yang
  perlu penekanan status (bukan seluruh kalimat), ikon interaktif.

### Tokens yang diselaraskan

| Token | Flutter (`ledger_theme.dart`) | Web (CSS vars) |
|---|---|---|
| Radius | 24 / 20 / 16 / 12 (sudah ada) | selaraskan ke skala yang sama |
| Spacing | kelipatan 4/8 | kelipatan 4/8 |
| Teks primer (dark) | `#F2F5F3` | samakan |
| Teks muted (dark) | `#A8B3AD` | samakan |
| Aksen | `#5EEAD4` (interaktif saja) | samakan |

## Cakupan Layar

**Flutter:** home, activity, assistant (chat), budgets, accounts, recurring,
savings, debts, split bill, settings, onboarding, login/register, app lock.
**Web:** dashboard, transactions, accounts, budgets, recurring, debts, savings,
chat, profile, login/register.

## Yang diserahkan ke builder

- Pilihan exact motion curve/durasi (asal halus dan cepat: ≤300ms untuk
  micro-interaction).
- Detail implementasi per komponen selama mengikuti tokens dan anti-goals.
- Urutan pengerjaan layar (disarankan: tokens dulu, lalu layar utama, lalu
  layar sekunder).

## Keputusan yang sudah disetujui Arif (2026-10-16)

1. **Magic UI di web: install + custom.** Token warna/spacing/radius di-override
   mengikuti design tokens Cuan; hanya komponen fungsional yang dipakai.
2. **Review per milestone.** Milestone 1: mobile home + web dashboard — Arif
   approve arah visual dulu, baru lanjut ke layar lain. Plan distruktur
   bergate.
3. **Token web: timpa yang ada.** Nilai baru menimpa token existing
   (`packages/ui/src/index.css`) agar tidak ada dua sistem warna paralel.
4. **Audit commit `77e1685`** (warna teks teal→netral) sebagai task 0 plan —
   selaraskan dengan aturan hierarki di doc ini sebelum layar lain dikerjakan.

## Keputusan saya (bisa dikoreksi Arif saat review)

1. Struktur navigasi TIDAK diubah — hanya visual. ("Rubah total" diartikan
   sebagai bahasa visual, bukan IA.)
2. Chart colors dan warna income/expense (hijau/merah) TIDAK diubah — itu
   konvensi finansial.
3. Komponen Magic UI yang "cantik tapi noisy" (particle, globe, rainbow)
   TIDAK dipakai — hanya yang fungsional.
4. Design doc disimpan di repo `cuan` (web+backend) karena redesign mencakup
   kedua platform; plan implementasi boleh dipecah per repo.
