"""The verdict steps of ci.yml and codeql.yml fail closed on a job's result (#1072): a job that got no runner ends
`abandoned`, and the verdict passed it as verified. This runs the step's own script, read from the workflow, with jq."""
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VERDICTS = {
    "ci.yml": ("Every CI job verified, or a promotion",
               ["scope", "lint", "docs", "pre-commit", "fixture-tooling", "engine-linux", "mac-ci-flag", "engine-apple",
                "app-changes", "app-tests", "app-release", "app", "gitleaks", "dependency-review"]),
    "codeql.yml": ("Both analyses verified, or a promotion", None),
}


def step_script(workflow, step):
    """The `run: |` block of the step named `step`, dedented."""
    text = (ROOT / ".github/workflows" / workflow).read_text()
    start = text.index("      - name: %s\n" % step)
    block = text[start:]
    run = re.search(r"\n        run: \|\n((?:          .*\n|\s*\n)+)", block)
    return "\n".join(line[10:] for line in run.group(1).splitlines())


def needed_jobs(workflow):
    text = (ROOT / ".github/workflows" / workflow).read_text()
    verdict = text[text.index("\n  verdict:\n"):]
    return [n.strip() for n in re.search(r"^    needs: \[(.+)\]$", verdict, re.M).group(1).split(",")]


@unittest.skipUnless(shutil.which("jq") and shutil.which("bash"), "needs bash and jq")
class VerdictResultTests(unittest.TestCase):
    def run_verdict(self, workflow, results, kind="full"):
        import json
        step, _ = VERDICTS[workflow]
        needs = {job: {"result": results.get(job, "success"), "outputs": {}} for job in needed_jobs(workflow)}
        env = dict(os.environ, NEEDS=json.dumps(needs), KIND=kind)
        env.update(dict(re.findall(r'^          (MUST_\w+): "([^"]*)"$', (ROOT / ".github/workflows" / workflow).read_text(),
                                   re.M)))
        return subprocess.run(["bash", "-c", step_script(workflow, step)], env=env, capture_output=True, text=True)

    def test_every_job_passed_is_verified(self):
        for workflow in VERDICTS:
            with self.subTest(workflow=workflow):
                done = self.run_verdict(workflow, {})
                self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
                self.assertIn("Verified (scope: full).", done.stdout)

    def test_a_job_with_any_other_result_fails_and_is_named(self):
        for workflow in VERDICTS:
            # A job with a path condition, so `skipped` is allowed for it: only its result decides.
            job = "app" if workflow == "ci.yml" else needed_jobs(workflow)[-1]
            for result in ("abandoned", "cancelled", "failure", "timed_out", "", "neutral"):
                with self.subTest(workflow=workflow, result=result):
                    done = self.run_verdict(workflow, {job: result})
                    self.assertNotEqual(done.returncode, 0, done.stdout)
                    self.assertIn("%s (%s)" % (job, result), done.stdout)
                    self.assertNotIn("Verified", done.stdout)

    def test_a_skipped_job_and_a_failed_scope_still_pass(self):
        for workflow in VERDICTS:
            with self.subTest(workflow=workflow):
                job = "app" if workflow == "ci.yml" else needed_jobs(workflow)[-1]
                self.assertEqual(self.run_verdict(workflow, {job: "skipped"}).returncode, 0)
                done = self.run_verdict(workflow, {"scope": "failure"}, kind="")
                self.assertEqual(done.returncode, 0, done.stdout)
                self.assertNotEqual(self.run_verdict(workflow, {"scope": "abandoned"}, kind="").returncode, 0)


if __name__ == "__main__":
    unittest.main()
