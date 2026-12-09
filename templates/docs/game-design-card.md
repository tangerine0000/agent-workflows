# Game Design & Decision Card: <Title>

- **Criticality:** Tier 2 — Decide Before Building (Upfront Confirmation Gate)
- **Domain:** <New Mechanic / Mode / Economy & Balance / Wire Protocol / UX Shift / Release>
- **Governing Decisions Checked:** `<D-*.md, constraints.md, open-decisions.md>`

## 1. Player Intent (MDA)
- **Target Experience (Aesthetics):** <How should this feel to play — tension, comeback thrill, clarity?>
- **Runtime Dynamics:** <How does this change pacing, player interaction, risk/reward, or match length?>
- **Scope / Inheritance:** <Modes or subsystems affected — note any base-rule delegation invariants>

## 2. Options & Trade-offs
| Option | Summary | Upside | Trade-off / Risk |
|---|---|---|---|
| **Option A (Recommended Default)** | <Concrete proposal> | <Why it fits best> | <Cost or compromise> |
| **Option B** | <Alternative> | <Upside> | <Cost or compromise> |
| **Option C (Optional)** | <Minimal/deferral variant> | <Upside> | <Cost or compromise> |

> **Reply `"go with default"`** to approve **Option A**, or pick B/C or specify adjustments.

## 3. Product Invariants & Edge Cases
- [ ] **Baseline Single-Player / Core Flow:** Baseline solo flow still starts cleanly without workarounds.
- [ ] **Pure Determinism:** Seeded RNG in pure core modules; no wall-clock/I/O side effects inside rule engines.
- [ ] **Economy & Config Parity:** Numeric scales align with shared game configuration.
- [ ] **Protocol / Schema Parity:** Server and client wire schemas stay synchronized.
- [ ] **UI & Mobile Budgets:** Follows shared design tokens, accessibility (`prefers-reduced-motion`), and payload/perf budgets in `constraints.md`.
- [ ] **Edge Cases Checked:** <Disconnect/reconnect, bankruptcy/endgame, mid-turn state, concurrency>.

## 4. Two-Pass Execution Plan
*(For new mechanics, modes, cards, or economy tuning — validate fun & math before polish)*
1. **Pass 1 — Greybox & Headless Simulation:** Implement core rules + minimal functional UI; run N-game seeded bot simulation (before/after match length, seat win-rate spread, stalemate %, trigger rate) and confirm dynamics.
2. **Pass 2 — Vertical Slice & Polish (Tier 1 Proof Gate):** Add 2D UI, VFX, audio, and localization; pass all automated + E2E checks; present observable Proof Artifacts (desktop+mobile screenshots, live preview, bundle KB delta, locale table).
