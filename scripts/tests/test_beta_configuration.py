"""Tests for the app's identity and its internal-TestFlight Beta configuration (LOT-161 step 1, #251; #1019).

The fork has one app identity in every configuration (ADR 0018, #1019): bundle id com.francois-g.hfrbeta,
team 6CG7VUW5Q9, display name « HFR β ». The Beta configuration takes its values from App/Config/Beta.xcconfig: a
target-level setting in project.pbxproj would silently win over the xcconfig, so these tests read the project file itself.
They also check the release script's argument rules that run before any build.
"""
import plistlib
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
PROJECT = ROOT / "App/SwiftHFR.xcodeproj/project.pbxproj"
SCHEMES = ROOT / "App/SwiftHFR.xcodeproj/xcshareddata/xcschemes"
BETA_XCCONFIG = ROOT / "App/Config/Beta.xcconfig"
SCRIPT = ROOT / "scripts/release-testflight.sh"
CONFIG_DIR = ROOT / "App/Config"
APP_TARGET_LIST = "Build configuration list for PBXNativeTarget \"SwiftHFR\""
PROJECT_LIST = "Build configuration list for PBXProject \"SwiftHFR\""
TESTS_TARGET_LIST = "Build configuration list for PBXNativeTarget \"SwiftHFRTests\""
APP_ID = "com.francois-g.hfrbeta"
TEAM = "6CG7VUW5Q9"
DISPLAY_NAME = "HFR β"
# The legacy app's identity (ezzz's record): never this app's own (#1019).
LEGACY_IDENTITY = ("hfrplus.red.super", "QMG83DG7YP")
# The bundle id of the second record that ADR 0018 dropped (#1102): nothing may point to it any more.
DROPPED_ID = re.compile(r"com\.francois-g\.hfr(?!beta)")


def configurations(project: str, list_name: str) -> dict[str, str]:
    """Maps each configuration name of a configuration list to the text of its XCBuildConfiguration block."""
    listed = re.search(r"/\* " + re.escape(list_name) + r" \*/ = \{.*?buildConfigurations = \((.*?)\);", project, re.S)
    assert listed, list_name
    result = {}
    for ident, name in re.findall(r"([0-9A-F]{24}) /\* (\w+) \*/", listed.group(1)):
        block = re.search(r"\t\t" + ident + r" /\* \w+ \*/ = \{\n(.*?)\n\t\t\};", project, re.S)
        assert block, ident
        result[name] = block.group(1)
    return result


def xcconfig_value(text: str, key: str) -> str | None:
    match = re.search(r"^" + re.escape(key) + r"\s*=\s*(.*?)\s*$", text, re.M)
    return match.group(1) if match else None


class BetaConfigurationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.project = PROJECT.read_text(encoding="utf-8")

    def test_every_list_has_a_beta_configuration(self):
        for name in (PROJECT_LIST, APP_TARGET_LIST, TESTS_TARGET_LIST):
            self.assertEqual(sorted(configurations(self.project, name)), ["Beta", "Debug", "Release"], name)

    def test_debug_and_release_carry_the_app_identity(self):
        app = configurations(self.project, APP_TARGET_LIST)
        for name in ("Debug", "Release"):
            self.assertIn(f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID};", app[name], name)
            self.assertIn(f'INFOPLIST_KEY_CFBundleDisplayName = "{DISPLAY_NAME}";', app[name], name)
            self.assertIn("/* Shared.xcconfig */", app[name], name)
        tests = configurations(self.project, TESTS_TARGET_LIST)
        for name in ("Debug", "Release", "Beta"):
            self.assertIn(f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID}.tests;", tests[name], name)

    def test_every_configuration_signs_with_the_operator_team(self):
        project = configurations(self.project, PROJECT_LIST)
        for name in ("Debug", "Release", "Beta"):
            self.assertIn(f"DEVELOPMENT_TEAM = {TEAM};", project[name], name)
        # No target overrides the project's team with another one.
        for list_name in (APP_TARGET_LIST, TESTS_TARGET_LIST):
            for name, block in configurations(self.project, list_name).items():
                for team in re.findall(r"DEVELOPMENT_TEAM = (\w+);", block):
                    self.assertEqual(team, TEAM, f"{list_name} {name}")

    def test_nothing_carries_the_legacy_identity_as_this_app_s_own(self):
        # The legacy app's id and team may be named where they stand for the legacy app (legacy import, oracle tooling,
        # dated docs, fixtures), never in this app's build settings, its own-id fallbacks or its release script.
        files = [PROJECT, SCRIPT, ROOT / "scripts/release.env.example", *sorted(CONFIG_DIR.glob("*.xcconfig*")),
                 *sorted((ROOT / "App/SwiftHFR").rglob("*.swift"))]
        for path in files:
            text = path.read_text(encoding="utf-8")
            for legacy in LEGACY_IDENTITY:
                self.assertNotIn(legacy, text, path.relative_to(ROOT))
            self.assertNotRegex(text, DROPPED_ID, path.relative_to(ROOT))

    def test_beta_takes_its_identity_from_the_xcconfig(self):
        beta = configurations(self.project, APP_TARGET_LIST)["Beta"]
        self.assertIn("baseConfigurationReference = 080A00000000000000000504 /* Beta.xcconfig */;", beta)
        # A target-level value would override the xcconfig (Beta.xcconfig holds the identity of this configuration).
        self.assertNotIn("PRODUCT_BUNDLE_IDENTIFIER", beta)
        self.assertNotIn("CFBundleDisplayName", beta)
        # The primary icon is Icon-GLASS-H, as in Debug and Release (operator, 2026-12-15, #1076; Icon-BETA from #1013 until
        # then); Icon-BETA stays an alternate icon, and the alternate icon list is the same in every configuration.
        self.assertIn('ASSETCATALOG_COMPILER_APPICON_NAME = "Icon-GLASS-H";', beta)
        # Its own product name too, so Xcode Cloud's « Select Product » lists « HFR Beta » apart from « SwiftHFR »; the Swift
        # module stays SwiftHFR (imports, @testable, type names unchanged).
        self.assertIn('PRODUCT_NAME = "HFR Beta";', beta)
        self.assertIn("PRODUCT_MODULE_NAME = SwiftHFR;", beta)
        for name in ("Debug", "Release"):
            self.assertIn('ASSETCATALOG_COMPILER_APPICON_NAME = "Icon-GLASS-H";', configurations(self.project, APP_TARGET_LIST)[name])
        self.assertIn("path = Config/Beta.xcconfig;", self.project)
        text = BETA_XCCONFIG.read_text(encoding="utf-8")
        self.assertIn('#include "Shared.xcconfig"', text)
        self.assertEqual(xcconfig_value(text, "PRODUCT_BUNDLE_IDENTIFIER"), APP_ID)
        self.assertEqual(xcconfig_value(text, "INFOPLIST_KEY_CFBundleDisplayName"), DISPLAY_NAME)
        self.assertEqual(xcconfig_value(text, "DEVELOPMENT_TEAM"), TEAM)
        self.assertEqual(xcconfig_value(text, "CODE_SIGN_STYLE"), "Automatic")

    def test_each_configuration_names_its_channel(self):
        # One bundle id for TestFlight and the App Store (ADR 0018): the User-Agent's channel comes from the configuration.
        shared = (CONFIG_DIR / "Shared.xcconfig").read_text(encoding="utf-8")
        self.assertEqual(xcconfig_value(shared, "APP_CHANNEL"), "dev")
        self.assertEqual(xcconfig_value(shared, "APP_CHANNEL[config=Release]"), "appstore")
        self.assertEqual(xcconfig_value(BETA_XCCONFIG.read_text(encoding="utf-8"), "APP_CHANNEL"), "beta")
        # A setting in the project file would win over the xcconfig files.
        self.assertNotIn("APP_CHANNEL", self.project)
        info = plistlib.loads((CONFIG_DIR / "Info-Keys.plist").read_bytes())
        self.assertEqual(info.get("AppChannel"), "$(APP_CHANNEL)")

    def test_beta_build_settings_otherwise_match_release(self):
        app = configurations(self.project, APP_TARGET_LIST)
        # The primary icon is the same as Release's since #1076, so it is compared here too.
        dropped = ("PRODUCT_BUNDLE_IDENTIFIER", "INFOPLIST_KEY_CFBundleDisplayName", "baseConfigurationReference", "name =",
                   "PRODUCT_NAME =", "PRODUCT_MODULE_NAME =")

        def settings(block: str) -> list[str]:
            return [line for line in block.splitlines()[1:] if not any(key in line for key in dropped)]

        self.assertEqual(settings(app["Beta"]), settings(app["Release"]))

    def test_beta_scheme_archives_the_beta_configuration(self):
        scheme = (SCHEMES / "SwiftHFR Beta.xcscheme").read_text(encoding="utf-8")
        for action in ("LaunchAction", "ProfileAction", "ArchiveAction"):
            self.assertRegex(scheme, r"<" + action + r"\s+buildConfiguration = \"Beta\"", action)
        default = (SCHEMES / "SwiftHFR.xcscheme").read_text(encoding="utf-8")
        self.assertRegex(default, r"<ArchiveAction\s+buildConfiguration = \"Release\"")


class ReleaseScriptBetaArgumentsTests(unittest.TestCase):
    def run_script(self, *args: str) -> subprocess.CompletedProcess:
        # An invalid signing style stops the script right after its settings are read, before any git or xcodebuild call.
        env = {"PATH": "/usr/bin:/bin", "NO_COLOR": "1", "HOME": "/nonexistent", "HFR_SIGNING_STYLE": "invalid"}
        return subprocess.run(["bash", str(SCRIPT), *args], capture_output=True, text=True, check=False, env=env)

    def test_beta_build_must_be_an_integer(self):
        result = self.run_script("--beta", "--version", "5.0", "--build", "1.2", "--dry-run")
        self.assertEqual(result.returncode, 1)
        self.assertIn("--build must be a positive integer with --beta", result.stderr)

    def test_store_build_is_still_required_without_beta(self):
        result = self.run_script("--version", "5.0", "--dry-run")
        self.assertEqual(result.returncode, 1)
        self.assertIn("--build is required", result.stderr)

    def test_no_run_has_a_legacy_floor(self):
        # The fork's record « HFR β » is a new app, not an in-place update of the legacy app (#1019): any version goes.
        store = self.run_script("--version", "1.0", "--build", "1", "--dry-run")
        self.assertNotIn("legacy floor", store.stdout + store.stderr)
        self.assertIn(f"Store {APP_ID}, version 1.0 (1)", store.stdout)
        self.assertIn("HFR_SIGNING_STYLE must be manual or automatic", store.stderr)
        beta = self.run_script("--beta", "--version", "1.0", "--dry-run")
        self.assertNotIn("legacy floor", beta.stdout + beta.stderr)
        self.assertIn(f"Beta {APP_ID}, version 1.0", beta.stdout)
        self.assertIn("HFR_SIGNING_STYLE must be manual or automatic", beta.stderr)

if __name__ == "__main__":
    unittest.main()
