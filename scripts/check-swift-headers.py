#!/usr/bin/env python3
"""Check that every tracked Swift file of the folders below starts with the licence header (#1173, #1181, #1202).

The header is the licence line then a copyright line, exactly, at the very top; in a package manifest, right after the
`swift-tools-version` line, which SwiftPM wants first. It reads every tracked file (`git ls-files`, staged ones
included), not only the changed ones, so a file added by any route is found. Run by the `swift-headers` hook of
.pre-commit-config.yaml (the required `Pre-commit` check).

A file is a port of legacy code when a comment of it, anywhere in the file, says `port of`, `ported from` or `ports`
(any case) followed by what was ported: a name in backticks, `-[…]`, `the …`, `legacy …`, a legacy folder (`HFRswift/`,
`SuperHFRplus/`, `Classes/`) or a `.swift`, `.m`, `.h` or `.mm` file; a plain name counts when such a folder or file follows
it in parentheses (`Port of X (Classes/X.m)`). The comment is a `//` or `///` line at the start
of its line, and consecutive such lines are read as one, so the words may wrap. `Port of none`, `Port: none`,
`not a port`, `isn't a port` and citing legacy code without those words do not make a port. A port takes the copyright line that also
names the legacy authors; any other file takes the default line, or keeps theirs if it has it (code moved out of a port).

  python3 scripts/check-swift-headers.py [repository root]
"""
import re
import subprocess
import sys
from pathlib import Path

from ci_changes import MANIFEST

FOLDERS = ("Packages/HFRKit", "App", "tooling")
LICENCE_LINE = "// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0"
DEFAULT_LINE = "// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors"
LEGACY_LINE = DEFAULT_LINE + " and the legacy authors in CREDITS.md"
TOOLS_VERSION = "// swift-tools-version"
COMMENT = re.compile(r"\s*//+(.*)")
LEGACY_SOURCE = r"(?:HFRswift/|SuperHFRplus/|Classes/|[\w+-]+\.(?:swift|mm|m|h)\b)"  # a legacy folder or file
PORT = re.compile(
    r"(?<!\bnot )(?<!\bnot a )(?<!n't a )(?<!n’t a )\b(?:port of|ported from|ports)\s+"
    rf"(?:`|-\[|the\s|legacy\b|{LEGACY_SOURCE}|[\w.]+\s+\(`?{LEGACY_SOURCE})",
    re.IGNORECASE,
)


def is_port(text):
    """True when a comment of `text` says the file ports legacy code (the rule in the module's docstring)."""
    blocks, block = [], []
    for line in text.split("\n") + [""]:
        comment = COMMENT.match(line)
        if comment:
            block.append(comment[1].strip())
        elif block:
            blocks.append(" ".join(block))
            block = []
    return any(PORT.search(block) for block in blocks)


def copyright_line(path, text):
    """The copyright line of the header where it belongs in `text`, the content of the file at `path`; None without one."""
    lines = text.split("\n")
    if MANIFEST.search(path):
        if not lines[0].startswith(TOOLS_VERSION):
            return None
        lines = lines[1:]
    if len(lines) >= 2 and lines[0] == LICENCE_LINE and lines[1] in (DEFAULT_LINE, LEGACY_LINE):
        return lines[1]
    return None


def swift_files(root, folder):
    """The tracked Swift files under `folder`, as paths from `root`."""
    listed = subprocess.run(["git", "ls-files", "-z", "--", folder], cwd=root, capture_output=True, check=True).stdout
    return [path for path in listed.decode("utf-8").split("\0") if path.lower().endswith(".swift")]


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    root = Path(argv[0]) if argv else Path(__file__).resolve().parent.parent
    checked, empty = 0, []
    missing = {DEFAULT_LINE: [], LEGACY_LINE: []}  # by the line each file should take
    unnamed = []  # ports with the default line
    for folder in FOLDERS:
        paths = swift_files(root, folder)
        if not paths:
            empty.append(folder)  # a moved folder must not turn the check into a silent pass
        for path in paths:
            file = root / path
            if not file.is_file() and not file.is_symlink():
                continue  # deleted in the working tree, not yet in the index
            checked += 1
            # Bytes, not text mode: a CR or a byte-order mark is not the exact line. A broken symlink reads as empty.
            text = file.read_bytes().decode("utf-8", errors="replace") if file.is_file() else ""
            port, line = is_port(text), copyright_line(path, text)
            if line is None:
                missing[LEGACY_LINE if port else DEFAULT_LINE].append(path)
            elif port and line != LEGACY_LINE:
                unnamed.append(path)
    for folder in empty:
        print(f"No tracked Swift file under {folder}: update FOLDERS in scripts/check-swift-headers.py.")
    for line, paths in missing.items():
        if paths:
            print(f"{len(paths)} Swift file(s) without the licence header:")
            for path in paths:
                print(f"  {path}")
            print(f"Add these two lines at the top (in a package manifest, right after the `{TOOLS_VERSION}` line):")
            print(f"{LICENCE_LINE}\n{line}")
    if unnamed:
        print(f"{len(unnamed)} port(s) of legacy code that leave out the legacy authors:")
        for path in unnamed:
            print(f"  {path}")
        print(f"Their second line must be:\n{LEGACY_LINE}")
    failed = bool(empty or unnamed or any(missing.values()))
    if not failed:
        print(f"{checked} Swift file(s) checked for the licence header, none missing it.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
