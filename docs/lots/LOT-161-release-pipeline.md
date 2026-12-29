# LOT-161 — Release pipeline: from a promotion to a build in App Store Connect

- **Module:** App (Xcode Cloud, `App/ci_scripts/ci_post_clone.sh`; fallback `scripts/release-testflight.sh`)
- **Difficulty / model:** medium · Opus 5.5 → Fable (AGENTS.md §6)
- **Issue:** [#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216) (copied from ezzz/HFRnow#251: a `#251` below is that issue, and other bare numbers in passages dated before 2026-12-11 are ezzz/HFRnow's)
- **Inputs:** [LOT-080](LOT-080-app-target.md) (app target, scheme `SwiftHFR`) · [LOT-160](LOT-160-privacy-manifest.md) (manifest,
  export compliance) · [ADR 0007](../adr/0007-third-party-api-keys.md) (keys outside the repository) · [ADR 0012](../adr/0012-app-project-file-strategy.md)

## Present scope (2026-12-29)

HFR β ships through **Xcode Cloud** on a branch promotion, for TestFlight (`beta`) and for the App Store (`master`), under one identity ([ADR 0018](../adr/0018-one-app-identity.md)). The branches, workflows, secrets, steps and the `app-publish` skill behind each step are in [DELIVERY](../DELIVERY.md), and only there. The submission to App Review is [LOT-165](LOT-165-app-store-submission.md).

| Part | State |
|---|---|
| Identity, `Beta` configuration, signing by Xcode Cloud | done (#1006, #1020) |
| « TestFlight (beta) » | done: builds 1.0.0 (1), (2) and (4) |
| « Public Release » | done: build 1.0.0 (3), submitted on 2026-12-24 |
| A new build reaches the internal group by itself | not established: build 1 was attached by hand, build 4 was not in the group on 2026-12-28 ([#1023](https://github.com/francoisgn/ios-app_swift_HFR/issues/1023)) |
| `scripts/release-testflight.sh` | a fallback, never used for an upload. Its follow-ups are [#760](https://github.com/francoisgn/ios-app_swift_HFR/issues/760) and [#1109](https://github.com/francoisgn/ios-app_swift_HFR/issues/1109) |

Version and build numbers: the project sets the version, Xcode Cloud the build ([DELIVERY §1](../DELIVERY.md#1-branches)). The numbering rules below are the script's.

**Everything below describes the fallback script and records how the lot was built.** It is not the way a build ships.

## Legacy sources
Read-only, ezzz/HFRnow `master` @ `21173e77`:
- `push_realease.md` (whole file): the legacy hand procedure. Bump `CURRENT_PROJECT_VERSION` of target `HFRswift` in the project file,
  manual signing with profile `iOS-Distribution-Profile-v2` and identity `iPhone Distribution`, a Release build check, a commit
  "Prepare build N", a tag `build#N`, push, then a French summary of the changes grouped by theme. Archive, export and upload were
  done in Xcode by hand ("À clarifier" section).
- `SuperHFRplus.xcodeproj/project.pbxproj:6056,6095,6098` (Debug) and `:6138,6173,6176` (Release): target `HFRswift`, bundle id
  `hfrplus.red.super`, `MARKETING_VERSION = 4.0.3`, `CURRENT_PROJECT_VERSION = 36`. The issue's floor (4.0.2 build 30) is older:
  the last legacy tag is `build#30`, but the project file went on to 4.0.3 (36).

## Behaviour
One Mac script, run by the maintainer. It dates from the time when the repository was hosted on ezzz/HFRnow (ADR 0010, superseded).

```sh
scripts/release-testflight.sh --version 1.0.0 --build 1 --dry-run [--unsigned]   # stops before the upload
scripts/release-testflight.sh --version 1.0.0 --build 1 --upload                 # operator only
```

Steps, in order (each failure stops the script):

| # | Step | Dry run | `--upload` |
|---|---|---|---|
| 1 | Arguments: `--version` and `--build` are required (no default), numeric (no legacy floor since #1019) | checked | checked |
| 2 | Local settings: environment variables, then `~/.config/swifthfr/release.env` (or `--config`, `HFR_RELEASE_CONFIG`; with `--beta` `release-beta.env`, `HFR_BETA_RELEASE_CONFIG`), parsed for known keys, never sourced; refused inside the repository; warns when group/other can read it; `HFR_CHANNEL` (`store`/`beta`) set and not this run's mode → refused | loaded | loaded |
| 3 | Preflight: Xcode ≥ 27; on `dev-swift`; clean tree; `HEAD` = freshly fetched `origin/dev-swift`; API key id, issuer and `.p8` present **and outside the repository**; manual signing names a profile, automatic signing has the provisioning opt-in, `--since` ref exists | warnings (a key file inside the repository, an unknown `--since` ref: hard failures) | hard failures |
| 4 | `xcodebuild archive` (scheme `SwiftHFR`, Release, `generic/platform=iOS`) with `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` passed as overrides; `--unsigned` adds `CODE_SIGNING_ALLOWED=NO` | yes | yes (signed) |
| 5 | Archive checks: `CFBundleShortVersionString`/`CFBundleVersion` equal the parameters, `ITSAppUsesNonExemptEncryption` false and `PrivacyInfo.xcprivacy` present (LOT-160), `codesign --verify` when signed | yes | yes |
| 6 | `ExportOptions.plist`: `method` `app-store-connect`, `destination` `export`, `manageAppVersionAndBuildNumber` NO (the build number is ours), `uploadSymbols` YES, `signingStyle`, optional `teamID`, `testFlightInternalTestingOnly`, and for manual signing `provisioningProfiles` {bundle id → profile name} plus `signingCertificate` when `HFR_SIGNING_CERTIFICATE` is set (unset: Xcode's selector picks a distribution certificate); `plutil -lint` | yes | yes |
| 7 | `xcodebuild -exportArchive` → `.ipa` | signed only | yes |
| 8 | Release notes draft from `scripts/release-notes.template.md` (below) | yes | yes |
| 9 | Confirmation on `/dev/tty` (prompt and answer): the operator types `upload <beta or store> <bundle id> <version> (<build>)` (both channels share one record, so the channel is in the phrase: a beta phrase never confirms a store upload); `/dev/tty` cannot be opened → refused at step 1, before any fetch or build | — | yes |
| 10 | `xcrun altool --upload-package <ipa> --api-key <id> --api-issuer <issuer> --p8-file-path <p8>` | never | after step 9 |

Flags checked against the local Xcode 27.2 (`xcrun altool --help`, altool 27.10.4; `xcodebuild -help`, export option keys), not
guessed. `altool --upload-app` is the older form; `--upload-package` is the documented one for an `.ipa`.

Output: `build/release/<version>-<build>/` (git-ignored `/build/`) or `--output DIR` (relative to the current directory, like `--config`): archive, `ExportOptions.plist`, `export/`,
release notes, and one log per long step (`archive.log`, `export.log`, `upload.log`); the console shows `error:` lines only.
Console: `[ok]` green, `[warn]` yellow, `[ko]` red, off without a TTY or with `NO_COLOR`; a spinner while a step runs on a TTY.

### Inputs the operator provides (never in the repository)
`scripts/release.env.example` lists them; copy it to `~/.config/swifthfr/release.env`, `chmod 600`.

| Setting | What | Needed for |
|---|---|---|
| `HFR_ASC_KEY_ID`, `HFR_ASC_ISSUER_ID` | App Store Connect API key id and issuer id (Users and Access → Integrations), role App Manager or higher | upload |
| `HFR_ASC_KEY_PATH` | path of `AuthKey_<id>.p8`, outside the repository (the script refuses a path inside it) | upload |
| `HFR_SIGNING_STYLE` | `manual` (default, legacy habit) or `automatic` | export |
| `HFR_SIGNING_CERTIFICATE` | certificate for manual signing; empty lets Xcode pick a valid distribution certificate (legacy used "iPhone Distribution") | export (optional) |
| `HFR_PROFILE_NAME` | name of the App Store provisioning profile for `com.francois-g.hfrbeta` (manual; both runs, #1019), installed in Xcode; its distribution certificate and private key are in the login keychain (see `HFR_SIGNING_CERTIFICATE`) | export |
| `HFR_TEAM_ID` | team id, when the archive's team is not the one to export with | export (optional) |
| `HFR_ALLOW_PROVISIONING_UPDATES` | `1` lets xcodebuild create or update profiles with the API key (`-allowProvisioningUpdates`, needed by `automatic`), on archive and export, so a signed dry run then contacts Apple too (signing only, no upload). Opt-in: the operator, or an agent on the operator's Mac for team `6CG7VUW5Q9` (AGENTS.md §12, #1005); CI never sets it | export (automatic) |
| `HFR_INTERNAL_ONLY` | `1` marks the build "TestFlight internal testing only" | optional |

The archive itself signs with the project's settings (automatic, team of `App/README.md`); the export re-signs for distribution.
Measured 2026-11-02 on the maintainer's Mac: a signed archive without the opt-in fails at once with "No profiles for
'hfrplus.red.super' were found … Automatic signing is disabled and unable to generate a profile" (no iOS App Development profile for
that bundle id is installed; nothing is sent to Apple). Before the first signed run the operator either installs one (open the
project in Xcode once with the team's account, or download it from the developer portal) or sets `HFR_ALLOW_PROVISIONING_UPDATES=1`.
The script never edits `project.pbxproj` nor the operator's signing settings: the version and build exist only in the archive.

### Version and build rule (settled 2026-12-23; the question is kept as a record)
App Store Connect refuses a version lower than the last one on the App Store and a build number already used for that version.
The highest legacy values found are 4.0.3 (36) (above); what App Store Connect actually holds is only visible to the operator
(TestFlight tab of the app record), and that is the real floor.

> **Superseded (operator, 2026-12-12, [#1019](https://github.com/francoisgn/ios-app_swift_HFR/issues/1019)):** the fork does not
> update the legacy app's record; both runs publish the fork's own record « HFR β » (`com.francois-g.hfrbeta`, team `6CG7VUW5Q9`),
> so there is no legacy floor any more: the script checks numeric values only, and App Store Connect refuses a version or build
> already used. The table below and the paragraph after it are kept as the record of the question.
>
> **First version (operator, 2026-12-23, [#1116](https://github.com/francoisgn/ios-app_swift_HFR/issues/1116)):** HFR β starts at **1.0.0**, not at
> the `5.0` of both options below ([ADR 0017](../adr/0017-app-identity-and-direction.md), Amendment 1).

| Option | First upload | Later builds |
|---|---|---|
| A — continue the legacy counter (recommended) | `5.0` (`37`, or above the highest build in App Store Connect) | build +1 on every upload, never reset nor reused, across versions; version bumped per milestone (5.0 → 5.1 …) |
| B — restart per version | `5.0` (`1`) | build +1 within a version, back to 1 on each new version |

A keeps one monotonic counter, so a TestFlight crash report or a tester's "build N" never names two binaries; B is allowed by
App Store Connect but makes legacy build 1–36 and SwiftHFR build 1–36 ambiguous. Asked on #251; the script enforces only what is
certain (numeric values, version above 4.0.3) until the operator decides, then this section records the rule.

After an upload by the script (by hand, operator-confirmed): record the version and build on #216, paste the release notes in
TestFlight ("What to Test"), tag the commit `swifthfr-<version>-<build>` and push the tag (the next release notes start from it).

### Release notes template
`scripts/release-notes.template.md`: French sections from the legacy habit (Corrections, Améliorations de l'interface, Navigation
et stabilité, Recherche/favoris/messages, À tester en priorité), filled by the author, plus the raw `git log` since the last
`swifthfr-*` tag (or `--since REF`) for the author's eyes only. TestFlight's "What to Test" holds at most 4000 characters.

### Dry run vs operator-confirmed

| Action | Who |
|---|---|
| Dry run, unsigned (`--dry-run --unsigned`) | anyone, agents included |
| Dry run, signed (uses the keychain identity and installed profiles; contacts Apple only with `HFR_ALLOW_PROVISIONING_UPDATES=1`) | operator, or an agent on the operator's Mac (#1005) |
| `HFR_ALLOW_PROVISIONING_UPDATES=1` | operator, or an agent on the operator's Mac (team `6CG7VUW5Q9` only, #1005) |
| Upload (`--upload` + typed confirmation) | operator only (AGENTS.md §0) |
| Tag push, recording the build | operator-confirmed |

## Step 1 — internal TestFlight beta under its own bundle id (`--beta`)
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
(`beta`) and the App Store (`master`) publish the same record « HFR β » ([DELIVERY](../DELIVERY.md)). The store run
(`scripts/release-testflight.sh` without `--beta`) therefore expects that id too and has no legacy floor. The Beta configuration
stays the TestFlight flavour (primary icon Icon-GLASS-H like the others since #1076, product name « HFR Beta », internal testing only);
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
- `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` are build-time overrides passed by the script, as for the store build.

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

### Beta numbering rule
- The beta record is a new app: **no legacy floor**; `--version` is required (the project's `MARKETING_VERSION`, 1.0.0 for the first TestFlight, #1092).
- **One build counter for the record, from 1**, +1 per upload, never reused, across versions and channels (option A's
  monotonic rule; the record is shared with the store run, ADR 0018). Integers only for a beta.
- The last uploaded build, beta or store, is kept **outside the repository** in `~/.config/swifthfr/beta-build-number`
  (`HFR_BETA_COUNTER`, absolute path, refused inside the repository). "Inside" is decided by git, not by comparing
  strings: the nearest existing folder of the path is asked for its top level (`git -C <dir> rev-parse --show-toplevel`),
  which catches another letter case, a symlink or a sub-folder still to create; the same check covers the API key file
  and the settings file. Without `--build`, a beta run uses counter + 1
  (1 when the file is missing); in both runs `--build N` at or below the counter is warned in a dry run and refused with
  `--upload` (a dotted store build counts by its first number).
  The script writes the counter only after a successful upload, of either channel: a dry run never consumes a number.
  Xcode Cloud numbers its own builds and does not touch the counter: after one, set the counter by hand before an upload from the Mac. App Store Connect
  stays the authority: uploading from a second Mac needs that Mac's counter set by hand (or `--build`).
- Tags: `swifthfr-beta-<version>-<build>`; the release notes list the changes since the last `swifthfr-beta-*` tag.

### What `--beta` changes in the script
Scheme `SwiftHFR Beta`, configuration `Beta`; the archived bundle id must be `com.francois-g.hfrbeta` (without `--beta`
too since #1019: both runs check it); default settings file `~/.config/swifthfr/release-beta.env`
(same keys, `HFR_PROFILE_NAME` names the profile of the beta id; `HFR_BETA_RELEASE_CONFIG` overrides it, `HFR_RELEASE_CONFIG`
is the store run's only; a file holding `HFR_CHANNEL=beta` is refused without `--beta` and `HFR_CHANNEL=store` with it); `HFR_INTERNAL_ONLY` forced to 1
(`testFlightInternalTestingOnly`); output `build/release/beta-<version>-<build>/`. The upload prompt lists the app record,
scheme, version, build, commit, package and size, tester scope and API key id, then asks for the typed confirmation.

### Before the first upload
**Operator** (#1005): create the explicit App ID `com.francois-g.hfrbeta` on team `6CG7VUW5Q9` (iCloud KV storage enabled,
see above); create the App Store Connect app record on it (« HFR β », primary language French, any SKU); invite ezzz as a
tester; create the internal testing group with ezzz and the operator. The operator uploads from his Mac.

**Operator** (or whoever uploads):
1. App Store Connect API key (Users and Access → Integrations, role App Manager or higher), saved as
   `~/.appstoreconnect/private_keys/AuthKey_<id>.p8`, `chmod 600`; never in the repository.
2. `cp scripts/release.env.example ~/.config/swifthfr/release-beta.env`, `chmod 600`, fill the key id, issuer and path.
3. Signing: an Apple Distribution certificate in the login keychain and an App Store profile for `com.francois-g.hfrbeta`
   (`HFR_SIGNING_STYLE=manual`, `HFR_PROFILE_NAME`), plus a development profile for the archive's automatic signing (open
   the project once in Xcode with the team's account and the `SwiftHFR Beta` scheme); or the operator's opt-in
   `HFR_SIGNING_STYLE=automatic` + `HFR_ALLOW_PROVISIONING_UPDATES=1`. That opt-in lets xcodebuild act on the developer
   portal with the API key: besides creating profiles, it may **register the App ID `com.francois-g.hfrbeta` on the team**
   (Xcode's automatic signing does so for an unknown bundle id; not verified here), **in a dry run too**. Use it only once
   the operator has created the App ID, or to register it. On this repository an agent on the operator's Mac may pass `-allowProvisioningUpdates` (or set
   `HFR_ALLOW_PROVISIONING_UPDATES=1`) for the operator's team `6CG7VUW5Q9` (operator decision of 2026-12-11, #1005):
   it registers App IDs and creates profiles on that team only. CI never passes it; nobody passes it for `QMG83DG7YP`.
4. `App/Config/Secrets.xcconfig` filled on that Mac, or the beta ships with image upload and the GIF picker off.

### Dry-run procedure
1. Anyone, agents included: `scripts/release-testflight.sh --beta --version 1.0.0 --dry-run --unsigned` (archive, Info.plist
   and bundle-id checks, `ExportOptions.plist`, notes; nothing sent to Apple).
2. Operator: `scripts/release-testflight.sh --beta --version 1.0.0 --dry-run` on `dev-swift` = `origin/dev-swift`, clean tree
   (signed archive and export; nothing uploaded, counter untouched).
3. Operator only, confirmed: `scripts/release-testflight.sh --beta --version 1.0.0 --upload`, type `upload beta com.francois-g.hfrbeta 1.0.0 (N)`. Then
   record the build on #216, add the build to the internal group if it is not automatic, paste the notes in "What to
   Test", tag `swifthfr-beta-1.0.0-N` (operator-confirmed push).

### Known limits of the beta id
- **No legacy data migration test**: the app (every configuration since #1019) has its own container and keychain service,
  so it never sees the data of `hfrplus.red.super` (the legacy app, behaviour reference); the legacy import (LOT-067/LOT-158)
  finds nothing there. Accounts are logged in again.
- **The app's iCloud key-value store** (ADR 0013 line 115 derives it from the bundle id): since #1019 TestFlight and store
  builds share it, being one App ID.
- **One record, two channels** ([ADR 0018](../adr/0018-one-app-identity.md)): store and beta builds are numbered in one sequence; the
  script refuses a build at or below the shared counter and advances it after an upload of either channel.
- A beta build and a store build are the same app (same id, same display name « HFR β » since #1019, same primary icon
  Icon-GLASS-H since #1076): installing one replaces the other, and nothing on the home screen tells which one is installed.
- The counter is per Mac (above).

### Measured (2026-11-27, mac/mac-mbp-w251, Xcode 27.2)
- `xcodebuild build -scheme "SwiftHFR Beta" -configuration Beta -destination 'generic/platform=iOS Simulator'
  CODE_SIGNING_ALLOWED=NO`: succeeded; built Info.plist `hfrplus-swift.red.super`, « SwiftHFR β », 5.0 (1), Giphy base URL
  present (Shared.xcconfig reached through Beta.xcconfig).
- `--beta --version 5.0 --dry-run --unsigned` (lot branch): archive succeeded, `hfrplus-swift.red.super 5.0 (1), "SwiftHFR β"`,
  `ITSAppUsesNonExemptEncryption` NO, manifest present, `ExportOptions.plist` with `testFlightInternalTestingOnly` true, notes
  titled « β, test interne »; build 1 from a missing counter, the counter file **not** written; warned about branch, `HEAD` and
  the missing API key settings; nothing sent to Apple.
- Signed archive of `SwiftHFR Beta` without `-allowProvisioningUpdates`: fails at once (exit 65) with "No profiles for
  'hfrplus-swift.red.super' were found: Xcode couldn't find any iOS App Development provisioning profiles matching
  'hfrplus-swift.red.super'. Automatic signing is disabled and unable to generate a profile." Expected: the App ID does not
  exist yet (ezzz, #1134); nothing was sent to Apple. Not run: signed export, upload.

## Edge cases
- A build number already in App Store Connect: altool fails after the upload starts; the script cannot know it locally. Pick a
  higher one (the rule above).
- Archive folder already present: the script stops instead of overwriting (an uploaded build's archive is kept for its dSYMs).
- Manual signing without `HFR_PROFILE_NAME`: warned in a dry run, refused with `--upload`.
- No TTY (agent, CI): the upload is refused before any network call.

## Dry run (2026-11-02, mac/lot-161, Xcode 27.2)
`--version 5.0 --build 1 --dry-run --unsigned` on the lot branch: archive succeeded, Info.plist `hfrplus.red.super 5.0 (1)`,
`ITSAppUsesNonExemptEncryption` NO, manifest present, `ExportOptions.plist` linted, notes written; warned about branch, `HEAD` and
missing API key settings; nothing sent to Apple. Not run: signed archive, export, upload (need the operator's signing assets and key).

## Intentional differences from legacy
- No project-file bump, release commit nor `build#N` tag push by the script: the version and build are build-time overrides
  verified in the archive, and tagging stays an operator action.
- Upload from the command line with an API key instead of Xcode Organizer.
- `ITSAppUsesNonExemptEncryption` already answered by LOT-160, so no export question at each upload.

## Out of scope
- The App Store submission (LOT-165) and its metadata.
- Associated domains `webcredentials:forum.hardware.fr` (LOT-160 out of scope): needs the App ID capability and a profile including
  it; not added here.
- The iPad simulator run and the Organizer validation deferred by LOT-160: left to the operator's first signed run (Organizer, or
  `xcrun altool --validate-app <ipa>` with the same API key, before `--upload`).

## Learnings
- `xcodebuild -exportArchive` re-signs an automatically signed archive with cloud-managed certificates only with
  `-allowProvisioningUpdates` (CI never passes it; agents only on the operator's Mac for team `6CG7VUW5Q9`, #1005): manual export signing (distribution certificate + App Store profile) is the
  default so the script does not need it.
