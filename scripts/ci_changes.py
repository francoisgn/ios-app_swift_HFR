#!/usr/bin/env python3
"""Does a PR's change need the macOS jobs? The `Detect app changes` job of ci.yml asks (#1106, #1111).

Reads the changed paths (one per line, `git diff --name-only`) on stdin and prints, for $GITHUB_OUTPUT:
  app=true|false     the app build and tests (`App build + tests`);
  engine=true|false  the engine's macOS tests and iOS build.
A path under `App/` or `Packages/`, or one of the files that drive those jobs, needs them, except:
  - Markdown under `Packages/` (`ENGINE.md`, `CHANGELOG.md`, fixture READMEs) needs neither: no target compiles or reads
    it, and the `Docs consistency` job checks it on Linux. Markdown in a `Resources/` folder of a package is bundled, so
    it keeps the rule, as does Markdown under `App/`, since the app bundles some of its text;
  - the engine's tests and fixtures, `engine.json` and `VERSION` need the engine job only: the app builds none of them.
    The captured pages (`CAPTURES`) keep both: the app's own tests read them from the source tree;
  - `.github/workflows/ci.yml` needs a job only when that job's definition, or that of a job it needs, differs between
    the two files given by --base-workflow and --head-workflow, or when a workflow-level key that jobs inherit does
    (`INHERITED`). This script and `ci_scope.py` need neither: the
    `Fixture tooling tests` job tests them on Linux.
It fails open: a workflow it is not given, cannot read or does not understand counts as a change of both jobs.
Paths must be unquoted (`git -c core.quotePath=false diff`); one that git still quotes (a quote, a backslash or a control
character in its name) counts as a change of both jobs.

A Swift file that only gains the licence header at its very top (in a package manifest, after its first line, the tools
version) starts neither job (#1173): the compiler sees the same code, and the Linux jobs still build and test the engine
and lint every file. No other comment counts as one, since some app tests read comments. That is read from the diff with `origin/$BASE_REF`; without a base, or when git
fails or prints anything unexpected, the file counts as changed.

  git show origin/dev-swift:.github/workflows/ci.yml > /tmp/base-ci.yml
  git -c core.quotePath=false diff --no-renames --name-only origin/dev-swift...HEAD | BASE_REF=dev-swift \\
    python3 scripts/ci_changes.py --base-workflow /tmp/base-ci.yml --head-workflow .github/workflows/ci.yml
"""
import argparse
import os
import re
import subprocess
import sys

WORKFLOW = ".github/workflows/ci.yml"
APP_JOB, ENGINE_JOB = "app", "engine-apple"
# The files that change what the macOS jobs run, so a change to one is verified by running them.
DRIVERS = (".github/workflows/ci-scope.yml", "scripts/select_xcode26.sh")
APP_ONLY_DRIVERS = (".github/flaky-tests.txt", "scripts/flaky_tests.py", ".github/app-test-shards.txt", "scripts/app_test_shards.py",
                    "scripts/ios26_simulator.py")
DOCS_UNDER_PACKAGES = re.compile(r"^Packages/.*\.md$", re.IGNORECASE)
BUNDLED = re.compile(r"/Resources/")
CAPTURES = "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/"
ENGINE_ONLY = re.compile(r"^Packages/HFRKit/(Tests/.*|engine\.json|VERSION)$")
# A pure insertion before line 1, or after it in a package manifest.
TOP_HUNK = re.compile(r"^@@ -0,0 \+1(,\d+)? @@")
MANIFEST = re.compile(r"(^|/)Package(@swift-[^/]+)?\.swift$")
HEADER_LINE = re.compile(r"\+(// SPDX-License-Identifier: [\w.+-]+|// Copyright © \d{4} [\w ./-]+|// swiftlint:disable file_length|)")
MANIFEST_HUNK = re.compile(r"^@@ -1,0 \+2(,\d+)? @@")

# The workflow-level keys that change what a job does; `name`, `on` and `concurrency` do not.
INHERITED = ("env", "defaults", "permissions")
WORKFLOW_LEVEL = "<workflow>"  # their text in the result of job_blocks; no job id can hold a `<`
TOP_KEY = re.compile(r"^([A-Za-z-]+):(?:\s|$)")
# An anchor (any name) or an alias where a YAML value starts, after a tag or not: it can carry the text of one job into another.
ALIAS = re.compile(r"(?:^\s*|[:,\[{?-]\s*)(?:!\S*\s+)?(?:&[^\s&]|\*[\w-])")
# A literal that keeps its trailing blank lines (`|+`): they are dropped from the end of a block here.
KEEPS_BLANK_LINES = re.compile(r"[:-]\s+(?:!\S*\s+)?[|>][0-9]?\+[0-9]?\s*(?:#.*)?$")
JOB_HEADER = re.compile(r"^  ([A-Za-z_][A-Za-z0-9_-]*):\s*(?:#.*)?$")
NEEDS = re.compile(r"^    needs:[ \t]*(.*)$", re.M)
JOB_KEY = re.compile(r"^    (?:[A-Za-z-]+:(?:\s|$)|- )")
JOB_ID = re.compile(r"[A-Za-z_][A-Za-z0-9_-]*")


def job_blocks(text):
    """{job id: its lines} of a workflow, plus the lines of the INHERITED keys under WORKFLOW_LEVEL. The standard library
    has no YAML parser: jobs are cut at their headers, the keys indented by two spaces under `jobs:`. A comment at that
    indent or less belongs to no job. Lines are kept as they are: a space after a `\\` breaks a shell command. A layout
    this reader does not know raises ValueError."""
    blocks, job, top, seen = {WORKFLOW_LEVEL: []}, None, None, set()
    for number, line in enumerate(text.split("\n"), 1):
        stripped = line.strip()
        indent = len(line) - len(line.lstrip(" "))
        if stripped.startswith("#") and (indent == 0 or (indent <= 2 and top not in INHERITED)):
            continue  # in an inherited key, such a line can be the text of a literal
        if not stripped.startswith("#") and (ALIAS.search(line) or KEEPS_BLANK_LINES.search(line)):
            raise ValueError(f"line {number}: an alias, an anchor or a `|+` literal: {line!r}")
        if stripped and indent == 0:
            key = TOP_KEY.match(line)
            if not key or key[1] in seen or (key[1] == "jobs" and not re.match(r"jobs:\s*(#.*)?$", line)):
                raise ValueError(f"line {number}: not a workflow key: {line!r}")
            top, job = key[1], None
            seen.add(top)
        if top != "jobs":
            if top in INHERITED:
                blocks[WORKFLOW_LEVEL].append(line)
        elif indent == 0 and stripped:
            continue
        elif stripped and indent <= 2:
            header = JOB_HEADER.match(line)
            if not header or header[1] in blocks:
                raise ValueError(f"line {number}: not a job header: {line!r}")
            job = header[1]
            blocks[job] = []
        elif job is not None:
            if stripped and indent <= 4 and not stripped.startswith("#") and not JOB_KEY.match(line):
                raise ValueError(f"line {number}: not a key of a job: {line!r}")
            if stripped and indent > 4 and not any(kept.strip() for kept in blocks[job]):
                raise ValueError(f"line {number}: a job not indented by four spaces")
            blocks[job].append(line)
        elif stripped:
            raise ValueError(f"line {number}: text before the first job")
    return {name: "\n".join(lines).strip("\n") for name, lines in blocks.items()}


def needed(block):
    """The job ids of a block's `needs:`, written as `a`, `[a, b]` or a list of `- a` lines."""
    found = list(NEEDS.finditer(block))
    if not found:
        return []
    value = re.sub(r"(^|\s+)#.*$", "", found[0][1]).strip()
    if value.startswith("[") and value.endswith("]"):
        names = [name.strip() for name in value[1:-1].split(",")]
    elif value:
        names = [value]
    else:
        names = []
        for line in block[found[0].end():].split("\n")[1:]:
            if not line.strip() or line.strip().startswith("#"):
                continue
            item = re.match(r"^ {4,}-\s+(\S+)\s*(?:#.*)?$", line)
            if item:
                names.append(item[1])
            elif JOB_KEY.match(line) and not line.startswith("    -"):
                break  # the next key of the job
            else:
                raise ValueError(f"`needs:` not understood: {line!r}")
    if len(found) > 1 or not names or not all(JOB_ID.fullmatch(name) for name in names):
        raise ValueError(f"`needs:` not understood: {found[0][0]!r}")
    return names


def definition(blocks, job):
    """{job id: block} of `job` and of every job it needs, directly or not, with the workflow-level keys."""
    found, todo = {WORKFLOW_LEVEL: blocks[WORKFLOW_LEVEL]}, [job]
    while todo:
        name = todo.pop()
        if name in found:
            continue
        if name not in blocks:
            raise ValueError(f"no job `{name}`")
        found[name] = blocks[name]
        todo += needed(blocks[name])
    return found


def workflow_needs(base_path, head_path):
    """(app, engine) for a change to ci.yml: does the definition of each macOS job differ between the two files?"""
    try:
        if not base_path or not head_path:
            raise ValueError("--base-workflow and --head-workflow not given")
        blocks = []
        for path in (base_path, head_path):
            with open(path, encoding="utf-8", newline="") as file:  # a CR is a change
                blocks.append(job_blocks(file.read()))
        base, head = blocks
        return tuple(definition(base, job) != definition(head, job) for job in (APP_JOB, ENGINE_JOB))
    except (OSError, ValueError) as error:  # UnicodeDecodeError is a ValueError
        print(f"::warning title=Detect app changes::ci.yml not compared ({error}): both macOS jobs run.", file=sys.stderr)
        return True, True


def needs(path):
    """Return (app, engine) for one changed path other than ci.yml."""
    if path in DRIVERS or path.startswith('"'):
        return True, True
    if path in APP_ONLY_DRIVERS:
        return True, False
    if path.startswith("Packages/"):
        if DOCS_UNDER_PACKAGES.match(path) and not BUNDLED.search(path):
            return False, False
        if ENGINE_ONLY.match(path) and not path.startswith(CAPTURES):
            return False, True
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


def classify(paths, base_workflow=None, head_workflow=None, *, unchanged=frozenset()):
    """Return (app, engine) for a whole change: a job runs if any path needs it. `unchanged`: paths that need none."""
    app = engine = False
    for path in paths:
        if not path or path in unchanged:  # a blank line; a space may belong to a file name, so nothing is trimmed
            continue
        a, e = workflow_needs(base_workflow, head_workflow) if path == WORKFLOW else needs(path)
        app, engine = app or a, engine or e
    return app, engine


def main(argv=None, stdin=sys.stdin):
    parser = argparse.ArgumentParser(description="Which macOS jobs does a change need? (paths on stdin)")
    parser.add_argument("--base-workflow", help="ci.yml of the base branch")
    parser.add_argument("--head-workflow", help="ci.yml of the change")
    args = parser.parse_args(argv)
    app, engine = classify(stdin.read().splitlines(), args.base_workflow, args.head_workflow,
                           unchanged=header_only_since(os.environ.get("BASE_REF")))
    print(f"app={'true' if app else 'false'}")
    print(f"engine={'true' if engine else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
