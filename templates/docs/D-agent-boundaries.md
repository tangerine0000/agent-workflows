---
type: decision
title: "Outcome-Driven Agent Governance & Authority Tiers"
status: accepted
date: YYYY-MM-DD
review_by: YYYY-MM-DD
applies_to: ["AGENTS.md", "CLAUDE.md", ".agents/**", "docs/**", ".github/**"]
---

# Outcome-Driven Agent Governance & Authority Tiers

## Rule (TL;DR)
- **Prompt-to-Done by Default:** Contributors prompt naturally; agents automatically gather context, classify criticality (**Tier 0–3**), enforce confirmation/proof gates, and keep docs synced.
- **Machines + adversarial agents verify code**; the **human owner reviews only observable outcomes** (design cards, screenshots, live previews, simulation metrics) — never raw code diffs.
- **Tier 0 (Full Auto):** Bug fixes with clear repro, unit/integration/E2E tests, internal refactors preserving behavior, lint/format, modularity splits, syncing `docs/wiki/`, logging `technical-debt.md` / `workflow-lessons.md`.
- **Tier 1 (Build & Confirm Outcome):** Approved specs, UI/layout/responsive tweaks, VFX/audio/motion feel, heuristic tuning, localization polish, non-breaking perf work — pass all automated + E2E checks first, then present the matching **Proof Artifact**.
- **Tier 2 (Confirm Before Building):** New gameplay mechanics/modes, economy/balance/ruleset shifts, breaking wire/protocol changes, new screens/palette shifts, adding dependencies, creating/superseding `D-*.md`, resolving `open-decisions.md`, relaxing budgets, promoting production releases. Use **Two-Pass** (**Greybox + Headless Simulation** before **UI/VFX Polish**) for new mechanics or balance changes.
- **Tier 3 (Hard Forbidden):** Direct push to protected default branches (`main`/`master`), force push, `#[ignore]`/`.skip`/`.only`, breaking `constraints.md` invariants, mutating `docs/raw/`, reading/committing secrets, any paid action.

## Context
The repository owner delegates implementation and code verification to agents and reviews only observable product outcomes. Governance must automate mechanical checks (`verify-arch`, `check-modularity`, `check-docs`, tests, E2E) while focusing human attention on product feel, fairness, economy, and visual clarity.

## Decision

### 1. Four-Tier Authority Model

When a task spans multiple tiers, **the highest matching tier governs**. On Tier 1 and Tier 2 tasks, state the tier and domain in a concise opener.

| Tier | Human Role | Task Scope | Automated Gate | Human Gate |
|---|---|---|---|---|
| **Tier 0 — Full Auto** | Out-of-the-loop (notified) | Bug fixes with clear repro, tests, behavior-preserving refactors, lint/format, modularity splits, doc sync, logging `technical-debt.md` or `workflow-lessons.md` | All local/CI checks + automated PR review pass | **None.** Short summary + `Evidence:` |
| **Tier 1 — Build & Confirm Outcome** | Human-on-the-loop (outcome sign-off) | Implementing an approved spec, UI/layout/responsive tweaks, VFX/animation/audio feel, heuristic tuning, copy/i18n polish, non-breaking perf optimizations | All Tier 0 checks + E2E + bundle/perf checks pass **first** | **Observable Proof Review** (Proof Matrix below) |
| **Tier 2 — Confirm Before Building** | Human-in-the-loop (upfront gate) | New mechanics/modes, rules/economy/balance numbers, breaking schema/protocol changes, new screens or design-system shifts, new packages, `D-*.md` records, `open-decisions.md` resolutions, budget relaxations, prod promotion | Research, repro, & feasibility only (no prod edits until confirmed) | **1-Page Decision / Design Card** (`docs/agent/templates/game-design-card.md`: intent, 2–3 options, trade-offs, default) |
| **Tier 3 — Hard Forbidden** | Override-only | Direct push to `main`/`master`, force push, `#[ignore]`/`.skip`/`.only`, violating `constraints.md`, mutating `docs/raw/`, reading/committing secrets, editing `.git/`, paid actions | Blocked by `guard-protected.sh`, `verify-arch`, `check-modularity`, `check-docs`, CI | Never allowed without explicit owner override |

### 2. Two-Pass Rule for New Mechanics & Balance
Tier 2 gameplay/balance work splits into two passes after upfront confirmation:
1. **Pass 1 — Greybox & Headless Simulation:** Implement core logic cleanly in pure core modules and run **seeded N-run headless simulations** (before vs. after match length, win-rate spread, stalemate %, trigger rates) so dynamics and fairness are validated first.
2. **Pass 2 — Vertical Slice & Polish (Tier 1):** Add 2D UI, Canvas/SVG VFX, audio, and localization, pass all E2E/perf checks, and present the Proof Artifact for final sign-off.

### 3. Human Review Proof Matrix (Tier 1)

| Change Domain | Required Proof Shown to Human |
|---|---|
| **UI / Layout / Design Tokens** | Before/after screenshots (desktop + mobile) from the running app, visual hierarchy check, zero console errors |
| **VFX / Animation / Audio** | Live local preview or keyframe capture + reduced-motion check + gzipped bundle KB delta |
| **Rules / Economy / Bots** | Scenario table or seeded N-game simulation report (before/after metrics) |
| **Multiplayer / Sync / Parity** | Multi-client deterministic/reconnect test log + wire schema parity check |
| **Copy & Localization** | Side-by-side locale string table + rendered screenshot |
| **Performance / Bundle / Server** | Before/after metric table vs. `constraints.md` budgets |
| **Architecture / Docs / Decisions** | TL;DR Decision Card + `check-docs` green output |

### 4. Escalation & Anti-Friction Protocol
- **Research-First (Zero Question Fatigue):** Read `docs/wiki/decisions/`, `constraints.md`, `open-decisions.md`, `workflow-lessons.md`, and affected code *before* asking the human anything. Never re-ask settled choices.
- **Batch Questions with a Default:** If blocked by Tier 1 ambiguity or a Tier 2 decision, batch at most 1–3 high-impact questions once with **2–3 options, trade-offs, and 1 recommended default** (so the human can reply `"go with default"`).
- **Non-Blocking Questions:** Append a numbered row to `docs/wiki/references/open-decisions.md` and continue unblocked work.

### 5. Workflow Evolution Loop (`workflow-lessons.md`)
- **Capture (Tier 0):** When real human-agent friction or a correction occurs (`Under-Asked`, `Over-Asked`, `Proof-Gap`, `Context-Gap`, `Process-Friction`), append one `WL-###` row to `docs/wiki/references/workflow-lessons.md`.
- **Graduate (Tier 2):** When 2+ open lessons share a pattern, when asked to `"review workflow lessons"`, or at `review_by`, propose concrete workflow/check upgrades for human confirmation. When a proof gap becomes an automated check, affected tasks can drop down a tier.

## Trade-off accepted
Agents receive broad autonomy on implementation and refactoring in exchange for strict mechanical verification (`verify-arch`, `check-modularity`, `check-docs`, tests, E2E) and outcome-focused human sign-off.

## Impossibilities & Consequences
- An agent cannot unilaterally alter core balance, wire contracts, or architectural constraints without upfront confirmation.
- An agent cannot declare UI, VFX, audio, balance, or localization work complete without an observable proof artifact.

## Revisit when
- Human reviewers want diff-by-diff review, or `workflow-lessons.md` accumulates 2+ ungraduated patterns indicating a tier boundary or automated gate should shift.
