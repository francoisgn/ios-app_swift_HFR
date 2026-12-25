"""Tests of scripts/nightly_ios27.py (#1149): no network, GitHub is a small fake. nightly_real_jobs.json holds jobs of ci.yml as
GitHub's API listed them in December 2026 (names, conclusions, steps), one per way a macOS job ended."""
import contextlib
import io
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import issue_claims  # noqa: E402
import nightly_ios27 as nightly  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts/nightly_ios27.py"
WORKFLOW = (ROOT / ".github/workflows/nightly-ios27.yml").read_text()
REAL = {job["id"]: job for job in json.loads((Path(__file__).parent / "nightly_real_jobs.json").read_text())}
STALLED, STALLED_AGAIN, UNASSIGNED = REAL[159226648360], REAL[159431345659], REAL[159226648391]
SILENT, CANCELLED, FAILED, GREEN = REAL[159084232261], REAL[158117686760], REAL[159207892877], REAL[154064932604]
ENGINE, APP = nightly.TEST_JOBS


def marked(job, step):
    """`job` as the nightly workflow would list it: ci.yml has no marker step."""
    return {**job, "steps": job["steps"] + [{"name": step, "status": "completed", "conclusion": "success"}]}


RED = marked(FAILED, nightly.RED_STEP)
UNFINISHED = {**GREEN, "status": "in_progress", "conclusion": None}
SKIPPED = {"status": "completed", "conclusion": "skipped", "runner_id": 0, "steps": []}


def run_jobs(engine=GREEN, app=GREEN, done=False, reported=True):
    plan = [{"name": nightly.DONE_STEP, "conclusion": "success" if done else "skipped"}]
    return [{"name": nightly.PLAN_JOB, "status": "completed", "conclusion": "success", "runner_id": 1, "steps": plan},
            {**engine, "name": ENGINE}, {**app, "name": APP},
            {"name": nightly.REPORT_JOB, "status": "completed", "conclusion": "success" if reported else "failure", "steps": []}]


NIGHT_RED, NIGHT_LOST = run_jobs(app=RED), run_jobs(app=UNASSIGNED)
NIGHT_DONE = run_jobs(SKIPPED, SKIPPED, done=True)


class GitHub:
    """The runs, jobs, issues and comments the script reads and writes. Runs are given oldest first; the last is tonight."""

    def __init__(self, *runs, issues=()):
        self.runs = [{"id": n, "status": "completed", "event": "schedule", "head_sha": f"{n:040x}", **extra, "jobs": jobs}
                     for n, (jobs, extra) in enumerate((r if isinstance(r, tuple) else (r, {}) for r in runs), 1)]
        self.issues, self.comments = list(issues), {}

    def api(self, path, method="GET", payload=None):
        if match := re.match(r"actions/runs/(\d+)/jobs", path):
            return {"jobs": self.runs[int(match[1]) - 1]["jobs"]}
        if path.startswith("actions/workflows/nightly-ios27.yml/runs?branch=dev-swift&"):
            sha = re.search(r"head_sha=(\w+)", path)
            return {"workflow_runs": [r for r in reversed(self.runs) if not sha or r["head_sha"] == sha[1]]}
        if match := re.match(r"issues/(\d+)/comments", path):
            comments = self.comments.setdefault(int(match[1]), [])
            if method == "POST":
                comments.append({"user": {"login": nightly.BOT}, **payload})
            return comments
        if path == "issues" and method == "POST":
            self.issues.append({"number": 900 + len(self.issues), "user": {"login": nightly.BOT}, **payload})
            return self.issues[-1]
        if path.startswith("issues?state=open"):
            return self.issues if path.endswith("&page=1") else []
        raise AssertionError(f"unexpected call: {method} {path}")

    def call(self, command, **env):
        tonight = self.runs[-1]
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / "output"
            values = {"GITHUB_RUN_ID": str(tonight["id"]), "GITHUB_SHA": tonight["head_sha"], "GITHUB_EVENT_NAME": tonight["event"],
                      "GITHUB_REF_NAME": "dev-swift", "GITHUB_SERVER_URL": "https://github.com", "GITHUB_REPOSITORY": "o/r",
                      "GITHUB_OUTPUT": str(output), "GITHUB_STEP_SUMMARY": str(Path(folder) / "summary"), **env}
            log = io.StringIO()
            with mock.patch.dict(os.environ, values), mock.patch.object(nightly, "api", self.api), \
                    mock.patch.object(issue_claims, "api", self.api), mock.patch("time.sleep"), contextlib.redirect_stdout(log):
                assert command() == 0
            return output.read_text() if output.exists() else log.getvalue()

    def report(self, **env):
        return self.call(nightly.report, **env)

    def written(self):
        return [c["body"] for comments in self.comments.values() for c in comments]


class JudgeTests(unittest.TestCase):
    def test_the_real_ways_a_job_ended(self):
        for job, state, why in (
                (GREEN, "green", "passed"),
                (UNASSIGNED, "lost", "no machine"),
                # The step stopped by its time limit reads « failure », as a failed test does.
                (STALLED, "lost", "stopped in « Build and test on the simulator (unsigned) »"),
                (STALLED_AGAIN, "lost", "stopped in « Build and test on the simulator (unsigned) »"),
                (SILENT, "lost", "stopped in « Build and test on the simulator (unsigned) »"),
                (CANCELLED, "lost", "stopped in « Build and test on the simulator (unsigned) »"),
                (RED, "red", "failed"),
                (marked(REAL[155811542080], nightly.RED_STEP), "red", "failed"),
                (UNFINISHED, "unknown", "still in_progress")):
            with self.subTest(job["what"], state=state):
                got = nightly.judge_job(job)
                self.assertEqual(got[0], state)
                self.assertIn(why, got[1])

    def test_only_two_passed_jobs_are_green(self):
        self.assertEqual(nightly.judge(run_jobs())[0], "green")
        self.assertEqual(nightly.judge([])[0], "unknown")
        self.assertEqual(nightly.judge(run_jobs()[:2])[0], "unknown")
        self.assertEqual(nightly.judge(run_jobs(app=UNFINISHED))[0], "unknown")
        self.assertEqual(nightly.judge(run_jobs(app={**GREEN, "conclusion": "something_new", "runner_id": 1}))[0], "lost")
        for jobs in (NIGHT_LOST, run_jobs(app=UNFINISHED), run_jobs(engine=SKIPPED)):
            self.assertNotEqual(nightly.judge(jobs)[0], "green")

    def test_a_red_job_counts_whatever_happened_to_the_other(self):
        self.assertEqual(nightly.judge(run_jobs(engine=RED, app=STALLED))[0], "red")
        # Red, then the machine stalled while the job was closing: the job itself reads « cancelled ».
        self.assertEqual(nightly.judge(run_jobs(app={**RED, "conclusion": "cancelled"}))[0], "red")

    def test_done_needs_the_plan_to_say_so(self):
        self.assertEqual(nightly.judge(NIGHT_DONE)[0], "done")
        self.assertEqual(nightly.judge(run_jobs(SKIPPED, SKIPPED))[0], "unknown")  # a run cancelled before its tests


class PlanTests(unittest.TestCase):
    def plan(self, *earlier, **env):
        same = {"head_sha": "a" * 40}
        return GitHub(*((jobs, {**same, **extra}) for jobs, extra in earlier), ([], same)).call(nightly.plan, **env)

    def test_a_judged_commit_is_not_run_again(self):
        for jobs in (run_jobs(), NIGHT_RED):
            self.assertEqual(self.plan((jobs, {})), "run=false\n")
            self.assertEqual(self.plan((jobs, {}), (NIGHT_DONE, {})), "run=false\n")

    def test_everything_else_runs(self):
        self.assertEqual(self.plan(), "run=true\n")
        self.assertEqual(self.plan((NIGHT_LOST, {})), "run=true\n")                     # a lost night is tried again
        self.assertEqual(self.plan((run_jobs(app=UNFINISHED), {})), "run=true\n")
        self.assertEqual(self.plan((run_jobs(app=RED, reported=False), {})), "run=true\n")  # red, but nobody was told
        self.assertEqual(self.plan((run_jobs(), {"head_sha": "b" * 40})), "run=true\n")
        self.assertEqual(self.plan((run_jobs(), {}), GITHUB_EVENT_NAME="workflow_dispatch"), "run=true\n")

    def test_an_unreadable_history_runs(self):
        github = GitHub([])
        github.api = mock.Mock(side_effect=OSError)
        self.assertEqual(github.call(nightly.plan), "run=true\n")


class ReportTests(unittest.TestCase):
    def test_red_opens_one_issue_then_comments(self):
        github = GitHub(NIGHT_RED)
        github.report(APP_FAILURES='["aTest()"]')
        github.report(APP_FAILURES='["anotherTest()"]')
        self.assertEqual(len(github.issues), 1)
        issue = github.issues[0]
        self.assertTrue(issue["body"].startswith("### Summary\n"))
        for expected in ("aTest()", github.runs[0]["head_sha"], "https://github.com/o/r/actions/runs/1", "<!-- nightly-ios27: red -->"):
            self.assertIn(expected, issue["body"])
        for sentence in ("A red night can also come from the machine (a lost network, a simulator or test runner that hangs at launch): the "
                         "names and the end of the log tell.", "Such a night is not tried again by itself: re-run the scheduled run, which "
                         "clears it and comments green here when it passes."):
            self.assertIn(sentence, issue["body"])
        self.assertEqual({label.split(":")[0] for label in issue["labels"]}, {"type", "priority", "difficulty", "area", "origin", "status"})
        self.assertEqual(len(github.written()), 1)
        self.assertIn("anotherTest()", github.written()[0])

    def test_a_failure_without_a_name_is_told_the_same_night(self):
        github = GitHub(NIGHT_RED)
        github.report(APP_RED="true", APP_FAILURES="[]")
        self.assertIn("its log names no test and no build error", github.issues[0]["body"])
        self.assertNotIn("not a red test", github.issues[0]["body"])

    def test_a_red_the_job_list_does_not_show_yet_is_told(self):
        for jobs in (run_jobs(app=FAILED), run_jobs()[:1], []):
            github = GitHub(jobs)
            github.report(APP_RED="true", APP_FAILURES='["aTest()"]')
            self.assertEqual(nightly.MARKER.findall(github.issues[0]["body"]), ["red"])
        github = GitHub([])
        github.report()  # an empty list is waited for, then judged unknown
        self.assertEqual(github.issues, [])

    def test_an_incomplete_job_list_is_read_again(self):
        for early in ([], NIGHT_RED[:1]):
            github = GitHub(NIGHT_RED)
            answers, real = [{"jobs": early}], github.api
            github.api = lambda path, *rest: answers.pop() if answers and path.startswith("actions/runs/") else real(path, *rest)
            github.report()
            self.assertEqual(len(github.issues), 1)

    def test_failures_named_before_a_stop_are_shown(self):
        github = GitHub(NIGHT_LOST, NIGHT_LOST, run_jobs(app=STALLED))
        github.report(APP_FAILURES='["aTest()"]', QUARANTINED_FAILURES='["aFlakyTest()"]')
        for expected in ("had named these failures before that\n\n```text\naTest()", "Quarantined tests, not counted:\n\n```text\naFlakyTest()"):
            self.assertIn(expected, github.issues[0]["body"])

    def test_green_comments_once_on_the_open_issue_and_opens_none(self):
        github = GitHub(run_jobs())
        github.report()
        self.assertEqual((github.issues, github.written()), ([], []))
        github = GitHub(NIGHT_RED)
        github.report()
        github.runs[0]["jobs"] = run_jobs()
        github.report(GITHUB_REF_NAME="some-branch")
        self.assertEqual(github.written(), [])  # another branch says nothing about dev-swift
        github.report()
        github.report()
        self.assertEqual([nightly.MARKER.findall(c) for c in github.written()], [["green"]])
        github.runs[0]["jobs"] = NIGHT_RED
        github.report()
        self.assertEqual(len(github.written()), 2)

    def test_a_red_run_on_demand_for_a_pr_can_leave_the_issue_alone(self):
        for branch, tell, issues in (("a-pr", "false", 0), ("a-pr", "true", 1), ("a-pr", "", 1),
                                     ("dev-swift", "false", 1)):  # its commit then counts as judged: a silent red would hide it
            github = GitHub((NIGHT_RED, {"event": "workflow_dispatch"}))
            log = github.report(GITHUB_REF_NAME=branch, TELL_ISSUE=tell, APP_FAILURES='["aTest()"]')
            self.assertEqual(len(github.issues), issues, (branch, tell))
            self.assertIn("aTest()", log)

    def test_a_marker_someone_else_wrote_is_not_our_issue(self):
        body = "<!-- nightly-ios27: red -->"
        ours = {"number": 5, "user": {"login": nightly.BOT}, "body": body}
        for other in ({**ours, "user": {"login": "someone"}}, {**ours, "pull_request": {}}, {**ours, "body": nightly.TITLE}):
            github = GitHub(NIGHT_RED, issues=[other])
            github.report()
            self.assertEqual((len(github.issues), github.written()), (2, []))
        github = GitHub(NIGHT_RED, issues=[ours])
        github.report()
        self.assertEqual((len(github.issues), len(github.written())), (1, 1))

    def test_lost_nights_are_logged_and_the_third_in_a_row_is_reported(self):
        def nights(*runs):
            github = GitHub(*runs)
            log = github.report()
            self.assertIn("::warning title=Nightly iOS 27::no result", log)
            return len(github.issues)
        lost = NIGHT_LOST
        by_hand = {"event": "workflow_dispatch"}
        self.assertEqual(nights(lost), 0)
        self.assertEqual(nights(lost, lost), 0)
        self.assertEqual(nights(lost, lost, lost), 1)
        self.assertEqual(nights(lost, run_jobs(app=STALLED), run_jobs(app=UNFINISHED)), 1)  # no result, whatever the reason
        self.assertEqual(nights(lost, lost, lost, lost), 0)
        self.assertEqual(nights(*[lost] * 6), 1)
        for result in (run_jobs(), NIGHT_RED, NIGHT_DONE, (run_jobs(), by_hand)):
            self.assertEqual(nights(lost, result, lost, lost), 0)
            self.assertEqual(nights(result, lost, lost), 0)
        self.assertEqual(nights(lost, lost, (lost, by_hand), lost), 1)  # a run by hand is no night
        self.assertEqual(nights(lost, lost, (lost, by_hand)), 0)

    def test_lost_coverage_has_its_own_words(self):
        for third in (NIGHT_LOST, run_jobs(app=UNFINISHED)):
            github = GitHub(NIGHT_LOST, NIGHT_LOST, third)
            github.report()
            body = github.issues[0]["body"]
            self.assertIn("No iOS 27 result for 3 nights in a row", body)
            self.assertNotIn("**Red**", body)
            self.assertNotIn("not a red test", body)
            self.assertEqual(nightly.MARKER.findall(body), ["lost"])

    def test_a_done_night_writes_nothing(self):
        github = GitHub(NIGHT_RED, NIGHT_DONE)
        github.report()
        self.assertEqual((github.issues, github.written()), ([], []))

    def test_names_cannot_leave_their_block(self):
        github = GitHub(NIGHT_RED)
        github.report(APP_FAILURES=json.dumps(["a```\n@someone <!-- nightly-ios27: green -->"] + ["b" * 999] * 99))
        body = github.issues[0]["body"]
        self.assertEqual(body.count("```"), 2)
        self.assertNotIn("\n@someone", body)
        self.assertEqual(nightly.MARKER.findall(body), ["red"])
        self.assertLess(len(body), 60000)
        for broken in ("not json", '{"a": 1}', ""):
            GitHub(NIGHT_RED).report(APP_FAILURES=broken)


class RunTests(unittest.TestCase):
    def run_script(self, code, stop=None):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder) / "output"
            process = subprocess.Popen([sys.executable, SCRIPT, "run", sys.executable, "-uc", code], stdout=subprocess.PIPE,
                                       env={**os.environ, "GITHUB_OUTPUT": str(output)})
            if stop:
                self.assertTrue(process.stdout.readline())  # the command is running
                process.send_signal(stop)
            log = process.communicate(timeout=30)[0].decode()
            return process.returncode, output.read_text() if output.exists() else "", log

    def test_a_command_that_fails_by_itself_is_red_named_or_not(self):
        status, output, _ = self.run_script("print('✘ Test aTest() recorded an issue at A.swift:1:1: x'); exit(65)")
        self.assertEqual((status, output), (65, 'red=true\nfailures=["aTest()"]\n'))
        self.assertEqual(self.run_script("print('?'); exit(70)")[:2], (70, "red=true\nfailures=[]\n"))
        self.assertEqual(self.run_script("print('✘ Test aTest() recorded an issue')")[:2], (0, ""))

    def test_a_stopped_command_gives_no_result(self):
        failing = "import time; print('✘ Test aTest() recorded an issue', flush=True); time.sleep(30)"
        for number in (signal.SIGINT, signal.SIGTERM):
            status, output, log = self.run_script(failing, stop=number)
            self.assertEqual((status, output), (1, 'failures=["aTest()"]\n'))  # named, but not red
            self.assertIn("stopped before its end", log)
        # A command that catches the stop and exits with a status of its own, as xcodebuild may.
        catching = "import signal; signal.signal(15, lambda *_: exit(65)); " + failing
        self.assertEqual(self.run_script(catching, stop=signal.SIGTERM)[:2], (1, 'failures=["aTest()"]\n'))
        self.assertEqual(self.run_script("import os; os.kill(os.getpid(), 9)")[:2], (1, "failures=[]\n"))

    def test_what_names_a_failure(self):
        for line, name in (
                # Lines of real logs (jobs 159207892877, 152765291794, 159207892846), then the formats no log here showed.
                ('✘ Test "Deep nesting does not overflow the stack" failed after 49.914 seconds with 1 issue.', '"Deep nesting does not overflow the stack"'),
                ("2026-12-14 16:26:43.475666+0000 Swi✘ Test aTest(change:layout:) recorded an issue with 2 arguments", "aTest(change:layout:)"),
                ("✘ Test aTest(portrait:tab:) with 6 test cases failed after 9.1 seconds with 1 issue.", "aTest(portrait:tab:)"),
                # Job 155811542080: the test runner died at launch. Then `swift test` on a test that traps (Swift 6.4.4, path shortened).
                ("\tafterALiveChangeAScreenIsPixelIdenticalToOneShownOnTheNewTheme(kind:start:) encountered an error (The test runner hung before establishing connection.)",
                 "afterALiveChangeAScreenIsPixelIdenticalToOneShownOnTheNewTheme(kind:start:) encountered an error (The test runner hung before establishing connection.)"),
                ("error: Process '/usr/libexec/swift/pm/swiftpm-testing-helper --test-bundle-path /x --parallel' exited with unexpected signal code 5",
                 "exited with unexpected signal code 5"),
                ("Swift/ContiguousArrayBuffer.swift:695: Fatal error: Index out of range", "ContiguousArrayBuffer.swift:695: Fatal error: Index out of range"),
                ("  an out-of-date resolved file was detected at /Users/x, which", "an out-of-date resolved file was detected"),
                ("\x1b[31m/Users/r/App/A.swift:3:9: error: cannot find 'x' in scope\x1b[0m", "A.swift:3:9: error: cannot find 'x' in scope"),
                ("Test Case '-[T aTest]' failed (0.1 seconds).", "-[T aTest]"),
                ("Restarting after unexpected exit, crash, or test timeout in T.aTest(); summary will",
                 "Restarting after unexpected exit, crash, or test timeout in T.aTest()"),
                ("** TEST BUILD FAILED **", "TEST BUILD FAILED")):
            self.assertEqual(nightly.failure_in(line), name)
        for line in ("✘ Test run with 11 tests in 9 suites failed after 471.630 seconds with 1 issue.", "✔ Test aTest() passed after 1 seconds.",
                     "✘ Suite T failed after 3.521 seconds with 1 issue.", "** TEST FAILED **", "◇ Test aFailedSave() started.",
                     "2026-12-15 19:04:34 SwiftHFR[1:2] [error] building pipeline took 0.5 seconds", "Test aTest() recorded a known issue at A.swift"):
            self.assertIsNone(nightly.failure_in(line), line)


class WorkflowTests(unittest.TestCase):
    def test_the_names_the_script_reads_are_those_of_the_workflow(self):
        for name in (*nightly.TEST_JOBS, nightly.PLAN_JOB, nightly.REPORT_JOB):
            self.assertEqual(WORKFLOW.count(f'\n    name: "{name}"\n'), 1, name)
        self.assertEqual(WORKFLOW.count(f"- name: {nightly.DONE_STEP}\n"), 1)
        self.assertEqual(WORKFLOW.count(f'- name: "{nightly.RED_STEP}"\n'), 2)

    def test_the_conditions_and_outputs_the_outcome_rests_on(self):
        blocks = dict(re.findall(r"\n  (plan|engine|app|report):\n(.*?)(?=\n  \w+:\n|\Z)", WORKFLOW, re.S))
        own = "github.repository == 'francoisgn/ios-app_swift_HFR'"
        env = "".join(f"          {key}: ${{{{ needs.{job}.outputs.{output} }}}}\n" for key, job, output in (
            ("ENGINE_RED", "engine", "red"), ("ENGINE_FAILURES", "engine", "failures"), ("APP_RED", "app", "red"),
            ("APP_FAILURES", "app", "failures"), ("QUARANTINED_FAILURES", "app", "quarantined")))
        expected = {
            "plan": ["      run: ${{ steps.plan.outputs.run }}\n", "      - id: plan\n",
                     f"      - name: {nightly.DONE_STEP}\n        if: ${{{{ steps.plan.outputs.run == 'false' }}}}\n"],
            "report": ["    needs: [plan, engine, app]\n", f"    if: ${{{{ always() && {own} }}}}\n", env,
                       "          TELL_ISSUE: ${{ inputs.issue }}"],
        }
        for job, second in (("engine", "build"), ("app", "release")):
            expected[job] = [
                "    needs: plan\n", f"    if: ${{{{ !cancelled() && {own} && needs.plan.outputs.run != 'false' }}}}\n",
                *(f"      {out}: ${{{{ steps.tests.outputs.{out} || steps.{second}.outputs.{out} }}}}\n" for out in ("red", "failures")),
                "      - id: tests\n", f"      - id: {second}\n",
                f'      - name: "{nightly.RED_STEP}"\n        if: ${{{{ always() && (steps.tests.outputs.red == \'true\' '
                f"|| steps.{second}.outputs.red == 'true') }}}}\n"]
        expected["app"] += ["        name: Build and test on the simulator (unsigned)\n        timeout-minutes: 85\n",
                            "          list=$(python3 scripts/flaky_tests.py skip)\n          skips=()\n          while IFS= read -r line; do "
                            "if [ -n \"$line\" ]; then skips+=(\"$line\"); fi; done <<< \"$list\"\n",
                            "      quarantined: ${{ steps.quarantine.outputs.failures }}\n",
                            "      - id: quarantine\n        name: Quarantined tests (reported, never blocking, #1571)\n        continue-on-error: true\n"]
        for job, texts in expected.items():
            for text in texts:
                self.assertEqual(blocks[job].count(text), 1, f"{job}: {text}")

    def test_a_run_by_hand_tells_the_issue_unless_asked_not_to(self):
        self.assertRegex(WORKFLOW, r"\n  workflow_dispatch:\n    inputs:\n      issue:\n        description: .+\n        type: boolean\n        default: true\n")

    def test_the_commands_are_those_of_ci(self):
        def commands(name):
            text = re.sub(r"\s*#.*", "", (ROOT / ".github/workflows" / name).read_text()).replace("\\\n", " ")
            # The per-test limit of #1113 is left out on purpose until it is decided for the night (#1149).
            text = re.sub(r"-test-timeouts-enabled YES|-(?:default|maximum)-test-execution-time-allowance \d+", "", text)
            # The night runs the suite in one piece, a PR in shards (#954): only the selection of tests differs.
            text = re.sub(r'"\$\{args\[@\]\}"|\$\{skips\[@\]\+"\$\{skips\[@\]\}"\}', "<selection>", text)
            found = re.findall(r"(?:xcodebuild (?:build|test)|swift test)\b.*?(?=2>&1|\n      +- |\n\n|\Z)", text, re.S)
            return {" ".join(command.split()) for command in found}  # the Linux job repeats `swift test`
        ci = commands("ci.yml")
        # The quarantined tests of a PR have a machine of their own, so a build of their own; at night they use the suite's.
        own = {command for command in ci if command.startswith("xcodebuild build-for-testing ")}
        self.assertEqual((len(ci), len(own)), (6, 1))
        self.assertEqual(commands("nightly-ios27.yml"), ci - own)
        self.assertEqual(len(re.findall(r"nightly_ios27\.py run\s", WORKFLOW)), 5)  # each through the wrapper, with no shell between it and the runner
        self.assertEqual(len(re.findall(r"\bexec python3 \S*nightly_ios27\.py run\s", WORKFLOW)), 5)

    def test_no_job_is_named_like_a_required_check(self):
        rules = (ROOT / ".github/rulesets/dev-swift.json").read_text()
        for name in re.findall(r'^    name: "(.+)"$', WORKFLOW, re.M):
            self.assertNotIn(f'"{name}"', rules)

    def test_only_the_report_writes_and_only_issues(self):
        self.assertEqual(re.findall(r"permissions:.*(?:\n  contents: read\n)?|\S+: write", WORKFLOW),
                         ["permissions:\n  contents: read\n", "permissions: { contents: read, issues: write }"])
        self.assertGreater(WORKFLOW.index("issues: write"), WORKFLOW.index("\n  report:"))
        self.assertNotIn("secrets.", WORKFLOW)
        self.assertNotIn("pull_request", WORKFLOW)

    def test_no_expression_reaches_a_command_line(self):
        for command in re.findall(r"\n      (?:- |  )run: (.*(?:\n {10,}.*)*)", WORKFLOW):
            self.assertNotIn("${{", command)


if __name__ == "__main__":
    unittest.main()
