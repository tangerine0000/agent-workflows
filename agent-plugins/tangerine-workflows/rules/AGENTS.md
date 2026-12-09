# Shared Engineering & Agent Governance Rules (`agent-workflows`)

These cross-repo standards apply alongside the repository's own `AGENTS.md` and `docs/wiki/`.

## 1. Outcome-Driven Governance (Tiers 0–3)
Follow `docs/wiki/decisions/D-agent-boundaries.md` if present:
- **Tier 0 (Full Auto):** Bug fixes with repro, tests, internal refactors preserving public APIs, lint/format, modularity splits, syncing `docs/wiki/` to code, logging `technical-debt.md`.
- **Tier 1 (Build & Show Proof):** UI polish, VFX, approved features, perf improvements — pass all automated checks first, then present an observable proof artifact (screenshots, simulation metrics, or benchmark table).
- **Tier 2 (Decide Before Building):** Balance/economy/rules, breaking wire contracts, new screens/palettes/dependencies, new `D-*.md` records, resolving `open-decisions.md`, relaxing budgets, deploys. Present 2–3 options + trade-offs + 1 recommendation before editing.
- **Tier 3 (Hard Forbidden):** Pushing directly to `main`/`master`, skipping/weakening tests (`#[ignore]`, `.skip`, `.only`), mutating `docs/raw/`, reading/printing secrets, editing `.git/` or `.env*`.

## 2. Clean Code & Modularity
- **Deep modules over shallow wrappers:** Avoid pass-through wrappers that only forward arguments.
- **Strict DAG dependencies:** Never introduce circular imports or violate layer boundaries defined in `.arch-rules.json` / `AGENTS.md`.
- **Modularity ratchet:** Keep new files under line limits (`.ts`/`.tsx`/`.css` <= 500, `.rs` <= 600, Rust tests <= 800) and never grow files pinned in `scripts/modularity-baseline.json`. Extract sibling modules instead, and run `check-modularity --tighten` when shrinking them.
- **Test integrity:** Never delete, skip, or weaken assertions to make a check pass.

## 3. Docs Wiki Discipline
- `docs/wiki/` is the single System of Record (`docs/wiki/INDEX.md`).
- Never hand-edit files with `generated_by:` frontmatter, never mutate `docs/raw/`, and never link from `docs/wiki/` bodies into `docs/raw/` (cite raw sources in YAML `sources:` frontmatter).
- Never silently resolve `docs/wiki/references/open-decisions.md`; record deferred workarounds in `docs/wiki/references/technical-debt.md`.
- Validate doc updates with `check-docs --for-diff`, `check-docs --sync-index` (if pages added/renamed), and `check-docs`.
