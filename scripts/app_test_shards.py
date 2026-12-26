#!/usr/bin/env python3
"""The shards of the app tests of a PR (#954, #851): .github/app-test-shards.txt gives shards 1 and 2 their suites, the last shard runs the rest.

  app_test_shards.py select <shard>    -> the xcodebuild arguments of that shard, one per line; checks the list first
  app_test_shards.py count <log>       -> how many tests the xcodebuild output says it ran
  app_test_shards.py stalls <log>      -> a warning per test whose main thread stalled (#1191), then how many stalls there were
  app_test_shards.py stalled <n>...    -> the line of the summary that adds up these counts
  app_test_shards.py total <n> <n>...  -> fails unless there is one count per shard and they add up to every test that the
                                          sources declare, less the quarantined ones (.github/flaky-tests.txt)

The last shard is « everything but the listed suites », so together the shards hold each test once, a new suite included. `total` checks
the sum of what really ran, not the names: one test lost and another run twice would cancel out.
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import flaky_tests  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
LIST = ROOT / ".github/app-test-shards.txt"
TESTS = ROOT / "App/SwiftHFRTests"
SHARDS = 3
# A declaration: `@Test` first on its line, after other attributes or not. In a comment or a string it is not first.
DECLARED = re.compile(r"^[ \t]*(?:@\w+(?:\([^)\n]*\))?\s+)*@Test\b", re.M)
RAN = re.compile(r"Test run with (\d+) tests? in \d+ suites? passed")
# A line of App/SwiftHFRTests/Common/MainThreadStall.swift; the simulator's own log may stand before it on the same line.
STALL = re.compile(r"\[main thread stall\] (.+): (\d+)s\s*$", re.M)


def listed(path=LIST):
    """{shard: its suites}; a line that is not understood, or a listed shard without a suite, raises ValueError."""
    found = {shard: [] for shard in range(1, SHARDS)}
    for number, raw in enumerate(path.read_text().splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        match = re.fullmatch(r"(\d+)\s+(\w+)", line)
        if not match or int(match[1]) not in found:
            raise ValueError(f"{path.name}:{number}: expected « <1 to {SHARDS - 1}> <suite> », got {line!r}")
        found[int(match[1])].append(match[2])
    if empty := [shard for shard, suites in found.items() if not suites]:  # with no -only-testing it would run everything
        raise ValueError(f"{path.name}: no suite for shard {empty[0]}")
    return found


def sources(tests=TESTS):
    return [path.read_text() for path in sorted(tests.rglob("*.swift"))]


def problems(path=LIST, tests=TESTS, quarantine=flaky_tests.LIST):
    try:
        names = [name for suites in listed(path).values() for name in suites]
    except ValueError as error:
        return [str(error)]
    text = "\n".join(sources(tests))
    held = {test_id.split("/")[1] for test_id, _ in flaky_tests.entries(quarantine)}
    out = [f"{name}: listed twice" for name in sorted({n for n in names if names.count(n) > 1})]
    out += [f"{name}: holds a quarantined test, take it off the list" for name in names if name in held]
    return out + [f"{name}: no such suite under {tests.name}" for name in names
                  if not re.search(rf"^(?:@.*\s)?(?:final )?(?:struct|class|actor|enum) {name}\b", text, re.M)]


def select(shard, path=LIST, quarantine=flaky_tests.LIST):
    suites = listed(path)
    if shard in suites:
        return [f"-only-testing:SwiftHFRTests/{name}" for name in suites[shard]]
    if shard != SHARDS:
        raise ValueError(f"no shard {shard}")
    return ([f"-skip-testing:SwiftHFRTests/{name}" for names in suites.values() for name in names]
            + [f"-skip-testing:{test_id}" for test_id, _ in flaky_tests.entries(quarantine)])


def expected(tests=TESTS, quarantine=flaky_tests.LIST):
    return sum(len(DECLARED.findall(text)) for text in sources(tests)) - len(flaky_tests.entries(quarantine))


def count(log):
    """The number of tests of the one passed run in `log`; 0 when there is none, or more than one."""
    runs = RAN.findall(log)
    return int(runs[0]) if len(runs) == 1 else 0


def stalls(log):
    """{test: the seconds of each stall of its main thread}, from the lines the waits print."""
    found = {}
    for name, seconds in STALL.findall(log):
        found.setdefault(name, []).append(int(seconds))
    return found


def warnings(found):
    """One annotation per stalled test. A name is text of the log: `%` starts an escape of a workflow command."""
    return [f"::warning title=Main thread stall::{name.replace('%', '%25')}: {', '.join(f'{s} s' for s in seconds)} (#1191)"
            for name, seconds in found.items()]


def stalled(counts):
    """The summary's line; a shard that gave no count is said so, never read as none."""
    known = [int(n) for n in counts if re.fullmatch(r"\d+", n)]
    missing = f"; no count from {len(counts) - len(known)} shard(s)" if len(known) < len(counts) else ""
    return f"Main thread stalls of more than 5 s: {sum(known)}{missing} (#1191). The waits of the split view suites do not count them."


def total(counts, want=None):
    want = expected() if want is None else want
    if len(counts) != SHARDS or not all(re.fullmatch(r"[1-9]\d*", n) for n in counts):
        return f"a shard gave no count: {counts}"
    ran = sum(map(int, counts))
    print(f"{ran} app tests ran ({' + '.join(counts)}); the sources declare {want}, quarantined ones left out.")
    return None if ran == want else (
        f"{ran} tests ran, the sources declare {want}. Either a shard did not run what {LIST.name} gives it, or a `@Test` is written in a "
        "way this script miscounts: under `#if`, first on a line inside a string, or after an attribute with nested parentheses")


def main(argv):
    command, args = (argv[1], argv[2:]) if len(argv) > 1 else ("", [])
    if command == "select" and len(args) == 1 and args[0].isdigit():
        if found := problems():
            print("\n".join(found), file=sys.stderr)
            return 1
        print("\n".join(select(int(args[0]))))
        return 0
    if command == "count" and len(args) == 1:
        print(count(Path(args[0]).read_text(errors="replace")))
        return 0
    if command == "stalls" and len(args) == 1:
        found = stalls(Path(args[0]).read_text(errors="replace"))
        print("\n".join([*warnings(found), str(sum(map(len, found.values())))]))
        return 0
    if command == "stalled" and args:
        print(stalled(args))
        return 0
    if command == "total":
        if error := total(args):
            print(f"::error title=App tests::{error}")
            return 1
        return 0
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
