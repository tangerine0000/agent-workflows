#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "1. Checking bash syntax..."
bash -n scripts/*.sh .github/scripts/*.sh

echo "2. Checking Python syntax..."
python3 -m py_compile scripts/check_docs.py scripts/check_modularity.py

echo "3. Testing guard-protected.sh..."
RES_OK="$(bash scripts/guard-protected.sh <<< '{"toolCall":{"args":{"TargetFile":"src/app.ts","CodeContent":"export const ok = 1;"}}}')"
echo "$RES_OK" | grep -q '"decision": "allow"'

RES_ENV="$(bash scripts/guard-protected.sh <<< '{"toolCall":{"args":{"TargetFile":".env.local","CodeContent":"SECRET=1"}}}')"
echo "$RES_ENV" | grep -q '"decision": "deny"'

RES_SKIP="$(bash scripts/guard-protected.sh <<< '{"toolCall":{"args":{"TargetFile":"tests/a.test.ts","CodeContent":"it.skip(\"x\", () => {})"}}}')"
echo "$RES_SKIP" | grep -q '"decision": "deny"'

RES_RAW="$(bash scripts/guard-protected.sh <<< '{"toolCall":{"args":{"TargetFile":"docs/raw/notes.md","CodeContent":"overwrite"}}}')"
echo "$RES_RAW" | grep -q '"decision": "deny"'

echo "4. Testing post-edit-lint.sh..."
RES_LINT="$(bash scripts/post-edit-lint.sh <<< '{"toolCall":{"args":{"TargetFile":"README.md"}}}')"
[[ "$RES_LINT" == "{}" ]]

echo "5. Testing verify-arch.sh escape valve & normal execution..."
RES_EXEC3="$(bash scripts/verify-arch.sh <<< '{"executionNum":3}')"
echo "$RES_EXEC3" | grep -q '"decision":"allow"'

RES_ARCH="$(bash scripts/verify-arch.sh --root "$ROOT" <<< '{"executionNum":0}')"
echo "$RES_ARCH" | grep -q '"decision":"allow"'

echo "6. Verifying npm pack tarball contents..."
TGZ="$(npm pack --silent | tail -n 1)"
TAR_FILES="$(tar -tzf "$TGZ")"
rm -f "$TGZ"
for req in \
  package/bin/check-docs.mjs \
  package/bin/check-modularity.mjs \
  package/bin/verify-arch.mjs \
  package/scripts/check_docs.py \
  package/scripts/check_modularity.py \
  package/scripts/verify-arch.sh \
  package/scripts/guard-protected.sh \
  package/scripts/post-edit-lint.sh \
  package/agent-plugins/tangerine-workflows/plugin.json \
  package/agent-plugins/tangerine-workflows/hooks.json \
  package/agent-plugins/tangerine-workflows/rules/AGENTS.md \
  package/agent-plugins/tangerine-workflows/skills/arch-refactor/SKILL.md \
  package/agent-plugins/tangerine-workflows/skills/docs-sync/SKILL.md \
  package/templates/docs/D-agent-boundaries.md \
  package/templates/docs/game-design-card.md \
  package/templates/docs/workflow-lessons.md; do
  echo "$TAR_FILES" | grep -qx "$req" || { echo "Missing from tarball: $req"; exit 1; }
done

echo "ALL SELF-TESTS PASSED"
