"""Tests of scripts/ci_changes.py: which changes start the macOS jobs (#1106)."""
import io
import os
import re
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import ci_changes  # noqa: E402

# The rule ci.yml applied before #1106, kept to show where the new one differs and where it must not.
OLD_APP = re.compile(r"^(App/|Packages/|\.github/workflows/(ci|ci-scope)\.yml$|scripts/ci_scope\.py$"
                     r"|\.github/flaky-tests\.txt$|scripts/flaky_tests\.py$)")
OLD_ENGINE = re.compile(r"^(Packages/|\.github/workflows/(ci|ci-scope)\.yml$|scripts/ci_scope\.py$)")


def old(paths):
    return any(OLD_APP.match(p) for p in paths), any(OLD_ENGINE.match(p) for p in paths)


class ClassifyTests(unittest.TestCase):
    def test_markdown_under_packages_starts_no_macos_job(self):
        for paths in (["Packages/HFRKit/ENGINE.md"],
                      ["Packages/HFRKit/CHANGELOG.md", "docs/LOTS.md"],
                      ["Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/MANIFEST.md"],
                      ["Packages/HFRKit/NOTES.MD"]):
            with self.subTest(paths=paths):
                self.assertEqual(ci_changes.classify(paths), (False, False))
                self.assertEqual(old(paths), (True, True))  # #1104: the old rule ran both jobs

    def test_any_other_file_under_packages_starts_both(self):
        for path in ("Packages/HFRKit/Sources/HFRModels/HFRKitVersion.swift",
                     "Packages/HFRKit/Package.swift",
                     "Packages/HFRKit/Package.resolved",
                     "Packages/HFRKit/VERSION",
                     "Packages/HFRKit/engine.json",
                     "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/captures/T1071a.html",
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

    def test_docs_and_tooling_start_nothing(self):
        for paths in ([], [""], ["docs/LOTS.md"], ["scripts/hfrkit-drift.py"], ["README.md", ".github/labels.yml"]):
            with self.subTest(paths=paths):
                self.assertEqual(ci_changes.classify(paths), (False, False))

    def test_same_as_the_old_rule_outside_markdown_under_packages(self):
        paths = ["App/SwiftHFR/X.swift", "App/README.md", "Packages/HFRKit/Package.swift", "docs/a.md",
                 ".github/workflows/ci.yml", ".github/workflows/ci-scope.yml", "scripts/ci_scope.py",
                 ".github/flaky-tests.txt", "scripts/flaky_tests.py", ".github/workflows/codeql.yml",
                 "Packages/HFRKit/Tests/HFRParsingTests/Fixtures/x.json", "tooling/roadmap/hygiene.py"]
        for path in paths:
            with self.subTest(path=path):
                self.assertEqual(ci_changes.classify([path]), old([path]))

    def test_ci_yml_calls_the_script_on_unquoted_paths(self):
        workflow = (Path(__file__).resolve().parents[2] / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        self.assertNotIn("grep -qE '^(App/|Packages/", workflow)
        job = workflow.split("\n  app-changes:\n", 1)[1].split("\n  app:\n", 1)[0]
        self.assertIn("git -c core.quotePath=false diff --no-renames --name-only", job)
        self.assertIn("python3 scripts/ci_changes.py <", job)

    def test_main_prints_github_outputs(self):
        self.enterContext(mock.patch.dict(os.environ, {"BASE_REF": ""}))
        out = io.StringIO()
        with redirect_stdout(out):
            ci_changes.main(io.StringIO("Packages/HFRKit/ENGINE.md\n"))
        self.assertEqual(out.getvalue(), "app=false\nengine=false\n")
        out = io.StringIO()
        with redirect_stdout(out):
            ci_changes.main(io.StringIO("App/SwiftHFR/X.swift\n\n"))
        self.assertEqual(out.getvalue(), "app=true\nengine=false\n")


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
        self.assertEqual(ci_changes.classify(paths, found), (False, False))
        self.assertEqual(ci_changes.classify([*paths, "Packages/K/data.json"], found), (True, True))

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
