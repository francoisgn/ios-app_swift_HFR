#!/usr/bin/env python3
"""Does a PR's change need the macOS jobs? The `Detect app changes` job of ci.yml asks (#1106).

Reads the changed paths (one per line, `git diff --name-only`) on stdin and prints, for $GITHUB_OUTPUT:
  app=true|false     the app build and tests (`App build + tests`);
  engine=true|false  the engine's macOS tests and iOS build.
A path under `App/` or `Packages/`, or one of the files that drive those jobs, needs them; Markdown under `Packages/`
(`ENGINE.md`, `CHANGELOG.md`, fixture READMEs) does not: no target compiles or reads it, and the `Docs consistency`
job checks it on Linux. Markdown in a `Resources/` folder of a package is bundled, so it keeps the rule, as does Markdown
under `App/`, since the app bundles some of its text. Paths must be unquoted (`git -c core.quotePath=false diff`): a
quoted non-ASCII path would match no rule.

A Swift file that only gains the licence header at its very top (in a package manifest, after its first line, the tools
version) starts neither job (#1173): the compiler sees the same code, and the Linux jobs still build and test the engine
and lint every file. No other comment counts as one, since some app tests read comments. That is read from the diff with `origin/$BASE_REF`; without a base, or when git
fails or prints anything unexpected, the file counts as changed.

  git -c core.quotePath=false diff --no-renames --name-only origin/dev-swift...HEAD | python3 scripts/ci_changes.py
"""
import os
import re
import subprocess
import sys

# The files that change what the macOS jobs run, so a change to one is verified by running them. Not this script: the
# macOS jobs never run it, its tests run on Linux (`Fixture tooling tests`).
DRIVERS = (
    ".github/workflows/ci.yml",
    ".github/workflows/ci-scope.yml",
    "scripts/ci_scope.py",
)
APP_ONLY_DRIVERS = (".github/flaky-tests.txt", "scripts/flaky_tests.py")
DOCS_UNDER_PACKAGES = re.compile(r"^Packages/.*\.md$", re.IGNORECASE)
BUNDLED = re.compile(r"/Resources/")
# A pure insertion before line 1, or after it in a package manifest.
TOP_HUNK = re.compile(r"^@@ -0,0 \+1(,\d+)? @@")
MANIFEST = re.compile(r"(^|/)Package(@swift-[^/]+)?\.swift$")
HEADER_LINE = re.compile(r"\+(// SPDX-License-Identifier: [\w.+-]+|// Copyright © \d{4} [\w ./-]+|// swiftlint:disable file_length|)")
MANIFEST_HUNK = re.compile(r"^@@ -1,0 \+2(,\d+)? @@")


def needs(path):
    """Return (app, engine) for one changed path."""
    if path in DRIVERS:
        return True, True
    if path in APP_ONLY_DRIVERS:
        return True, False
    if path.startswith("Packages/"):
        if DOCS_UNDER_PACKAGES.match(path) and not BUNDLED.search(path):
            return False, False
        return True, True
    if path.startswith("App/"):
        return True, False
    return False, False


def header_only(diff):
    """The Swift files of a `git diff --unified=0` whose only change is the licence header added at the top."""
    found = set()
    for section in re.split(r"^diff --git ", diff, flags=re.MULTILINE)[1:]:
        lines = section.split("\n")
        if lines[-1] == "":
            lines.pop()
        # Exactly: the names, `index`, `---`, `+++`, one hunk. A mode change, a new, deleted or binary file has other lines.
        if len(lines) < 6 or not lines[1].startswith("index ") or not lines[2].startswith("--- a/"):
            continue
        path = lines[2][len("--- a/"):].removesuffix("\t")  # git ends a name that holds a space with a tab
        if lines[3].removesuffix("\t") != f"+++ b/{path}" or not path.endswith(".swift"):
            continue
        hunk = MANIFEST_HUNK if MANIFEST.search(path) else TOP_HUNK
        if hunk.match(lines[4]) and all(HEADER_LINE.fullmatch(line) for line in lines[5:]):
            found.add(path)
    return found


def header_only_since(base):
    """`header_only` of this checkout against `origin/<base>`; empty without a base or when git fails."""
    if not base:
        return set()
    command = ["git", "-c", "core.quotePath=false", "-c", "diff.noprefix=false", "-c", "diff.mnemonicPrefix=false", "diff",
               "--no-ext-diff", "--no-textconv", "--no-color", "--no-renames", "--unified=0", f"origin/{base}...HEAD"]
    result = subprocess.run(command, capture_output=True, check=False)
    if result.returncode != 0:
        return set()
    return header_only(result.stdout.decode("utf-8", errors="replace"))


def classify(paths, unchanged=frozenset()):
    """Return (app, engine) for a whole change: a job runs if any path needs it. `unchanged`: paths that need none."""
    app = engine = False
    for path in paths:
        if not path or path in unchanged:  # a blank line; a space may belong to a file name, so nothing is trimmed
            continue
        a, e = needs(path)
        app, engine = app or a, engine or e
    return app, engine


def main(stdin=sys.stdin):
    app, engine = classify(stdin.read().splitlines(), header_only_since(os.environ.get("BASE_REF")))
    print(f"app={'true' if app else 'false'}")
    print(f"engine={'true' if engine else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
