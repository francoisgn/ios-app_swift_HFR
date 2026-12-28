"""Tests of scripts/ci_changes.py: which changes start the macOS jobs (#1106, #1111)."""
import io
import os
import re
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ci_changes  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CI = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
CAPTURES = "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/"


def old(path):
    """The rule before #1111, kept to show where the new one differs and where it must not."""
    if path in (".github/workflows/ci.yml", ".github/workflows/ci-scope.yml", "scripts/ci_scope.py", "scripts/ci_changes.py"):
        return True, True
    if path in (".github/flaky-tests.txt", "scripts/flaky_tests.py"):
        return True, False
    if path == "scripts/select_xcode26.sh":  # on a PR the HFRKit job alone uses it (#954); the iOS 26 night does too (#1172)
        return False, True
    if path.startswith("Packages/"):
        docs = path.lower().endswith(".md") and "/Resources/" not in path
        return (False, False) if docs else (True, True)
    return path.startswith("App/"), False


def changed_by_1111(path):
    """The paths whose outcome #1111 changes on purpose (ci.yml depends on its content: WorkflowTests)."""
    if path in (".github/workflows/ci.yml", "scripts/ci_scope.py", "scripts/ci_changes.py",
                "Packages/HFRKit/engine.json", "Packages/HFRKit/VERSION"):
        return True
    return path.startswith("Packages/HFRKit/Tests/") and not path.startswith(CAPTURES) and old(path) != (False, False)


class ClassifyTests(unittest.TestCase):
    def test_markdown_under_packages_starts_no_macos_job(self):
        for paths in (["Packages/HFRKit/ENGINE.md"],
                      ["Packages/HFRKit/CHANGELOG.md", "docs/LOTS.md"],
                      ["Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/MANIFEST.md"],
                      ["Packages/HFRKit/NOTES.MD"]):
            with self.subTest(paths=paths):
                self.assertEqual(ci_changes.classify(paths), (False, False))

    def test_any_other_file_under_packages_starts_both(self):
        for path in ("Packages/HFRKit/Sources/HFRModels/HFRKitVersion.swift",
                     "Packages/HFRKit/Package.swift",
                     "Packages/HFRKit/Package.resolved",
                     "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/T1071a.html",
                     "Packages/HFRKit/VERSION.swift",
                     "Packages/Other/Tests/OtherTests/ATests.swift",
                     "Packages/HFRKit/Sources/HFRModels/Resources/notes.md.json"):
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path]), (True, True))

    def test_a_space_belongs_to_the_file_name(self):
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/notes.md "]), (True, True))
        self.assertEqual(ci_changes.classify([" Packages/HFRKit/ENGINE.md"]), (False, False))

    def test_bundled_markdown_still_starts_both(self):
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/Sources/HFRModels/Resources/notes.md"]), (True, True))

    def test_non_ascii_unquoted_path(self):
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/Sources/HFRModels/Café.swift"]), (True, True))
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/Résumé.md"]), (False, False))

    def test_markdown_with_code_still_starts_both(self):
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/ENGINE.md", "Packages/HFRKit/Package.swift"]),
                         (True, True))

    def test_a_path_git_still_quotes_starts_both(self):
        self.assertEqual(ci_changes.classify(['"App/a\\"b.swift"']), (True, True))

    def test_app_markdown_keeps_the_app_job(self):
        self.assertEqual(ci_changes.classify(["App/README.md"]), (True, False))

    def test_drivers(self):
        self.assertEqual(ci_changes.classify(["scripts/ci_changes.py"]), (False, False))  # tested on Linux (#1173)
        for path in ci_changes.DRIVERS:
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path]), (True, True))
        for path in ci_changes.APP_ONLY_DRIVERS:
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path]), (True, False))

    def test_the_xcode_26_choice_drives_the_engine_job_alone(self):
        # The iOS 26 night runs it too, but on dev-swift, never for a PR (#1172).
        self.assertEqual({job for job, block in ci_changes.job_blocks(CI).items() if "scripts/select_xcode26.sh" in block}, {"engine-apple"})
        self.assertEqual(ci_changes.classify(["scripts/select_xcode26.sh"]), (False, True))

    def test_the_ci_scripts_and_their_tests_start_nothing(self):
        for path in ("scripts/ci_scope.py", "scripts/ci_changes.py", "scripts/tests/test_ci_scope.py",
                     "scripts/tests/test_ci_changes.py"):
            with self.subTest(path=path):
                self.assertTrue((ROOT / path).is_file())
                self.assertEqual(ci_changes.classify([path]), (False, False))

    def test_what_only_the_engine_tests_read_starts_the_engine_job_alone(self):
        for path in ("Packages/HFRKit/Tests/HFRModelsTests/HFRKitVersionTests.swift",
                     "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/topic.html",
                     "Packages/HFRKit/Tests/HFRParsingTests/Resources/notes.md",
                     "Packages/HFRKit/engine.json",
                     "Packages/HFRKit/VERSION"):
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path]), (False, True))
        self.assertEqual(ci_changes.classify(["Packages/HFRKit/VERSION", "Packages/HFRKit/Sources/HFRModels/A.swift"]),
                         (True, True))

    def test_every_engine_test_file_the_app_tests_read_keeps_the_app_job(self):
        # The app's tests open captured pages by path: a change to one can break them (#1111).
        found = set()
        for file in (ROOT / "App").rglob("*.swift"):
            found.update(re.findall(r"Packages/HFRKit/(?:Tests/[^\"\\]*|engine\.json|VERSION)", file.read_text(encoding="utf-8")))
        self.assertTrue(found)
        for path in found:
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path.rstrip("/") + "/x.html"]), (True, True))

    def test_docs_and_tooling_start_nothing(self):
        for paths in ([], [""], ["docs/LOTS.md"], ["scripts/hfrkit-drift.py"], ["README.md", ".github/labels.yml"]):
            with self.subTest(paths=paths):
                self.assertEqual(ci_changes.classify(paths), (False, False))

    def test_every_other_path_keeps_its_old_outcome(self):
        paths = ["App/SwiftHFR/X.swift", "App/README.md", "Packages/HFRKit/Package.swift", "docs/a.md",
                 ".github/workflows/ci-scope.yml", ".github/flaky-tests.txt", "scripts/flaky_tests.py", "scripts/select_xcode26.sh",
                 ".github/workflows/codeql.yml", CAPTURES + "x.html", CAPTURES + "MANIFEST.md", "scripts/mac-ci.sh",
                 "Packages/HFRKit/Tests/README.md", "Packages/HFRKit/Sources/HFRModels/Resources/a.md"]
        tracked = subprocess.run(["git", "-c", "core.quotePath=false", "ls-files"], cwd=ROOT, capture_output=True, text=True)
        paths += tracked.stdout.splitlines()  # the whole repository, when git can list it
        for path in paths:
            if not changed_by_1111(path) and ci_changes.classify([path]) != old(path):
                self.fail(f"{path}: {ci_changes.classify([path])}, was {old(path)}")


class WorkflowTests(unittest.TestCase):
    """A change to ci.yml starts a macOS job only when that job, or one it needs, is not the same on both sides (#1111)."""

    def outcome(self, head, base=CI):
        with tempfile.TemporaryDirectory() as folder, redirect_stderr(io.StringIO()) as self.err:
            paths = []
            for name, text in (("base.yml", base), ("head.yml", head)):
                paths.append(Path(folder) / name)
                if text is not None:
                    paths[-1].write_bytes(text if isinstance(text, bytes) else text.encode())
            return ci_changes.classify([ci_changes.WORKFLOW], *map(str, paths))

    def edit(self, job, text=CI):
        """`text` with one line added at the end of a job's definition."""
        blocks = ci_changes.job_blocks(text)
        self.assertEqual(text.count(blocks[job]), 1)
        return text.replace(blocks[job], blocks[job] + "\n    # edited")

    def test_the_same_definitions_start_nothing(self):
        self.assertEqual(self.outcome(CI), (False, False))
        self.assertEqual(self.err.getvalue(), "")

    def test_each_job_of_ci_yml(self):
        both = {"scope", "app-changes", "mac-ci-flag"}  # needed by the two macOS jobs
        jobs = ci_changes.job_blocks(CI)
        self.assertLessEqual(both | {"app", "engine-apple", "verdict", "lint", "gitleaks"}, set(jobs))
        for job in jobs:
            if job == ci_changes.WORKFLOW_LEVEL:
                continue
            with self.subTest(job=job):
                self.assertEqual(self.outcome(self.edit(job)), (job in both or job == "app", job in both or job == "engine-apple"))
                self.assertEqual(self.outcome(CI, base=self.edit(job)), self.outcome(self.edit(job)))

    def test_text_outside_the_jobs_starts_nothing(self):
        for head in (CI.replace("name: CI\n", "name: CI 2\n", 1), "# a comment\n" + CI,
                     CI.replace("\n  app:\n", "\n  # about the next job\n  app:\n"),
                     CI + "\n  extra:\n    runs-on: ubuntu-latest\n"):
            self.assertNotEqual(head, CI)
            self.assertEqual(self.outcome(head), (False, False))

    def test_a_workflow_level_key_that_jobs_inherit_runs_both(self):
        for name, head in (("env", CI.replace("\njobs:\n", "\nenv:\n  DEVELOPER_DIR: /nowhere\n\njobs:\n")),
                           ("env after the jobs", CI + "\nenv:\n  DEVELOPER_DIR: /nowhere\n"),
                           ("defaults", CI.replace("\njobs:\n", "\ndefaults:\n  run:\n    shell: sh\n\njobs:\n")),
                           ("permissions", CI.replace("\npermissions:\n  contents: read\n", "\npermissions: {}\n"))):
            with self.subTest(name):
                self.assertNotEqual(head, CI)
                self.assertEqual(self.outcome(head), (True, True))
                self.assertEqual(self.outcome(CI, base=head), (True, True))
                self.assertEqual(self.err.getvalue(), "")  # compared, not refused

    def test_white_space_that_breaks_a_command_is_a_change(self):
        head = CI.replace("xcodebuild build test -project App/SwiftHFR.xcodeproj -scheme SwiftHFR \\\n",
                          "xcodebuild build test -project App/SwiftHFR.xcodeproj -scheme SwiftHFR \\ \n")
        self.assertNotEqual(head, CI)
        self.assertEqual(self.outcome(head), (True, False))
        self.assertEqual(self.outcome(CI.replace("\n", "\r\n")), (True, True))

    def test_a_literal_of_a_workflow_level_key_is_not_a_comment(self):
        base = CI.replace("\njobs:\n", "\nenv:\n BANNER: |\n  #before\n\njobs:\n")
        self.assertEqual(self.outcome(base.replace("#before", "#after"), base=base), (True, True))
        self.assertEqual(self.outcome(base.replace("\n\njobs:\n", "\n\n# a comment\njobs:\n"), base=base), (False, False))

    def test_a_job_needed_through_another_one_or_no_longer_needed(self):
        flow = "jobs:\n  a:\n    runs-on: x\n  b:\n    needs: a\n  app:\n    needs:\n      - b  # why\n  engine-apple:\n    runs-on: y\n"
        self.assertEqual(self.outcome(flow, base=flow), (False, False))
        self.assertEqual(self.outcome(flow.replace("runs-on: x", "runs-on: z"), base=flow), (True, False))
        self.assertEqual(self.outcome(flow.replace("      - b  # why\n", "      - a\n"), base=flow), (True, False))
        self.assertEqual(self.outcome(flow.replace("runs-on: y", "runs-on: z"), base=flow), (False, True))
        for between in ("      # and\n", "\n", "    # and\n"):  # a comment or a blank line does not end the list
            listed = flow.replace("      - b  # why\n", "      - b\n" + between + "      - c\n    runs-on: x\n") + "  c:\n    runs-on: c1\n"
            self.assertEqual(self.outcome(listed.replace("c1", "c2"), base=listed), (True, False))

    def test_what_cannot_be_compared_runs_both(self):
        renamed = CI.replace("\n  app:\n", "\n  app-tests:\n")
        cases = {"missing": None, "empty": "", "not utf-8": b"\xff\xfe", "no jobs": "name: CI\n", "renamed job": renamed,
                 "inline job": CI.replace("\n  app:\n", "\n  z: {}\n  app:\n"),
                 "quoted needs": CI.replace("\n    needs: [scope, app-changes, mac-ci-flag]", '\n    "needs": [scope]'),
                 "unknown needs": CI.replace("needs: [scope, app-changes, mac-ci-flag]", "needs: [nowhere]"),
                 "needs on several lines": CI.replace("needs: [scope, app-changes, mac-ci-flag]", "needs: [scope,\n      app-changes]"),
                 "text in the needs list": CI.replace("needs: [scope, app-changes, mac-ci-flag]",
                                                      "needs:\n      - scope\n      app-changes"),
                 "alias": CI.replace("    timeout-minutes: 115\n", "    timeout-minutes: 115\n    env: *common\n"),
                 "anchor": CI.replace("    name: SwiftLint\n", "    name: SwiftLint\n    env: &common\n      A: b\n"),
                 "numeric alias": CI.replace("    timeout-minutes: 115\n", "    timeout-minutes: 115\n    env: *1\n"),
                 "numeric anchor": CI.replace("    name: SwiftLint\n", "    name: SwiftLint\n    env: &1\n      A: b\n"),
                 "odd anchor": CI.replace("    name: SwiftLint\n", "    name: SwiftLint\n    env: &.é\n      A: b\n"),
                 "tagged anchor": CI.replace("    name: SwiftLint\n", "    name: SwiftLint\n    env: !!map &x\n      A: b\n"),
                 "kept blank lines": CI.replace("    timeout-minutes: 115\n", "    timeout-minutes: 115\n    env:\n      A: |+\n        b\n"),
                 "a mapping in the needs list": CI.replace("needs: [scope, app-changes, mac-ci-flag]", "needs:\n    - scope\n    - c: d"),
                 "other indentation": "jobs:\n  app:\n      needs: b\n  engine-apple:\n      needs: b\n"}
        for name, text in cases.items():
            with self.subTest(name):
                self.assertNotEqual(text, CI)
                self.assertEqual(self.outcome(text), (True, True))
                self.assertEqual(self.outcome(CI, base=text), (True, True))
                self.assertEqual(self.outcome(text, base=text), (True, True))  # equal, yet not understood
                self.assertIn("::warning", self.err.getvalue())

    def test_without_the_two_files_ci_yml_runs_both(self):
        with redirect_stderr(io.StringIO()):
            self.assertEqual(ci_changes.classify([ci_changes.WORKFLOW]), (True, True))

    def test_another_changed_path_keeps_its_own_rule(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "ci.yml"
            file.write_text(CI, encoding="utf-8")
            self.assertEqual(ci_changes.classify([ci_changes.WORKFLOW, "App/A.swift"], str(file), str(file)), (True, False))


class StepTests(unittest.TestCase):
    def step(self):
        job = CI.split("\n  app-changes:\n", 1)[1].split("\n  app:\n", 1)[0]
        lines = job.split("        run: |\n", 1)[1].splitlines()
        return "\n".join(line[10:] for line in lines) + "\n"

    def run_step(self, message, edit, base_ref="dev-swift", base_ci=CI):
        """The step's own shell code in a small repository: `edit(root)` is the change; returns (status, $GITHUB_OUTPUT)."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder) / "repo"
            for name, text in (("scripts/ci_changes.py", (ROOT / "scripts/ci_changes.py").read_text(encoding="utf-8")),
                               (".github/workflows/ci.yml", base_ci), ("App/A.swift", "a\n")):
                if text is not None:
                    (root / name).parent.mkdir(parents=True, exist_ok=True)
                    (root / name).write_text(text, encoding="utf-8")

            def git(*args):
                subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@invalid", "-c", "core.hooksPath=/dev/null",
                                "-c", "commit.gpgsign=false", *args], cwd=root, check=True, capture_output=True)
            git("init", "-q")
            git("add", "-A")
            git("commit", "-qm", "base")
            git("update-ref", "refs/remotes/origin/dev-swift", "HEAD")
            edit(root)
            git("add", "-A")
            git("commit", "-qm", message)
            output = Path(folder) / "output"
            output.touch()
            env = {"PATH": os.environ["PATH"], "EVENT": "pull_request", "BASE_REF": base_ref,
                   "RUNNER_TEMP": folder, "GITHUB_OUTPUT": str(output)}
            done = subprocess.run(["bash", "-e", "-c", self.step()], cwd=root, env=env, capture_output=True, text=True)
            return done.returncode, output.read_text(encoding="utf-8")

    def write(self, name, change):
        def edit(root):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(change(path.read_text(encoding="utf-8") if path.exists() else ""), encoding="utf-8")
        return edit

    def test_the_step_calls_the_script_on_unquoted_paths_and_the_two_workflows(self):
        step = self.step()
        self.assertIn("git -c core.quotePath=false diff --no-renames --name-only", step)
        self.assertRegex(step, r'python3 scripts/ci_changes\.py --base-workflow "\$RUNNER_TEMP/base-ci\.yml" '
                               r'--head-workflow \.github/workflows/ci\.yml')

    def test_the_step_end_to_end(self):
        none, app, both = "app=false\nengine=false\n", "app=true\nengine=false\n", "app=true\nengine=true\n"
        ci = ".github/workflows/ci.yml"
        for name, edit, expected in (
                ("a job no macOS job needs", self.write(ci, lambda t: t.replace("    name: SwiftLint\n", "    name: Lint\n")), none),
                ("the app job", self.write(ci, lambda t: t.replace("    timeout-minutes: 115\n", "    timeout-minutes: 90\n")), app),
                ("the app", self.write("App/A.swift", lambda t: "b\n"), app),
                ("the engine", self.write("Packages/HFRKit/Sources/Café.swift", lambda t: "b\n"), both),
                ("docs", self.write("docs/a.md", lambda t: "b\n"), none)):
            with self.subTest(name):
                self.assertEqual(self.run_step(name, edit), (0, expected))

    def test_the_step_fails_open(self):
        edit = self.write(".github/workflows/ci.yml", lambda t: CI)
        self.assertEqual(self.run_step("no ci.yml on the base", edit, base_ci=None), (0, "app=true\nengine=true\n"))
        # A failing diff fails the step: the macOS jobs run on a failed detection (their `if:`).
        status, output = self.run_step("no base", self.write("docs/a.md", lambda t: "b\n"), base_ref="gone")
        self.assertNotEqual(status, 0)
        self.assertEqual(output, "")
        self.assertEqual(CI.count("needs.app-changes.result != 'success' ||"), 2)


class MainTests(unittest.TestCase):
    def test_main_prints_github_outputs(self):
        self.enterContext(mock.patch.dict(os.environ, {"BASE_REF": ""}))
        for paths, expected in (("Packages/HFRKit/ENGINE.md\n", "app=false\nengine=false\n"),
                                ("App/SwiftHFR/X.swift\n\n", "app=true\nengine=false\n")):
            out = io.StringIO()
            with redirect_stdout(out):
                ci_changes.main([], io.StringIO(paths))
            self.assertEqual(out.getvalue(), expected)

    def test_main_applies_both_rules_together(self):
        """A licence header (#1173) and a change to ci.yml (#1111) in one PR: neither rule hides what the other finds."""
        page, test = CAPTURES + "x.html", "Packages/HFRKit/Tests/ATests.swift"
        with tempfile.TemporaryDirectory() as folder, redirect_stderr(io.StringIO()):
            same, other = Path(folder) / "same.yml", Path(folder) / "other.yml"
            same.write_text(CI, encoding="utf-8")
            other.write_text(CI.replace("    timeout-minutes: 115\n", "    timeout-minutes: 90\n"), encoding="utf-8")
            for paths, head, found, expected in (
                    ([test], same, {test}, (False, False)),
                    ([test], same, set(), (False, True)),
                    ([test, ci_changes.WORKFLOW], same, {test}, (False, False)),
                    ([test, ci_changes.WORKFLOW], other, {test}, (True, False)),
                    ([test, ci_changes.WORKFLOW], Path(folder) / "missing.yml", {test}, (True, True)),
                    ([test, page], same, {test}, (True, True))):
                with self.subTest(paths=paths, head=head.name, found=found), redirect_stdout(io.StringIO()) as out, \
                        mock.patch.dict(os.environ, {"BASE_REF": "dev-swift"}), \
                        mock.patch.object(ci_changes, "header_only_since", return_value=found) as since:
                    ci_changes.main(["--base-workflow", str(same), "--head-workflow", str(head)], io.StringIO("\n".join(paths)))
                    since.assert_called_once_with("dev-swift")
                    self.assertEqual(out.getvalue(), "app={}\nengine={}\n".format(*(str(job).lower() for job in expected)))


HEADER = "// SPDX-License-Identifier: X\n// Copyright © 2026 someone\n\n"


class HeaderOnlyTests(unittest.TestCase):
    """A real repository per test: the diff is git's own, not a hand-written one (#1173)."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.git("init", "-q")
        self.write("Packages/K/Sources/A.swift", "import B\n\nlet a = 1\n")
        self.write("Packages/K/Package.swift", "// swift-tools-version: 6.2\nimport PackageDescription\n")
        self.write("App/Mon écran.swift", "// Old comment\nlet b = 2\n")
        self.write("Packages/K/data.json", "{}\n")
        self.commit()
        self.git("update-ref", "refs/remotes/origin/base", "HEAD")

    def git(self, *args):
        subprocess.run(["git", "-C", str(self.root), "-c", "user.name=t", "-c", "user.email=t@example.com",
                        "-c", "commit.gpgsign=false", *args], check=True, capture_output=True)

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(text.encode("utf-8"))  # as is: no newline translation

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "x", "--allow-empty")

    def found(self, base="base"):
        self.commit()
        here = os.getcwd()
        os.chdir(self.root)
        try:
            return ci_changes.header_only_since(base)
        finally:
            os.chdir(here)

    def test_a_header_starts_nothing(self):
        self.write("Packages/K/Sources/A.swift", HEADER + "import B\n\nlet a = 1\n")
        self.write("App/Mon écran.swift", HEADER + "// Old comment\nlet b = 2\n")
        self.write("Packages/K/Package.swift",
                   "// swift-tools-version: 6.2\n" + HEADER + "import PackageDescription\n")
        paths = {"Packages/K/Sources/A.swift", "App/Mon écran.swift", "Packages/K/Package.swift"}
        found = self.found()
        self.assertEqual(found, paths)
        self.assertEqual(ci_changes.classify(paths, unchanged=found), (False, False))
        self.assertEqual(ci_changes.classify([*paths, "Packages/K/data.json"], unchanged=found), (True, True))

    def test_any_other_change_counts(self):
        path, code = "Packages/K/Sources/A.swift", "import B\n\nlet a = 1\n"
        for name, text in {
            "code next to the header": HEADER + "import B\n\nlet a = 2\n",
            "code inside the header": "// SPDX-License-Identifier: X\nlet c = 3\n" + code,
            "another comment": "// x\n" + code,
            "code after a bare carriage return": "// Copyright © 2026 x\rlet c = 3\n" + code,
            "a block comment": "/* x\n" + code,
            "a comment lower down": "import B\n// x\n\nlet a = 1\n",
            "a line removed": HEADER + "\nlet a = 1\n",
            "code that looks like a file name": "++ b/x\n" + code,
        }.items():
            with self.subTest(name):
                self.write(path, text)
                self.assertEqual(self.found(), set())

    def test_the_tools_version_stays_first(self):
        self.write("Packages/K/Package.swift", HEADER + "// swift-tools-version: 6.2\nimport PackageDescription\n")
        self.assertEqual(self.found(), set())

    def test_only_real_manifests_take_it_after_line_1(self):
        for name, manifest in (("Package@swift-6.3.swift", True), ("PackageList.swift", False)):
            path = f"Packages/K/{name}"
            self.write(path, "let a = \"\"\"\nb\n\"\"\"\n")
            self.commit()
            self.git("update-ref", "refs/remotes/origin/base", "HEAD")
            self.write(path, "let a = \"\"\"\n" + HEADER + "b\n\"\"\"\n")
            with self.subTest(name):
                self.assertEqual(self.found(), {path} if manifest else set())

    def test_new_deleted_and_other_files_count(self):
        self.write("Packages/K/Sources/New.swift", HEADER)
        self.write("Packages/K/data.json", "// x\n{}\n")
        (self.root / "App/Mon écran.swift").unlink()
        (self.root / "Packages/K/Sources/A.swift").chmod(0o755)
        self.assertEqual(self.found(), set())

    def test_no_base_or_a_failing_git_exempts_nothing(self):
        self.write("Packages/K/Sources/A.swift", HEADER + "import B\n\nlet a = 1\n")
        self.assertEqual(self.found(base=""), set())
        self.assertEqual(self.found(base="missing"), set())


if __name__ == "__main__":
    unittest.main()
