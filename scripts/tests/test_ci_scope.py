"""Tests of scripts/ci_scope.py: which PRs get the full verification, and which skip it legitimately (#1010)."""
import io
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ci_scope  # noqa: E402

REPO = "francoisgn/ios-app_swift_HFR"


def decide(event="pull_request", base="dev-swift", head="fix/x", draft="false", head_repo=REPO, repo=REPO):
    return ci_scope.decide(event, base, head, draft, head_repo, repo)


class DecideTests(unittest.TestCase):
    def test_ready_pr_into_dev_swift_runs(self):
        self.assertEqual(decide()[:2], (True, "full"))
        self.assertEqual(decide(head_repo="someone/fork")[:2], (True, "full"))

    def test_draft_runs_nothing_and_is_not_a_pass(self):
        self.assertEqual(decide(draft="true")[:2], (False, "draft"))
        self.assertEqual(decide(draft=" True\n")[:2], (False, "draft"))
        self.assertEqual(decide(base="master", head="hotfix/crash", draft="true")[:2], (False, "draft"))
        self.assertEqual(decide(base="beta", head="dev-swift", draft="true")[:2], (False, "draft"))

    def test_unknown_draft_state_runs_everything(self):
        for draft in ("", "null", "error", "unknown"):
            self.assertEqual(decide(draft=draft)[:2], (True, "full"), draft)
            self.assertEqual(decide(base="beta", head="dev-swift", draft=draft)[:2], (True, "full"), draft)

    def test_promotions_only_get_the_guard(self):
        self.assertEqual(decide(base="beta", head="dev-swift")[:2], (False, "promotion"))
        self.assertEqual(decide(base="master", head="beta")[:2], (False, "promotion"))

    def test_a_fork_branch_named_like_ours_is_no_promotion(self):
        self.assertEqual(decide(base="beta", head="dev-swift", head_repo="someone/fork")[:2], (False, "other"))
        self.assertEqual(decide(base="master", head="beta", head_repo="")[:2], (False, "other"))

    def test_wrong_pairs_into_beta_or_master_are_other(self):
        self.assertEqual(decide(base="master", head="dev-swift")[:2], (False, "other"))
        self.assertEqual(decide(base="beta", head="fix/x")[:2], (False, "other"))
        self.assertEqual(decide(base="beta", head="master")[:2], (False, "other"))

    def test_hotfixes_into_beta_or_master_run(self):
        self.assertEqual(decide(base="master", head="hotfix/crash")[:2], (True, "full"))
        self.assertEqual(decide(base="beta", head="hotfix/crash")[:2], (True, "full"))

    def test_bare_or_lookalike_hotfix_names_are_not_hotfixes(self):
        for head in ("hotfix/", "hotfix", "fix/hotfix/x"):
            self.assertEqual(decide(base="master", head=head)[:2], (False, "other"), head)

    def test_other_bases_run_nothing(self):
        self.assertEqual(decide(base="feat/stacked")[:2], (False, "other"))

    def test_non_pull_request_events_run(self):
        for event in ("push", "schedule", "workflow_dispatch", ""):
            self.assertEqual(decide(event=event, draft="")[:2], (True, "event"), event)


class MainTests(unittest.TestCase):
    def test_prints_github_output_lines(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = ci_scope.main(["--event", "pull_request", "--base", "beta", "--head", "dev-swift", "--draft", "false",
                                  "--head-repo", REPO, "--repo", REPO])
        self.assertEqual(code, 0)
        lines = out.getvalue().splitlines()
        self.assertEqual(lines[:2], ["run=false", "kind=promotion"])
        self.assertTrue(lines[2].startswith("reason=promotion dev-swift → beta"))


if __name__ == "__main__":
    unittest.main()
