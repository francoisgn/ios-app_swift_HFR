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
    the two files given by --base-workflow and --head-workflow. This script and `ci_scope.py` need neither: the
    `Fixture tooling tests` job tests them on Linux.
It fails open: a workflow it is not given, cannot read or does not understand counts as a change of both jobs.
Paths must be unquoted (`git -c core.quotePath=false diff`): a quoted non-ASCII path would match no rule.

  git show origin/dev-swift:.github/workflows/ci.yml > /tmp/base-ci.yml
  git -c core.quotePath=false diff --no-renames --name-only origin/dev-swift...HEAD | python3 scripts/ci_changes.py \\
    --base-workflow /tmp/base-ci.yml --head-workflow .github/workflows/ci.yml
"""
import argparse
import re
import sys

WORKFLOW = ".github/workflows/ci.yml"
APP_JOB, ENGINE_JOB = "app", "engine-apple"
# The files that change what the macOS jobs run, so a change to one is verified by running them.
DRIVERS = (".github/workflows/ci-scope.yml",)
APP_ONLY_DRIVERS = (".github/flaky-tests.txt", "scripts/flaky_tests.py")
DOCS_UNDER_PACKAGES = re.compile(r"^Packages/.*\.md$", re.IGNORECASE)
BUNDLED = re.compile(r"/Resources/")
CAPTURES = "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/"
ENGINE_ONLY = re.compile(r"^Packages/HFRKit/(Tests/.*|engine\.json|VERSION)$")

JOB_HEADER = re.compile(r"^  ([A-Za-z_][A-Za-z0-9_-]*):\s*(?:#.*)?$")
NEEDS = re.compile(r"^    needs:[ \t]*(.*)$", re.M)
JOB_KEY = re.compile(r"^    (?:[A-Za-z-]+:(?:\s|$)|- )")
JOB_ID = re.compile(r"[A-Za-z_][A-Za-z0-9_-]*")


def job_blocks(text):
    """{job id: its lines} of a workflow. The standard library has no YAML parser: jobs are cut at their headers, the
    keys indented by two spaces under `jobs:`. A comment at that indent or less belongs to no job. Anything else there
    is a layout this reader does not know: ValueError."""
    blocks, job, inside, seen = {}, None, False, False
    for number, line in enumerate(text.splitlines(), 1):
        stripped = line.strip()
        indent = len(line) - len(line.lstrip(" "))
        if stripped and indent == 0 and not stripped.startswith("#"):
            inside, job = bool(re.match(r"jobs:\s*(#.*)?$", line)), None
            if inside and seen:
                raise ValueError(f"line {number}: a second `jobs:`")
            seen = seen or inside
        elif not inside or (indent <= 2 and stripped.startswith("#")):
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
            if stripped and indent > 4 and not any(blocks[job]):
                raise ValueError(f"line {number}: a job not indented by four spaces")
            blocks[job].append(line.rstrip())
        elif stripped:
            raise ValueError(f"line {number}: text before the first job")
    return {name: "\n".join(lines).strip("\n") for name, lines in blocks.items()}


def needed(block):
    """The job ids of a block's `needs:`, written as `a`, `[a, b]` or a list of `- a` lines."""
    found = list(NEEDS.finditer(block))
    if not found:
        return []
    value = re.sub(r"\s+#.*$", "", found[0][1]).strip()
    if value.startswith("[") and value.endswith("]"):
        names = [name.strip() for name in value[1:-1].split(",")]
    elif value and not value.startswith("#"):
        names = [value]
    else:
        names = []
        for line in block[found[0].end():].splitlines()[1:]:
            item = re.match(r"^ {4,}-\s+(\S+)\s*(?:#.*)?$", line)
            if not item:
                break
            names.append(item[1])
    if len(found) > 1 or not names or not all(JOB_ID.fullmatch(name) for name in names):
        raise ValueError(f"`needs:` not understood: {found[0][0]!r}")
    return names


def definition(blocks, job):
    """{job id: block} of `job` and of every job it needs, directly or not."""
    found, todo = {}, [job]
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
            with open(path, encoding="utf-8") as file:
                blocks.append(job_blocks(file.read()))
        base, head = blocks
        return tuple(definition(base, job) != definition(head, job) for job in (APP_JOB, ENGINE_JOB))
    except (OSError, ValueError) as error:  # UnicodeDecodeError is a ValueError
        print(f"::warning title=Detect app changes::ci.yml not compared ({error}): both macOS jobs run.", file=sys.stderr)
        return True, True


def needs(path):
    """Return (app, engine) for one changed path other than ci.yml."""
    if path in DRIVERS:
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


def classify(paths, base_workflow=None, head_workflow=None):
    """Return (app, engine) for a whole change: a job runs if any path needs it."""
    app = engine = False
    for path in paths:
        if not path:  # a blank line; a space may belong to a file name, so nothing is trimmed
            continue
        a, e = workflow_needs(base_workflow, head_workflow) if path == WORKFLOW else needs(path)
        app, engine = app or a, engine or e
    return app, engine


def main(argv=None, stdin=sys.stdin):
    parser = argparse.ArgumentParser(description="Which macOS jobs does a change need? (paths on stdin)")
    parser.add_argument("--base-workflow", help="ci.yml of the base branch")
    parser.add_argument("--head-workflow", help="ci.yml of the change")
    args = parser.parse_args(argv)
    app, engine = classify(stdin.read().splitlines(), args.base_workflow, args.head_workflow)
    print(f"app={'true' if app else 'false'}")
    print(f"engine={'true' if engine else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
