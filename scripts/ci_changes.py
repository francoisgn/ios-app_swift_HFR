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

  git -c core.quotePath=false diff --no-renames --name-only origin/dev-swift...HEAD | python3 scripts/ci_changes.py
"""
import re
import sys

# The files that change what the macOS jobs run, so a change to one is verified by running them.
DRIVERS = (
    ".github/workflows/ci.yml",
    ".github/workflows/ci-scope.yml",
    "scripts/ci_scope.py",
    "scripts/ci_changes.py",
)
APP_ONLY_DRIVERS = (".github/flaky-tests.txt", "scripts/flaky_tests.py")
DOCS_UNDER_PACKAGES = re.compile(r"^Packages/.*\.md$", re.IGNORECASE)
BUNDLED = re.compile(r"/Resources/")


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


def classify(paths):
    """Return (app, engine) for a whole change: a job runs if any path needs it."""
    app = engine = False
    for path in paths:
        if not path:  # a blank line; a space may belong to a file name, so nothing is trimmed
            continue
        a, e = needs(path)
        app, engine = app or a, engine or e
    return app, engine


def main(stdin=sys.stdin):
    app, engine = classify(stdin.read().splitlines())
    print(f"app={'true' if app else 'false'}")
    print(f"engine={'true' if engine else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
