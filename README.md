# agent-workflows

Shared Antigravity agent plugin (`tangerine-workflows`), validation CLIs, governance templates, and GitHub Actions reusable AI workflows across `tangerine0000` repositories.

## What's Included

1. **Antigravity Plugin (`agent-plugins/tangerine-workflows/`)**
   - `hooks.json`: `PreToolUse` protected-path & test-integrity guard (`guard-protected.sh`), `PostToolUse` `rustfmt` (`post-edit-lint.sh`), `Stop` architecture & modularity gate (`verify-arch.sh`).
   - `rules/AGENTS.md`: Tier 0–3 outcome-driven governance, Clean Code & modularity ratchet, Docs-Wiki discipline.
   - `skills/`: `arch-refactor`, `docs-sync`.
2. **Validation CLIs (`bin/`)**
   - `check-docs`: validates `docs/wiki/` frontmatter, links, `applies_to` globs, and `INDEX.md`.
   - `check-modularity`: enforces file line caps, ratchet baseline, `AGENTS.md` size caps, and `@path` pointers.
   - `verify-arch`: verifies declarative `.arch-rules.json` (Rust & Web DAGs), modularity, and Cargo lib tests.
3. **Reusable Templates (`templates/`)**
   - `templates/docs/` (`D-agent-boundaries.md`, `change.md`, `decision.md`, `feature.md`, `module.md`)
   - `templates/agents/arch-auditor.md`
   - `templates/ignore/{.antigravityignore,.geminiignore}`
   - `templates/starter/{plugins.json,arch-rules.json}`
4. **GitHub Actions Reusable Workflows (`.github/workflows/`)**
   - `pr-review.yml`: Automated AI PR review (`agy` primary + `mimo` fallback, fail-closed verdict, auto-approve/merge).
   - `issue-plan.yml`: Automated issue triage & fix plan comment.

## Adoption in Any Repo

```bash
npm install -D github:tangerine0000/agent-workflows#v0.1.0
```

Add `.agents/plugins.json`:

```json
{
  "entries": [
    { "path": "web/node_modules/tabletop-ui/agent-plugins" },
    { "path": "web/node_modules/agent-workflows/agent-plugins" }
  ]
}
```

Run checks locally or in CI:

```bash
npx --prefix web check-docs --summary
npx --prefix web check-modularity
npx --prefix web verify-arch <<< '{"executionNum":0}'
```
