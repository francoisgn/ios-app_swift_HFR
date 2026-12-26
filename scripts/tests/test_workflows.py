"""Workflow hardening (#1010): the repository requires every action to be pinned to a full commit SHA
(scripts/configure-repo.sh --repo-wide sets `sha_pinning_required`), so an unpinned `uses:` would fail at startup."""
import json
import os
import re
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = sorted((ROOT / ".github/workflows").glob("*.yml"))
USES = re.compile(r"^\s*(?:-\s*)?uses:\s*(\S+)(.*)$", re.M)


class WorkflowTests(unittest.TestCase):
    def test_every_action_is_pinned_by_sha_with_its_version(self):
        for wf in WORKFLOWS:
            for ref, rest in USES.findall(wf.read_text()):
                if ref.startswith("./"):
                    continue  # a workflow or action of this repository
                self.assertRegex(ref, r"^[\w.-]+/[\w./-]+@[0-9a-f]{40}$", f"{wf.name}: {ref}")
                self.assertRegex(rest, r"#\s*v\d", f"{wf.name}: {ref} has no version comment")

    def test_top_level_permissions_are_read_only(self):
        for wf in WORKFLOWS:
            match = re.search(r"^permissions:(.*(?:\n  .*)*)", wf.read_text(), re.M)
            self.assertIsNotNone(match, f"{wf.name}: no top-level permissions")
            block = match.group(1)
            self.assertNotIn("write", block, f"{wf.name}: write access at the top level")

    def jobs(self, name):
        """Job key -> its block of text, for a workflow of .github/workflows."""
        text = (ROOT / ".github/workflows" / name).read_text()
        body = text[text.index("\njobs:\n") + 7:]
        keys = list(re.finditer(r"^  ([A-Za-z0-9_-]+):\s*$", body, re.M))
        return {k.group(1): body[k.end():(keys[n + 1].start() if n + 1 < len(keys) else len(body))]
                for n, k in enumerate(keys)}

    def test_ready_pr_workflows_go_through_the_scope_and_end_with_a_verdict(self):
        # Every job but the scope waits for it; the verdict waits for every job and always runs (#1010).
        for name in ("ci.yml", "codeql.yml"):
            jobs = self.jobs(name)
            self.assertIn("uses: ./.github/workflows/ci-scope.yml", jobs["scope"], name)
            for key, block in jobs.items():
                if key in ("scope", "verdict"):
                    continue
                needs = re.search(r"^    needs: (.+)$", block, re.M)
                self.assertIsNotNone(needs, f"{name}: {key}")
                self.assertIn("scope", needs.group(1), f"{name}: {key}")
                self.assertRegex(block, r"needs\.scope\.outputs\.run != 'false'", f"{name}: {key}")
            verdict = jobs["verdict"]
            listed = re.search(r"^    needs: \[(.+)\]$", verdict, re.M).group(1)
            self.assertEqual({n.strip() for n in listed.split(",")}, set(jobs) - {"verdict"}, name)
            self.assertIn("if: ${{ always() }}", verdict, name)

    def test_ready_pr_triggers(self):
        # No push trigger on ci.yml (a merge re-runs nothing); no `edited` (a title edit would cancel a run and leave
        # a skipped verdict); both cover the three protected bases.
        for name in ("ci.yml", "codeql.yml"):
            text = (ROOT / ".github/workflows" / name).read_text()
            self.assertIn("branches: [dev-swift, beta, master]", text, name)
            self.assertIn("types: [opened, synchronize, reopened, ready_for_review, converted_to_draft]", text, name)
        self.assertNotIn("\n  push:", (ROOT / ".github/workflows/ci.yml").read_text())

    def test_every_pull_request_target_workflow_is_allowed_by_an_event_policy(self):
        # GitHub blocks pull_request_target in public repositories without an event policy (startup_failure, #1010).
        allowed = set()
        for policy in (ROOT / ".github/actions-policies").glob("*.json"):
            data = json.loads(policy.read_text())
            events = {e for r in data["rules"] if r["type"] == "restrict_action_events"
                      for e in r["parameters"]["allowed_events"]}
            if "pull_request_target" in events and data["enforcement"] == "active":
                allowed |= set(data["conditions"]["workflow_path"]["include"])
        for wf in WORKFLOWS:
            if re.search(r"^  pull_request_target:", wf.read_text(), re.M):
                self.assertIn(f".github/workflows/{wf.name}", allowed, wf.name)
        self.assertEqual(allowed, {".github/workflows/pr-issue.yml", ".github/workflows/coderabbit-trigger.yml"})

    def picked_simulator(self, workflow, runtimes):
        """What a PR (scripts/ios26_simulator.py) or the night (its own step) picks among `runtimes` (runtime id -> device
        names), as `<runtime> <device>`, and whether it warns."""
        command = [str(ROOT / "scripts/ios26_simulator.py")]
        if workflow != "ci.yml":
            script = re.search(r"simctl list devices available --json \| python3 -c '\n(.*?)\n\s*'\)", self.jobs(workflow)["app"], re.S)
            command = ["-c", textwrap.dedent(script.group(1))]
        devices = {f"com.apple.CoreSimulator.SimRuntime.{runtime}": [{"name": n, "udid": f"{runtime} {n}"} for n in names]
                   for runtime, names in runtimes.items()}
        result = subprocess.run([sys.executable, *command], capture_output=True, text=True,
                                input=json.dumps({"devices": devices}))
        return result.stdout.strip() or f"exit {result.returncode}", "::warning " in result.stderr

    def check_picks(self, workflow, cases):
        for runtimes, pick, warns in cases:
            with self.subTest(workflow=workflow, runtimes=runtimes):
                self.assertEqual(self.picked_simulator(workflow, runtimes), (pick, warns))

    def test_the_app_jobs_of_a_pr_use_the_ios_26_pick(self):
        jobs = self.jobs("ci.yml")
        for key in ("app-tests", "app-release"):
            self.assertIn("simctl list devices available --json | python3 scripts/ios26_simulator.py)", jobs[key])
            self.assertNotIn("simctl boot", jobs[key])  # it slows the build more than it saves

    def test_a_pr_runs_on_the_ios_26_5_simulator(self):
        # #954. The image's runtimes on 2026-12-25: 26.2, 26.4 and 26.5.
        phones = ["iPad mini (A17 Pro)", "iPhone 17", "iPhone 17 Pro", "iPhone 17 Pro Max"]
        image = {"iOS-26-2": phones, "iOS-26-4": phones, "iOS-26-5": phones}
        self.check_picks("ci.yml", (
            (image, "iOS-26-5 iPhone 17 Pro", False),
            (image | {"iOS-26-6": phones}, "iOS-26-5 iPhone 17 Pro", False),
            # Every fallback is named on the run: another device, then the newest other iOS 26, compared as numbers.
            (image | {"iOS-26-5": ["iPad mini (A17 Pro)", "iPhone 17e"]}, "iOS-26-5 iPhone 17e", True),
            ({"iOS-26-2": phones, "iOS-26-10": phones, "iOS-26-9": phones}, "iOS-26-10 iPhone 17 Pro", True),
            (image | {"iOS-26-5": ["iPad mini (A17 Pro)"]}, "iOS-26-4 iPhone 17 Pro", True),
            # Never iOS 27, which is the night's, nor a device-specific runtime.
            ({"iOS-27-2": phones, "iOS-26-5-iPhone18-1": phones, "watchOS-26-5": phones}, "exit 1", False),
        ))

    def test_the_night_runs_on_the_ios_27_2_simulator(self):
        # #1147: a booted iOS 27.0 simulator overloads the runner of image 20261216 (actions/runner-images#15553).
        phones = ["iPad mini", "iPhone 17", "iPhone 18 Pro"]
        image = {"iOS-27-0": phones, "iOS-27-1": ["iPhone Duo"], "iOS-27-2-iPhone19-4": ["iPhone Duo"], "iOS-27-2": phones}
        duo = {"iOS-27-2-iPhone19-4": ["iPhone Duo"]}
        self.check_picks("nightly-ios27.yml", (
            (image, "iOS-27-2 iPhone 18 Pro", False),
            # Never the device-specific runtime while a plain one has an iPhone, as in scripts/mac-ci.sh.
            ({"iOS-27-0": phones} | duo, "iOS-27-0 iPhone 18 Pro", True),
            ({"iOS-27-0": phones, "iOS-27-2": ["iPad mini"]} | duo, "iOS-27-0 iPhone 18 Pro", True),
            ({"iOS-27-3": phones} | duo, "iOS-27-3 iPhone 18 Pro", True),
            (duo, "iOS-27-2-iPhone19-4 iPhone Duo", True),
            # Every other fallback is named on the run.
            ({"iOS-27-0": phones, "iOS-27-2": ["iPhone 17e"]}, "iOS-27-2 iPhone 17e", True),
            ({"iOS-27-0": phones, "iOS-27-3": phones}, "iOS-27-0 iPhone 18 Pro", True),
            ({"iOS-26-5": phones, "iOS-27-3": ["iPad mini"]}, "exit 1", False),
        ))

    def test_a_pr_runs_on_intel_and_only_the_night_on_xcode_27(self):
        # #954: Xcode 27 needs Apple silicon, and GitHub is short of those machines, so no PR waits for one.
        runners = {(wf.name, key): match[1] for wf in WORKFLOWS for key, block in self.jobs(wf.name).items()
                   if (match := re.search(r"^    runs-on: (.+)$", block, re.M))}
        self.assertEqual({job for job, runner in runners.items() if "xcode-27" in runner},
                         {("nightly-ios27.yml", "engine"), ("nightly-ios27.yml", "app")})
        self.assertRegex(runners["ci.yml", "engine-apple"], r"&& 'ubuntu-latest' \|\| 'macos-26-intel' \}\}$")
        for job in (("ci.yml", "app-tests"), ("ci.yml", "app-release"), ("compile-check.yml", "compile"), ("codeql.yml", "analyze-swift")):
            self.assertEqual(runners[job], "macos-26-intel", job)
        self.assertEqual([job for job, runner in runners.items() if re.search(r"macos-(?!26-intel)", runner)], [])

    def selected_xcode(self, apps):
        """What scripts/select_xcode26.sh writes to $GITHUB_ENV when the applications are `apps`, or its exit status."""
        with tempfile.TemporaryDirectory() as folder:
            for app in apps:
                (Path(folder) / app).mkdir()
            env = Path(folder) / "env"
            result = subprocess.run(["bash", str(ROOT / "scripts/select_xcode26.sh")], capture_output=True, text=True,
                                    env={**os.environ, "GITHUB_ENV": str(env), "APPLICATIONS_DIR": folder})
            self.annotation = result.stdout.split(" title=")[0]
            return env.read_text().replace(folder, "") if env.exists() else f"exit {result.returncode}"

    def test_the_newest_xcode_26_of_the_image_is_selected_before_it_is_used(self):
        for name, key in (("ci.yml", "engine-apple"), ("ci.yml", "app-tests"), ("ci.yml", "app-release"), ("compile-check.yml", "compile")):
            block = self.jobs(name)[key]
            self.assertLess(block.index("        run: scripts/select_xcode26.sh\n"), block.index("- run: xcodebuild -version"), key)
        for apps, expected, annotation in (
            (["Xcode_26.0.1.app", "Xcode_26.5.app", "Xcode_26.6.app", "Xcode_26.4.1.app"], "Xcode_26.6.app", "::notice"),
            (["Xcode_26.9.app", "Xcode_26.10.app"], "Xcode_26.10.app", "::warning"),
            (["Xcode_26.6.app", "Xcode_26.7_beta.app", "Xcode_27.2.app", "Xcode.app"], "Xcode_26.6.app", "::notice"),
            (["Xcode_26.6.app", "Xcode_26.6.1.app"], "Xcode_26.6.1.app", "::notice"),
            (["Xcode_26.5.app"], "Xcode_26.5.app", "::warning"),
        ):
            self.assertEqual(self.selected_xcode(apps), f"DEVELOPER_DIR=/{expected}/Contents/Developer\n")
            self.assertEqual(self.annotation, annotation, apps)
        self.assertEqual(self.selected_xcode(["Xcode_27.2.app"]), "exit 1")

    def test_the_app_jobs_outlast_their_steps(self):
        # A job limit under the sum of its steps' would cut a slow run that no step limit had stopped.
        # In the Release job that includes the steps that never block: a cancelled job is red.
        for key, count in (("app-tests", 1), ("app-release", 3)):
            block = self.jobs("ci.yml")[key]
            job = int(re.search(r"^    timeout-minutes: (\d+)", block, re.M)[1])
            steps = [int(m) for m in re.findall(r"^        timeout-minutes: (\d+)", block, re.M)]
            self.assertEqual(len(steps), count, key)
            self.assertEqual(len(re.findall(r"xcodebuild (?:build|test)", block)), count, key)  # each long step has a limit
            self.assertGreaterEqual(job, sum(steps) + 5, key)  # the setup
            self.assertLessEqual(job, 150, key)

    def test_the_release_build_counts(self):
        block = self.jobs("ci.yml")["app-release"]
        steps = dict(re.findall(r"\n      - name: ([^\n]+)\n(.*?)(?=\n      - |\Z)", block, re.S))
        self.assertEqual({name for name, text in steps.items() if "continue-on-error: true" in text},
                         {"Build the app and its tests for the quarantined ones (unsigned)", "Quarantined tests (reported, never blocking, #1571)"})
        self.assertNotIn("continue-on-error", block.split("    steps:\n")[0])


if __name__ == "__main__":
    unittest.main()
