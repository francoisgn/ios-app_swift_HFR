"""Workflow hardening (#1010): the repository requires every action to be pinned to a full commit SHA
(scripts/configure-repo.sh --repo-wide sets `sha_pinning_required`), so an unpinned `uses:` would fail at startup."""
import json
import re
import subprocess
import sys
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

    def picked_simulator(self, runtimes):
        """What the App job's simulator step prints for `runtimes` (runtime id -> device names), as `<runtime> <device>`, and
        whether it warns."""
        script = re.search(r"simctl list devices available --json \| python3 -c '\n(.*?)\n\s*'\)", self.jobs("ci.yml")["app"], re.S)
        devices = {f"com.apple.CoreSimulator.SimRuntime.{runtime}": [{"name": n, "udid": f"{runtime} {n}"} for n in names]
                   for runtime, names in runtimes.items()}
        result = subprocess.run([sys.executable, "-c", textwrap.dedent(script.group(1))], capture_output=True, text=True,
                                input=json.dumps({"devices": devices}))
        return result.stdout.strip() or f"exit {result.returncode}", "\n::warning " in result.stderr

    def test_the_app_job_runs_on_the_ios_27_2_simulator(self):
        # #1147: a booted iOS 27.0 simulator overloads the runner of image 20261216 (actions/runner-images#15553).
        phones = ["iPad mini", "iPhone 17", "iPhone 18 Pro"]
        image = {"iOS-27-0": phones, "iOS-27-1": ["iPhone Duo"], "iOS-27-2-iPhone19-4": ["iPhone Duo"], "iOS-27-2": phones}
        duo = {"iOS-27-2-iPhone19-4": ["iPhone Duo"]}
        for runtimes, pick, warns in (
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
        ):
            with self.subTest(runtimes=runtimes):
                self.assertEqual(self.picked_simulator(runtimes), (pick, warns))


if __name__ == "__main__":
    unittest.main()
