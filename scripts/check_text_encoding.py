#!/usr/bin/env python3
"""Check repository text files for UTF-8 and common mojibake markers.

The script is intentionally conservative: it reports candidates but does not
rewrite files. Use it before and after batches that touch Chinese logs, UI
copy, comments, or docs.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import re
import sys


DEFAULT_ROOTS = ("lib", "test", "docs", "native")
TEXT_SUFFIXES = {
    ".dart",
    ".md",
    ".yaml",
    ".yml",
    ".json",
    ".txt",
    ".cpp",
    ".h",
    ".py",
}
SKIP_DIRS = {
    ".dart_tool",
    ".git",
    ".idea",
    ".trae",
    "book_cache",
    "build",
    "debug_content_html",
    "debug_web_html",
    "logs",
    "third_party",
}
SKIP_FILES = {
    "pubspec.lock",
    "skills-lock.json",
}

# Rare characters and fragments that commonly appear when UTF-8 Chinese text is
# decoded as GBK and saved back as UTF-8. Keep this list narrow to avoid noisy
# matches in legitimate Chinese prose.
MOJIBAKE_MARKERS = (
    "\u59dd\uff45",  # 姝ｅ...
    "\u7ef0\u72b2",  # 绔犲...
    "\u93c2\u56e8",  # 鏂囦...
    "\u7487\u950b",  # 璇锋...
    "\u934a\u72b6",  # 鍔犺...
    "\u9429",
    "\u95ac",
    "\u6d94",
    "\u6d7c",
    "\u6d93",
    "\u7f02",
)
QUESTION_MARK_RUN = re.compile(r"\?{6,}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "paths",
        nargs="*",
        default=list(DEFAULT_ROOTS),
        help="Files or directories to scan. Defaults to lib, test, and docs.",
    )
    return parser.parse_args()


def should_skip(path: Path) -> bool:
    if any(part in SKIP_DIRS for part in path.parts):
        return True
    if path.name in SKIP_FILES:
        return True
    if path.name.endswith(".g.dart") or path.name.endswith(".freezed.dart"):
        return True
    if path.is_file() and path.suffix.lower() not in TEXT_SUFFIXES:
        return True
    return False


def iter_files(paths: list[str]) -> list[Path]:
    files: list[Path] = []
    seen: set[Path] = set()
    for raw in paths:
        path = Path(raw)
        if not path.exists():
            continue
        if path.is_file():
            candidates = [path]
        else:
            candidates = [p for p in path.rglob("*") if p.is_file()]
        for candidate in candidates:
            if should_skip(candidate):
                continue
            resolved = candidate.resolve()
            if resolved in seen:
                continue
            seen.add(resolved)
            files.append(candidate)
    return sorted(files)


def scan_file(path: Path) -> tuple[list[str], list[tuple[int, str]]]:
    errors: list[str] = []
    marker_hits: list[tuple[int, str]] = []
    data = path.read_bytes()
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        return ([f"invalid UTF-8: {exc}"], marker_hits)

    if "\ufffd" in text:
        errors.append(f"contains replacement character U+FFFD ({text.count(chr(0xFFFD))})")

    for line_no, line in enumerate(text.splitlines(), 1):
        if any(marker in line for marker in MOJIBAKE_MARKERS) or QUESTION_MARK_RUN.search(line):
            marker_hits.append((line_no, line.strip()[:160]))
    return errors, marker_hits


def main() -> int:
    args = parse_args()
    files = iter_files(args.paths)
    invalid: list[tuple[Path, list[str]]] = []
    markers: list[tuple[Path, list[tuple[int, str]]]] = []

    for path in files:
        errors, marker_hits = scan_file(path)
        if errors:
            invalid.append((path, errors))
        if marker_hits:
            markers.append((path, marker_hits))

    print(f"Scanned {len(files)} text files.")
    if invalid:
        print("\nEncoding errors:")
        for path, errors in invalid:
            print(f"- {path}")
            for error in errors:
                print(f"  {error}")

    if markers:
        print("\nPossible mojibake markers:")
        for path, hits in markers:
            print(f"- {path}")
            for line_no, line in hits[:8]:
                print(f"  line {line_no}: {line}")
            if len(hits) > 8:
                print(f"  ... {len(hits) - 8} more")

    if invalid or markers:
        return 1
    print("No encoding errors or mojibake markers found.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
