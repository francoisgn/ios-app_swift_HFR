#!/usr/bin/env python3
"""The nightly runs of dev-swift, one per system: what a night is worth, and who is told.

iOS 27 (nightly-ios27.yml, #1149) unless NIGHTLY_IOS is 26 (nightly-ios26.yml, #1172). Each has its own history and its own issue:
neither ever reads, comments on or answers for the other.

  nightly_ios27.py plan             -> `run=true|false` for $GITHUB_OUTPUT: false when a scheduled night finds its commit already judged
  nightly_ios27.py simulator        -> the simulator the App job of ci.yml picks (`simctl list devices --json` on stdin); iOS 27 only
  nightly_ios27.py run <command...> -> runs a build or test command; writes `red=true` to $GITHUB_OUTPUT when it fails by itself, and
                                       `failures=[...]`, what its output names, also when it is stopped before its end
  nightly_ios27.py report           -> judges the finished run, writes the job summary and, when it is due, the one issue

A run is judged from the jobs GitHub lists for it (the same reading for tonight and for the nights before), never from a
job's conclusion alone: a step stopped at its time limit reads `failure`, exactly like a failed test.
  green    every test job succeeded
  red      a test job ran its RED_STEP, a step that only runs on the `red=true` above, whether the log names a failure or not
  done     the plan found this commit already judged: nothing ran
  lost     no red, and a test job got no machine, or stopped before a result (stall, time limit, cancel): infrastructure
  unknown  anything else, such as jobs that cannot be read; never read as green
"""
import json
import os
import re
import signal
import subprocess
import sys
import textwrap
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from issue_claims import all_comments, api  # noqa: E402  (GitHub REST through GITHUB_TOKEN)

ROOT = Path(__file__).resolve().parent.parent
IOS = os.environ.get("NIGHTLY_IOS", "27")
WORKFLOW = f"nightly-ios{IOS}.yml"
BRANCH = "dev-swift"
# Names the workflow uses (scripts/tests/test_nightly_ios27.py holds the two together).
# Test job -> the prefix of the variables its outputs reach the report in.
VARIABLES = {
    "27": {"Nightly: HFRKit tests (macOS) + iOS 27 build": "ENGINE", "Nightly: app build + tests (iOS 27 simulator)": "APP"},
    "26": {"Nightly: app build + tests (iOS 26 simulator)": "APP"},
}[IOS]
TEST_JOBS = tuple(VARIABLES)
PLAN_JOB, REPORT_JOB = "Nightly: plan", "Nightly: report"
DONE_STEP = "This commit is already judged"
RED_STEP = "Red: the command failed by itself"
NIGHTS = 3  # nights in a row without a result before the issue says so, then again every NIGHTS nights
BOT = "github-actions[bot]"
MARKER = re.compile(rf"^<!-- nightly-ios{IOS}: (red|green|lost) -->$", re.M)
TITLE = f"[SwiftHFR] The nightly iOS {IOS} run needs attention"
WHY = {"27": "no required PR check replaces it once the PR checks leave Xcode 27 (#954)",
       "26": "no PR check runs the whole app suite on iOS 26, the minimum system (#1172)"}[IOS]
LABELS = ["type: bug", "priority: high", "difficulty: medium", "area: ci", "origin: infra", "status: needs-triage"]
MAX_FAILURES, MAX_NAME = 40, 200

ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILURES = (
    re.compile(r"✘ Test (?!run with )(.+?)(?: with \d+ test cases?)? (?:recorded an issue|failed after)\b"),  # Swift Testing
    re.compile(r"Test [Cc]ase '(.+?)' failed\b"),                                               # XCTest
    re.compile(r"(Restarting after unexpected exit, crash, or test timeout in .+?)(?:;|$)"),   # xcodebuild
    re.compile(r"^\S*?([^/\s]+:\d+:\d+: (?:fatal )?error: .+)"),                                # compiler
    re.compile(r"^\s+(\S.* encountered an error \(.+\))"),                                      # xcodebuild: died or hung at launch
    re.compile(r"([^/\s]+:\d+: Fatal error: .+)"),                                             # a trap
    re.compile(r"^error: Process '.*' (exited with unexpected signal code \d+)"),              # swift test: the test process died
    re.compile(r"^(error: link command failed.*|.*an out-of-date resolved file was detected)"),  # linker, package pins
    re.compile(r"^\*\* ((?:TEST )?BUILD FAILED) \*\*"),
)


# ---- the macOS jobs

def failure_in(line):
    """The failed test or build error a line of an xcodebuild or swift log names, or None."""
    line = ANSI.sub("", line).rstrip()
    match = next((match for pattern in FAILURES if (match := pattern.search(line))), None)
    return match and match.group(1).strip()[:MAX_NAME]


def write_output(**values):
    with open(os.environ.get("GITHUB_OUTPUT") or os.devnull, "a", encoding="utf-8") as handle:
        handle.writelines(f"{key}={value}\n" for key, value in values.items())


def run(command):
    """Runs `command`, its output shown as it comes. Its exit status is kept; a stop asked by the runner (the step's time limit, a
    cancelled run) or a command killed by a signal is no result: it writes what was named until then, never `red`."""
    child = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    stopped, found = [], {}

    def write(**values):
        write_output(**values, failures=json.dumps(list(found)[:MAX_FAILURES]))

    def stop(number, _frame):
        if not stopped:  # at once: the runner kills a step a few seconds after it asks it to stop
            write()
        stopped.append(number)
        child.terminate()

    for number in (signal.SIGINT, signal.SIGTERM):
        signal.signal(number, stop)
    for raw in child.stdout:
        sys.stdout.buffer.write(raw)
        sys.stdout.buffer.flush()
        if name := failure_in(raw.decode(errors="replace")):
            found[name] = True
    status = child.wait()
    if stopped or status < 0:
        if not stopped:
            write()
        print(f"::warning title=Nightly iOS {IOS}::stopped before its end; {len(found)} failure(s) named until then.")
        return 1
    if status:
        write(red="true")
    return status


def simulator(devices, workflow=None):
    """Runs the App job's own simulator pick, read from ci.yml, so the night follows the runtime that job settles on (#1147)."""
    workflow = workflow or (ROOT / ".github/workflows/ci.yml").read_text()
    pick = re.search(r"simctl list devices available --json \| python3 -c '\n(.*?)\n\s*'\)", workflow, re.S)
    if not pick:
        sys.exit("no simulator pick found in ci.yml: update nightly_ios27.py with it")
    return subprocess.run([sys.executable, "-c", textwrap.dedent(pick.group(1))], input=devices, text=True).returncode


# ---- what a run is worth

def judge_job(job):
    """(state, why) of one test job, as GitHub's REST API lists it."""
    if job is None:
        return "unknown", "not in the run"
    status, conclusion = job.get("status"), job.get("conclusion")
    if status != "completed":
        return "unknown", f"still {status}"
    if conclusion == "success":
        return "green", "passed"
    if conclusion == "skipped":
        return "unknown", "skipped"
    steps = {step["name"]: step.get("conclusion") for step in job.get("steps") or []}
    if steps.get(RED_STEP) == "success":
        return "red", "failed"
    if not job.get("runner_id"):
        return "lost", "no machine"
    # A stopped step reads `failure` (time limit), `cancelled`, or nothing at all (the machine went silent).
    at = next((name for name, result in steps.items() if result not in ("success", "skipped")), "its last steps")
    return "lost", f"stopped in « {at} » before a result (stall, time limit, cancel or setup error)"


def judge(jobs):
    """(state, {test job: (state, why)}) of a whole run."""
    by_name = {job["name"]: job for job in jobs}
    tests = {name: judge_job(by_name.get(name)) for name in TEST_JOBS}
    states = {state for state, _ in tests.values()}
    plan = by_name.get(PLAN_JOB) or {}
    if any(s["name"] == DONE_STEP and s.get("conclusion") == "success" for s in plan.get("steps") or []) \
            and all((by_name.get(name) or {}).get("conclusion") == "skipped" for name in TEST_JOBS):
        return "done", tests
    return next((state for state in ("red", "unknown", "lost") if state in states), "green"), tests


def jobs_of(run_id):
    return (api(f"actions/runs/{run_id}/jobs?filter=latest&per_page=100") or {}).get("jobs", [])


def earlier_runs(**query):
    """The finished runs of this workflow on dev-swift, newest first, without the current one."""
    extra = "".join(f"&{key}={value}" for key, value in query.items())
    found = (api(f"actions/workflows/{WORKFLOW}/runs?branch={BRANCH}&per_page=50{extra}") or {}).get("workflow_runs", [])
    return [r for r in found if r["status"] == "completed" and r["id"] < int(os.environ["GITHUB_RUN_ID"])]


def already_judged(sha):
    """A finished run gave this commit a result and its report went through (a lost night is tried again)."""
    for past in earlier_runs(head_sha=sha):
        jobs = jobs_of(past["id"])
        reported = any(j["name"] == REPORT_JOB and j.get("conclusion") == "success" for j in jobs)
        if reported and judge(jobs)[0] in ("green", "red"):
            return True
    return False


def plan():
    """Only a scheduled night skips; a run started by hand always runs, and so does one whose history cannot be read."""
    go = True
    if os.environ["GITHUB_EVENT_NAME"] == "schedule":
        try:
            go = not already_judged(os.environ["GITHUB_SHA"])
        except (OSError, KeyError, ValueError) as error:
            print(f"::warning title=Nightly iOS {IOS}::history unreadable ({type(error).__name__}): the tests run.")
    write_output(run="true" if go else "false")
    return 0


def lost_nights():
    """Nights in a row without a result, tonight included: scheduled runs, back to the newest run that had one."""
    count = 1
    for past in earlier_runs():
        if judge(jobs_of(past["id"]))[0] in ("green", "red", "done"):
            break
        count += past["event"] == "schedule"
    return count


# ---- the one issue

def named(variable):
    """The failure list a test job handed over: untrusted text, kept only if it is what `run` writes."""
    try:
        names = json.loads(os.environ.get(variable) or "[]")
    except ValueError:
        return []
    if not isinstance(names, list):
        return []
    # Shown in a fenced block, where no mention, link or markup is live: nothing in a name may close the fence.
    return [re.sub(r"[\x00-\x1f\x7f`]", " ", str(name))[:MAX_NAME] for name in names[:MAX_FAILURES]]


def open_issue():
    """The open issue this workflow wrote, or None: the marker and the author, never the title (anyone can copy a marker)."""
    page = 1
    while batch := api(f"issues?state=open&creator=github-actions%5Bbot%5D&per_page=100&page={page}") or []:
        for issue in batch:
            if "pull_request" not in issue and issue["user"]["login"] == BOT and MARKER.search(issue.get("body") or ""):
                return issue
        page += 1
    return None


def last_state(issue):
    texts = [issue["body"]] + [c.get("body") or "" for c in all_comments(issue["number"]) if c["user"]["login"] == BOT]
    return [found[-1] for text in texts if (found := MARKER.findall(text))][-1]


def tell(state, text):
    """Comments on the open issue, or opens it; a green run only comments, once per return to green."""
    issue = open_issue()
    text += f"\n\n<!-- nightly-ios{IOS}: {state} -->"
    if issue:
        if state == "green" and last_state(issue) == "green":
            return
        api(f"issues/{issue['number']}/comments", "POST", {"body": text})
        print(f"commented on #{issue['number']}")
    elif state != "green":
        summary = (f"### Summary\n\nThe nightly iOS {IOS} run needs someone to look at it: {WHY}. "
                   f"Who reads this issue, and by when: docs/agents/ORCHESTRATION.md, « Nightly iOS {IOS} run ». Later "
                   "nights comment here; close it when the cause is fixed.\n\n"
                   "A red night can also come from the machine (a lost network, a simulator or test runner that hangs at launch): the "
                   "names and the end of the log tell. Such a night is not tried again by itself: re-run the scheduled run, which "
                   "clears it and comments green here when it passes.\n\n")
        issue = api("issues", "POST", {"title": TITLE, "body": summary + text, "labels": LABELS})
        print(f"opened #{issue['number']}")


def report():
    env = os.environ
    for _ in range(6):  # the last job may still be closing on GitHub's side
        jobs = jobs_of(env["GITHUB_RUN_ID"])
        if {j["name"] for j in jobs if j.get("status") == "completed"} >= set(TEST_JOBS):
            break
        time.sleep(10)
    state, tests = judge(jobs)
    # The jobs' own word wins over a list that does not show their red step yet: the next night would read it, and skip a red nobody was told.
    for name, prefix in VARIABLES.items():
        if env.get(f"{prefix}_RED") == "true":
            state, tests[name] = "red", ("red", "failed")
    ref = re.sub(r"[^\w./-]", "_", env["GITHUB_REF_NAME"])
    where = f"`{ref}` at {env['GITHUB_SHA']}, [run]({env['GITHUB_SERVER_URL']}/{env['GITHUB_REPOSITORY']}/actions/runs/{env['GITHUB_RUN_ID']})"
    lines = [f"**{state.capitalize()}**: {where}", ""]

    def show(line, names):
        lines.extend([line, "", "```text", *names, "```", ""] if names else [line])

    for name, (result, why) in tests.items():
        names = named(f"{VARIABLES[name]}_FAILURES")
        if result == "red" and not names:
            why += " by itself, and its log names no test and no build error: read the end of the log"
        elif result == "lost" and names:
            why += "; it had named these failures before that"
        show(f"- {name}: {why}", names)
    if names := named("QUARANTINED_FAILURES"):
        show("- Quarantined tests, not counted:", names)
    text = "\n".join(lines).rstrip()
    with open(env.get("GITHUB_STEP_SUMMARY") or os.devnull, "a", encoding="utf-8") as handle:
        handle.write(text + "\n")
    print(text)
    if state == "red" and ref != BRANCH and env.get("TELL_ISSUE") == "false":
        print(f"::warning title=Nightly iOS {IOS}::red; the nightly issue is not told, as asked for this run by hand.")
    elif state == "red" or (state == "green" and ref == BRANCH):
        tell(state, text)
    elif state in ("lost", "unknown"):
        print(f"::warning title=Nightly iOS {IOS}::no result: {'lost to the infrastructure' if state == 'lost' else 'the run cannot be judged'}.")
        if env["GITHUB_EVENT_NAME"] == "schedule" and (nights := lost_nights()) % NIGHTS == 0:
            tell("lost", f"**No iOS {IOS} result for {nights} nights in a row**: iOS {IOS} is not covered. Tonight's run is below. A test that hangs every "
                         f"night looks the same as a stalled machine: compare the last test started in the logs.\n\n{text}")
    return 0


def main(argv):
    command = argv[1] if len(argv) > 1 else ""
    if command == "run" and len(argv) > 2:
        return run(argv[2:])
    if command == "simulator":
        return simulator(sys.stdin.read())
    if command in ("plan", "report"):
        return {"plan": plan, "report": report}[command]()
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
