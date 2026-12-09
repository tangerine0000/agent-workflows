---
name: arch-refactor
description: "4-step Clean Code & Clean Architecture refactoring playbook: Explore & Plan, Lock Behavior, Atomic Refactor, and Adversarial Review."
---

# Architectural Refactoring Playbook

Follow these 4 steps strictly in order for any refactoring request.

## 1. Explore & Plan (Read-Only)
- Inspect recent hotspots: `git log -n 20 --stat`.
- Identify shallow pass-through modules, oversized functions, or layer leaks against the repo's `AGENTS.md`, `.arch-rules.json`, and `.agents/rules/clean-architecture.md` (if present).
- Present an **ASCII dependency diagram** of the current vs. target structure and an **atomic slice plan**.
- **Stop and wait for user approval** before editing any file.

## 2. Lock Behavior (Test-First)
- Write or verify characterization tests covering happy paths and key error paths using the repo's scoped test/build commands in `AGENTS.md`.
- Commit the characterization tests before making structural edits.

## 3. Atomic Refactor
- Refactor **one target per session** in small reviewable slices (~200-line diff max per slice).
- Never delete, skip (`#[ignore]`, `.skip`, `.only`), or weaken existing assertions.
- Run the architecture & modularity gate after each slice (`npx verify-arch <<< '{"executionNum":0}'` or `npx --prefix web verify-arch <<< '{"executionNum":0}'`).

## 4. Adversarial Review
- Invoke the `arch-auditor` subagent on `git diff` in a fresh context before concluding.
- Address any `FAIL` findings (layer violations, weakened tests, unnecessary abstractions, oversized functions) before reporting done.
