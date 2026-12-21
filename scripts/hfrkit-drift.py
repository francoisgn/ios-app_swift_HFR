#!/usr/bin/env python3
"""Version and drift of the HFRKit core (Packages/HFRKit/ENGINE.md).

`check --base <ref>`: a change that touches the core without a line in Packages/HFRKit/CHANGELOG.md fails; so does a
VERSION that is not `X.Y.Z`, differs from `engine.json`'s `version` or has no section in the changelog. Run by the `Docs consistency` job of ci.yml.

`report --downstream <ref> [--upstream <ref|tag>]`: compares the core of the downstream fork, file by file, with the
version it claims (default upstream: the tag `hfrkit-v<claimed version>`), and prints Markdown. Each file is `ok`,
`declared` (a deviation of the downstream's engine.json), `drift` (differs and not declared) or `local` (outside the
core); declared deviations that no longer differ are listed as stale. `--fail-on-drift` exits 1 when drift > 0.

Paths in engine.json are relative to Packages/HFRKit; a directory entry covers everything below it, and the longest
matching entry wins (so `Sources/HFRModels/Theme` in `local` beats `Sources/HFRModels` in `core`). Standard library only.
"""
import argparse
import fnmatch
import json
import re
import subprocess
import sys
from pathlib import Path

PACKAGE = "Packages/HFRKit"
ENGINE_JSON = f"{PACKAGE}/engine.json"
VERSION_FILE = f"{PACKAGE}/VERSION"
CHANGELOG = f"{PACKAGE}/CHANGELOG.md"
SEMVER = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
TAG_PREFIX = "hfrkit-v"


def git(repo, *args, check=True):
    result = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True, check=False)
    if check and result.returncode != 0:
        raise SystemExit(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result


def read_at(repo, ref, path):
    """The text of `path` at `ref`, or the working tree when `ref` is None; None when it does not exist."""
    if ref is None:
        file = Path(repo) / path
        return file.read_text(encoding="utf-8") if file.exists() else None
    result = git(repo, "show", f"{ref}:{path}", check=False)
    return result.stdout if result.returncode == 0 else None


def load_engine(text, origin):
    try:
        engine = json.loads(text)
    except json.JSONDecodeError as error:
        raise SystemExit(f"{origin}: not JSON ({error})")
    for key in ("core", "local", "meta"):
        if not isinstance(engine.get(key), list):
            raise SystemExit(f"{origin}: `{key}` must be a list of paths")
    deviations = engine.setdefault("deviations", [])
    for item in deviations:
        if not isinstance(item, dict) or not item.get("path") or item.get("kind") not in ("removed", "modified", "added"):
            raise SystemExit(f"{origin}: each deviation needs a `path` and a `kind` of removed, modified or added: {item}")
        if not item.get("reason") or not item.get("ref"):
            raise SystemExit(f"{origin}: deviation {item['path']} needs a `reason` and a `ref`")
    return engine


def covers(entry, path):
    entry = entry.rstrip("/")
    if any(char in entry for char in "*?["):
        return fnmatch.fnmatchcase(path, entry)
    return path == entry or path.startswith(entry + "/")


def classify(engine, path):
    """`core`, `local`, `meta` or `outside` for a path relative to Packages/HFRKit: the longest matching entry wins."""
    best, best_length = "outside", -1
    for scope in ("core", "local", "meta"):
        for entry in engine[scope]:
            if covers(entry, path) and len(entry) > best_length:
                best, best_length = scope, len(entry)
    return best


def relative(path):
    return path[len(PACKAGE) + 1:] if path.startswith(PACKAGE + "/") else None


def check(args):
    repo = args.repo
    engine_text = read_at(repo, None, ENGINE_JSON)
    if engine_text is None:
        print(f"FAIL: {ENGINE_JSON} is missing")
        return 1
    engine = load_engine(engine_text, ENGINE_JSON)
    failures = []
    version = (read_at(repo, None, VERSION_FILE) or "").strip()
    if not SEMVER.match(version):
        failures.append(f"{VERSION_FILE} must hold one line X.Y.Z, found {version!r}")
    elif engine.get("version") != version:
        failures.append(f"{ENGINE_JSON} claims {engine.get('version')!r}, {VERSION_FILE} says {version!r}")
    changelog = read_at(repo, None, CHANGELOG) or ""
    if not re.search(r"^## \[Unreleased\]", changelog, re.MULTILINE):
        failures.append(f"{CHANGELOG} has no `## [Unreleased]` section")
    if SEMVER.match(version) and not re.search(rf"^## \[{re.escape(version)}\]", changelog, re.MULTILINE):
        failures.append(f"{CHANGELOG} has no `## [{version}]` section for {VERSION_FILE}")

    changed = git(repo, "diff", "--name-only", f"{args.base}...HEAD").stdout.split()
    core = []
    for path in changed:
        inner = relative(path)
        # A Markdown file under the core (a fixture MANIFEST) is documentation: it needs no CHANGELOG line.
        if inner is not None and classify(engine, inner) == "core" and not inner.endswith(".md"):
            core.append(inner)
    if core and CHANGELOG not in changed and args.head_ref.startswith("dependabot/"):
        print(f"NOTE: {args.head_ref} is Dependabot's, which cannot add a line: the release PR adds it (ENGINE.md §Changelog)")
    elif core and CHANGELOG not in changed:
        failures.append(
            f"{len(core)} file(s) of the HFRKit core changed without a line in {CHANGELOG} "
            f"(ENGINE.md §Changelog): " + ", ".join(sorted(core)[:10]) + (" …" if len(core) > 10 else "")
        )
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}")
        return 1
    print(f"OK: HFRKit {version}; {len(core)} core file(s) changed since {args.base}")
    return 0


def tree(repo, ref):
    """{path relative to Packages/HFRKit: blob sha} at `ref`."""
    output = git(repo, "ls-tree", "-r", ref, "--", PACKAGE).stdout
    files = {}
    for line in output.splitlines():
        meta, path = line.split("\t", 1)
        files[relative(path)] = meta.split()[2]
    return files


def declared(deviations, path):
    return next((item for item in deviations if covers(item["path"], path)), None)


def report(args):
    repo = args.repo
    down_text = read_at(repo, args.downstream, ENGINE_JSON)
    if down_text is None:
        claimed, deviations = None, []
    else:
        down_engine = load_engine(down_text, f"{args.downstream}:{ENGINE_JSON}")
        claimed, deviations = down_engine.get("version"), down_engine["deviations"]
    upstream = args.upstream or (f"{TAG_PREFIX}{claimed}" if claimed else None)
    if upstream is None:
        raise SystemExit(f"{args.downstream} has no {ENGINE_JSON}: pass --upstream")
    # The scope is the upstream's (the source of truth); a tag older than engine.json reads the working tree's.
    scope_text = read_at(repo, upstream, ENGINE_JSON) or read_at(repo, None, ENGINE_JSON)
    if scope_text is None:
        raise SystemExit(f"no {ENGINE_JSON} at {upstream} nor in the working tree")
    engine = load_engine(scope_text, ENGINE_JSON)

    up_files, down_files = tree(repo, upstream), tree(repo, args.downstream)
    rows = {"ok": [], "declared": [], "drift": [], "local": []}
    for path in sorted(set(up_files) | set(down_files)):
        scope = classify(engine, path)
        if scope == "meta":
            continue
        if scope != "core":
            rows["local"].append((path, ""))
            continue
        up, down = up_files.get(path), down_files.get(path)
        if up == down:
            rows["ok"].append((path, ""))
            continue
        kind = "removed" if down is None else "added" if up is None else "modified"
        deviation = declared(deviations, path)
        if deviation:
            rows["declared"].append((path, f"{kind}; {deviation['reason']} ({deviation['ref']})"))
        else:
            rows["drift"].append((path, kind))
    stale = [
        item["path"] for item in deviations
        if not any(covers(item["path"], path) for path, _ in rows["declared"])
    ]

    print(f"## HFRKit drift: `{args.downstream}` against `{upstream}`\n")
    print(f"Claimed version: **{claimed or 'none (no engine.json)'}**\n")
    print("| Class | Files |\n|---|---|")
    for name, items in rows.items():
        print(f"| `{name}` | {len(items)} |")
    for name in ("drift", "declared"):
        if rows[name]:
            print(f"\n### `{name}`\n\n| File | Detail |\n|---|---|")
            for path, detail in rows[name]:
                print(f"| `{path}` | {detail} |")
    if stale:
        print("\n### Stale deviations (declared, but the file matches the upstream)\n")
        for path in stale:
            print(f"- `{path}`")
    return 1 if args.fail_on_drift and rows["drift"] else 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--repo", default=".", help="the git repository (default: the current directory)")
    commands = parser.add_subparsers(dest="command", required=True)
    check_parser = commands.add_parser("check", help="a core change needs a CHANGELOG line")
    check_parser.add_argument("--base", required=True, help="the ref the change is compared with (merge base)")
    check_parser.add_argument("--head-ref", default="", help="the PR's branch; a dependabot/* one needs no changelog line")
    report_parser = commands.add_parser("report", help="compare the downstream core with the version it claims")
    report_parser.add_argument("--downstream", required=True, help="the downstream ref, e.g. ezzz/dev-swift")
    report_parser.add_argument("--upstream", help="the upstream ref or tag (default: hfrkit-v<claimed version>)")
    report_parser.add_argument("--fail-on-drift", action="store_true", help="exit 1 when a core file drifts")
    args = parser.parse_args(argv)
    return check(args) if args.command == "check" else report(args)


if __name__ == "__main__":
    sys.exit(main())
