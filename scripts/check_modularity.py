#!/usr/bin/env python3
"""Enforces file-size modularity ceilings, ratchet baselines, and context hygiene."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

DEFAULT_CONFIG = {
    "webRoots": ["web/src", "src"],
    "webExtensions": [".ts", ".tsx", ".css"],
    "webLimit": 500,
    "rustSrcLimit": 600,
    "rustTestLimit": 800,
    "rootAgentsMaxBytes": 6144,
    "pkgAgentsMaxBytes": 3072,
    "baselinePath": "scripts/modularity-baseline.json",
}

AT_REF_RE = re.compile(
    r"@((?:crates|web|src|docs|scripts|\.agents)/[^\s\)\],`\"'>]+)"
)


def find_repo_root(explicit: str | None = None) -> Path:
    if explicit:
        return Path(explicit).resolve()
    cwd = Path.cwd().resolve()
    res = subprocess.run(
        ["git", "rev-parse", "--show-toplevel"],
        cwd=cwd,
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode == 0 and res.stdout.strip():
        top = Path(res.stdout.strip()).resolve()
        if "node_modules" not in top.parts:
            return top
    for p in (cwd, *cwd.parents):
        if (p / ".git").exists() and "node_modules" not in p.parts:
            return p
    return cwd


def load_config(root: Path) -> dict[str, object]:
    cfg = dict(DEFAULT_CONFIG)
    cfg_path = root / ".modularity.json"
    if cfg_path.exists():
        user_cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
        if isinstance(user_cfg, dict):
            cfg.update(user_cfg)
    return cfg


def line_count(path: Path) -> int:
    text = path.read_text(encoding="utf-8", errors="replace")
    return len(text.splitlines())


def iter_tracked_source_files(root: Path, cfg: dict[str, object]) -> list[tuple[Path, str, int]]:
    results: list[tuple[Path, str, int]] = []

    crates_dir = root / "crates"
    rust_src_limit = int(cfg["rustSrcLimit"])  # type: ignore[arg-type]
    rust_test_limit = int(cfg["rustTestLimit"])  # type: ignore[arg-type]
    if crates_dir.is_dir():
        for p in sorted(crates_dir.rglob("*.rs")):
            rel = p.relative_to(root).as_posix()
            parts = p.relative_to(crates_dir).parts
            is_test = "tests" in parts
            limit = rust_test_limit if is_test else rust_src_limit
            results.append((p, rel, limit))

    web_limit = int(cfg["webLimit"])  # type: ignore[arg-type]
    exts = tuple(f"*{e}" for e in cfg["webExtensions"])  # type: ignore[iterable]
    seen: set[str] = set()
    for rel_dir in cfg["webRoots"]:  # type: ignore[iterable]
        src_dir = root / str(rel_dir)
        if not src_dir.is_dir():
            continue
        for ext in exts:
            for p in sorted(src_dir.rglob(ext)):
                if "node_modules" in p.parts or "dist" in p.parts:
                    continue
                rel = p.relative_to(root).as_posix()
                if rel not in seen:
                    seen.add(rel)
                    results.append((p, rel, web_limit))

    return results


def load_baseline(baseline_path: Path) -> dict[str, int]:
    if not baseline_path.exists():
        return {}
    data = json.loads(baseline_path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{baseline_path} must be a JSON object")
    return {str(k): int(v) for k, v in data.items()}


def write_baseline(baseline_path: Path, data: dict[str, int]) -> None:
    baseline_path.parent.mkdir(parents=True, exist_ok=True)
    ordered = {k: data[k] for k in sorted(data.keys())}
    baseline_path.write_text(
        json.dumps(ordered, indent=2) + "\n",
        encoding="utf-8",
    )


def cmd_write_baseline(root: Path, cfg: dict[str, object], baseline_path: Path) -> int:
    baseline: dict[str, int] = {}
    for p, rel, limit in iter_tracked_source_files(root, cfg):
        lines = line_count(p)
        if lines > limit:
            baseline[rel] = lines
    write_baseline(baseline_path, baseline)
    print(f"Wrote {len(baseline)} entries to {baseline_path.relative_to(root).as_posix()}")
    return 0


def cmd_tighten(root: Path, cfg: dict[str, object], baseline_path: Path) -> int:
    baseline = load_baseline(baseline_path)
    current_map = {rel: (p, limit) for p, rel, limit in iter_tracked_source_files(root, cfg)}
    updated: dict[str, int] = {}
    for rel, prev_max in baseline.items():
        if rel not in current_map:
            continue
        p, limit = current_map[rel]
        lines = line_count(p)
        if lines <= limit:
            continue
        updated[rel] = min(prev_max, lines)
    write_baseline(baseline_path, updated)
    print(f"Tightened baseline to {len(updated)} entries")
    return 0


def check_context_hygiene(root: Path, cfg: dict[str, object], errors: list[str]) -> None:
    root_max = int(cfg["rootAgentsMaxBytes"])  # type: ignore[arg-type]
    pkg_max = int(cfg["pkgAgentsMaxBytes"])  # type: ignore[arg-type]

    root_agents = root / "AGENTS.md"
    if root_agents.exists():
        size = root_agents.stat().st_size
        if size > root_max:
            errors.append(
                f"AGENTS.md: {size} bytes exceeds {root_max} bytes cap."
            )

    pkg_agents: list[Path] = []
    web_agents = root / "web" / "AGENTS.md"
    if web_agents.exists():
        pkg_agents.append(web_agents)
    crates_dir = root / "crates"
    if crates_dir.is_dir():
        pkg_agents.extend(sorted(crates_dir.glob("*/AGENTS.md")))

    for p in pkg_agents:
        size = p.stat().st_size
        if size > pkg_max:
            rel = p.relative_to(root).as_posix()
            errors.append(
                f"{rel}: {size} bytes exceeds {pkg_max} bytes cap."
            )

    doc_files: list[Path] = []
    if root_agents.exists():
        doc_files.append(root_agents)
    doc_files.extend(pkg_agents)
    rules_dir = root / ".agents" / "rules"
    if rules_dir.is_dir():
        doc_files.extend(sorted(rules_dir.glob("*.md")))

    for doc in doc_files:
        text = doc.read_text(encoding="utf-8", errors="replace")
        rel_doc = doc.relative_to(root).as_posix()
        for m in AT_REF_RE.finditer(text):
            raw_ref = m.group(1).rstrip(".,;:`'\")")
            if any(ch in raw_ref for ch in ("{", "*", "<")):
                continue
            target = root / raw_ref
            if not target.exists():
                errors.append(f"{rel_doc}: broken @path pointer '@{raw_ref}'")


def cmd_check(root: Path, cfg: dict[str, object], baseline_path: Path) -> int:
    errors: list[str] = []
    baseline = load_baseline(baseline_path)

    for p, rel, limit in iter_tracked_source_files(root, cfg):
        lines = line_count(p)
        if lines <= limit:
            continue
        if rel not in baseline:
            errors.append(
                f"{rel}: {lines} lines exceeds cap ({limit}). Split into cohesive sibling modules."
            )
        elif lines > baseline[rel]:
            errors.append(
                f"{rel}: {lines} lines grew past ratchet baseline ({baseline[rel]}, cap {limit}). "
                "Extract new code into a sibling module instead of growing this monolith."
            )

    check_context_hygiene(root, cfg, errors)

    if errors:
        for err in errors[:20]:
            print(err, file=sys.stderr)
        if len(errors) > 20:
            print(f"... and {len(errors) - 20} more error(s).", file=sys.stderr)
        return 1
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", help="Repository root directory (defaults to git toplevel / cwd)")
    group = parser.add_mutually_exclusive_group()
    group.add_argument(
        "--write-baseline",
        action="store_true",
        help="Write modularity baseline JSON from current oversized files.",
    )
    group.add_argument(
        "--tighten",
        action="store_true",
        help="Lower or remove entries in modularity baseline JSON as files shrink.",
    )
    args = parser.parse_args()

    root = find_repo_root(args.root)
    cfg = load_config(root)
    baseline_path = root / str(cfg["baselinePath"])

    if args.write_baseline:
        return cmd_write_baseline(root, cfg, baseline_path)
    if args.tighten:
        return cmd_tighten(root, cfg, baseline_path)
    return cmd_check(root, cfg, baseline_path)


if __name__ == "__main__":
    sys.exit(main())
