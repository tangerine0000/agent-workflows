#!/usr/bin/env bash
set -euo pipefail

PY="$(command -v python3 || command -v python)"
FILE="$("$PY" -c '
import json, sys
try:
    args = (json.loads(sys.stdin.read() or "{}").get("toolCall") or {}).get("args") or {}
    for k in ("Path", "TargetFile", "path", "file_path"):
        if isinstance(args.get(k), str) and args[k]:
            print(args[k])
            break
except Exception:
    pass
')"

if [[ -n "$FILE" && -f "$FILE" && "$FILE" == *.rs ]] && command -v rustfmt >/dev/null 2>&1; then
  rustfmt --edition 2021 "$FILE" >/dev/null 2>&1 || true
fi

echo "{}"
