#!/usr/bin/env bash
set -uo pipefail

: "${ISSUE_NUMBER:?ISSUE_NUMBER is required}"
: "${ISSUE_TITLE:?ISSUE_TITLE is required}"
: "${ISSUE_BODY:=}"

AGY_BIN="${AGY_BIN:-/root/.local/bin/agy}"
if [ ! -x "$AGY_BIN" ] && command -v agy >/dev/null 2>&1; then
  AGY_BIN="$(command -v agy)"
fi

PROMPT="You are a senior software engineer triaging a newly opened GitHub issue.
Do NOT modify any files. Only read/search the repository and output your analysis in clean GitHub-flavored Markdown.

Issue Title: $ISSUE_TITLE
Issue Body:
$ISSUE_BODY

Follow these steps:
1. Read & Locate: Search the repository for files, symbols, and tests related to this issue.
2. Validate:
   - Classify the issue (Bug / Feature / Question / Duplicate / Invalid).
   - Check if the issue has enough information to act on. If critical details are missing, list exactly what is needed from the author.
   - If it's a bug, confirm whether the reported behavior matches the current code.
3. Propose a Fix Plan (if actionable):
   - Root Cause / Context: Briefly explain where the issue lives (cite exact file paths and symbol names).
   - Proposed Changes: Step-by-step plan of which files to update and what logic to change.
   - Verification: How to test and verify the fix.

Keep the response concise, objective, and directly useful to a developer picking up this issue."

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
