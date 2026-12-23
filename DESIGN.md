# Cuan Mobile — Design Direction
> Per anti-ai-slop-ui skill process. This document is written BEFORE any UI code.

## 1. Classification
Mobile app screens — personal finance companion (native mobile, portrait, thumb-first).

## 2. Product Context
- **Product**: Cuan mobile — personal finance tracker for Indonesian users.
- **Target user**: Indonesian individuals managing daily money (same as web).
- **Primary actions**: (1) glance at balance, (2) chat with AI to log spending — the signature "super power", (3) check budgets.
- **Trust requirement**: HIGH — this is their money.
- **Emotional tone**: calm, intimate, premium. Like a private banker, not a game.
- **Constraint from user**: UI/UX must be DIFFERENT from the website.

## 3. Ink and warm paper

The approved treatment uses cobalt for actions, green for incoming money and brick for spending. Signed figures and direction icons keep the meaning visible without color. Both modes retain the same mobile hierarchy and flows.

### Approaches
Forest green would keep the previous identity but compete with income. Copper would overlap budget warnings. Ink and cobalt separate actions from financial status and keep warm neutral surfaces for reading.

| Role | Light | Dark |
|---|---|---|
| Page | #FAF7F0 | #101A2B |
| Surface | #FFFEFB | #19263B |
| Fields | #F0EDE6 | #23334C |
| Text | #15263F | #F6F4EE |
| Supporting text | #49586C | #B5C3D9 |
| Action | #1744B6 | #A2C1FF |
| Income | #09613E | #78DCAE |
| Expense | #9F3422 | #FFAC96 |

Use a quiet ink gradient only behind balance summaries and profile identity with independent paper text. Keep actions solid and charts flat. Contrast targets are 4.5:1 for text and 3:1 for chart marks.

- **Typography**:
  - Display: serif (Georgia/system serif) — ONLY for the balance hero. This is
    the distinctive editorial signature, shared with web but used differently.
  - UI: system sans. Numerals: tabular, tightly set.
  - Inter and Playfair Display retain the existing typographic hierarchy.
- **Radius**: 20px cards, 28px bottom sheets, pill inputs. Not "rounded on everything" —
  list rows are flush, sheets are the roundest element.
- **Icon style**: Lucide-style outline icons (via `lucide_icons` package), 1.75 stroke.

## 4. Layout Strategy (mobile-native, not a shrunk dashboard)
- **Bottom navigation** (5 tabs): Home, Activity, **Assistant (center, raised)**,
  Budgets, Accounts. The Assistant is the centerpiece — the "super power".
- **Home = "one big object"**: balance hero (serif, animated count) → AI prompt
  bar ("Ceritakan pengeluaranmu…", tappable → Assistant) → month in/out strip →
  recent activity list. NO KPI card grid (that's the web's pattern).
- **Sheets, not dialogs**: all creation flows (add transaction, add budget) use
  native bottom sheets.
- **Assistant tab**: full chat UI — suggestion chips, streaming replies, transaction
  result cards inline.

## 5. Motion Rules (functional only)
- Balance count-up on load (communicates "computed live").
- Chat message streaming (communicates "AI is working").
- Bottom-sheet slide (native platform convention).
- No scroll reveals, no gradient text animation, no decorative blobs.
- Respect `prefers-reduced-motion` via Flutter's accessibility (disable animations
  when needed).

## 6. Anti-Slop Check (pre-build)
- [x] Not a default shadcn/Material demo? Yes — custom dark theme, custom nav.
- [x] Purple/indigo accent? No — cobalt distinguishes actions.
- [x] Gradient hero text? No — solid serif.
- [x] Hero + 3 cards + CTA? No — chat-centric home.
- [x] Emoji as icons? No — Lucide outlines.
- [x] Glassmorphism everywhere? No — solid surfaces.
- [x] Bento grid? No.
- [x] Identical cards, equal weight? Home has clear hierarchy (hero → AI → list).

## 7. API Contract (backend: https://cuan-core.akudong85.workers.dev)
- Auth: `POST /auth/api/sign-in/email` { email, password } → cookie session.
  Flutter: `dio` + `cookie_jar` persistent cookies.
- `GET /api/accounts` → accounts list + balances.
- `GET /api/transactions?limit=` → recent transactions.
- `GET /api/dashboard/stats` (or summary) → month income/expense.
- `GET /api/budgets?month=YYYY-MM` → budgets + progress.
- `GET /api/categories` → categories.
- `POST /api/chat/` { message, locale: "id", history: [], timezone } → AI reply.
- `POST /api/transactions` → create transaction.
