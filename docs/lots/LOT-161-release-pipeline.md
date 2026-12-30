# LOT-161 — Release pipeline: from a promotion to a build in App Store Connect

- **Module:** App (Xcode Cloud, `App/ci_scripts/ci_post_clone.sh`)
- **Difficulty / model:** medium · Opus 5.5 → Fable (AGENTS.md §6)
- **Issue:** [#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216) (copied from ezzz/HFRnow#251: a `#251` below is that issue, and other bare numbers in passages dated before 2026-12-11 are ezzz/HFRnow's)
- **Inputs:** [LOT-080](LOT-080-app-target.md) (app target, scheme `SwiftHFR`) · [LOT-160](LOT-160-privacy-manifest.md) (manifest,
  export compliance) · [ADR 0007](../adr/0007-third-party-api-keys.md) (keys outside the repository) · [ADR 0012](../adr/0012-app-project-file-strategy.md)

## Present scope (2026-12-29)

HFR β ships through **Xcode Cloud** on a branch promotion, for TestFlight (`beta`) and for the App Store (`master`), under one identity ([ADR 0018](../adr/0018-one-app-identity.md)). The branches, workflows, secrets, steps and the `app-publish` skill behind each step are in [DELIVERY](../DELIVERY.md), and only there. The submission to App Review is [LOT-165](LOT-165-app-store-submission.md).

| Part | State |
|---|---|
| Identity, `Beta` configuration, signing by Xcode Cloud | done (#1006, #1020) |
| Workflows « TestFlight (beta) » and « Public Release » | done, both have delivered: [builds so far](../DELIVERY.md#builds-so-far) |
| A new build reaches the internal group by itself | not established: checked by hand after each promotion ([DELIVERY §2.1](../DELIVERY.md#21-workflow--testflight-beta-)) |
| Upload script for the Mac | removed on 2026-12-29, never used for an upload ([below](#the-mac-upload-script-removed-on-2026-12-29)) |

Version and build numbers: the project sets the version, Xcode Cloud the build ([DELIVERY §1](../DELIVERY.md#1-branches)).

**What follows records how the lot was built**: the configuration and the identity are still in force, the rest is history.

## Legacy sources
Read-only, ezzz/HFRnow `master` @ `21173e77`:
- `push_realease.md` (whole file): the legacy hand procedure. Bump `CURRENT_PROJECT_VERSION` of target `HFRswift` in the project file,
  manual signing with profile `iOS-Distribution-Profile-v2` and identity `iPhone Distribution`, a Release build check, a commit
  "Prepare build N", a tag `build#N`, push, then a French summary of the changes grouped by theme. Archive, export and upload were
  done in Xcode by hand ("À clarifier" section).
- `SuperHFRplus.xcodeproj/project.pbxproj:6056,6095,6098` (Debug) and `:6138,6173,6176` (Release): target `HFRswift`, bundle id
  `hfrplus.red.super`, `MARKETING_VERSION = 4.0.3`, `CURRENT_PROJECT_VERSION = 36`. The issue's floor (4.0.2 build 30) is older:
  the last legacy tag is `build#30`, but the project file went on to 4.0.3 (36).

## The Mac upload script, removed on 2026-12-29
`scripts/release-testflight.sh` archived, checked, exported and uploaded a build from the maintainer's Mac. It dated from the hosting on
ezzz/HFRnow, before Xcode Cloud, and never uploaded one. The operator had it removed on 2026-12-29 ([#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216)), with
`release.env.example`, `release-notes.template.md` and its tests: the `app-publish` plugin serves this step ([DELIVERY §5](../DELIVERY.md#5-the-app-publish-skills)).
To read it again: `git show f00cb41a:scripts/release-testflight.sh`, and its full description in this file at the same commit.

| What it did | Now |
|---|---|
| Archive, signing, export, upload | Xcode Cloud ([DELIVERY §2](../DELIVERY.md#2-testflight-through-xcode-cloud-set-up-once-by-the-owner)) |
| Trial archive before a promotion (`--dry-run --unsigned`) | nothing archives before the merge into `beta`: CI builds Debug and Release, never the `Beta` configuration. `test_beta_build_settings_otherwise_match_release` keeps Beta equal to Release but for its identity settings; what it cannot see fails on Xcode Cloud, after the merge |
| Branch, clean tree and up-to-date commit before a build | a promotion PR; Xcode Cloud builds its merge commit |
| Build counter kept on the Mac | Xcode Cloud's own number, one sequence for both workflows |
| Refusal of an archive without its keys | the build fails: `scripts/check-secrets.sh`, and `ci_post_clone.sh` before it |
| The opt-out of the missing-keys check unset, so one exported in the shell never reached an archive | a rule, not a check: never a variable of an Xcode Cloud workflow ([DELIVERY §2.2](../DELIVERY.md#22-secrets-of-both-workflows-appci_scriptsci_post_clonesh)). In the repository, a test allows it on the unsigned test builds only (`scripts/tests/test_check_secrets.py`) |
| Refusal of an API key file or a settings file inside the repository | for the key file, a warning of the plugin's App Store Connect tools (`asc.py`), for any repository, no longer a refusal; there is no settings file any more, and the plugin's app config holds no secret. gitleaks and push protection still guard the repository |
| Checks on the archive: bundle id, version, build, export compliance, privacy manifest, signature, keys | the plugin's `build-check.py`, by hand on the archive downloaded from Xcode Cloud; the project's settings are held by `scripts/tests/test_beta_configuration.py` |
| Channel of the archive ([#1109](https://github.com/francoisgn/ios-app_swift_HFR/issues/1109)): never checked | `APP_CHANNEL` is set after the include of `Secrets.xcconfig`, which can no longer change it (same test); `build-check.py` reads `AppChannel` in the archive |
| Xcode 27 or later | the workflow's Xcode version; `min_sdk` of `build-check.py` |
| « Internal testing only » for a beta | not used: the workflow prepares for App Store Connect ([DELIVERY §2.1](../DELIVERY.md#21-workflow--testflight-beta-)) |
| Release notes from `git log`, tags `swifthfr-*` | « What to Test » in [app-store/README](../app-store/README.md#testflight-notes); tag `vX.Y.Z` after a release (DELIVERY §3.2). No `swifthfr-*` tag was ever made |
| Typed confirmation before the upload | the operator's merge of the promotion, then the typed phrase of the plugin's `asc-release.py` for a submission |

## Numbering

### Version and build rule (settled 2026-12-23; the question is kept as a record)
App Store Connect refuses a version lower than the last one on the App Store and a build number already used for that version.
The highest legacy values found are 4.0.3 (36) (above); what App Store Connect actually holds is only visible to the operator
(TestFlight tab of the app record), and that is the real floor.

> **Superseded (operator, 2026-12-12, [#1019](https://github.com/francoisgn/ios-app_swift_HFR/issues/1019)):** the fork does not
> update the legacy app's record; both runs publish the fork's own record « HFR β » (`com.francois-g.hfrbeta`, team `6CG7VUW5Q9`),
> so there is no legacy floor any more: App Store Connect refuses a version or build already used. The table below and the paragraph after it are kept as the record of the question.
>
> **First version (operator, 2026-12-23, [#1116](https://github.com/francoisgn/ios-app_swift_HFR/issues/1116)):** HFR β starts at **1.0.0**, not at
> the `5.0` of both options below ([ADR 0017](../adr/0017-app-identity-and-direction.md), Amendment 1).

| Option | First upload | Later builds |
|---|---|---|
| A — continue the legacy counter (recommended) | `5.0` (`37`, or above the highest build in App Store Connect) | build +1 on every upload, never reset nor reused, across versions; version bumped per milestone (5.0 → 5.1 …) |
| B — restart per version | `5.0` (`1`) | build +1 within a version, back to 1 on each new version |

A keeps one monotonic counter, so a TestFlight crash report or a tester's "build N" never names two binaries; B is allowed by
App Store Connect but makes legacy build 1–36 and SwiftHFR build 1–36 ambiguous. Asked on #251.

## Step 1 — internal TestFlight beta under its own bundle id
Operator decision of 2026-11-27 on #251: a minimal internal TestFlight now, before the in-place update of
`hfrplus.red.super` (which stays the final release: ADR 0011 Q-1, ADR 0013 §5). Testers: ezzz and the operator, App Store
Connect users in an internal group (internal testing needs no Beta App Review).
The in-place update of `hfrplus.red.super` is no longer the plan (#1019, below).

**Identity changed by the operator decision of 2026-12-11 (#1005):** the beta is `com.francois-g.hfrbeta` on the
operator's team `6CG7VUW5Q9`, with its App Store Connect record (« HFR β ») in the operator's account, instead of
`hfrplus-swift.red.super` on `QMG83DG7YP`. The App ID and the record are created by the operator, no longer by ezzz
(ezzz/HFRnow#1134 stays about the store app). The verification notes further down keep the old id: they record what was run then.

**One identity ([ADR 0018](../adr/0018-one-app-identity.md), operator, 2026-12-21; [#1019](https://github.com/francoisgn/ios-app_swift_HFR/issues/1019)):**
Debug, Release and Beta all carry `com.francois-g.hfrbeta` on team `6CG7VUW5Q9`, display name « HFR β »; TestFlight
(`beta`) and the App Store (`master`) publish the same record « HFR β » ([DELIVERY](../DELIVERY.md)). The Beta configuration
stays the TestFlight flavour (primary icon Icon-GLASS-H like the others since #1076, product name « HFR Beta »);
`hfrplus.red.super` and `QMG83DG7YP` are the legacy app's, the behaviour reference, and never this app's identity.

### Configuration and scheme
- Build configuration **`Beta`** (a copy of `Release`, project and both targets) and shared scheme **`SwiftHFR Beta`**
  (run, profile and archive in `Beta`; test stays `Debug`, like `SwiftHFR`). `SwiftHFR` and its Debug/Release are unchanged.
- The beta's identity lives in `App/Config/Beta.xcconfig`, which includes `Shared.xcconfig` (so the API keys of
  `Secrets.xcconfig` reach the beta too): `PRODUCT_BUNDLE_IDENTIFIER = com.francois-g.hfrbeta`,
  `INFOPLIST_KEY_CFBundleDisplayName = HFR β`, `DEVELOPMENT_TEAM = 6CG7VUW5Q9`, `CODE_SIGN_STYLE = Automatic` (since
  #1019 the same values as Debug and Release). The target's `Beta` configuration does **not** set the bundle id nor the
  display name: a target setting would win over the xcconfig. `scripts/tests/test_beta_configuration.py` guards this, that
  Debug/Release carry the same identity, and that no configuration carries `hfrplus.red.super` or `QMG83DG7YP`.
- Same pattern as legacy's separate `hfrplus-legacy.red.super` (`SuperHFRplus.xcodeproj/project.pbxproj:6345,6410`
  @ `87fe0d1c`: its own bundle id, display name and build counter, `CURRENT_PROJECT_VERSION = 30`, `MARKETING_VERSION = 3.2`).
- `MARKETING_VERSION` comes from the project, the build number from Xcode Cloud.

### What reads the bundle id at run time
All derive from `Bundle.main.bundleIdentifier`, so the beta follows without code: the account keychain service
(`AccountServices.swift`, `LegacyImportServices.swift`), the YouTube player `Referer` (`VideoPlayerSheet.appReferer`, test
case for the app's id). Their fallback, used only without a bundle id, is `com.francois-g.hfrbeta` (#1019). No app group, no notification category or background task identifier is derived from it
(`com.hfrplus.refresh_mp` is a fixed per-app identifier).

### Capabilities of the beta App ID (operator, #1005)
There is no entitlements file in the repository today: the iCloud key-value wiring (#447) is not merged, the keychain uses
the default access group (LOT-173: no capability), local notifications need no capability, and background refresh is
Info.plist only (`UIBackgroundModes` `fetch`, `BGTaskSchedulerPermittedIdentifiers`). So the first beta needs **no
capability** on the App ID. To enable now anyway, so #447 does not break the next beta: **iCloud, Key-value storage only**
(no CloudKit container). #447 adds `com.apple.developer.ubiquity-kvstore-identifier` =
`$(TeamIdentifierPrefix)$(CFBundleIdentifier)` (ADR 0013 line 115), which resolves to the beta id on the beta App ID
by itself. Not wanted: Push Notifications, Associated Domains (out of scope above), App Groups.

### Known limits of the beta id
- **No legacy data migration test**: the app (every configuration since #1019) has its own container and keychain service,
  so it never sees the data of `hfrplus.red.super` (the legacy app, behaviour reference); the legacy import (LOT-067/LOT-158)
  finds nothing there. Accounts are logged in again.
- **The app's iCloud key-value store** (ADR 0013 line 115 derives it from the bundle id): since #1019 TestFlight and store
  builds share it, being one App ID.
- **One record, two channels** ([ADR 0018](../adr/0018-one-app-identity.md)): store and beta builds are numbered in one sequence, by Xcode Cloud.
- A beta build and a store build are the same app (same id, same display name « HFR β » since #1019, same primary icon
  Icon-GLASS-H since #1076): installing one replaces the other, and nothing on the home screen tells which one is installed.

### Measured (2026-11-27, mac/mac-mbp-w251, Xcode 27.2)
- `xcodebuild build -scheme "SwiftHFR Beta" -configuration Beta -destination 'generic/platform=iOS Simulator'
  CODE_SIGNING_ALLOWED=NO`: succeeded; built Info.plist `hfrplus-swift.red.super`, « SwiftHFR β », 5.0 (1), Giphy base URL
  present (Shared.xcconfig reached through Beta.xcconfig).
- Signed archive of `SwiftHFR Beta` without `-allowProvisioningUpdates`: fails at once (exit 65) with "No profiles for
  'hfrplus-swift.red.super' were found: Xcode couldn't find any iOS App Development provisioning profiles matching
  'hfrplus-swift.red.super'. Automatic signing is disabled and unable to generate a profile." Expected: the App ID does not
  exist yet (ezzz, #1134); nothing was sent to Apple. Not run: signed export, upload.

## Intentional differences from legacy
- No commit nor `build#N` tag for a build: Xcode Cloud numbers it, and the list of builds is in [DELIVERY](../DELIVERY.md#builds-so-far).
- `ITSAppUsesNonExemptEncryption` already answered by LOT-160, so no export question at each upload.

## Out of scope
- The App Store submission (LOT-165) and its metadata.
- Associated domains `webcredentials:forum.hardware.fr` (LOT-160 out of scope): needs the App ID capability and a profile including
  it; not added here.
- The iPad simulator run and the Organizer validation deferred by LOT-160: not done in this lot. App Store Connect accepted the
  builds sent since ([list](../DELIVERY.md#builds-so-far)).

## Learnings
- `xcodebuild -exportArchive` re-signs an automatically signed archive with cloud-managed certificates only with
  `-allowProvisioningUpdates` (CI never passes it; agents only on the operator's Mac for team `6CG7VUW5Q9`, #1005).
