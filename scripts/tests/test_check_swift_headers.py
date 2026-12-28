"""Tests for scripts/check-swift-headers.py: the licence header at the top of every tracked Swift file (#1181, #1202)."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "check-swift-headers.py"
LICENCE = "// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0\n"
COPYRIGHT = "// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors\n"
HEADER = LICENCE + COPYRIGHT
LEGACY_HEADER = LICENCE + COPYRIGHT.rstrip("\n") + " and the legacy authors in CREDITS.md\n"
ENGINE_NOTE = "// Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn\n"
APP_NOTE = "// UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn\n"
TOOLS = "// swift-tools-version: 6.2\n"
SOURCE = "Packages/HFRKit/Sources/K/A.swift"
MANIFEST = "Packages/HFRKit/Package.swift"


class CheckSwiftHeadersTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        for folder in ("Packages/HFRKit", "App", "tooling"):  # an empty folder fails the check
            self.write(f"{folder}/Base.swift", HEADER)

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
        self.write("docs/Sample.swift", "let a = 1\n")
        self.assert_passes()

    def test_every_folder_is_checked(self):
        for path in ("App/SwiftHFR/A.swift", "App/SwiftHFRTests/ATests.swift", "tooling/art/derive.swift"):
            with self.subTest(path):
                self.assert_refused(path, "let a = 1\n")

    def test_a_folder_without_any_swift_file_fails(self):
        for folder in ("Packages/HFRKit", "App", "tooling"):
            with self.subTest(folder):
                subprocess.run(["git", "rm", "-qf", f"{folder}/Base.swift"], cwd=self.root, check=True)
                result = self.run_check()
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn(f"No tracked Swift file under {folder}:", result.stdout)
                self.write(f"{folder}/Base.swift", HEADER)

    def test_a_versioned_manifest_follows_the_manifest_rule(self):
        path = "Packages/HFRKit/Package@swift-6.2.swift"
        self.write(path, TOOLS + HEADER)
        self.assert_passes()
        self.assert_refused(path, TOOLS + "import PackageDescription\n")

    def test_an_upper_case_extension_is_checked(self):
        self.assert_refused("App/Upper.SWIFT", "let a = 1\n")

    def test_a_broken_symlink_is_refused(self):
        link = self.root / "App/Link.swift"
        link.symlink_to("Nowhere.swift")
        subprocess.run(["git", "add", "--", "App/Link.swift"], cwd=self.root, check=True)
        result = self.run_check()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn("  App/Link.swift\n", result.stdout)

    def test_a_file_deleted_in_the_working_tree_is_skipped(self):
        self.write(SOURCE, "let a = 1\n")
        (self.root / SOURCE).unlink()
        self.assert_passes()


class PortRuleTests(unittest.TestCase):
    """Which files are ports of legacy code, and the line they must take (#1202)."""

    setUp = CheckSwiftHeadersTests.setUp
    write = CheckSwiftHeadersTests.write
    run_check = CheckSwiftHeadersTests.run_check
    assert_passes = CheckSwiftHeadersTests.assert_passes
    path = "App/SwiftHFR/A.swift"

    PORTS = (
        "// Port of HFRswift/Swift/A.swift (A) @ 87fe0d1c.",
        "// Port of Classes/Forum.m @ 87fe0d1c.",
        "/// Port of `-[NSString filterTU]`.",
        "// Port of the legacy `nb_mp` writes.",
        "/// Ports `ObjCForumsParser.parseForumsFromData:`.",
        "/// The pure edits, ported from the legacy engine.",
        "enum A {\n    /// Narrows the quote: a port of\n    /// `ReplyQuoteSelectionFormatter`.\n}",
        "// A.swift: port of SuperHFRplus/A.m.",
        "/// Port of -[Forum getHFRID].",
        "/// Port of legacy's rules.",
        "// Port of Forum.m.",
        "/// Port of Forum (`Classes/Forum.m`).",
        "/// Port of Forum (Forum.m:34-60).",
    )
    NOT_PORTS = (
        "// Port of none @ 87fe0d1c: legacy has no such screen.",
        "// Port: none @ 87fe0d1c.",
        "/// The operator's decision, not a port of the legacy tint.",
        "/// Lookups match legacy `Forum.m:34-60`.",
        "/// A port of 127.0.0.1 that refuses connections.",
        "/// The types are strings, numbers, arrays of ports; no URL.",
        "let note = \"Port of the legacy\"",
        "/// Not ported from `Forum.m`.",
        "/// This isn't a port of `Forum.m`.",
        "/// This isn’t a port of `Forum.m`.",
        "let a = 1 // Port of the legacy table.",
        "/// A port of Forum (the listener's).",
    )

    def test_a_port_with_the_default_line_is_refused(self):
        for body in self.PORTS:
            with self.subTest(body):
                self.write(self.path, f"{HEADER}\n{body}\n")
                result = self.run_check()
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                self.assertIn(f"without a legacy header:\n  {self.path}\n", result.stdout)
                self.assertIn(LEGACY_HEADER.split("\n")[1], result.stdout)

    def test_a_port_with_the_legacy_line_passes(self):
        for body in self.PORTS:
            with self.subTest(body):
                self.write(self.path, f"{LEGACY_HEADER}\n{body}\n")
                self.assert_passes()

    def test_a_file_that_is_not_a_port_takes_the_default_line(self):
        for body in self.NOT_PORTS:
            with self.subTest(body):
                self.write(self.path, f"{HEADER}\n{body}\n")
                self.assert_passes()

    def test_a_file_that_is_not_a_port_may_keep_the_legacy_line(self):
        self.write(self.path, f"{LEGACY_HEADER}\nlet a = 1\n")
        self.assert_passes()

    def test_a_port_without_header_is_shown_the_legacy_line(self):
        self.write(self.path, "// Port of HFRswift/Swift/A.swift @ 87fe0d1c.\n")
        result = self.run_check()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn(LEGACY_HEADER, result.stdout)


class RewriteHeaderTests(unittest.TestCase):
    """The headers of a rewrite: the default line, then where the legacy logic or UI comes from (#1209)."""

    setUp = CheckSwiftHeadersTests.setUp
    write = CheckSwiftHeadersTests.write
    run_check = CheckSwiftHeadersTests.run_check
    assert_passes = CheckSwiftHeadersTests.assert_passes
    engine = SOURCE
    app = "App/SwiftHFR/A.swift"
    port = "\n// Port of Classes/Forum.m @ 87fe0d1c.\n"

    def assert_fails(self, path, text, message):
        self.write(path, text)
        result = self.run_check()
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIn(message, result.stdout)
        self.assertIn(f"  {path}\n", result.stdout)
        self.write(path, HEADER)

    def test_a_port_passes_with_the_note_of_its_folder(self):
        self.write(self.engine, HEADER + ENGINE_NOTE + self.port)
        self.write(self.app, HEADER + APP_NOTE + self.port)
        self.write(MANIFEST, TOOLS + HEADER + ENGINE_NOTE)
        self.assert_passes()

    def test_a_rewrite_need_not_say_it_is_a_port(self):
        self.write(self.engine, HEADER + ENGINE_NOTE + "\nlet a = 1\n")
        self.assert_passes()

    def test_a_note_outside_its_folder_is_refused(self):
        for path, note in ((self.engine, APP_NOTE), (self.app, ENGINE_NOTE), ("tooling/art/a.swift", APP_NOTE),
                           ("tooling/art/a.swift", ENGINE_NOTE)):
            with self.subTest(path=path, note=note):
                self.assert_fails(path, HEADER + note, "wrong legacy note")

    def test_a_misspelt_or_misplaced_note_is_refused(self):
        for text in (HEADER + APP_NOTE.replace("francoisgn", "someone"), HEADER + "\n" + APP_NOTE,
                     LEGACY_HEADER + APP_NOTE, HEADER + APP_NOTE + ENGINE_NOTE):
            with self.subTest(text):
                self.assert_fails(self.app, text, "wrong legacy note")

    def test_a_third_line_that_is_nearly_a_note_is_refused(self):
        for line in ("// UI from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn\n",
                     "// logic and UI from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn\n",
                     "// Rewritten for SwiftHFR by github.com/francoisgn\n", "/// Taken from the Legacy App.\n"):
            for first in (HEADER, LEGACY_HEADER):
                with self.subTest(line=line, first=first):
                    self.assert_fails(self.app, first + line, "wrong legacy note")

    def test_the_legacy_line_with_an_exact_note_is_refused(self):
        for path, note in ((self.engine, ENGINE_NOTE), (self.app, APP_NOTE)):
            with self.subTest(path):
                self.assert_fails(path, LEGACY_HEADER + note, "wrong legacy note")

    def test_a_comment_about_the_legacy_app_elsewhere_is_left_alone(self):
        self.write(self.app, HEADER + "\n// Logic from the legacy app is described in the spec.\n")
        self.assert_passes()

    def test_a_port_without_header_is_told_the_headers_of_its_folder(self):
        for path, note, other in ((self.engine, ENGINE_NOTE, APP_NOTE), (self.app, APP_NOTE, ENGINE_NOTE)):
            with self.subTest(path):
                self.write(path, "// Port of Classes/Forum.m @ 87fe0d1c.\n")
                result = self.run_check()
                self.assertIn(LEGACY_HEADER, result.stdout)
                self.assertIn(note, result.stdout)
                self.assertNotIn(other, result.stdout)
                self.write(path, HEADER)


if __name__ == "__main__":
    unittest.main()
