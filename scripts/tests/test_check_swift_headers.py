"""Tests for scripts/check-swift-headers.py: the licence header at the top of every tracked Swift file (#1181)."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "check-swift-headers.py"
LICENCE = "// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0\n"
COPYRIGHT = "// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors\n"
HEADER = LICENCE + COPYRIGHT
TOOLS = "// swift-tools-version: 6.2\n"
SOURCE = "Packages/HFRKit/Sources/K/A.swift"
MANIFEST = "Packages/HFRKit/Package.swift"


class CheckSwiftHeadersTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)

    def write(self, path, text, track=True):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(text.encode("utf-8"))
        if track:
            subprocess.run(["git", "add", "--", path], cwd=self.root, check=True)

    def run_check(self):
        return subprocess.run([sys.executable, str(SCRIPT), str(self.root)], capture_output=True, text=True,
                              encoding="utf-8", check=False)

    def assert_refused(self, path, text):
        self.write(path, text)
        result = self.run_check()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn(f"  {path}\n", result.stdout)
        self.assertIn(HEADER, result.stdout)  # the two lines to add

    def assert_passes(self):
        result = self.run_check()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_correct_files_pass(self):
        self.write(SOURCE, HEADER + "\nimport Foundation\n")
        self.write(MANIFEST, TOOLS + HEADER + "\nimport PackageDescription\n")
        self.assert_passes()

    def test_missing_header_is_refused(self):
        self.assert_refused(SOURCE, "import Foundation\n")

    def test_empty_file_is_refused(self):
        self.assert_refused(SOURCE, "")

    def test_wrong_first_line_is_refused(self):
        self.assert_refused(SOURCE, "// SPDX-License-Identifier: MIT\n" + COPYRIGHT)

    def test_wrong_second_line_is_refused(self):
        self.assert_refused(SOURCE, LICENCE + "// Copyright © 2026 someone else\n")

    def test_header_not_at_the_top_is_refused(self):
        self.assert_refused(SOURCE, "\n" + HEADER)

    def test_crlf_header_is_refused(self):
        self.assert_refused(SOURCE, HEADER.replace("\n", "\r\n"))

    def test_manifest_without_header_is_refused(self):
        self.assert_refused(MANIFEST, TOOLS + "import PackageDescription\n")

    def test_manifest_with_the_header_above_the_tools_version_is_refused(self):
        self.assert_refused(MANIFEST, HEADER + TOOLS)

    def test_only_a_manifest_may_start_with_the_tools_version(self):
        self.assert_refused(SOURCE, TOOLS + HEADER)

    def test_every_missing_file_is_named(self):
        other = "Packages/HFRKit/Tests/KTests/BTests.swift"
        self.write(SOURCE, "let a = 1\n")
        self.write(other, "let b = 2\n")
        result = self.run_check()
        self.assertIn(f"  {SOURCE}\n", result.stdout)
        self.assertIn(f"  {other}\n", result.stdout)

    def test_untracked_files_other_types_and_other_folders_are_left_alone(self):
        self.write(SOURCE, HEADER)
        self.write("Packages/HFRKit/Sources/K/Scratch.swift", "let a = 1\n", track=False)
        self.write("Packages/HFRKit/README.md", "text\n")
        self.write("App/App.swift", "let a = 1\n")
        self.assert_passes()

    def test_a_folder_without_any_swift_file_fails(self):
        result = self.run_check()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("No tracked Swift file under Packages/HFRKit", result.stdout)


if __name__ == "__main__":
    unittest.main()
