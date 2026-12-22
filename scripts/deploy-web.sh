#!/usr/bin/env bash
#
# Deploy frontend Cuan (web) ke Cloudflare Workers dengan pengaman wajib.
#
# Latar: dua kali (2026-10-14 dan 2026-10-16) frontend ke-deploy TANPA
# VITE_API_URL, sehingga app memanggil origin-nya sendiri dan semua data
# list kosong. Penyebabnya: base-url.ts diam-diam fallback ke
# window.location.origin kalau env var kosong. Script ini bikin kegagalan
# itu mustahil terlewat: build dibatalkan sebelum jalan kalau URL kosong,
# dan bundle diverifikasi mengandung URL backend sebelum deploy.
#
# Pemakaian:
#   VITE_API_URL=https://cuan-core.akudong85.workers.dev \
#   CLOUDFLARE_API_TOKEN=<token sekali pakai dari Arif> \
#   ./scripts/deploy-web.sh
#
# Token TIDAK disimpan di mana pun — hanya dipakai lewat env var ini.
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/web"

fail() { echo "ERROR: $*" >&2; exit 1; }

[ -n "${VITE_API_URL:-}" ] || fail "VITE_API_URL kosong. Set dulu, mis.: VITE_API_URL=https://cuan-core.akudong85.workers.dev"
[ -n "${CLOUDFLARE_API_TOKEN:-}" ] || fail "CLOUDFLARE_API_TOKEN kosong. Minta token Cloudflare baru ke Arif (sekali pakai, tidak disimpan)."

echo "==> 1/4 Verifikasi token Cloudflare…"
CLOUDFLARE_API_TOKEN="$CLOUDFLARE_API_TOKEN" ./node_modules/.bin/wrangler whoami \
  || fail "Token tidak valid / tidak punya akses. Minta token baru dengan template 'Edit Cloudflare Workers' + D1 Edit."

echo "==> 2/4 Build dengan VITE_API_URL=$VITE_API_URL"
VITE_API_URL="$VITE_API_URL" bun run build

echo "==> 3/4 Verifikasi bundle mengandung URL backend…"
HOST="$(printf '%s' "$VITE_API_URL" | sed -e 's#^https\?://##' -e 's#/.*$##')"
BUNDLE_HIT="$(grep -rl -- "$HOST" dist/assets 2>/dev/null | head -1 || true)"
[ -n "$BUNDLE_HIT" ] || fail "Bundle dist TIDAK mengandung '$HOST' — build kemungkinan tanpa VITE_API_URL. Deploy dibatalkan."
echo "    OK: backend URL terdeteksi di dist ($(basename "$BUNDLE_HIT"))"

echo "==> 4/4 Deploy ke Cloudflare Workers (cuan-web)…"
# Nama worker + direktori assets sudah di web/wrangler.toml (name = "cuan-web",
# [assets] directory = "dist"). Flag --project-name tidak dikenal wrangler 4
# dan membuat deploy gagal dengan menampilkan help (ditemukan 2026-10-25),
# jadi deploy tanpa argumen tambahan dari direktori web.
CLOUDFLARE_API_TOKEN="$CLOUDFLARE_API_TOKEN" ./node_modules/.bin/wrangler deploy

echo "==> Verifikasi live…"
sleep 3
CODE="$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 https://cuan-web.akudong85.workers.dev)"
echo "    cuan-web.akudong85.workers.dev -> HTTP $CODE"
[ "$CODE" = "200" ] || fail "Live check gagal (HTTP $CODE)."

echo "Selesai. Token tidak disimpan."
