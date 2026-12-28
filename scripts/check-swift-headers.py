#!/usr/bin/env python3
"""Check that every tracked Swift file of the folders below starts with the licence header (#1173, #1181).

The header is the licence line then one of the copyright lines, exactly, at the very top; in a package manifest, right
after the `swift-tools-version` line, which SwiftPM wants first. It reads every tracked file (`git ls-files`, staged ones
included), not only the changed ones, so a file added by any route is found. Run by the `swift-headers` hook of
.pre-commit-config.yaml (the required `Pre-commit` check).

  python3 scripts/check-swift-headers.py [repository root]
"""
import subprocess
import sys
from pathlib import Path

from ci_changes import MANIFEST

FOLDERS = ("Packages/HFRKit",)
LICENCE_LINE = "// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0"
COPYRIGHT_LINES = (  # the accepted second lines; the first one is the one a failure shows
    "// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors",
)
TOOLS_VERSION = "// swift-tools-version"


def has_header(path, text):
    """True when `text`, the content of the file at `path`, holds the header where it belongs."""
    lines = text.split("\n")
    if MANIFEST.search(path):
        if not lines[0].startswith(TOOLS_VERSION):
            return False
        lines = lines[1:]
    return len(lines) >= 2 and lines[0] == LICENCE_LINE and lines[1] in COPYRIGHT_LINES


def swift_files(root, folder):
    """The tracked Swift files under `folder`, as paths from `root`."""
    listed = subprocess.run(["git", "ls-files", "-z", "--", folder], cwd=root, capture_output=True, check=True).stdout
    return [path for path in listed.decode("utf-8").split("\0") if path.endswith(".swift")]


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    root = Path(argv[0]) if argv else Path(__file__).resolve().parent.parent
    checked, missing, empty = 0, [], []
    for folder in FOLDERS:
        paths = swift_files(root, folder)
        if not paths:
            empty.append(folder)  # a moved folder must not turn the check into a silent pass
        for path in paths:
            file = root / path
            if not file.is_file():
                continue  # deleted in the working tree, not yet in the index
            checked += 1
            # Bytes, not text mode: a CR or a byte-order mark is not the exact line.
            if not has_header(path, file.read_bytes().decode("utf-8", errors="replace")):
                missing.append(path)
    for folder in empty:
        print(f"No tracked Swift file under {folder}: update FOLDERS in scripts/check-swift-headers.py.")
    if missing:
        print(f"{len(missing)} Swift file(s) without the licence header:")
        for path in missing:
            print(f"  {path}")
        print(f"Add these two lines at the top (in a package manifest, right after the `{TOOLS_VERSION}` line):")
        print(f"{LICENCE_LINE}\n{COPYRIGHT_LINES[0]}")
    else:
        print(f"{checked} Swift file(s) checked for the licence header, none missing it.")
    return 1 if missing or empty else 0


if __name__ == "__main__":
    sys.exit(main())
