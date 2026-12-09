---
id: D-agent-boundaries
type: decision
title: "Outcome-Driven Agent Governance & Authority Tiers"
purpose: Define what agents do autonomously, what requires human proof or upfront approval, and what is forbidden
status: accepted
standing: review
review_by: 2027-06-01
applies_to: ["AGENTS.md", ".agents/**", "docs/**", ".github/**"]
---

# Outcome-Driven Agent Governance & Authority Tiers

## Rule (TL;DR)
- **Machines + adversarial agents verify code**; the **human owner reviews only observable outcomes** (screenshots, live previews, simulation numbers, decision cards) — never raw code diffs.
- **Tier 0 (Full Auto):** Bug fixes with repro, tests, internal refactors, lint/modularity splits, syncing `docs/wiki/` to code.
- **Tier 1 (Build & Show Proof):** UI polish, VFX, approved feature specs, perf optimizations — pass all automated checks first, then present the matching **Proof Artifact**.
- **Tier 2 (Decide Before Building):** Game rules/economy/balance, breaking protocol changes, new screens/brand shifts, new dependencies, `D-*.md` records, `open-decisions.md` rows, relaxing budgets, deploys.
- **Tier 3 (Hard Forbidden):** Pushing to `main`/`master`, skipping/weakening tests, breaking `constraints.md` invariants, silently resolving `open-decisions.md`, mutating `docs/raw/`, reading/printing secrets, any paid action.

## Context
The repository owner does not review raw code PRs. Governance must separate automated code verification from human outcome review.

## Decision
- Follow the 4-tier authority model (Tier 0 Auto, Tier 1 Proof, Tier 2 Decision Card, Tier 3 Forbidden).
- Always attach observable proof (desktop + mobile screenshots, simulation metrics, or benchmark tables) for Tier 1 changes.
- Check `docs/wiki/decisions/` and `docs/wiki/references/open-decisions.md` before asking settled questions.

## Trade-off accepted
Agents have broad implementation autonomy, trading human diff review for strict mechanical checks (`verify-arch`, `check-modularity`, `check-docs`, E2E) and outcome-only human sign-off.

## Impossibilities & Consequences
- An agent cannot unilaterally alter game balance, wire contracts, or design direction.
- An agent cannot claim "done" on UI/VFX/balance work without an observable proof artifact.

## Revisit when
- A human reviewer joins who wants to review code diffs directly, or automated PR review misses a class of defects.
