"""Tests of scripts/ci_changes.py: which changes start the macOS jobs (#1106)."""
import io
import re
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path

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
        self.assertEqual(ci_changes.classify(["scripts/ci_changes.py"]), (True, True))  # the rule itself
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
        out = io.StringIO()
        with redirect_stdout(out):
            ci_changes.main(io.StringIO("Packages/HFRKit/ENGINE.md\n"))
        self.assertEqual(out.getvalue(), "app=false\nengine=false\n")
        out = io.StringIO()
        with redirect_stdout(out):
            ci_changes.main(io.StringIO("App/SwiftHFR/X.swift\n\n"))
        self.assertEqual(out.getvalue(), "app=true\nengine=false\n")


if __name__ == "__main__":
    unittest.main()
