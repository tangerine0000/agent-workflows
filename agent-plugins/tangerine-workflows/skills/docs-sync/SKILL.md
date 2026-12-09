---
name: docs-sync
description: Keep docs/wiki/ synchronized with code changes, respect agent boundaries, and validate with check-docs.
---

# Docs Sync Workflow

Run this 4-step loop whenever a change affects contracts, rules, features, UI tokens, or technical debt:

1. **Discover governing docs:**
   ```bash
   npx check-docs --for-diff   # or npx --prefix web check-docs --for-diff
   ```
   Read any governing `D-*` decision and affected `docs/wiki/` page before editing.

2. **Update living truth in `docs/wiki/`:**
   - Update matching `docs/wiki/modules/` or `docs/wiki/features/` pages in the same PR.
   - If you hit a Tier 2 product/balance/brand ambiguity, **never** guess: add a numbered row to `docs/wiki/references/open-decisions.md` (or ask the owner if blocking).
   - If you defer technical debt, add a row to `docs/wiki/references/technical-debt.md`.
   - **Never** hand-edit files with `generated_by:` frontmatter, **never** mutate `docs/raw/`, and **never** link from `docs/wiki/` bodies into `docs/raw/`.

3. **Regenerate index if pages were added/renamed:**
   ```bash
   npx check-docs --sync-index
   ```

4. **Validate:**
   ```bash
   npx check-docs --summary
   ```
