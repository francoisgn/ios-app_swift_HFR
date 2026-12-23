"""Branch model A (#1007, docs/DELIVERY.md): rulesets, harness config, the branch-flow guard and the Xcode Cloud
post-clone script that writes App/Config/Secrets.xcconfig. Text checks on the workflow: no YAML parser in the stdlib."""
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RULESETS = ROOT / ".github/rulesets"
FLOW_WORKFLOW = ROOT / ".github/workflows/branch-flow.yml"
POST_CLONE = ROOT / "App/ci_scripts/ci_post_clone.sh"
EXAMPLE = ROOT / "App/Config/Secrets.xcconfig.example"
SENTINEL = "zq9-sentinel-value"  # stands for a key value; must never reach the output
FLOW = "beta:dev-swift beta:hotfix/* master:beta master:hotfix/*"


def rules(name):
    data = json.loads((RULESETS / f"{name}.json").read_text())
    return data, {r["type"]: r.get("parameters", {}) for r in data["rules"]}


class RulesetTests(unittest.TestCase):
    def test_one_ruleset_per_protected_branch_and_nothing_else(self):
        self.assertEqual(sorted(p.stem for p in RULESETS.glob("*.json")), ["beta", "dev-swift", "master", "tags"])
        for name in ("beta", "dev-swift", "master"):
            data, _ = rules(name)
            self.assertEqual(data["conditions"]["ref_name"]["include"], [f"refs/heads/{name}"], name)
            self.assertEqual(data["enforcement"], "active", name)

    def test_every_branch_needs_a_pr_and_refuses_force_push_and_deletion(self):
        for name in ("beta", "dev-swift", "master"):
            _, by_type = rules(name)
            self.assertIn("pull_request", by_type, name)
            self.assertIn("non_fast_forward", by_type, name)
            self.assertIn("deletion", by_type, name)

    def test_dev_swift_squashes_and_promotions_keep_merge_commits(self):
        self.assertEqual(rules("dev-swift")[1]["pull_request"]["allowed_merge_methods"], ["squash"])
        for name in ("beta", "master"):
            self.assertEqual(rules(name)[1]["pull_request"]["allowed_merge_methods"], ["merge"], name)
            self.assertNotIn("required_linear_history", rules(name)[1], name)

    def test_required_checks_exist_as_job_names(self):
        names = set()
        for wf in (ROOT / ".github/workflows").glob("*.yml"):
            text = wf.read_text()
            names |= set(re.findall(r"^    name: (.+)$", text, re.M))  # a job's name
            names |= set(re.findall(r"^  ([A-Za-z0-9_-]+):\s*$", text, re.M))  # a job without one reports its key
        for name in ("beta", "dev-swift", "master"):
            for check in rules(name)[1]["required_status_checks"]["required_status_checks"]:
                self.assertIn(check["context"], names, f"{name}: {check['context']}")

    def test_promotions_require_the_branch_flow_check_and_the_verdicts(self):
        # A promotion passes the verdicts without re-running anything; a hotfix/* PR must pass the full run (#1010).
        for name in ("beta", "master"):
            contexts = [c["context"] for c in rules(name)[1]["required_status_checks"]["required_status_checks"]]
            self.assertEqual(contexts, ["Allowed source branch", "CI verdict", "CodeQL verdict"], name)

    def test_required_checks_come_from_github_actions(self):
        for name in ("beta", "dev-swift", "master"):
            for check in rules(name)[1]["required_status_checks"]["required_status_checks"]:
                self.assertEqual(check.get("integration_id"), 15368, f"{name}: {check['context']}")

    def test_the_ready_pr_checks_are_required_on_dev_swift(self):
        contexts = {c["context"] for c in rules("dev-swift")[1]["required_status_checks"]["required_status_checks"]}
        for check in ("SwiftLint", "Pre-commit", "App build + tests (iOS 27 simulator)", "gitleaks", "Dependency review",
                      "Analyze (actions)", "Analyze (swift)", "CI verdict", "CodeQL verdict"):
            self.assertIn(check, contexts)

    def test_admins_bypass_only_through_a_pr(self):
        for name in ("beta", "dev-swift", "master"):
            data, _ = rules(name)
            self.assertEqual({a["bypass_mode"] for a in data["bypass_actors"]}, {"pull_request"}, name)

    def test_release_tags_are_immutable(self):
        data = json.loads((RULESETS / "tags.json").read_text())
        self.assertEqual(data["target"], "tag")
        self.assertEqual(data["conditions"]["ref_name"]["include"], ["refs/tags/v*"])
        self.assertEqual({r["type"] for r in data["rules"]}, {"deletion", "update", "non_fast_forward"})
        self.assertEqual(data["bypass_actors"], [])

    def test_configure_repo_applies_every_ruleset_file(self):
        script = (ROOT / "scripts/configure-repo.sh").read_text()
        for name in ("beta", "dev-swift", "master", "tags"):
            self.assertIn(f'"$RULESETS/{name}.json"', script, name)


class HarnessConfigTests(unittest.TestCase):
    def test_model_a(self):
        config = json.loads((ROOT / ".harness/config.json").read_text())
        self.assertEqual(config["branch_model"], "A")
        self.assertEqual(config["integration_branch"], "dev-swift")
        self.assertEqual(sorted(config["protected_branches"]), ["beta", "dev-swift", "master"])
        self.assertIn("hotfix", config["branch_types"])


class BranchFlowTests(unittest.TestCase):
    """Runs the `run:` block of branch-flow.yml with bash, as the job does."""

    @classmethod
    def setUpClass(cls):
        text = FLOW_WORKFLOW.read_text()
        cls.text = text
        block = text[text.index("        run: |\n") + len("        run: |\n"):]
        cls.script = "\n".join(line[10:] for line in block.splitlines())
        cls.flow = re.search(r'FLOW: "([^"]*)"', text).group(1)

    def run_flow(self, base, head, head_repo="francoisgn/ios-app_swift_HFR"):
        env = {"PATH": "/usr/bin:/bin", "FLOW": self.flow, "BASE": base, "HEAD": head, "HEAD_REPO": head_repo,
               "GITHUB_REPOSITORY": "francoisgn/ios-app_swift_HFR"}
        done = subprocess.run(["bash", "-c", self.script], env=env, capture_output=True, text=True)
        return done.returncode, done.stdout + done.stderr

    def test_flow_is_the_model_a_flow(self):
        self.assertEqual(self.flow, FLOW)
        self.assertIn("branches: [beta, master]", self.text)

    def test_allowed_pairs(self):
        for base, head in (("beta", "dev-swift"), ("beta", "hotfix/crash"), ("master", "beta"),
                           ("master", "hotfix/crash")):
            code, out = self.run_flow(base, head)
            self.assertEqual(code, 0, f"{head} → {base}: {out}")

    def test_refused_pairs(self):
        for base, head in (("beta", "master"), ("beta", "chore/x"), ("master", "dev-swift"), ("master", "fix/y"),
                           ("master", "hotfix/"), ("beta", "hotfix"), ("beta", "dev-swift-copy"),
                           ("master", "xhotfix/a")):
            code, out = self.run_flow(base, head)
            self.assertEqual(code, 1, f"{head} → {base}")
            self.assertIn("::error::", out)

    def test_a_fork_branch_named_like_ours_is_refused(self):
        code, out = self.run_flow("beta", "dev-swift", head_repo="someone/fork")
        self.assertEqual(code, 1)
        self.assertIn("::error::", out)


class PostCloneTests(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        (self.tmp / "App/Config").mkdir(parents=True)
        shutil.copy(EXAMPLE, self.tmp / "App/Config/Secrets.xcconfig.example")
        self.target = self.tmp / "App/Config/Secrets.xcconfig"
        self.full = {"REHOST_BASE_URL": "https://h.invalid", "REHOST_API_KEY": SENTINEL,
                     "GIPHY_BASE_URL": "https://api.giphy.invalid/v1", "GIPHY_API_KEY": SENTINEL + "2"}

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_script(self, settings, cloud=True):
        env = {"PATH": "/usr/bin:/bin", "CI_PRIMARY_REPOSITORY_PATH": str(self.tmp), **settings}
        if cloud:
            env["CI_XCODE_CLOUD"] = "TRUE"
        done = subprocess.run(["bash", str(POST_CLONE)], env=env, capture_output=True, text=True)
        return done.returncode, done.stdout + done.stderr

    def test_executable(self):
        self.assertTrue(os.access(POST_CLONE, os.X_OK))

    def test_variable_names_are_the_example_keys(self):
        keys = re.findall(r"^([A-Z][A-Z0-9_]*)\s*=", EXAMPLE.read_text(), re.M)
        self.assertEqual(keys, ["REHOST_BASE_URL", "REHOST_API_KEY", "GIPHY_BASE_URL", "GIPHY_API_KEY"])
        self.assertEqual(set(keys), set(self.full))

    def test_writes_every_key_with_xcconfig_safe_urls_and_prints_no_value(self):
        code, out = self.run_script(self.full)
        self.assertEqual(code, 0, out)
        self.assertNotIn(SENTINEL, out)
        self.assertNotIn("h.invalid", out)
        text = self.target.read_text()
        self.assertIn("REHOST_BASE_URL = https:/$()/h.invalid\n", text)
        self.assertIn("GIPHY_BASE_URL = https:/$()/api.giphy.invalid/v1\n", text)
        self.assertIn(f"REHOST_API_KEY = {SENTINEL}\n", text)
        self.assertNotIn("MODERATOR_ALERT_MAIL_ADDRESS", text)  # optional, unset: Shared.xcconfig's value stays
        self.assertEqual(self.target.stat().st_mode & 0o077, 0)
        self.assertFalse((self.tmp / "App/Config/Secrets.xcconfig.tmp").exists())

    def test_optional_key_written_when_set(self):
        code, out = self.run_script({**self.full, "MODERATOR_ALERT_MAIL_ADDRESS": "mod@x.invalid"})
        self.assertEqual(code, 0, out)
        self.assertIn("MODERATOR_ALERT_MAIL_ADDRESS = mod@x.invalid\n", self.target.read_text())
        self.assertNotIn("mod@x.invalid", out)

    def test_missing_variable_fails_naming_it_and_writes_nothing(self):
        code, out = self.run_script({**self.full, "GIPHY_API_KEY": "", "REHOST_BASE_URL": ""})
        self.assertEqual(code, 1)
        self.assertIn("error:", out)
        self.assertIn("REHOST_BASE_URL GIPHY_API_KEY", out)
        self.assertNotIn(SENTINEL, out)
        self.assertFalse(self.target.exists())

    def test_line_break_in_a_value_is_refused(self):
        code, out = self.run_script({**self.full, "REHOST_API_KEY": SENTINEL + "\nOTHER = 1"})
        self.assertEqual(code, 1)
        self.assertIn("REHOST_API_KEY", out)
        self.assertNotIn(SENTINEL, out)
        self.assertFalse(self.target.exists())

    def test_outside_xcode_cloud_does_nothing(self):
        self.target.write_text("mine\n")
        code, out = self.run_script(self.full, cloud=False)
        self.assertEqual(code, 0)
        self.assertEqual(self.target.read_text(), "mine\n")
