---
type: reference
title: "Workflow Lessons & Evolution Log"
purpose: Actionable human-agent interaction lessons used to evolve criticality tiers, domain checks, and guardrails over time
status: active
applies_to: ["AGENTS.md", ".agents/**", "docs/wiki/decisions/D-agent-boundaries.md", "docs/wiki/references/workflow-lessons.md"]
---

# Workflow Lessons & Evolution Log

This log makes the default human-agent workflow self-improving without bloating `AGENTS.md` or `.agents/rules/`.

## How Evolution Works

1. **Capture (Tier 0 — Automatic):**
   - Append one `WL-###` row to **Open Lessons** whenever real human-agent workflow friction or a human correction occurs during a task — or when a human explicitly asks to `"log a workflow lesson"`.
   - Do **not** log routine code bugs, test failures, or feature TODOs here (use regression tests or [`technical-debt.md`](technical-debt.md)).
2. **Categories:**
   - `Under-Asked` — Agent made a risky/subjective design, balance, or UX call without confirming upfront.
   - `Over-Asked` — Agent interrupted the human on something inferable from the codebase, `docs/wiki/`, or an obvious safe default.
   - `Proof-Gap` — Tier 1 proof missed a repeatable defect (e.g., mobile overlap, rendering defect, timing, bundle jump).
   - `Context-Gap` — Agent missed a governing decision, invariant, or file map pointer.
   - `Process-Friction` — Workflow step slowed down collaboration without catching real risk.
3. **Graduate (Tier 2 — Human Confirmed):**
   - Trigger review when **2+ open lessons** point to the same pattern, when a human says `"review workflow lessons"`, or during `D-agent-boundaries.md` review.
   - Propose concrete upgrades (tier adjustment, new default rule, domain check, or automated CI/E2E check that lets work drop down a tier).
   - Once the owner decides, update `Status` to `Graduated (<PR/doc/check>)` or `Declined (<reason>)` and move the row to **Graduated / Closed**.

## Open Lessons

| ID | Date | Category | Trigger / What Happened | Proposed Workflow Upgrade | Status |
|---|---|---|---|---|---|

*(No open lessons yet — append `WL-001` when real workflow friction or corrections occur.)*

## Graduated / Closed

| ID | Category | Lesson Summary | Resolution |
|---|---|---|---|
