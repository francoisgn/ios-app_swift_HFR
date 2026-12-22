"""Tests for tooling/device-data/transfer-app-data.sh (#1021), run against a stub `xcrun` that plays the device.

The stub answers `devicectl device info apps` with a listing and `device copy from` with a fixture container, and logs
every call, so a test sees whether anything would have been written to the phone. No device, no network.
"""
import os
import plistlib
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SCRIPT = ROOT / "tooling/device-data/transfer-app-data.sh"
OLD = "hfrplus.red.super.testfgu"
NEW = "com.francois-g.hfrbeta"

STUB = """#!/usr/bin/env bash
printf '%s\\n' "$*" >>"$STUB_LOG"
case "$*" in
  *"device info apps"*) cat "$STUB_APPS" ;;
  *"device copy from"*)
    while [ $# -gt 0 ]; do [ "$1" = --destination ] && dest="$2"; shift; done
    cp -R "$STUB_CONTAINER/." "$dest" ;;
esac
"""


class DeviceDataTransferTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.tmp = Path(self.folder.name).resolve()
        self.bin = self.tmp / "bin"
        self.bin.mkdir()
        (self.bin / "xcrun").write_text(STUB)
        (self.bin / "xcrun").chmod(0o755)
        self.log = self.tmp / "calls.log"
        self.log.touch()
        self.apps = self.tmp / "apps.txt"
        self.apps.write_text(f"HFR old   {OLD}   5.0  1\nHFR β   {NEW}   1.0.0  1\n")
        self.container = self.tmp / "container"
        for name in ("Documents/a.txt", "Library/Application Support/Drafts/d.json", "Library/Caches/c.bin",
                     "Library/Cookies/Cookies.binarycookies", "Library/WebKit/w.db", "Library/HTTPStorages/h.db",
                     "SystemData/s.bin", "tmp/t.txt"):
            path = self.container / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("x")
        preferences = self.container / f"Library/Preferences/{OLD}.plist"
        preferences.parent.mkdir(parents=True)
        preferences.write_bytes(plistlib.dumps({"k": 1}))

    def tearDown(self):
        self.folder.cleanup()

    def run_script(self, work: str, *extra: str) -> tuple[int, str]:
        env = {"PATH": f"{self.bin}:{os.environ['PATH']}", "NO_COLOR": "1", "HOME": str(self.tmp),
               "STUB_LOG": str(self.log), "STUB_APPS": str(self.apps), "STUB_CONTAINER": str(self.container)}
        done = subprocess.run(["bash", str(SCRIPT), "--device", "UDID", "--from", OLD, "--to", NEW, "--work", work, *extra],
                              capture_output=True, text=True, check=False, env=env, timeout=60)
        return done.returncode, done.stdout + done.stderr

    def writes(self) -> list[str]:
        return [line for line in self.log.read_text().splitlines() if "copy to" in line]

    def files(self, work: Path) -> list[str]:
        return [line.strip() for line in (work / "files-to-copy.txt").read_text().splitlines()]

    def test_a_dry_run_prepares_only_what_the_guide_says_moves(self):
        work = self.tmp / "run1"
        rc, out = self.run_script(str(work))
        self.assertEqual(rc, 0, out)
        self.assertEqual(sorted(self.files(work)), sorted([
            "Documents/a.txt", "Library/Application Support/Drafts/d.json", f"Library/Preferences/{NEW}.plist"]))
        self.assertEqual(self.writes(), [])

    def test_apply_saves_the_target_before_it_writes(self):
        work = self.tmp / "run2"
        rc, out = self.run_script(str(work), "--apply")
        self.assertEqual(rc, 0, out)
        calls = [line for line in self.log.read_text().splitlines() if "device copy" in line]
        self.assertEqual(["copy from" in c for c in calls], [True, True, False])
        self.assertIn(f"--domain-identifier {NEW}", calls[1])
        self.assertIn(f"--domain-identifier {NEW}", calls[2])
        self.assertTrue((work / f"before-{NEW}").is_dir())

    def test_a_work_path_with_special_characters_is_listed_right(self):
        for name in ("transfer[run", "a#b", "with space"):
            work = self.tmp / name
            rc, out = self.run_script(str(work))
            self.assertEqual(rc, 0, out)
            self.assertIn("Documents/a.txt", self.files(work), name)

    def test_a_work_path_that_climbs_back_into_a_repository_is_refused(self):
        repo = self.tmp / "repo"
        repo.mkdir()
        subprocess.run(["git", "init", "-q", str(repo)], check=True)
        (self.tmp / "outside").mkdir()
        for work in (f"{self.tmp}/outside/missing/../../repo/private", f"{repo}/private", f"{self.tmp}/outside/.."):
            rc, out = self.run_script(work)
            self.assertEqual(rc, 1, f"{work}\n{out}")
        self.assertFalse((repo / "private").exists())
        self.assertEqual(self.log.read_text(), "")

    def test_an_installed_app_is_found_early_in_a_large_listing(self):
        filler = "".join(f"App {i}   com.example.app{i}   1.0  1\n" for i in range(40000))
        self.apps.write_text(self.apps.read_text() + filler)
        rc, out = self.run_script(str(self.tmp / "run3"))
        self.assertEqual(rc, 0, out)

    def test_a_missing_target_app_stops_before_any_copy(self):
        self.apps.write_text(f"HFR old   {OLD}   5.0  1\n")
        rc, out = self.run_script(str(self.tmp / "run4"))
        self.assertEqual(rc, 1, out)
        self.assertIn(f"{NEW} is not installed", out)
        self.assertNotIn("copy", self.log.read_text())

    def test_a_file_that_cannot_be_prepared_stops_the_run(self):
        # The pulled copy holds an unreadable file: the run must not go on with a partial set.
        (self.bin / "xcrun").write_text(STUB.replace('"$dest" ;;', '"$dest"; chmod 000 "$dest/Documents/a.txt" ;;'))
        rc, out = self.run_script(str(self.tmp / "run5"), "--apply")
        self.assertNotEqual(rc, 0, out)
        self.assertEqual(self.writes(), [])


if __name__ == "__main__":
    unittest.main()
