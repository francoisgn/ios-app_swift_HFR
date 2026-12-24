#!/usr/bin/env python3
"""The nightly iOS 27 run of dev-swift (.github/workflows/nightly-ios27.yml, #1149): what a night is worth, and who is told.

  nightly_ios27.py plan             -> `run=true|false` for $GITHUB_OUTPUT: false when a scheduled night finds its commit already judged
  nightly_ios27.py simulator        -> the simulator the App job of ci.yml picks (`simctl list devices --json` on stdin)
  nightly_ios27.py run <command...> -> runs a build or test command; when it fails by itself, writes `failures=[...]` and `red=true` to
                                       $GITHUB_OUTPUT, or `red=false` when its output names no failed test and no build error
  nightly_ios27.py report           -> judges the finished run, writes the job summary and, when it is due, the one issue

A run is judged from the jobs GitHub lists for it (the same reading for tonight and for the nights before), never from a
job's conclusion alone: a step stopped at its time limit reads `failure`, exactly like a failed test.
  green    both test jobs succeeded
  red      a test job ran its RED_STEP, a step that only runs on the `red=true` above
  done     the plan found this commit already judged: nothing ran
  lost     no red, and a test job got no machine, or stopped before a result (stall, time limit, cancel): infrastructure
  unknown  anything else, such as a command that failed without naming a failure (UNNAMED_STEP); never read as green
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
WORKFLOW = "nightly-ios27.yml"
BRANCH = "dev-swift"
# Names the workflow uses (scripts/tests/test_nightly_ios27.py holds the two together).
TEST_JOBS = ("Nightly: HFRKit tests (macOS) + iOS 27 build", "Nightly: app build + tests (iOS 27 simulator)")
PLAN_JOB, REPORT_JOB = "Nightly: plan", "Nightly: report"
DONE_STEP = "This commit is already judged"
RED_STEP, UNNAMED_STEP = "Red: the log names the failures", "Unknown: failed without a named failure"
NIGHTS = 3  # nights in a row without a result before the issue says so, then again every NIGHTS nights
BOT = "github-actions[bot]"
MARKER = re.compile(r"^<!-- nightly-ios27: (red|green|lost) -->$", re.M)
TITLE = "[SwiftHFR] The nightly iOS 27 run needs attention"
LABELS = ["type: bug", "priority: high", "difficulty: medium", "area: ci", "origin: infra", "status: needs-triage"]
MAX_FAILURES, MAX_NAME = 40, 200

ANSI = re.compile(r"\x1b\[[0-9;]*m")
FAILURES = (
    re.compile(r"✘ Test (?!run with )(.+?)(?: with \d+ test cases?)? (?:recorded an issue|failed after)\b"),  # Swift Testing
    re.compile(r"Test [Cc]ase '(.+?)' failed\b"),                                               # XCTest
    re.compile(r"(Restarting after unexpected exit, crash, or test timeout in .+?)(?:;|$)"),   # xcodebuild
    re.compile(r"^\S*?([^/\s]+:\d+:\d+: (?:fatal )?error: .+)"),                                # compiler
    re.compile(r"^(error: link command failed.*|.*an out-of-date resolved file was detected)"),  # linker, package pins
    re.compile(r"^\*\* ((?:TEST )?BUILD FAILED) \*\*"),
)


# ---- the macOS jobs

def failures_in(lines):
    """The failed tests and build errors an xcodebuild or swift log names, each once, in order."""
    found = {}
    for line in lines:
        line = ANSI.sub("", line).rstrip()
        for pattern in FAILURES:
            if match := pattern.search(line):
                found[match.group(1).strip()[:MAX_NAME]] = True
                break
    return list(found)


def write_output(**values):
    with open(os.environ.get("GITHUB_OUTPUT") or os.devnull, "a", encoding="utf-8") as handle:
        handle.writelines(f"{key}={value}\n" for key, value in values.items())


def run(command):
    """Runs `command`, its output shown as it comes. Its exit status is kept; a stop asked by the runner (the step's time limit, a
    cancelled run) or a command killed by a signal is no result, so it writes no output."""
    child = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    stopped = []

    def stop(number, _frame):
        stopped.append(number)
        child.terminate()

    for number in (signal.SIGINT, signal.SIGTERM):
        signal.signal(number, stop)
    lines = []
    for raw in child.stdout:
        sys.stdout.buffer.write(raw)
        sys.stdout.buffer.flush()
        lines.append(raw.decode(errors="replace"))
    status = child.wait()
    failures = failures_in(lines) if status or stopped else []
    if stopped or status < 0:
        print(f"::warning title=Nightly iOS 27::stopped before its end; {len(failures)} failure(s) named until then.")
        return 1
    if status:
        write_output(red="true" if failures else "false", failures=json.dumps(failures[:MAX_FAILURES]))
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
    if steps.get(UNNAMED_STEP) == "success":
        return "unknown", "the command failed, but its log names no failed test and no build error"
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
            print(f"::warning title=Nightly iOS 27::history unreadable ({type(error).__name__}): the tests run.")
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
    text += f"\n\n<!-- nightly-ios27: {state} -->"
    if issue:
        if state == "green" and last_state(issue) == "green":
            return
        api(f"issues/{issue['number']}/comments", "POST", {"body": text})
        print(f"commented on #{issue['number']}")
    elif state != "green":
        summary = ("### Summary\n\nThe nightly iOS 27 run needs someone to look at it: no required PR check replaces it once the PR checks "
                   "leave Xcode 27 (#954). Who reads this issue, and by when: docs/agents/ORCHESTRATION.md, « Nightly iOS 27 run ». Later "
                   "nights comment here; close it when the cause is fixed.\n\n")
        issue = api("issues", "POST", {"title": TITLE, "body": summary + text, "labels": LABELS})
        print(f"opened #{issue['number']}")


def report():
    env = os.environ
    for _ in range(6):  # the last job may still be closing on GitHub's side
        jobs = jobs_of(env["GITHUB_RUN_ID"])
        if all(j.get("status") == "completed" for j in jobs if j["name"] in TEST_JOBS):
            break
        time.sleep(10)
    state, tests = judge(jobs)
    ref = re.sub(r"[^\w./-]", "_", env["GITHUB_REF_NAME"])
    where = f"`{ref}` at {env['GITHUB_SHA']}, [run]({env['GITHUB_SERVER_URL']}/{env['GITHUB_REPOSITORY']}/actions/runs/{env['GITHUB_RUN_ID']})"
    lines = [f"**{state.capitalize()}**: {where}", ""]
    for (name, (_, why)), variable in zip(tests.items(), ("ENGINE_FAILURES", "APP_FAILURES")):
        lines.append(f"- {name}: {why}")
        if names := named(variable):
            lines += ["", "```text", *names, "```", ""]
    text = "\n".join(lines).rstrip()
    with open(env.get("GITHUB_STEP_SUMMARY") or os.devnull, "a", encoding="utf-8") as handle:
        handle.write(text + "\n")
    print(text)
    if state == "red" or (state == "green" and ref == BRANCH):
        tell(state, text)
    elif state in ("lost", "unknown"):
        print(f"::warning title=Nightly iOS 27::no result ({state}): not a red test.")
        if env["GITHUB_EVENT_NAME"] == "schedule" and (nights := lost_nights()) % NIGHTS == 0:
            tell("lost", f"**No iOS 27 result for {nights} nights in a row.** This is lost coverage, not a red test.\n\n{text}")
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
