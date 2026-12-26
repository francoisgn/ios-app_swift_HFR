"""Tests of the iOS 26 night (#1172): what scripts/nightly_ios27.py does with NIGHTLY_IOS=26, and nightly-ios26.yml. The rest of the
mechanism is shared with the iOS 27 night and tested in test_nightly_ios27.py, whose fake GitHub is used here."""
import importlib.util
import json
import os
import re
import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import test_nightly_ios27 as shared  # noqa: E402

ROOT = shared.ROOT
WORKFLOW = (ROOT / ".github/workflows/nightly-ios26.yml").read_text()
NIGHT27 = shared.WORKFLOW


def load(system):
    """scripts/nightly_ios27.py as a job with this NIGHTLY_IOS runs it."""
    spec = importlib.util.spec_from_file_location(f"nightly_as_ios{system}", shared.SCRIPT)
    module = importlib.util.module_from_spec(spec)
    with mock.patch.dict(os.environ, {"NIGHTLY_IOS": system}):
        spec.loader.exec_module(module)
    return module


nightly = load("26")
APP, = nightly.TEST_JOBS


def run_jobs(app=shared.GREEN, done=False, reported=True):
    plan, _, _, report = shared.run_jobs(done=done, reported=reported)
    return [plan, {**app, "name": APP}, report]


RED, LOST, DONE = run_jobs(shared.RED), run_jobs(shared.UNASSIGNED), run_jobs(shared.SKIPPED, done=True)


class GitHub(shared.GitHub):
    """The fake GitHub, asked by the iOS 26 night: the runs of another workflow are an unexpected call."""

    def api(self, path, method="GET", payload=None):
        if path.startswith("actions/workflows/"):
            assert path.startswith("actions/workflows/nightly-ios26.yml/runs?branch=dev-swift&"), path
            path = path.replace("nightly-ios26.yml", "nightly-ios27.yml")
        return super().api(path, method, payload)

    def call(self, command, **env):
        with mock.patch.object(nightly, "api", self.api):
            return super().call(command, **env)

    def report(self, **env):
        return self.call(nightly.report, **env)


class NightTests(unittest.TestCase):
    def test_one_job_makes_the_night(self):
        for jobs, state in ((run_jobs(), "green"), (RED, "red"), (LOST, "lost"), (DONE, "done"), (run_jobs(shared.STALLED), "lost"),
                            (run_jobs(shared.SKIPPED), "unknown"), ([], "unknown"), (shared.run_jobs(), "unknown")):
            self.assertEqual(nightly.judge(jobs)[0], state)

    def test_a_judged_commit_is_not_run_again(self):
        same = {"head_sha": "a" * 40}
        for jobs, answer in ((run_jobs(), "false"), (RED, "false"), (LOST, "true"), (run_jobs(shared.RED, reported=False), "true")):
            self.assertEqual(GitHub((jobs, same), ([], same)).call(nightly.plan), f"run={answer}\n")

    def test_a_red_night_opens_one_issue_then_comments(self):
        github = GitHub(RED)
        github.report(APP_RED="true", APP_FAILURES='["aTest()"]', QUARANTINED_FAILURES='["aFlakyTest()"]')
        github.report(APP_RED="true", APP_FAILURES='["anotherTest()"]')
        self.assertEqual((len(github.issues), len(github.written())), (1, 1))
        issue = github.issues[0]
        self.assertEqual(issue["title"], "[SwiftHFR] The nightly iOS 26 run needs attention")
        self.assertTrue(issue["body"].startswith("### Summary\n\nThe nightly iOS 26 run needs someone to look at it: no PR check runs the whole app suite "))
        for expected in ("aTest()", "aFlakyTest()", "« Nightly iOS 26 run »", "<!-- nightly-ios26: red -->"):
            self.assertIn(expected, issue["body"])
        self.assertNotIn("iOS 27", issue["body"])
        self.assertIn("anotherTest()", github.written()[0])

    def test_a_red_the_job_list_does_not_show_yet_is_told(self):
        github = GitHub(run_jobs(shared.FAILED))
        github.report(APP_RED="true")
        self.assertEqual(nightly.MARKER.findall(github.issues[0]["body"]), ["red"])

    def test_the_third_night_without_a_result_is_told(self):
        for nights, issues in ((2, 0), (3, 1)):
            github = GitHub(*[LOST] * nights)
            self.assertIn("::warning title=Nightly iOS 26::no result", github.report())
            self.assertEqual(len(github.issues), issues)
        self.assertIn("No iOS 26 result for 3 nights in a row**: iOS 26 is not covered", github.issues[0]["body"])

    def test_no_night_touches_the_issue_of_the_other(self):
        for ours, night, other, red, green in ((nightly, GitHub, shared.nightly, RED, run_jobs()),
                                               (shared.nightly, shared.GitHub, nightly, shared.NIGHT_RED, shared.run_jobs())):
            theirs = {"number": 5, "user": {"login": ours.BOT}, "title": other.TITLE, "body": f"<!-- nightly-ios{other.IOS}: red -->"}
            github = night(green, issues=[theirs])
            github.report()
            self.assertEqual((len(github.issues), github.written()), (1, []))  # green says nothing on it
            github = night(red, issues=[theirs])
            github.report()
            self.assertEqual((len(github.issues), github.written()), (2, []))  # red opens its own
            self.assertEqual(github.issues[1]["title"], ours.TITLE)

    def test_a_red_run_by_hand_on_a_branch_can_leave_the_issue_alone(self):
        for branch, tell, issues in (("a-branch", "false", 0), ("a-branch", "true", 1), ("a-branch", "", 1),
                                     ("dev-swift", "false", 1)):  # its commit then counts as judged: a silent red would hide it
            github = GitHub((RED, {"event": "workflow_dispatch"}))
            log = github.report(GITHUB_REF_NAME=branch, TELL_ISSUE=tell, APP_FAILURES='["aTest()"]')
            self.assertEqual(len(github.issues), issues, (branch, tell))
            self.assertIn("aTest()", log)

    def test_the_night_is_ios_27_unless_told_and_never_another(self):
        with mock.patch.dict(os.environ):
            os.environ.pop("NIGHTLY_IOS", None)
            code = f"import sys; sys.path.insert(0, {str(shared.SCRIPT.parent)!r}); import nightly_ios27 as n; print(n.WORKFLOW)"
            self.assertEqual(subprocess.run([sys.executable, "-c", code], capture_output=True, text=True).stdout, "nightly-ios27.yml\n")
        with self.assertRaises(KeyError):
            load("28")


class SimulatorTests(unittest.TestCase):
    def picked(self, runtimes):
        """What scripts/ios26_simulator.py picks among `runtimes` (runtime id -> device names), as `<runtime> <device>`, and whether it warns."""
        devices = {f"com.apple.CoreSimulator.SimRuntime.{runtime}": [{"name": n, "udid": f"{runtime} {n}"} for n in names]
                   for runtime, names in runtimes.items()}
        result = subprocess.run([sys.executable, str(ROOT / "scripts/ios26_simulator.py")], capture_output=True, text=True,
                                input=json.dumps({"devices": devices}))
        return result.stdout.strip() or f"exit {result.returncode}", "::warning " in result.stderr

    def test_an_iphone_on_ios_26_and_a_warning_when_it_is_another_one(self):
        phones = ["iPad mini (A17 Pro)", "iPhone 17", "iPhone 17 Pro", "iPhone 17 Pro Max"]
        image = {"iOS-26-2": phones, "iOS-26-4": phones, "iOS-26-5": phones}
        for runtimes, pick, warns in (
            (image, "iOS-26-5 iPhone 17 Pro", False),
            (image | {"iOS-26-6": phones}, "iOS-26-5 iPhone 17 Pro", False),
            # Another device, then the newest other iOS 26, compared as numbers.
            (image | {"iOS-26-5": ["iPad mini (A17 Pro)", "iPhone 17e"]}, "iOS-26-5 iPhone 17e", True),
            ({"iOS-26-2": phones, "iOS-26-10": phones, "iOS-26-9": phones}, "iOS-26-10 iPhone 17 Pro", True),
            (image | {"iOS-26-5": ["iPad mini (A17 Pro)"]}, "iOS-26-4 iPhone 17 Pro", True),
            # Never another system, nor a device-specific runtime.
            ({"iOS-27-2": phones, "iOS-26-5-iPhone18-1": phones, "watchOS-26-5": phones}, "exit 1", False),
        ):
            with self.subTest(runtimes=runtimes):
                self.assertEqual(self.picked(runtimes), (pick, warns))


class WorkflowTests(unittest.TestCase):
    def blocks(self, text):
        return dict(re.findall(r"\n  (plan|engine|app|report):\n(.*?)(?=\n  \w+:\n|\Z)", text, re.S))

    def test_the_whole_workflow_is_the_ios_26_night(self):
        self.assertIn('\npermissions:\n  contents: read\n\nenv:\n  NIGHTLY_IOS: "26"\n', WORKFLOW)  # every step of every job gets it
        self.assertEqual(WORKFLOW.count("NIGHTLY_IOS:"), 1)
        self.assertNotIn("NIGHTLY_IOS:", NIGHT27)
        self.assertEqual(set(self.blocks(WORKFLOW)), {"plan", "app", "report"})
        for group in ("nightly-ios26-${{ github.ref }}", "nightly-ios26-report"):
            self.assertEqual(WORKFLOW.count(f"group: {group}\n"), 1)
        self.assertNotIn("group: nightly-ios27", WORKFLOW)

    def test_it_never_starts_for_a_pr_and_at_another_hour_than_the_ios_27_night(self):
        triggers = WORKFLOW[WORKFLOW.index("\non:\n"):WORKFLOW.index("\npermissions:")]
        self.assertEqual(re.findall(r"^  (\w+):", triggers, re.M), ["schedule", "workflow_dispatch"])
        hours = [int(re.search(r'- cron: "\d+ (\d+) \* \* \*"', text)[1]) for text in (WORKFLOW, NIGHT27)]
        self.assertGreaterEqual((hours[1] - hours[0]) % 24, 3)  # a run takes up to two hours

    def test_the_plan_is_that_of_the_ios_27_night(self):
        self.assertEqual(self.blocks(WORKFLOW)["plan"], self.blocks(NIGHT27)["plan"])

    def test_the_names_and_outputs_the_outcome_rests_on(self):
        blocks, own = self.blocks(WORKFLOW), "github.repository == 'francoisgn/ios-app_swift_HFR'"
        expected = {
            "app": [f'    name: "{APP}"\n', "    needs: plan\n", "    runs-on: macos-26\n",
                    f"    if: ${{{{ !cancelled() && {own} && needs.plan.outputs.run != 'false' }}}}\n",
                    "      red: ${{ steps.tests.outputs.red }}\n", "      failures: ${{ steps.tests.outputs.failures }}\n",
                    "      quarantined: ${{ steps.quarantine.outputs.failures }}\n",
                    "      - id: tests\n        name: Build and test on the simulator (unsigned)\n        timeout-minutes: 85\n",
                    "      - id: quarantine\n        name: Quarantined tests (reported, never blocking, #1571)\n        continue-on-error: true\n"
                    "        timeout-minutes: 15\n",
                    f'      - name: "{nightly.RED_STEP}"\n        if: ${{{{ always() && steps.tests.outputs.red == \'true\' }}}}\n',
                    "          id=$(xcrun simctl list devices available --json | python3 scripts/ios26_simulator.py)\n"],
            "report": [f'    name: "{nightly.REPORT_JOB}"\n', "    needs: [plan, app]\n", f"    if: ${{{{ always() && {own} }}}}\n",
                       "          TELL_ISSUE: ${{ inputs.issue }}", "          APP_RED: ${{ needs.app.outputs.red }}\n",
                       "          APP_FAILURES: ${{ needs.app.outputs.failures }}\n",
                       "          QUARANTINED_FAILURES: ${{ needs.app.outputs.quarantined }}\n"]}
        for job, texts in expected.items():
            for text in texts:
                self.assertEqual(blocks[job].count(text), 1, f"{job}: {text}")
        self.assertGreater(int(re.search(r"^    timeout-minutes: (\d+)", blocks["app"], re.M)[1]), 85 + 15)
        self.assertRegex(WORKFLOW, r"\n    inputs:\n      issue:\n        description: .+\n        type: boolean\n        default: true\n")

    def test_xcode_26_is_selected_before_it_is_used(self):
        app = self.blocks(WORKFLOW)["app"]
        self.assertLess(app.index("        run: scripts/select_xcode26.sh\n"), app.index("- run: xcodebuild -version"))

    def test_the_commands_are_those_of_the_app_job_of_ci_without_the_release_build(self):
        def commands(block):
            text = re.sub(r"\s*#.*", "", block).replace("\\\n", " ")
            return {" ".join(c.split()) for c in re.findall(r"xcodebuild (?:build|test)\b.*?(?=2>&1|\n      +- |\n\n|\Z)", text, re.S)}
        ci = (ROOT / ".github/workflows/ci.yml").read_text()
        wanted = commands(re.search(r"\n  app:\n(.*?)\n  gitleaks:\n", ci, re.S)[1])
        release = {command for command in wanted if "-configuration Release" in command}
        self.assertEqual((len(wanted), len(release)), (3, 1))
        app = self.blocks(WORKFLOW)["app"]
        self.assertEqual(commands(app), wanted - release)
        # Each through the wrapper, with no shell between it and the runner; the quarantine is skipped by one step and run by the other.
        self.assertEqual(len(re.findall(r"\bexec python3 scripts/nightly_ios27\.py run\s", app)), 2)
        self.assertEqual(re.findall(r"list=\$\(python3 scripts/flaky_tests\.py (\w+)\)", app), ["skip", "only"])

    def test_no_job_is_a_required_check(self):
        for ruleset in (ROOT / ".github/rulesets").glob("*.json"):
            for name in re.findall(r'^    name: "(.+)"$', WORKFLOW, re.M):
                self.assertNotIn(f'"{name}"', ruleset.read_text())

    def test_only_the_report_writes_and_only_issues(self):
        self.assertEqual(re.findall(r"permissions:.*(?:\n  contents: read\n)?|\S+: write", WORKFLOW),
                         ["permissions:\n  contents: read\n", "permissions: { contents: read, issues: write }"])
        self.assertIn("issues: write", self.blocks(WORKFLOW)["report"])
        self.assertNotIn("secrets.", WORKFLOW)

    def test_no_expression_reaches_a_command_line(self):
        for command in re.findall(r"\n      (?:- |  )run: (.*(?:\n {10,}.*)*)", WORKFLOW):
            self.assertNotIn("${{", command)


if __name__ == "__main__":
    unittest.main()
