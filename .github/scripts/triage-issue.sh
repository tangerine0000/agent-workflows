#!/usr/bin/env bash
set -uo pipefail

: "${ISSUE_NUMBER:?ISSUE_NUMBER is required}"
: "${ISSUE_TITLE:?ISSUE_TITLE is required}"
: "${ISSUE_BODY:=}"

AGY_BIN="${AGY_BIN:-/root/.local/bin/agy}"
if [ ! -x "$AGY_BIN" ] && command -v agy >/dev/null 2>&1; then
  AGY_BIN="$(command -v agy)"
fi

EXTRA_GUIDANCE=""
ACTION_HEADING="Propose a Fix Plan (if actionable):"
if [ -f "docs/wiki/decisions/D-agent-boundaries.md" ]; then
  ACTION_HEADING="Propose Action Plan & Required Gate:"
  EXTRA_GUIDANCE="
   - Read \`docs/wiki/decisions/D-agent-boundaries.md\`, \`docs/wiki/architecture/constraints.md\`, and \`docs/wiki/references/open-decisions.md\` (plus related \`docs/wiki/decisions/D-*.md\`) before triaging.
   - Assign the **Criticality Tier (Tier 0 / Tier 1 / Tier 2 / Tier 3)** per \`D-agent-boundaries.md\` (highest matching tier wins) and list applicable governing decisions/invariants.
   - Specify the required gate: **Tier 2** requires an upfront Design / Decision Card (e.g., \`docs/agent/templates/game-design-card.md\`) and Two-Pass execution when mechanics/economy change; **Tier 1** requires observable Proof Artifacts; **Tier 0** can proceed autonomously."
fi

PROMPT="You are a senior software engineer triaging a newly opened GitHub issue.
Do NOT modify any files. Only read/search the repository and output your analysis in clean GitHub-flavored Markdown.

Issue Title: $ISSUE_TITLE
Issue Body:
$ISSUE_BODY

Follow these steps:
1. Read & Locate: Search the repository for files, symbols, and tests related to this issue.${EXTRA_GUIDANCE}
2. Validate:
   - Classify the issue (Bug / Feature / Balance / UI-VFX / Question / Duplicate / Invalid).
   - Check if the issue has enough information to act on. If critical details are missing, list at most 1-3 concrete questions with recommended defaults.
   - If it's a bug, confirm whether the reported behavior matches the current code.
3. ${ACTION_HEADING}
   - Root Cause / Context: Briefly explain where the issue lives (cite exact file paths and symbol names).
   - Proposed Changes: Step-by-step plan of which files to update and what logic to change.
   - Verification: How to test and verify the fix.

Keep the response concise, objective, and directly useful to a developer or agent picking up this issue."

OUTPUT_FILE=$(mktemp)
ERR_FILE=$(mktemp)
trap 'rm -f "$OUTPUT_FILE" "$ERR_FILE"' EXIT

"$AGY_BIN" -p "$PROMPT" \
  --mode plan \
  --dangerously-skip-permissions \
  --print-timeout 300s \
  >"$OUTPUT_FILE" 2>"$ERR_FILE"
EXIT_CODE=$?

RESPONSE=$(cat "$OUTPUT_FILE")
ERR_MSG=$(cat "$ERR_FILE")

if [ "$EXIT_CODE" -ne 0 ] || [ -z "${RESPONSE// /}" ]; then
  echo "agy failed with exit code $EXIT_CODE"
  echo "stderr: $ERR_MSG"

  if echo "$ERR_MSG $RESPONSE" | grep -qiE "quota|rate.?limit|429|resource.?exhausted"; then
    gh issue comment "$ISSUE_NUMBER" --body "⚠️ Unable to analyze this issue right now because the Antigravity Plan quota/rate limit was reached. Please retry later.

---
*Reviewed by Gemini*"
  elif echo "$ERR_MSG $RESPONSE" | grep -qiE "auth|unauthorized|login|token"; then
    gh issue comment "$ISSUE_NUMBER" --body "⚠️ Unable to analyze this issue because the runner's \`agy\` session is not authenticated. Please re-authenticate on the runner.

---
*Reviewed by Gemini*"
  else
    gh issue comment "$ISSUE_NUMBER" --body "⚠️ Automated analysis failed (exit code: $EXIT_CODE). Check the GitHub Actions run logs for details.

---
*Reviewed by Gemini*"
  fi
  exit "$EXIT_CODE"
fi

gh issue comment "$ISSUE_NUMBER" --body "$RESPONSE

---
*Reviewed by Gemini*"
