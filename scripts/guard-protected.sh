#!/usr/bin/env bash
set -euo pipefail

PY="$(command -v python3 || command -v python)"

"$PY" -c '
import json, os, re, sys

raw = sys.stdin.read().strip()
if not raw:
    print(json.dumps({"decision": "allow"}))
    sys.exit(0)

try:
    payload = json.loads(raw)
except Exception:
    print(json.dumps({"decision": "allow"}))
    sys.exit(0)

args = (payload.get("toolCall") or {}).get("args") or {}
path = ""
for k in ("Path", "TargetFile", "path", "file_path"):
    if isinstance(args.get(k), str) and args[k]:
        path = args[k]
        break

norm = path.replace("\\", "/")
base = os.path.basename(norm)

if "/.git/" in f"/{norm}" or norm.startswith(".git/") or "/docs/raw/" in f"/{norm}" or norm.startswith("docs/raw/") or base == ".env" or base.startswith(".env."):
    print(json.dumps({"decision": "deny", "reason": f"Protected path blocked: {path}"}))
    sys.exit(0)

# Skip test-marker scan on documentation or the guard script itself
if norm.endswith(".md") or norm.endswith("guard-protected.sh"):
    print(json.dumps({"decision": "allow"}))
    sys.exit(0)

chunks = []
for k in ("Content", "CodeContent", "Replacement", "ReplacementContent"):
    v = args.get(k)
    if isinstance(v, str):
        chunks.append(v)
for c in args.get("ReplacementChunks") or []:
    if isinstance(c, dict) and isinstance(c.get("ReplacementContent"), str):
        chunks.append(c["ReplacementContent"])

text = "\n".join(chunks)
patterns = [
    (r"#\[ignore(?:\s*\(|\s*=|\s*\])", "#[ignore]"),
    (r"\.(?:skip|only)\s*\(", ".skip()/.only()"),
    (r"\b(?:xit|xdescribe|fit|fdescribe)\s*\(", "focused/skipped JS test"),
    (r"pytest\.mark\.skip", "pytest.mark.skip"),
    (r"@Disabled\b", "@Disabled"),
]
for pat, label in patterns:
    if re.search(pat, text):
        print(json.dumps({"decision": "deny", "reason": f"Skipped/focused test marker ({label}) is blocked."}))
        sys.exit(0)

print(json.dumps({"decision": "allow"}))
'
