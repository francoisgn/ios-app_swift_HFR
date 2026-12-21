"""Tests for scripts/hfrkit-drift.py: the changelog check and the drift report (Packages/HFRKit/ENGINE.md)."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "hfrkit-drift.py"
PACKAGE = "Packages/HFRKit"
ENGINE = {
    "version": "1.0.0",
    "core": ["Package.swift", "Sources/HFRModels", "Sources/HFRParsing", "Tests/HFRParsingTests"],
    "local": ["Sources/HFRModels/Theme", "Sources/HFRStorage"],
    "meta": ["CHANGELOG.md", "ENGINE.md", "VERSION", "engine.json", "Sources/HFRModels/HFRKitVersion.swift"],
    "deviations": [],
}
CHANGELOG = "# HFRKit core changelog\n\n## [Unreleased]\n\n## [1.0.0] - 2026-12-21\n"


class Repo:
    """A throwaway git repository holding a minimal Packages/HFRKit."""

    def __init__(self, directory):
        self.root = Path(directory)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "user.name", "test")
        self.write("Package.swift", "// package\n")
        self.write("Sources/HFRModels/Topic.swift", "struct Topic {}\n")
        self.write("Sources/HFRModels/Theme/Theme.swift", "struct Theme {}\n")
        self.write("Sources/HFRStorage/Store.swift", "struct Store {}\n")
        self.write("Sources/HFRParsing/Parser.swift", "enum Parser {}\n")
        self.write("Tests/HFRParsingTests/Fixtures/MANIFEST.md", "| a |\n")
        self.write("VERSION", "1.0.0\n")
        self.write("CHANGELOG.md", CHANGELOG)
        self.write_engine(ENGINE)
        self.commit("base")

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.root), *args], capture_output=True, text=True, check=True).stdout

    def write(self, path, text):
        file = self.root / PACKAGE / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def remove(self, path):
        (self.root / PACKAGE / path).unlink()

    def write_engine(self, engine):
        self.write("engine.json", json.dumps(engine, indent=2))

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", message)
        return self.git("rev-parse", "HEAD").strip()

    def run(self, *args):
        return subprocess.run(
            [sys.executable, str(SCRIPT), "--repo", str(self.root), *args], capture_output=True, text=True, check=False
        )


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.repo = Repo(self.directory.name)
        self.base = self.repo.git("rev-parse", "HEAD").strip()

    def tearDown(self):
        self.directory.cleanup()

    def test_core_change_without_changelog_line_fails(self):
        self.repo.write("Sources/HFRParsing/Parser.swift", "enum Parser { case a }\n")
        self.repo.commit("core change")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn("Sources/HFRParsing/Parser.swift", result.stdout)

    def test_core_change_with_changelog_line_passes(self):
        self.repo.write("Sources/HFRParsing/Parser.swift", "enum Parser { case a }\n")
        self.repo.write("CHANGELOG.md", CHANGELOG.replace("## [Unreleased]\n", "## [Unreleased]\n\n- A case (#1, upstream).\n"))
        self.repo.commit("core change")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("1 core file(s) changed", result.stdout)

    def test_blank_changelog_touch_is_not_an_entry(self):
        self.repo.write("Sources/HFRParsing/Parser.swift", "enum Parser { case a }\n")
        self.repo.write("CHANGELOG.md", CHANGELOG + "\n")
        self.repo.commit("core change, blank line")
        self.assertEqual(self.repo.run("check", "--base", self.base).returncode, 1)

    def test_entry_under_a_released_version_is_not_an_entry(self):
        self.repo.write("Sources/HFRParsing/Parser.swift", "enum Parser { case a }\n")
        self.repo.write("CHANGELOG.md", CHANGELOG + "\n- Slipped into 1.0.0 (#1, upstream).\n")
        self.repo.commit("entry under a released section")
        self.assertEqual(self.repo.run("check", "--base", self.base).returncode, 1)

    def test_core_file_moved_out_of_the_core_needs_a_line(self):
        self.repo.git("mv", f"{PACKAGE}/Sources/HFRParsing/Parser.swift", f"{PACKAGE}/Sources/HFRStorage/Parser.swift")
        self.repo.commit("move out of the core")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn("Sources/HFRParsing/Parser.swift", result.stdout)

    def test_unclassified_source_path_fails(self):
        self.repo.write("Sources/HFRNew/A.swift", "enum A {}\n")
        self.repo.commit("new module")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1)
        self.assertIn("Sources/HFRNew/A.swift", result.stdout)

    def test_non_ascii_core_name_is_seen(self):
        self.repo.write("Tests/HFRParsingTests/Fixtures/R1-é page.html", "<html></html>\n")
        self.repo.commit("non-ASCII fixture")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1)
        self.assertIn("R1-é page.html", result.stdout)

    def test_package_manifest_is_core(self):
        self.repo.write("Package.swift", "// bumped\n")
        self.repo.commit("bump")
        self.assertEqual(self.repo.run("check", "--base", self.base).returncode, 1)

    def test_dependabot_bump_needs_no_line(self):
        self.repo.write("Package.swift", "// bumped\n")
        self.repo.commit("bump")
        result = self.repo.run("check", "--base", self.base, "--head-ref", "dependabot/swift/swiftsoup-2.15.0")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("release PR adds it", result.stdout)

    def test_local_meta_and_markdown_changes_need_no_line(self):
        self.repo.write("Sources/HFRModels/Theme/Theme.swift", "struct Theme { var a = 1 }\n")
        self.repo.write("Sources/HFRStorage/Store.swift", "struct Store { var a = 1 }\n")
        self.repo.write("Sources/HFRModels/HFRKitVersion.swift", "enum HFRKitVersion {}\n")
        self.repo.write("Tests/HFRParsingTests/Fixtures/MANIFEST.md", "| b |\n")
        self.repo.commit("local only")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("0 core file(s) changed", result.stdout)

    def test_version_must_be_semver(self):
        self.repo.write("VERSION", "1.0\n")
        self.repo.commit("bad version")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1)
        self.assertIn("X.Y.Z", result.stdout)

    def test_version_must_match_engine_json(self):
        self.repo.write("VERSION", "1.1.0\n")
        self.repo.write("CHANGELOG.md", CHANGELOG + "\n## [1.1.0] - 2026-12-22\n")
        self.repo.commit("release without engine.json")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1)
        self.assertIn("claims '1.0.0'", result.stdout)

    def test_version_needs_a_changelog_section(self):
        self.repo.write("VERSION", "1.1.0\n")
        self.repo.write_engine({**ENGINE, "version": "1.1.0"})
        self.repo.commit("release without a section")
        result = self.repo.run("check", "--base", self.base)
        self.assertEqual(result.returncode, 1)
        self.assertIn("## [1.1.0]", result.stdout)

    def test_deviation_without_reason_is_refused(self):
        self.repo.write_engine({**ENGINE, "deviations": [{"path": "Sources/HFRParsing", "kind": "modified"}]})
        self.repo.commit("bad deviation")
        result = self.repo.run("check", "--base", self.base)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("reason", result.stdout + result.stderr)


class ReportTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.repo = Repo(self.directory.name)
        self.repo.git("tag", "hfrkit-v1.0.0")
        self.repo.git("switch", "-q", "-c", "downstream")

    def tearDown(self):
        self.directory.cleanup()

    def report(self, *extra):
        return self.repo.run("report", "--downstream", "downstream", *extra)

    def test_identical_core_is_ok_and_reads_the_claimed_tag(self):
        result = self.report("--fail-on-drift")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("against `hfrkit-v1.0.0`", result.stdout)
        self.assertIn("| `drift` | 0 |", result.stdout)

    def test_undeclared_change_is_drift(self):
        self.repo.remove("Sources/HFRParsing/Parser.swift")
        self.repo.commit("downstream removal")
        result = self.report("--fail-on-drift")
        self.assertEqual(result.returncode, 1)
        self.assertIn("| `Sources/HFRParsing/Parser.swift` | removed |", result.stdout)

    def test_declared_directory_covers_its_files_and_local_is_never_drift(self):
        self.repo.remove("Sources/HFRParsing/Parser.swift")
        self.repo.write("Sources/HFRModels/Theme/Theme.swift", "// downstream theme\n")
        self.repo.remove("Sources/HFRStorage/Store.swift")
        deviation = {"path": "Sources/HFRParsing", "kind": "removed", "reason": "product removal", "ref": "x#1"}
        self.repo.write_engine({**ENGINE, "deviations": [deviation]})
        self.repo.commit("declared")
        result = self.report("--fail-on-drift")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("| `declared` | 1 |", result.stdout)
        self.assertIn("removed; product removal (x#1)", result.stdout)
        self.assertIn("| `local` | 2 |", result.stdout)

    def test_deviation_of_another_kind_is_drift(self):
        self.repo.write("Sources/HFRParsing/Parser.swift", "enum Parser { case downstream }\n")
        deviation = {"path": "Sources/HFRParsing", "kind": "removed", "reason": "r", "ref": "x#3"}
        self.repo.write_engine({**ENGINE, "deviations": [deviation]})
        self.repo.commit("modified, declared removed")
        result = self.report("--fail-on-drift")
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn("modified, declared removed (x#3)", result.stdout)
        self.assertNotIn("Stale deviations", result.stdout)

    def test_unclassified_path_and_non_ascii_name_are_reported(self):
        self.repo.write("Sources/HFRNew/A.swift", "enum A {}\n")
        self.repo.write("Tests/HFRParsingTests/Fixtures/R1-é.html", "<html></html>\n")
        self.repo.commit("unclassified and non-ASCII")
        result = self.report("--fail-on-drift")
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("| `unclassified` | 1 |", result.stdout)
        self.assertIn("| `Tests/HFRParsingTests/Fixtures/R1-é.html` | added |", result.stdout)

    def test_meta_files_are_not_compared(self):
        self.repo.write("VERSION", "0.9.0\n")
        self.repo.write("Sources/HFRModels/HFRKitVersion.swift", "// 0.9.0\n")
        self.repo.write_engine({**ENGINE, "version": "0.9.0"})
        self.repo.commit("claims 0.9.0")
        result = self.report("--upstream", "hfrkit-v1.0.0", "--fail-on-drift")
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("Claimed version: **0.9.0**", result.stdout)

    def test_deviation_matching_upstream_again_is_stale(self):
        deviation = {"path": "Sources/HFRModels/Topic.swift", "kind": "modified", "reason": "r", "ref": "x#2"}
        self.repo.write_engine({**ENGINE, "deviations": [deviation]})
        self.repo.commit("stale deviation")
        result = self.report()
        self.assertIn("Stale deviations", result.stdout)
        self.assertIn("- `Sources/HFRModels/Topic.swift`", result.stdout)

    def test_downstream_without_engine_json_needs_upstream(self):
        self.repo.remove("engine.json")
        self.repo.commit("no engine.json")
        self.assertNotEqual(self.report().returncode, 0)
        result = self.report("--upstream", "hfrkit-v1.0.0")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("none (no engine.json)", result.stdout)


if __name__ == "__main__":
    unittest.main()
