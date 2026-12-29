#!/usr/bin/env python3
"""Check that every tracked Swift file of the folders below starts with the licence header (#1173, #1181, #1202, #1209).

The header is the licence line then a copyright line, exactly, at the very top; in a package manifest, right after the
`swift-tools-version` line, which SwiftPM wants first. It reads every tracked file (`git ls-files`, staged ones
included), not only the changed ones, so a file added by any route is found. Run by the `swift-headers` hook of
.pre-commit-config.yaml (the required `Pre-commit` check).

There are three legacy headers (#1209), the default one standing alone for a file that takes nothing from legacy:
  1. legacy code reused: the copyright line also names the legacy authors;
  2. engine, legacy logic rewritten: the default line, then ENGINE_NOTE, under `Packages/HFRKit` only;
  3. app, legacy UI and logic rewritten: the default line, then APP_NOTE, under `App/` only.
Which of them is right is the author's and the reviewer's call; the check only holds their form.

A file is a port of legacy code when a comment of it, anywhere in the file, says `port of`, `ported from` or `ports`
(any case) followed by what was ported: a name in backticks, `-[…]`, `the …`, `legacy …`, a legacy folder (`HFRswift/`,
`SuperHFRplus/`, `Classes/`) or a `.swift`, `.m`, `.h` or `.mm` file; a plain name counts when such a folder or file follows
it in parentheses (`Port of X (Classes/X.m)`). The comment is a `//` or `///` line at the start
of its line, and consecutive such lines are read as one, so the words may wrap. `Port of none`, `Port: none`,
`not a port`, `isn't a port` and citing legacy code without those words do not make a port. A port takes one of the three
legacy headers; any other file may take any header that fits its folder (code moved out of a port keeps its own).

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
NOTE_END = " from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn"
ENGINE_NOTE = "// Logic" + NOTE_END
APP_NOTE = "// UI and logic" + NOTE_END
NOTES = {"Packages/HFRKit/": ENGINE_NOTE, "App/": APP_NOTE}  # the note of each folder that has one
# On the line under the copyright line, a comment that says this and is not the folder's note is a wrong note.
CREDIT_WORDS = re.compile(r"\s*//.*(?:legacy app|rewritten for SwiftHFR)", re.IGNORECASE)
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


def folder_note(path):
    """The legacy note a file at `path` may take; None for a folder without one."""
    return next((note for folder, note in NOTES.items() if path.startswith(folder)), None)


def header(path, text):
    """(copyright line, line under it) of the header where it belongs in `text`, the content of the file at `path`:
    (None, "") without a header."""
    lines = text.split("\n")
    if MANIFEST.search(path):
        if not lines[0].startswith(TOOLS_VERSION):
            return None, ""
        lines = lines[1:]
    if len(lines) >= 2 and lines[0] == LICENCE_LINE and lines[1] in (DEFAULT_LINE, LEGACY_LINE):
        return lines[1], lines[2] if len(lines) > 2 else ""
    return None, ""


def swift_files(root, folder):
    """The tracked Swift files under `folder`, as paths from `root`."""
    listed = subprocess.run(["git", "ls-files", "-z", "--", folder], cwd=root, capture_output=True, check=True).stdout
    return [path for path in listed.decode("utf-8").split("\0") if path.lower().endswith(".swift")]


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    root = Path(argv[0]) if argv else Path(__file__).resolve().parent.parent
    checked, empty = 0, []
    missing = {}  # (copyright line to add, folder's note): paths
    unnamed = []  # ports with the default line alone
    misnoted = []  # a note that is not its folder's, not right under the default line, or written another way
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
            port, (line, under) = is_port(text), header(path, text)
            placed = line == DEFAULT_LINE and under == folder_note(path)
            # A note written exactly, anywhere but its place, or a near note in its place.
            written = sum(each in NOTES.values() for each in text.split("\n"))
            if written > (1 if placed else 0) or (line is not None and not placed and CREDIT_WORDS.match(under)):
                misnoted.append(path)
            elif line is None:
                wanted = (LEGACY_LINE, folder_note(path)) if port else (DEFAULT_LINE, None)
                missing.setdefault(wanted, []).append(path)
            elif port and line != LEGACY_LINE and not placed:
                unnamed.append(path)
    for folder in empty:
        print(f"No tracked Swift file under {folder}: update FOLDERS in scripts/check-swift-headers.py.")
    for (line, note), paths in missing.items():
        print(f"{len(paths)} Swift file(s) without the licence header:")
        for path in paths:
            print(f"  {path}")
        print(f"Add these two lines at the top (in a package manifest, right after the `{TOOLS_VERSION}` line):")
        print(f"{LICENCE_LINE}\n{line}")
        if note:
            print("Or, when no legacy code is reused, this line and the note instead of the second one:")
            print(f"{DEFAULT_LINE}\n{note}")
    if unnamed:
        print(f"{len(unnamed)} port(s) of legacy code without a legacy header:")
        for path in unnamed:
            print(f"  {path}")
        print(f"Legacy code reused, even adapted: their second line must be:\n{LEGACY_LINE}")
        print(f"Otherwise keep the default line and add under it, under Packages/HFRKit:\n{ENGINE_NOTE}")
        print(f"under App/:\n{APP_NOTE}")
    if misnoted:
        print(f"{len(misnoted)} Swift file(s) with a wrong legacy note:")
        for path in misnoted:
            print(f"  {path}")
        print(f"A note goes right under the default copyright line, once: under Packages/HFRKit\n{ENGINE_NOTE}")
        print(f"under App/\n{APP_NOTE}")
    failed = bool(empty or unnamed or misnoted or missing)
    if not failed:
        print(f"{checked} Swift file(s) checked for the licence header, none missing it.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
