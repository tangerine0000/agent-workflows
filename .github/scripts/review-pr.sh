#!/usr/bin/env bash
set -uo pipefail

: "${REPO:?REPO is required}"
: "${PR_NUMBER:?PR_NUMBER is required}"
: "${HEAD_SHA:?HEAD_SHA is required}"
: "${BASE_REF:?BASE_REF is required}"

PROJECT_NAME="${PROJECT_NAME:-$REPO}"
PROJECT_SUMMARY="${PROJECT_SUMMARY:-this repository}"
UI_PATH_REGEX="${UI_PATH_REGEX:-^web/|\\.css$|\\.html$|\\.svg$|\\.tsx?$}"
REVIEW_CONTEXT_FILE="${REVIEW_CONTEXT_FILE:-.github/review-context.md}"

AGY_MODEL="${AGY_MODEL:-gemini-4-neon-medium}"
AGY_MODEL_LABEL="${AGY_MODEL_LABEL:-}"
MIMO_MODEL="${MIMO_MODEL:-}"
MIMO_MODEL_LABEL="${MIMO_MODEL_LABEL:-}"
REVIEW_TIMEOUT="${REVIEW_TIMEOUT:-600}"

set_output() {
  local key="$1"
  local value="$2"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    echo "${key}=${value}" >> "$GITHUB_OUTPUT"
  fi
}

resolve_agy_bin() {
  if [ -n "${AGY_BIN:-}" ] && [ -x "$AGY_BIN" ]; then
    echo "$AGY_BIN"
  elif [ -x "/root/.local/bin/agy" ]; then
    echo "/root/.local/bin/agy"
  elif command -v agy >/dev/null 2>&1; then
    command -v agy
  else
    echo ""
  fi
}

resolve_mimo_bin() {
  if [ -n "${MIMO_BIN:-}" ] && [ -x "$MIMO_BIN" ]; then
    echo "$MIMO_BIN"
  elif command -v mimo >/dev/null 2>&1; then
    command -v mimo
  elif [ -x "/root/.local/bin/mimo" ]; then
    echo "/root/.local/bin/mimo"
  elif [ -x "${HOME}/.local/bin/mimo" ]; then
    echo "${HOME}/.local/bin/mimo"
  else
    echo ""
  fi
}

resolve_agy_model_label() {
  local agy_bin="$1"
  local model_id="$2"

  if [ -n "$AGY_MODEL_LABEL" ]; then
    echo "$AGY_MODEL_LABEL"
    return
  fi

  local label=""
  if [ -n "$agy_bin" ]; then
    label=$("$agy_bin" models 2>/dev/null | awk -F'\t' -v id="$model_id" '$1 == id { print $2; exit }')
  fi

  if [ -n "$label" ]; then
    echo "$label"
    return
  fi

  case "$model_id" in
    gemini-4-neon-low) echo "Gemini 4 Neon (Low)" ;;
    gemini-4-neon-medium) echo "Gemini 4 Neon (Medium)" ;;
    gemini-4-neon-high) echo "Gemini 4 Neon (High)" ;;
    gemini-4-neon-xhigh) echo "Gemini 4 Neon (XHigh)" ;;
    gemini-4-hydrogen-low) echo "Gemini 4 Hydrogen (Low)" ;;
    gemini-4-hydrogen-medium) echo "Gemini 4 Hydrogen (Medium)" ;;
    gemini-4-hydrogen-high) echo "Gemini 4 Hydrogen (High)" ;;
    gemini-4-hydrogen-xhigh) echo "Gemini 4 Hydrogen (XHigh)" ;;
    *) echo "$model_id" ;;
  esac
}

resolve_mimo_model_label() {
  if [ -n "$MIMO_MODEL_LABEL" ]; then
    echo "$MIMO_MODEL_LABEL"
  elif [ -n "$MIMO_MODEL" ]; then
    echo "$MIMO_MODEL"
  else
    echo "MiMo Code"
  fi
}

is_quota_or_auth_error() {
  local text="$1"
  echo "$text" | grep -qiE "quota|rate.?limit|429|resource.?exhausted|auth|unauthorized|login|token"
}

has_verdict_line() {
  local text="$1"
  echo "$text" | grep -qiE '^[[:space:]*`_#-]*VERDICT[[:space:]]*:[[:space:]]*(PASS|CHANGES_REQUESTED)'
}

# Ensure base ref exists locally for git diff
git fetch origin "$BASE_REF" --depth=50 >/dev/null 2>&1 || git fetch origin "$BASE_REF" >/dev/null 2>&1 || true

PR_JSON=$(gh pr view "$PR_NUMBER" --repo "$REPO" --json title,body,author,headRefName,baseRefName)
PR_TITLE=$(jq -r '.title // ""' <<< "$PR_JSON")
PR_BODY=$(jq -r '.body // ""' <<< "$PR_JSON")
PR_AUTHOR=$(jq -r '.author.login // "unknown"' <<< "$PR_JSON")
PR_HEAD_REF=$(jq -r '.headRefName // ""' <<< "$PR_JSON")

CHANGED_FILES=$(git diff --name-only "origin/${BASE_REF}...HEAD" 2>/dev/null || git diff --name-only HEAD~1..HEAD 2>/dev/null || true)
DIFF_STAT=$(git diff --stat "origin/${BASE_REF}...HEAD" 2>/dev/null || git diff --stat HEAD~1..HEAD 2>/dev/null || true)

UI_CHANGED="no"
if echo "$CHANGED_FILES" | grep -qE "$UI_PATH_REGEX"; then
  UI_CHANGED="yes"
fi

UI_SECTION=""
if [ "$UI_CHANGED" = "yes" ]; then
  UI_SECTION="
5. **Responsive UI & Visual Quality (UI files changed in this PR)**:
   - Inspect CSS media queries, viewport units (\`100vw\` overflow traps, horizontal scrollbars), flex/grid wrapping, and modal/panel sizing on mobile (< 640px), tablet, and desktop.
   - Check touch target sizes, overlapping fixed/floating HUD elements, and Vietnamese diacritics/typography rendering.
   - Verify design-system rules and invariants in \`AGENTS.md\` (e.g., 2D cards, token usage via \`tabletop-ui\`)."
else
  UI_SECTION="
5. **Repo Invariants (\`AGENTS.md\`)**:
   - Verify no regression to core invariants, layer boundaries, or shared client/server contracts documented in \`AGENTS.md\`."
fi

REPO_CONTEXT_SECTION=""
if [ -n "$REVIEW_CONTEXT_FILE" ] && [ -f "$REVIEW_CONTEXT_FILE" ]; then
  REPO_CONTEXT_CONTENT=$(cat "$REVIEW_CONTEXT_FILE")
  REPO_CONTEXT_SECTION="

## Repository-Specific Review Notes (\`${REVIEW_CONTEXT_FILE}\`)
${REPO_CONTEXT_CONTENT}"
fi

GOVERNANCE_SECTION=""
DEBT_NUM=6
if [ -f "docs/wiki/decisions/D-agent-boundaries.md" ]; then
  GOVERNANCE_SECTION="
6. **Governance Tier & Proof Check (\`docs/wiki/decisions/D-agent-boundaries.md\`)**:
   - Identify the PR's **Criticality Tier (Tier 0–3)** from the changed files.
   - Note whether expected Tier 1 Proof Artifacts (screenshots, preview/KB delta, simulation/scenario table, localization check) or Tier 2 upfront approval context appear in the PR description/commits (keep missing proof **non-blocking** unless a real High/Critical bug or **Tier 3** invariant violation in \`constraints.md\` / \`docs/raw/\` / skipped tests is found)."
  DEBT_NUM=7
fi

DEBT_SECTION=""
if [ -f "docs/wiki/references/technical-debt.md" ]; then
  DEBT_SECTION="
${DEBT_NUM}. **Technical Debt (\`docs/wiki/references/technical-debt.md\`)**:
   - Check if this PR introduces or defers technical debt (e.g., \`TODO\`/\`FIXME\`, temporary workarounds, skipped edge cases, perf shortcuts, magic constants, or missing test coverage) that is NOT yet recorded in \`docs/wiki/references/technical-debt.md\`.
   - If new debt is found, list it under \`### Technical Debt\` and include a ready-to-paste Markdown table row for \`docs/wiki/references/technical-debt.md\`. (Technical debt alone is non-blocking unless it causes a High/Critical bug.)"
else
  DEBT_SECTION="
${DEBT_NUM}. **Technical Debt**:
   - Note any introduced \`TODO\`/\`FIXME\`, temporary workarounds, or skipped edge cases under \`### Technical Debt\`."
fi

PROMPT="You are a principal software engineer performing a thorough pull request code review for **${PROJECT_NAME}** (${PROJECT_SUMMARY}).

Do NOT modify any files. Only read/search the repository and inspect \`git diff origin/${BASE_REF}...HEAD\`. Output your review in clean GitHub-flavored Markdown.

## Pull Request Context
- **PR**: #${PR_NUMBER} — ${PR_TITLE}
- **Author**: @${PR_AUTHOR}
- **Branch**: \`${PR_HEAD_REF}\` -> \`${BASE_REF}\`
- **Commit**: \`${HEAD_SHA}\`
- **UI files changed**: ${UI_CHANGED}

### PR Description
${PR_BODY:-_(empty)_}

### Diff Stat
\`\`\`
${DIFF_STAT:-_(unavailable)_}
\`\`\`

### Changed Files
\`\`\`
${CHANGED_FILES:-_(unavailable)_}
\`\`\`${REPO_CONTEXT_SECTION}

## Review Checklist
Inspect the full diff (\`git diff origin/${BASE_REF}...HEAD\`) and surrounding code as needed, checking:
1. **Correctness & Bugs**: logic errors, panics/unhandled errors on untrusted input, async/network race conditions, cross-layer state/contract desync.
2. **Feature Completeness**: verify the implementation completely satisfies the PR title/description and any related \`docs/wiki/\` spec or contract; flag missing error handling, half-wired paths, or missing tests.
3. **Edge Cases & Security**: boundary values, malformed network messages, isolation, XSS/injection in client/SVG, unsafe workflow/script quoting.
4. **Maintainability & Tests**: confirm changed behavior has adequate tests and adheres to repo conventions in \`AGENTS.md\`.${UI_SECTION}${GOVERNANCE_SECTION}${DEBT_SECTION}

## Severity & Verdict Rules
- **Critical** / **High**: definite bugs, regressions, security issues, broken invariants, or incomplete core requirements. **Blocking.**
- **Medium** / **Low**: code quality improvements, minor edge cases, nits, or non-critical tech debt. **Non-blocking.**
- Cite exact \`path/to/file:line\` for every finding. Do NOT invent issues if the PR is clean.

## Required Output Format
Start your response with EXACTLY one verdict line:
- \`VERDICT: PASS\` — if there are 0 Critical and 0 High findings.
- \`VERDICT: CHANGES_REQUESTED\` — if there is 1 or more Critical or High finding.

Then include these sections (omit empty finding lists cleanly):
### Summary
(2-4 concise bullets on what the PR does, its Criticality Tier if \`D-agent-boundaries.md\` exists, and overall quality)

### Blocking Issues (Critical / High)
(Only if any; each item with severity tag, \`file:line\`, impact, and concrete fix)

### Non-Blocking Suggestions (Medium / Low)
(Optional improvements, missing Tier 1/2 proof reminders if applicable, or \"None.\")

### Responsive UI Check
(Include if UI files changed; summarize mobile/tablet/desktop checks)

### Technical Debt
(State \"No new technical debt detected.\" OR list detected debt)

Do NOT add a \"Reviewed by\" footer — the CI script appends it automatically."

OUTPUT_FILE=$(mktemp)
ERR_FILE=$(mktemp)
trap 'rm -f "$OUTPUT_FILE" "$ERR_FILE"' EXIT

REVIEW_RESPONSE=""
REVIEWER_MODEL_LABEL=""
AGY_FAILURE_REASON=""
MIMO_FAILURE_REASON=""

# 1. Primary engine: Antigravity CLI (agy)
AGY_BIN=$(resolve_agy_bin)
if [ -n "$AGY_BIN" ]; then
  AGY_LABEL=$(resolve_agy_model_label "$AGY_BIN" "$AGY_MODEL")
  echo "Running primary reviewer: agy ($AGY_MODEL -> $AGY_LABEL)"

  "$AGY_BIN" -p "$PROMPT" \
    --model "$AGY_MODEL" \
    --mode plan \
    --dangerously-skip-permissions \
    --print-timeout "${REVIEW_TIMEOUT}s" \
    >"$OUTPUT_FILE" 2>"$ERR_FILE"
  AGY_EXIT=$?
  AGY_OUT=$(cat "$OUTPUT_FILE")
  AGY_ERR=$(cat "$ERR_FILE")

  if [ "$AGY_EXIT" -eq 0 ] && [ -n "${AGY_OUT// /}" ] && (has_verdict_line "$AGY_OUT" || ! is_quota_or_auth_error "$AGY_OUT"); then
    REVIEW_RESPONSE="$AGY_OUT"
    REVIEWER_MODEL_LABEL="$AGY_LABEL"
  else
    AGY_FAILURE_REASON="exit=${AGY_EXIT}"
    if is_quota_or_auth_error "$AGY_ERR $AGY_OUT"; then
      AGY_FAILURE_REASON="quota/auth error (exit=${AGY_EXIT})"
    fi
    echo "Primary reviewer agy failed: ${AGY_FAILURE_REASON}"
    echo "agy stderr: ${AGY_ERR}"
  fi
else
  AGY_FAILURE_REASON="agy binary not found"
  echo "Primary reviewer agy unavailable: ${AGY_FAILURE_REASON}"
fi

# 2. Fallback engine: MiMo Code CLI (mimo)
if [ -z "$REVIEW_RESPONSE" ]; then
  MIMO_BIN=$(resolve_mimo_bin)
  if [ -n "$MIMO_BIN" ]; then
    MIMO_LABEL=$(resolve_mimo_model_label)
    echo "Falling back to MiMo Code: $MIMO_BIN (label: $MIMO_LABEL)"
    : >"$OUTPUT_FILE"
    : >"$ERR_FILE"

    MIMO_ARGS=(run "$PROMPT" --dangerously-skip-permissions)
    if [ -n "$MIMO_MODEL" ]; then
      MIMO_ARGS+=(--model "$MIMO_MODEL")
    fi

    timeout "${REVIEW_TIMEOUT}" "$MIMO_BIN" "${MIMO_ARGS[@]}" \
      >"$OUTPUT_FILE" 2>"$ERR_FILE"
    MIMO_EXIT=$?
    MIMO_OUT=$(cat "$OUTPUT_FILE")
    MIMO_ERR=$(cat "$ERR_FILE")

    if [ "$MIMO_EXIT" -eq 0 ] && [ -n "${MIMO_OUT// /}" ] && (has_verdict_line "$MIMO_OUT" || ! is_quota_or_auth_error "$MIMO_OUT"); then
      REVIEW_RESPONSE="$MIMO_OUT"
      REVIEWER_MODEL_LABEL="$MIMO_LABEL"
    else
      MIMO_FAILURE_REASON="exit=${MIMO_EXIT}"
      if is_quota_or_auth_error "$MIMO_ERR $MIMO_OUT"; then
        MIMO_FAILURE_REASON="quota/auth error (exit=${MIMO_EXIT})"
      fi
      echo "Fallback reviewer mimo failed: ${MIMO_FAILURE_REASON}"
      echo "mimo stderr: ${MIMO_ERR}"
    fi
  else
    MIMO_FAILURE_REASON="mimo binary not found"
    echo "Fallback reviewer mimo unavailable: ${MIMO_FAILURE_REASON}"
  fi
fi

# 3. Both engines failed -> fail-closed (hold auto-merge)
if [ -z "$REVIEW_RESPONSE" ]; then
  gh pr comment "$PR_NUMBER" --repo "$REPO" --body "⚠️ **Automated PR Code Review could not complete** for \`${HEAD_SHA:0:7}\`. Auto-merge is held until review passes.

- **Primary (\`agy\` / \`${AGY_MODEL}\`)**: ${AGY_FAILURE_REASON}
- **Fallback (\`mimo\`)**: ${MIMO_FAILURE_REASON}

Comment \`/review\` to retry once the runner/quota is ready, or review and merge manually.

---
Reviewed by Automated Review (unavailable)"
  set_output "verdict" "error"
  exit 1
fi

# 4. Parse verdict (fail-closed if unrecognized)
VERDICT_LINE=$(echo "$REVIEW_RESPONSE" | grep -iE '^[[:space:]*`_#-]*VERDICT[[:space:]]*:[[:space:]]*(PASS|CHANGES_REQUESTED)' | head -n 1 || true)
VERDICT="unknown"
if echo "$VERDICT_LINE" | grep -qi "CHANGES_REQUESTED"; then
  VERDICT="changes_requested"
elif echo "$VERDICT_LINE" | grep -qi "PASS"; then
  VERDICT="pass"
fi

# Strip any trailing model footer if the model added one despite instructions, then append canonical footer
CLEAN_RESPONSE=$(echo "$REVIEW_RESPONSE" | sed -E '/^[[:space:]]*\*?Reviewed by .*\*?[[:space:]]*$/d')
FINAL_BODY="${CLEAN_RESPONSE}

---
Reviewed by ${REVIEWER_MODEL_LABEL}"

if [ "$VERDICT" = "pass" ]; then
  gh pr review "$PR_NUMBER" --repo "$REPO" --comment --body "$FINAL_BODY" || \
    gh pr comment "$PR_NUMBER" --repo "$REPO" --body "$FINAL_BODY"
  set_output "verdict" "pass"
  exit 0
elif [ "$VERDICT" = "changes_requested" ]; then
  gh pr review "$PR_NUMBER" --repo "$REPO" --request-changes --body "$FINAL_BODY" || \
    gh pr comment "$PR_NUMBER" --repo "$REPO" --body "$FINAL_BODY"
  set_output "verdict" "changes_requested"
  exit 1
else
  gh pr comment "$PR_NUMBER" --repo "$REPO" --body "⚠️ **Automated PR Code Review finished without a valid \`VERDICT\` line** for \`${HEAD_SHA:0:7}\`. Auto-merge is held; comment \`/review\` to retry.

${FINAL_BODY}"
  set_output "verdict" "error"
  exit 1
fi
