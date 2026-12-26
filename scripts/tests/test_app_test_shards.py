"""Tests of the shards of the app tests (#954, #851): scripts/app_test_shards.py, its list, and the check that gathers them in ci.yml."""
import contextlib
import io
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import app_test_shards as shards  # noqa: E402
import flaky_tests  # noqa: E402

CI = (ROOT / ".github/workflows/ci.yml").read_text()
ALL = range(1, shards.SHARDS + 1)


def job(key):
    return re.search(rf"\n  {key}:\n(.*?)(?=\n  \S|\Z)", CI, re.S)[1]


class ShardTests(unittest.TestCase):
    def listing(self, text):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = Path(folder.name) / "list.txt"
        path.write_text(text)
        return path

    def test_the_committed_list_is_valid(self):
        self.assertEqual(shards.problems(), [])

    def test_every_suite_of_the_sources_is_in_exactly_one_shard(self):
        suites = set(re.findall(r"^(?:@.*\s)?(?:final )?(?:struct|class|actor|enum) (\w+)", "\n".join(shards.sources()), re.M))
        suites |= {"ASuiteWrittenTomorrowTests"}
        self.assertGreater(len(suites), 400)
        flags = {n: shards.select(n) for n in ALL}

        def runs(suite, shard):  # as xcodebuild reads the flags
            only = [f for f in flags[shard] if f.startswith("-only-testing:")]
            chosen = f"-only-testing:SwiftHFRTests/{suite}" in only if only else True
            return chosen and f"-skip-testing:SwiftHFRTests/{suite}" not in flags[shard]
        for suite in suites:
            self.assertEqual(sum(runs(suite, n) for n in ALL), 1, suite)
        self.assertTrue(runs("ASuiteWrittenTomorrowTests", shards.SHARDS))

    def test_the_quarantined_tests_run_in_no_shard(self):
        for test_id, _ in flaky_tests.entries():
            self.assertIn(f"-skip-testing:{test_id}", shards.select(shards.SHARDS))
        # `-only-testing` wins over `-skip-testing`, so a listed suite may hold none.
        suite = shards.listed()[1][0]
        found = shards.problems(quarantine=self.listing(f"SwiftHFRTests/{suite}/aTest()  #1\n"))
        self.assertEqual(found, [f"{suite}: holds a quarantined test, take it off the list"])

    def test_a_wrong_list_is_refused(self):
        good = "1 AppThemeTests\n2 DuoLayoutHostedTests\n"
        self.assertEqual(shards.problems(self.listing(good)), [])
        for text, problem in ((good + "2 AppThemeTests\n", "listed twice"), (good + "2 NoSuchTests\n", "no such suite"),
                              (good + "3 ListLookHostedTests\n", "expected"), (good + "AppThemeTests\n", "expected"),
                              (good + "1 ListLookHostedTests/a()\n", "expected"), ("1 AppThemeTests\n", "no suite for shard 2"), ("", "no suite")):
            self.assertIn(problem, shards.problems(self.listing(text))[0])

    def test_a_shard_does_not_start_on_a_wrong_list(self):
        with mock.patch.object(shards, "problems", return_value=["X: listed twice"]), contextlib.redirect_stdout(io.StringIO()) as out, \
                contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(shards.main(["", "select", "1"]), 1)
        self.assertEqual(out.getvalue(), "")

    def test_the_expected_total_is_what_the_sources_declare(self):
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "ATests.swift").write_text(
                "struct ATests {\n    @Test func a() {}\n    @MainActor @Test(arguments: [\n        1, 2,\n    ]) func b(n: Int) {}\n"
                '    // @Test func c() {}\n    /// A `@Test(`\n    let text = "@Test func d() {}"\n}\n@Test("Named") func e() {}\n')
            self.assertEqual(shards.expected(Path(folder), self.listing("")), 3)
            self.assertEqual(shards.expected(Path(folder), self.listing("T/ATests/a()  #1\n")), 2)

    def test_the_total_that_ran_is_checked(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertIsNone(shards.total(["5", "3", "2"], 10))
            self.assertIn("10 app tests ran (5 + 3 + 2)", out.getvalue())
            for counts in (["5", "3", "1"], ["5", "3", "3"], ["5", "5", "0"], ["5", "5", ""], ["5", "5"], ["5", "5", "x"], []):
                self.assertIsNotNone(shards.total(counts, 10), counts)

    def test_the_count_of_a_log(self):
        line = "2026-12-25T19:16:24.62Z \u2714 Test run with 3490 tests in 497 suites passed after 2193.712 seconds.\n"  # job 160234639029
        self.assertEqual(shards.count("x\n" + line), 3490)
        known = "\u2501 Test run with 80 tests in 16 suites passed after 495.845 seconds with 1 known issue.\n"  # job 160469210486, #1189
        self.assertEqual(shards.count(known), 80)
        for log in ("", line + line, line.replace("passed", "failed")):
            self.assertEqual(shards.count(log), 0)


class StallTests(unittest.TestCase):
    LOG = ("[main thread stall] theUnfoldedDuo(): 13s\n2026-12-26 14:01:02 Swi[main thread stall] aRow(tab:sendsEdit:): 25s\n"
           "[main thread stall] aRow(tab:sendsEdit:): 6s\n[late wait] aRow(tab:sendsEdit:): 33s, 31s of it stalled\n")

    def test_each_stalled_test_is_a_warning_and_the_stalls_are_counted(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "tests.log"
            for text, expected in ((self.LOG, ["::warning title=Main thread stall::theUnfoldedDuo(): 13 s (#1191)",
                                               "::warning title=Main thread stall::aRow(tab:sendsEdit:): 25 s, 6 s (#1191)", "3"]),
                                   ("Test run with 5 tests in 1 suite passed after 1 seconds.\n", ["0"]), ("", ["0"])):
                log.write_text(text)
                with contextlib.redirect_stdout(io.StringIO()) as out:
                    self.assertEqual(shards.main(["", "stalls", str(log)]), 0)
                self.assertEqual(out.getvalue().splitlines(), expected)
        self.assertEqual(shards.warnings({"a 100% name": [7]}), ["::warning title=Main thread stall::a 100%25 name: 7 s (#1191)"])

    def test_the_summary_never_reads_a_missing_count_as_none(self):
        self.assertIn("more than 5 s: 5 (#1191)", shards.stalled(["3", "0", "2"]))
        self.assertIn("more than 5 s: 3; no count from 2 shard(s)", shards.stalled(["3", "", "x"]))

    def test_the_lines_are_those_the_waits_print(self):
        source = (ROOT / "App/SwiftHFRTests/Common/MainThreadStall.swift").read_text()
        self.assertIn('"[\\(kind)] \\(Test.current?.name ?? "no test"): \\(text)"', source)
        self.assertEqual(source.count('line("main thread stall", '), 2)
        self.assertIn('"\\(components.seconds)s"', source)

    def test_only_what_shows_a_split_view_forgives_a_stall(self):
        # Every other wait counts every second. A new entry needs a stall seen there: #1191.
        found = {path.stem: path.read_text().count(".forgivesMainThreadStalls") for path in (ROOT / "App/SwiftHFRTests").rglob("*.swift")}
        found = {name: n for name, n in found.items() if n and not name.startswith("MainThreadStall") and name not in ("UntilDeadline", "ReaderWebTestSupport")}
        self.assertEqual(found, {"DuoLayoutTests": 1, "SidebarDetailHostedTests": 1, "BackgroundListLoadHostedTests": 1, "RegularWidthListStyleTests": 1,
                                 "TabSplitWidthTests": 1, "ReaderDuoDockedComposerHostedTests": 1, "ReaderDuoKeyboardColumnsHostedTests": 1,
                                 "AppThemeTests": 1, "ThemeEngineWindowTests": 2})


class WorkflowTests(unittest.TestCase):
    def test_the_matrix_and_the_outputs_are_those_of_the_script(self):
        numbers = list(ALL)
        self.assertIn(f"        shard: {numbers}\n", job("app-tests"))
        self.assertIn(f"    name: App tests (shard ${{{{ matrix.shard }}}} of {shards.SHARDS})\n", job("app-tests"))
        for n in numbers:
            self.assertIn(f"      tests_{n}: ${{{{ steps.tests.outputs.tests_{n} }}}}\n", job("app-tests"))
            self.assertIn(f"          TESTS_{n}: ${{{{ needs.app-tests.outputs.tests_{n} }}}}\n", job("app"))
            self.assertIn(f"      stalls_{n}: ${{{{ steps.stalls.outputs.stalls_{n} }}}}\n", job("app-tests"))
            self.assertIn(f"          STALLS_{n}: ${{{{ needs.app-tests.outputs.stalls_{n} }}}}\n", job("app"))
        self.assertIn(" ".join(f'"$TESTS_{n}"' for n in numbers) + " | tee", job("app"))
        self.assertIn("      fail-fast: false", job("app-tests"))

    def test_the_stalls_are_told_after_a_red_test_step_and_never_block(self):
        step = job("app-tests").split("- name: Main thread stalls (told, never blocking, #1191)\n")[1]
        self.assertIn("        if: ${{ always() && steps.tests.outcome != 'skipped' }}\n        continue-on-error: true\n", step)
        log = '"$RUNNER_TEMP/tests.log"'
        self.assertIn(f"app_test_shards.py stalls {log} | tee", step)
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "tests.log").write_text(StallTests.LOG)
            script = "\n".join(line[10:] for line in step.split("        run: |\n")[1].splitlines())
            env = {**os.environ, "RUNNER_TEMP": folder, "SHARD": "2", "GITHUB_OUTPUT": f"{folder}/output"}
            done = subprocess.run(["bash", "-eo", "pipefail", "-c", script], cwd=ROOT, env=env, capture_output=True, text=True)
            self.assertEqual(done.stdout.count("::warning title=Main thread stall::"), 2, done.stderr)
            self.assertEqual((Path(folder) / "output").read_text(), "stalls_2=3\n")

    def test_a_failed_xcodebuild_fails_its_shard(self):
        # `shell: bash` is what GitHub runs with pipefail: without it the step takes the status of `tee`.
        step = job("app-tests").split("- name: Build and test on the simulator (unsigned)\n")[1]
        self.assertRegex(step, r"\n        shell: bash\n(?:        #.*\n)*        run: \|\n")
        self.assertIn('2>&1 | tee "$RUNNER_TEMP/tests.log"\n', step)

    def test_the_required_check_is_never_skipped_for_a_failed_or_cancelled_shard(self):
        text = job("app")
        self.assertTrue(text.startswith("    name: App build + tests (iOS 27 simulator)\n"))
        self.assertIn("needs: [scope, app-changes, mac-ci-flag, app-tests, app-release]\n", text)
        self.assertIn("${{ always() && needs.scope.outputs.run != 'false'", text)
        self.assertNotIn("continue-on-error", text)

    def gate(self, **env):
        script = re.search(r"- name: Every shard and the Release build passed.*?        run: \|\n(.*)", job("app"), re.S)[1]
        script = "\n".join(line[10:] for line in script.splitlines())
        want = shards.expected()
        values = {"STALLS_1": "2", "STALLS_2": "0", "STALLS_3": "1", "SHARDS": "success", "RELEASE": "success", "TESTS_1": "10", "TESTS_2": "20", "TESTS_3": str(want - 30),
                  **env}
        with tempfile.NamedTemporaryFile("r") as summary:
            values["GITHUB_STEP_SUMMARY"] = summary.name
            status = subprocess.run(["bash", "-eo", "pipefail", "-c", script], cwd=ROOT, env={**os.environ, **values}, capture_output=True,
                                    text=True).returncode
            self.summary = summary.read()
        return status

    def test_the_gate_step_fails_closed(self):
        self.assertEqual(self.gate(), 0)
        self.assertIn("Xcode 26 and iOS 26 (26.5, unless a shard warns", self.summary)
        self.assertIn("nothing here covers iOS 27", self.summary)
        self.assertIn("Main thread stalls of more than 5 s: 3 (#1191)", self.summary)
        self.assertIn(f"{shards.expected()} app tests ran", self.summary)
        for result in ("failure", "cancelled", "skipped", "abandoned", ""):
            self.assertEqual(self.gate(SHARDS=result), 1, result)
            self.assertIn("Main thread stalls of more than 5 s: 3", self.summary)  # said on a red run too
            self.assertEqual(self.gate(RELEASE=result), 1, result)
        for count in ("", "0", "21"):
            self.assertEqual(self.gate(TESTS_2=count), 1, count)


if __name__ == "__main__":
    unittest.main()
