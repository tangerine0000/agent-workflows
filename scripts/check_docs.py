#!/usr/bin/env python3
"""Validate docs/wiki/ structure, frontmatter, links, applies_to globs, and INDEX.md."""

from __future__ import annotations

import argparse
import datetime as dt
import os
import re
import subprocess
import sys
from pathlib import Path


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


REQUIRED_FM = ("type", "title", "purpose", "status")
DECISION_HEADINGS = (
    "## Rule (TL;DR)",
    "## Context",
    "## Decision",
    "## Trade-off accepted",
    "## Impossibilities & Consequences",
    "## Revisit when",
)
MD_LINK_RE = re.compile(r"\[[^\]]*\]\(([^)]+)\)")


class Colors:
    def __init__(self, enabled: bool) -> None:
        self.enabled = enabled
        self.reset = "\033[0m" if enabled else ""
        self.bold = "\033[1m" if enabled else ""
        self.red = "\033[31m" if enabled else ""
        self.green = "\033[32m" if enabled else ""
        self.yellow = "\033[33m" if enabled else ""
        self.cyan = "\033[36m" if enabled else ""
        self.orange = "\033[38;5;208m" if enabled else ""


def parse_frontmatter(text: str) -> tuple[dict[str, object], str]:
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return {}, text
    end_idx = None
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            end_idx = i
            break
    if end_idx is None:
        return {}, text

    data: dict[str, object] = {}
    current_list_key: str | None = None
    for raw in lines[1:end_idx]:
        stripped = raw.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if stripped.startswith("- ") and current_list_key:
            val = stripped[2:].strip().strip("\"'")
            lst = data.setdefault(current_list_key, [])
            if isinstance(lst, list):
                lst.append(val)
            continue
        current_list_key = None
        if ":" not in raw:
            continue
        key, val = raw.split(":", 1)
        key = key.strip()
        val = val.split("#", 1)[0].strip()
        if not val:
            data[key] = []
            current_list_key = key
        elif val.startswith("[") and val.endswith("]"):
            inner = val[1:-1].strip()
            items = [x.strip().strip("\"'") for x in inner.split(",") if x.strip()] if inner else []
            data[key] = items
        else:
            data[key] = val.strip("\"'")
    body = "\n".join(lines[end_idx + 1 :])
    return data, body


def all_repo_files(root: Path) -> list[str]:
    files: list[str] = []
    skip = {".git", "node_modules", "target", "dist"}
    for p in root.rglob("*"):
        if any(part in skip for part in p.parts):
            continue
        if p.is_file():
            files.append(p.relative_to(root).as_posix())
    return files


def glob_matches(pattern: str, rel_path: str) -> bool:
    pat_parts = [p for p in pattern.split("/") if p]
    path_parts = [p for p in rel_path.split("/") if p]
    from fnmatch import fnmatchcase

    def _match(pi: int, si: int) -> bool:
        if pi == len(pat_parts) and si == len(path_parts):
            return True
        if pi == len(pat_parts):
            return False
        if pat_parts[pi] == "**":
            if pi + 1 == len(pat_parts):
                return True
            for k in range(si, len(path_parts) + 1):
                if _match(pi + 1, k):
                    return True
            return False
        if si == len(path_parts):
            return False
        if fnmatchcase(path_parts[si], pat_parts[pi]):
            return _match(pi + 1, si + 1)
        return False

    return _match(0, 0)


def count_open_decisions(open_decisions_path: Path) -> list[tuple[str, str]]:
    if not open_decisions_path.exists():
        return []
    rows: list[tuple[str, str]] = []
    for line in open_decisions_path.read_text(encoding="utf-8").splitlines():
        if line.startswith("|") and not line.startswith("| #") and not line.startswith("|---"):
            parts = [p.strip() for p in line.strip("|").split("|")]
            if len(parts) >= 2 and parts[0].isdigit():
                rows.append((parts[0], parts[1]))
    return rows


def collect_wiki_pages(root: Path, wiki_dir: Path) -> list[tuple[Path, str, dict[str, object], str]]:
    pages: list[tuple[Path, str, dict[str, object], str]] = []
    if not wiki_dir.is_dir():
        return pages
    for p in sorted(wiki_dir.rglob("*.md")):
        rel = p.relative_to(root).as_posix()
        text = p.read_text(encoding="utf-8", errors="replace")
        fm, body = parse_frontmatter(text)
        pages.append((p, rel, fm, body))
    return pages


def render_index(
    pages: list[tuple[Path, str, dict[str, object], str]],
    open_decisions_path: Path,
) -> str:
    open_rows = count_open_decisions(open_decisions_path)
    decisions = []
    arch = []
    modules = []
    features = []
    refs = []

    for _, rel, fm, _ in pages:
        if rel == "docs/wiki/INDEX.md":
            continue
        link = rel[len("docs/wiki/") :]
        title = str(fm.get("title", link))
        purpose = str(fm.get("purpose", ""))
        ptype = str(fm.get("type", ""))
        if ptype == "decision":
            did = str(fm.get("id", link))
            standing = str(fm.get("standing", ""))
            review_by = str(fm.get("review_by", "—"))
            decisions.append((did, title, standing, review_by, link))
        elif ptype == "architecture":
            arch.append((title, purpose, link))
        elif ptype == "module":
            modules.append((title, purpose, link))
        elif ptype == "feature":
            features.append((title, purpose, link))
        elif ptype == "reference":
            refs.append((title, purpose, link))

    out = [
        "---",
        "type: index",
        'title: "Wiki Index"',
        'purpose: "Auto-generated table of contents for all docs/wiki/ pages"',
        "status: active",
        "generated_by: check-docs",
        "---",
        "",
        "# Docs Wiki Index",
        "",
        "> Auto-generated by `check-docs --sync-index`. Do not edit by hand.",
        "",
        f"## Open Decisions ({len(open_rows)})",
        "",
        f"- [open-decisions.md](references/open-decisions.md) — {len(open_rows)} owner-only item(s) awaiting decision.",
        "",
        "## Decisions (`D-*`)",
        "",
        "| ID | Title | Standing | Review By |",
        "|---|---|---|---|",
    ]
    for did, title, standing, review_by, link in decisions:
        out.append(f"| [{did}]({link}) | {title} | `{standing}` | {review_by} |")

    for heading, items in (
        ("## Architecture & Constraints", arch),
        ("## Modules", modules),
        ("## Features", features),
        ("## References", refs),
    ):
        out.extend(["", heading, "", "| Page | Purpose |", "|---|---|"])
        for title, purpose, link in items:
            out.append(f"| [{title}]({link}) | {purpose} |")

    out.append("")
    return "\n".join(out)


def validate(
    root: Path,
    pages: list[tuple[Path, str, dict[str, object], str]],
    index_path: Path,
    open_decisions_path: Path,
    check_index: bool = True,
) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    repo_files = all_repo_files(root)
    today = dt.date.today().isoformat()

    for p, rel, fm, body in pages:
        if not fm:
            errors.append(f"{rel}: missing YAML frontmatter")
            continue
        for key in REQUIRED_FM:
            if not fm.get(key):
                errors.append(f"{rel}: missing frontmatter key '{key}'")

        applies = fm.get("applies_to")
        if isinstance(applies, list):
            for pat in applies:
                if not any(glob_matches(str(pat), f) for f in repo_files):
                    errors.append(f"{rel}: dead applies_to glob '{pat}' (matches 0 files)")

        if fm.get("type") == "decision":
            if not fm.get("id"):
                errors.append(f"{rel}: decision missing 'id'")
            standing = str(fm.get("standing", ""))
            if standing not in ("fixed", "review", "trial"):
                errors.append(f"{rel}: decision 'standing' must be fixed|review|trial")
            review_by = str(fm.get("review_by", ""))
            if standing in ("review", "trial") and not review_by:
                errors.append(f"{rel}: decision with standing '{standing}' requires 'review_by'")
            elif review_by and review_by < today:
                warnings.append(f"{rel}: review_by '{review_by}' is overdue (today: {today})")
            for h in DECISION_HEADINGS:
                if h not in body:
                    errors.append(f"{rel}: decision missing required heading '{h}'")

        for m in MD_LINK_RE.finditer(body):
            target = m.group(1).strip()
            if not target or target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            target_no_anchor = target.split("#", 1)[0]
            if not target_no_anchor:
                continue
            if "raw/" in target_no_anchor:
                errors.append(f"{rel}: wiki body must not link into raw/ ('{target}'); use sources: frontmatter")
                continue
            resolved = (p.parent / target_no_anchor).resolve()
            if not resolved.exists():
                errors.append(f"{rel}: broken link '{target}'")

    if check_index:
        expected = render_index(pages, open_decisions_path)
        actual = index_path.read_text(encoding="utf-8") if index_path.exists() else ""
        if actual != expected:
            errors.append("docs/wiki/INDEX.md is out of sync; run 'check-docs --sync-index'")

    return errors, warnings


def get_diff_files(root: Path, base: str | None) -> list[str]:
    cmds = (
        [["git", "diff", "--name-only", base]]
        if base
        else [
            ["git", "diff", "--name-only"],
            ["git", "diff", "--cached", "--name-only"],
            ["git", "ls-files", "--others", "--exclude-standard"],
        ]
    )
    found: set[str] = set()
    for cmd in cmds:
        res = subprocess.run(cmd, cwd=root, capture_output=True, text=True, check=False)
        if res.returncode == 0:
            for line in res.stdout.splitlines():
                line = line.strip()
                if line:
                    found.add(line.replace("\\", "/"))
    return sorted(found)


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate and query docs/wiki/.")
    parser.add_argument("--root", help="Repository root directory (defaults to git toplevel / cwd)")
    parser.add_argument("--sync-index", action="store_true", help="Regenerate docs/wiki/INDEX.md")
    parser.add_argument("--for-diff", action="store_true", help="Show docs governing current git diff")
    parser.add_argument("--base", help="Git base ref for --for-diff")
    parser.add_argument("--for-path", nargs="+", help="Show docs governing specific repo-relative paths")
    parser.add_argument("--summary", action="store_true", help="Print colored health dashboard")
    parser.add_argument("--color", action="store_true", help="Force ANSI colors")
    args = parser.parse_args()

    root = find_repo_root(args.root)
    wiki_dir = root / "docs" / "wiki"
    index_path = wiki_dir / "INDEX.md"
    open_decisions_path = wiki_dir / "references" / "open-decisions.md"

    use_color = args.color or (sys.stdout.isatty() and not os.environ.get("NO_COLOR"))
    c = Colors(use_color)
    pages = collect_wiki_pages(root, wiki_dir)

    if not wiki_dir.is_dir():
        print(f"No docs/wiki/ directory found in {root}; skipping docs check.")
        return 0

    if args.sync_index:
        index_path.write_text(render_index(pages, open_decisions_path), encoding="utf-8")
        print(f"{c.green}Synced {index_path.relative_to(root).as_posix()}{c.reset}")
        return 0

    if args.for_diff or args.for_path:
        paths = args.for_path if args.for_path else get_diff_files(root, args.base)
        if not paths:
            print("No changed files detected.")
            return 0
        matched: list[tuple[str, str, str]] = []
        for _, rel, fm, _ in pages:
            applies = fm.get("applies_to")
            if not isinstance(applies, list):
                continue
            if any(glob_matches(str(pat), p) for pat in applies for p in paths):
                matched.append((str(fm.get("type", "")), str(fm.get("title", rel)), rel))
        print(f"{c.cyan}{c.bold}Governing docs for {len(paths)} path(s):{c.reset}")
        if not matched:
            print("  (none)")
        for ptype, title, rel in matched:
            tag = f"{c.orange}[{ptype}]{c.reset}" if ptype == "decision" else f"[{ptype}]"
            print(f"  {tag} {title} -> {rel}")
        return 0

    errors, warnings = validate(root, pages, index_path, open_decisions_path, check_index=True)
    open_rows = count_open_decisions(open_decisions_path)

    if args.summary:
        print(f"{c.cyan}{c.bold}=== Docs Wiki Health ==={c.reset}")
        print(f"Pages: {len(pages)} | Decisions: {sum(1 for _,_,fm,_ in pages if fm.get('type')=='decision')}")
        if open_rows:
            print(f"{c.orange}{c.bold}NEEDS OWNER ({len(open_rows)}):{c.reset}")
            for num, topic in open_rows:
                print(f"  {c.orange}#{num}: {topic}{c.reset}")
        if warnings:
            print(f"{c.yellow}{c.bold}WARNINGS ({len(warnings)}):{c.reset}")
            for w in warnings:
                print(f"  {c.yellow}- {w}{c.reset}")
        if errors:
            print(f"{c.red}{c.bold}ERRORS ({len(errors)}):{c.reset}")
            for e in errors:
                print(f"  {c.red}- {e}{c.reset}")
            return 1
        print(f"{c.green}{c.bold}PASS: All docs checks green.{c.reset}")
        return 0

    for w in warnings:
        print(f"{c.yellow}WARN: {w}{c.reset}")
    if errors:
        for e in errors:
            print(f"{c.red}ERROR: {e}{c.reset}", file=sys.stderr)
        return 1
    print(f"{c.green}docs check passed ({len(pages)} pages).{c.reset}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
