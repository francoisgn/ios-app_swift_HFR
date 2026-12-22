"""Tests for tooling/device-data/transfer-app-data.sh (#1021), run against a stub `xcrun` that plays the device.

The stub keeps one folder per app container: `device copy from` reads it and `device copy to` writes it, so a test sees what
the phone would hold afterwards. `STUB_FAIL` is a pattern of calls that fail,
`STUB_FAIL_LATE` of calls that copy, then fail, `STUB_MODE` a call that lies (exit 0). No device,
no network.
"""
import os
import plistlib
import shutil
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
if [ -n "${STUB_FAIL:-}" ] && [[ "$*" == *$STUB_FAIL* ]]; then exit 1; fi
call="$*"
while [ $# -gt 0 ]; do
  case "$1" in --source) src="$2" ;; --destination) dest="$2" ;; --domain-identifier) id="$2" ;; esac
  shift
done
case "$call" in
  *"device info apps"*) cat "$STUB_APPS" ;;
  *"device copy from"*)
    case "${STUB_MODE:-}" in
      empty-pull) exit 0 ;;
      nested-pull) dest="$dest/$id"; mkdir -p "$dest" ;;
    esac
    cp -R "$STUB_DEVICE/$id/." "$dest" ;;
  *"device copy to"*)
    to="$STUB_DEVICE/$id$dest"
    case "${STUB_MODE:-}" in
      lost-write) exit 0 ;;
      nested-write) to="$to/copied"; mkdir -p "$to" ;;
    esac
    cp -R "$src" "$to"
    if [ "${STUB_MODE:-}" = changed-write ]; then printf 'other' >"$STUB_DEVICE/$id/Documents/a.txt"; fi ;;
esac
if [ -n "${STUB_FAIL_LATE:-}" ] && [[ "$call" == *$STUB_FAIL_LATE* ]]; then exit 1; fi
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
        self.device = self.tmp / "device"
        self.container = self.device / OLD
        (self.device / NEW / "Library/Preferences").mkdir(parents=True)
        (self.device / NEW / "Library/Preferences/kept.plist").write_text("target")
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

    def run_script(self, work: str, *extra: str, args: list[str] | None = None, **stub: str) -> tuple[int, str]:
        env = {"PATH": f"{self.bin}:{os.environ['PATH']}", "NO_COLOR": "1", "HOME": str(self.tmp), "STUB_LOG": str(self.log),
               "STUB_APPS": str(self.apps), "STUB_DEVICE": str(self.device), **stub}
        if args is None:
            args = ["--device", "UDID", "--from", OLD, "--to", NEW, "--work", work]
        done = subprocess.run(["bash", str(SCRIPT), *args, *extra], capture_output=True, text=True, check=False, env=env, timeout=60)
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

    def test_apply_saves_the_target_writes_the_prepared_files_and_reads_them_back(self):
        work = self.tmp / "run2"
        rc, out = self.run_script(str(work), "--apply")
        self.assertEqual(rc, 0, out)
        self.assertIn("Done", out)
        calls = [line for line in self.log.read_text().splitlines() if "device copy" in line]
        base = "--device UDID --domain-type appDataContainer --domain-identifier"
        self.assertEqual(calls, [
            f"devicectl device copy from {base} {OLD} --source / --destination {work}/from-{OLD}",
            f"devicectl device copy from {base} {NEW} --source / --destination {work}/before-{NEW}",
            f"devicectl device copy to {base} {NEW} --source {work}/to-{NEW}/. --destination /",
            f"devicectl device copy from {base} {NEW} --source / --destination {work}/after-{NEW}"])
        target = self.device / NEW
        self.assertEqual(sorted(str(p.relative_to(target)) for p in target.rglob("*") if p.is_file()), sorted([
            "Documents/a.txt", "Library/Application Support/Drafts/d.json", f"Library/Preferences/{NEW}.plist",
            "Library/Preferences/kept.plist"]))
        self.assertEqual((work / f"before-{NEW}/Library/Preferences/kept.plist").read_text(), "target")
        self.assertFalse((work / f"before-{NEW}/Documents").exists(), "the save must be older than the write")
        self.assertEqual(work.stat().st_mode & 0o777, 0o700)

    def test_a_write_that_did_not_arrive_is_not_reported_as_done(self):
        for mode in ("lost-write", "nested-write", "changed-write"):
            rc, out = self.run_script(str(self.tmp / mode), "--apply", STUB_MODE=mode)
            self.assertEqual(rc, 1, f"{mode}\n{out}")
            self.assertNotIn("Done", out, mode)
            self.assertIn("a.txt", out, mode)

    def test_a_pull_without_a_container_in_it_stops_before_any_write(self):
        for mode in ("empty-pull", "nested-pull"):
            rc, out = self.run_script(str(self.tmp / mode), "--apply", STUB_MODE=mode)
            self.assertEqual(rc, 1, f"{mode}\n{out}")
            self.assertIn("No Library folder", out, mode)
        self.assertEqual(self.writes(), [])

    def test_a_container_with_nothing_to_move_stops_before_any_write(self):
        for name in ("Documents", "Library/Application Support", "Library/Preferences"):
            shutil.rmtree(self.container / name)
        rc, out = self.run_script(str(self.tmp / "none"), "--apply")
        self.assertEqual(rc, 1, out)
        self.assertEqual(self.writes(), [])

    def test_a_failed_device_call_stops_the_run(self):
        for call, writes in ((f"copy from*{OLD}", 0), (f"copy from*{NEW}", 0), ("copy to", 1), ("after-", 1), ("info apps", 0)):
            for when in ("STUB_FAIL", "STUB_FAIL_LATE"):
                self.log.write_text("")
                rc, out = self.run_script(str(self.tmp / f"{when}{len(call)}"), "--apply", **{when: call})
                self.assertEqual(rc, 1, f"{when} {call}\n{out}")
                self.assertIn("[ko]", out, call)
                self.assertNotIn("Done", out, call)
                self.assertEqual(len(self.writes()), writes, f"{when} {call}")

    def test_wrong_arguments_are_refused_before_the_device_is_touched(self):
        full = ["--device", "UDID", "--from", OLD, "--to", NEW, "--work", str(self.tmp / "w")]
        cases = {"same id": full[:4] + ["--to", OLD] + full[6:], "relative work": full[:6] + ["--work", "w"],
                 "unknown option": [*full, "--force"]}
        cases |= {f"no {full[i]}": full[:i] + full[i + 2:] for i in range(0, 8, 2)}
        for name, args in cases.items():
            rc, out = self.run_script("", args=args)
            self.assertEqual(rc, 1, f"{name}\n{out}")
        self.assertEqual(self.log.read_text(), "")

    def test_a_used_work_folder_is_refused(self):
        self.assertEqual(self.run_script(str(self.tmp / "twice"))[0], 0)
        self.log.write_text("")
        rc, out = self.run_script(str(self.tmp / "twice"), "--apply")
        self.assertEqual(rc, 1, out)
        self.assertNotIn("copy", self.log.read_text())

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

    def test_a_missing_app_stops_before_any_copy(self):
        listed = {OLD: f"HFR old   {OLD}   5.0  1\n", NEW: f"HFR β   {NEW}   1.0.0  1\n"}
        for missing in listed:
            # An id that only starts with the missing one is another app.
            self.apps.write_text("".join(row for name, row in listed.items() if name != missing) + f"Other   {missing}.tests   1  1\n")
            rc, out = self.run_script(str(self.tmp / "run4"))
            self.assertEqual(rc, 1, out)
            self.assertIn(f"{missing} is not installed", out)
        self.assertNotIn("copy", self.log.read_text())

    def test_an_id_at_the_end_of_its_line_is_found(self):
        self.apps.write_text(f"HFR old {OLD}\nHFR β {NEW}\n")
        rc, out = self.run_script(str(self.tmp / "run6"))
        self.assertEqual(rc, 0, out)

    def test_a_file_that_cannot_be_prepared_stops_the_run(self):
        # The pulled copy holds an unreadable file: the run must not go on with a partial set.
        (self.bin / "xcrun").write_text(STUB.replace('/$id/." "$dest" ;;', '/$id/." "$dest"; chmod 000 "$dest/Documents/a.txt" ;;'))
        rc, out = self.run_script(str(self.tmp / "run5"), "--apply")
        self.assertNotEqual(rc, 0, out)
        self.assertEqual(self.writes(), [])


if __name__ == "__main__":
    unittest.main()
