#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY="$(command -v python3 || command -v python)"

EXPLICIT_ROOT=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root)
      EXPLICIT_ROOT="${2:-}"
      shift 2
      ;;
    --root=*)
      EXPLICIT_ROOT="${1#*=}"
      shift
      ;;
    *)
      shift
      ;;
  esac
done

STDIN_RAW=""
if [[ ! -t 0 ]]; then
  STDIN_RAW="$(cat || true)"
fi

META="$("$PY" -c '
import json, os, subprocess, sys

raw = sys.argv[1].strip()
explicit = sys.argv[2].strip()
try:
    p = json.loads(raw) if raw else {}
except Exception:
    p = {}

exec_num = p.get("executionNum", 0) or 0
reason = p.get("terminationReason", "") or ""
skip = "yes" if (exec_num >= 3 or reason in ("USER_CANCELED", "ERROR")) else "no"

cand = explicit or p.get("cwd") or ""
if not cand:
    wpaths = p.get("workspacePaths") or []
    if isinstance(wpaths, list) and wpaths:
        cand = str(wpaths[0])
if not cand:
    cand = os.getcwd()

root = cand
try:
    top = subprocess.check_output(
        ["git", "rev-parse", "--show-toplevel"],
        cwd=cand,
        stderr=subprocess.DEVNULL,
        text=True,
    ).strip()
    if top and "node_modules" not in top.split("/"):
        root = top
except Exception:
    pass

print(skip)
print(os.path.abspath(root))
' "$STDIN_RAW" "$EXPLICIT_ROOT")"

SHOULD_SKIP="$(printf '%s\n' "$META" | sed -n '1p')"
REPO_ROOT="$(printf '%s\n' "$META" | sed -n '2p')"

if [[ "$SHOULD_SKIP" == "yes" ]]; then
  echo '{"decision":"allow"}'
  exit 0
fi

cd "$REPO_ROOT"

ARCH_ERR=""
if [[ -f "$REPO_ROOT/.arch-rules.json" ]]; then
  if ! ARCH_OUT="$("$PY" -c '
import json, os, re, subprocess, sys

with open(".arch-rules.json", "r", encoding="utf-8") as f:
    cfg = json.load(f)

errors = []

rust_cfg = cfg.get("rust")
if isinstance(rust_cfg, dict) and os.path.isfile("Cargo.toml"):
    meta = json.loads(subprocess.check_output(["cargo", "metadata", "--no-deps", "--format-version", "1"], text=True))
    pkgs = {p["name"]: p for p in meta["packages"]}
    ws_names = set(pkgs.keys())
    rules = {k: set(v) for k, v in (rust_cfg.get("crates") or {}).items()}
    banned_ext = {k: set(v) for k, v in (rust_cfg.get("bannedExternal") or {}).items()}

    for name, allowed in rules.items():
        if name not in pkgs:
            continue
        banned = banned_ext.get(name, set())
        for dep in pkgs[name]["dependencies"]:
            dname = dep["name"]
            if dname in ws_names and dname not in allowed:
                errors.append(f"Rust layer violation: {name} -> {dname} (allowed: {sorted(allowed)})")
            if dname in banned:
                errors.append(f"Rust purity violation: {name} depends on {dname}")

web_cfg = cfg.get("web")
if isinstance(web_cfg, dict):
    web_root = web_cfg.get("root", "web/src")
    if os.path.isdir(web_root):
        layer_map = web_cfg.get("layerMap") or []
        default_layer = int(web_cfg.get("defaultLayer", 4))
        zero_coupling = web_cfg.get("zeroCoupling") or []

        def layer_of(rel):
            rel = rel.replace("\\", "/").split("?")[0]
            for ext in (".ts", ".tsx"):
                if rel.endswith(ext):
                    rel = rel[:-len(ext)]
                    break
            for entry in layer_map:
                pref = entry["prefix"]
                if entry.get("exact"):
                    if rel == pref:
                        return int(entry["layer"])
                elif rel.startswith(pref):
                    return int(entry["layer"])
            return default_layer

        imp_re = re.compile(r"""(?:from\s+|import\s*\(\s*|import\s+)["\x27](\.[^"\x27]+)["\x27]""")
        for root, _, files in os.walk(web_root):
            for fn in files:
                if not (fn.endswith(".ts") or fn.endswith(".tsx")):
                    continue
                full = os.path.join(root, fn)
                rel = os.path.relpath(full, web_root).replace("\\", "/")
                src_layer = layer_of(rel)
                with open(full, "r", encoding="utf-8", errors="ignore") as f:
                    content = f.read()
                for m in imp_re.finditer(content):
                    target = os.path.normpath(os.path.join(os.path.dirname(rel), m.group(1))).replace("\\", "/")
                    tgt_layer = layer_of(target)
                    if tgt_layer > src_layer and src_layer < default_layer:
                        errors.append(f"Web layer violation: {web_root}/{rel} (L{src_layer}) -> {target} (L{tgt_layer})")
                    for zc in zero_coupling:
                        if rel.startswith(zc["prefix"]):
                            for bt in zc.get("bannedTargets") or []:
                                if target.startswith(bt) or target == bt:
                                    label = zc.get("label", zc["prefix"])
                                    errors.append(f"{label} zero-coupling violation: {web_root}/{rel} -> {target}")
                for zc in zero_coupling:
                    if rel.startswith(zc["prefix"]):
                        bpkgs = zc.get("bannedPackages") or []
                        if bpkgs:
                            pkg_re = re.compile(r"""(?:from\s+|import\s+)["\x27](?:""" + "|".join(re.escape(p) for p in bpkgs) + r""")["\x27]""")
                            for pkg_m in pkg_re.finditer(content):
                                label = zc.get("label", zc["prefix"])
                                errors.append(f"{label} zero-coupling violation: {web_root}/{rel} imports {pkg_m.group(0)}")

if errors:
    print("\n".join(errors[:8]))
    sys.exit(1)
' 2>&1)"; then
    ARCH_ERR="$ARCH_OUT"
  fi
fi

if [[ -n "$ARCH_ERR" ]]; then
  "$PY" -c 'import json,sys; lines=sys.argv[1].splitlines()[:10]; print(json.dumps({"decision":"continue","reason":"Architecture check failed:\n" + "\n".join(lines)}))' "$ARCH_ERR"
  exit 0
fi

if ! MOD_OUT="$("$PY" "$SCRIPT_DIR/check_modularity.py" --root "$REPO_ROOT" 2>&1)"; then
  "$PY" -c 'import json,sys; lines=sys.argv[1].splitlines()[:10]; print(json.dumps({"decision":"continue","reason":"Modularity check failed:\n" + "\n".join(lines)}))' "$MOD_OUT"
  exit 0
fi

if [[ -f "$REPO_ROOT/Cargo.toml" ]]; then
  RUN_CARGO_TEST="${FORCE_CARGO_TEST:-0}"
  if [[ "$RUN_CARGO_TEST" != "1" ]]; then
    if ! command -v git >/dev/null 2>&1 || ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      RUN_CARGO_TEST="1"
    elif git status --porcelain | grep -Eq '^(.. )?(crates/|Cargo\.(toml|lock))'; then
      RUN_CARGO_TEST="1"
    fi
  fi

  if [[ "$RUN_CARGO_TEST" == "1" ]]; then
    if ! TEST_OUT="$(cargo test --workspace --lib --quiet 2>&1)"; then
      "$PY" -c 'import json,sys; lines=[l for l in sys.argv[1].splitlines() if l.strip()][-10:]; print(json.dumps({"decision":"continue","reason":"Unit tests failed:\n" + "\n".join(lines)}))' "$TEST_OUT"
      exit 0
    fi
  fi
fi

echo '{"decision":"allow"}'
