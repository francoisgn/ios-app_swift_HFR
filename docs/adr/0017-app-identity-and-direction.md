# 0017 — App identity (« HFR β ») and product direction

**Status:** Accepted — 2026-12-13 (operator's decisions of 2026-12-11 to 2026-12-13, [#1005](https://github.com/francoisgn/ios-app_swift_HFR/issues/1005), [#1020 two identities](https://github.com/francoisgn/ios-app_swift_HFR/pull/1020#issuecomment-7670545914) with its [correction « HFR β » everywhere](https://github.com/francoisgn/ios-app_swift_HFR/pull/1020#issuecomment-7670615863), [#1024](https://github.com/francoisgn/ios-app_swift_HFR/issues/1024)). Supersedes the « one identity in every configuration » decision of 2026-12-12 ([#1019](https://github.com/francoisgn/ios-app_swift_HFR/issues/1019)), [ADR 0011](0011-contribution-model-and-feature-intake.md) Q-1 (ship as an in-place update of the legacy app's record) and the premise of [ADR 0013](0013-storage-tiers.md) that the app reads the legacy app's container.

> Superseded in part by [ADR 0018](0018-one-app-identity.md) (2026-12-22): one identity, `com.francois-g.hfrbeta`, for TestFlight and the App Store. The bundle ids, records and channels of the §Identity below, and the consequences drawn from two records, are history. In that section the origin of the prefix, the rule on the legacy app's ids and the primary icon row stay, as do the fork base and the product direction.

> Superseded in part by [ADR 0019](0019-engine-exchange-with-super-hfr.md) (2026-12-23), only on §Fork base « so a change can be carried either way with `git cherry-pick` » and « Nothing is synced from ezzz/HFRnow after that point »: ADR 0019 says what may cross (the engine core) and how (reviewed backports and forward-ports, no automatic sync). The fork commit and the tag `fork-base` stay.

## Context

This repository became an independent project on 2026-12-11 ([ADR 0016](0016-independent-repository-branch-model-a.md)). On `dev-swift`, until [#1020](https://github.com/francoisgn/ios-app_swift_HFR/pull/1020) lands, Debug and Release still carry the legacy app's identity (`hfrplus.red.super`, team `QMG83DG7YP`) and Beta still shows « SwiftHFR β », planned as an in-place update of the legacy app's App Store record ([ADR 0011](0011-contribution-model-and-feature-intake.md) Q-1). The fork now ships its own app, on the operator's Apple team, with a TestFlight channel and an App Store channel. The values were decided over three days and scattered over issue and PR threads; sessions asked for them again. This ADR is the one place they are written.

## Decision

### Identity

| | Beta (TestFlight) | Release (App Store) |
|---|---|---|
| Display name (home screen, `CFBundleDisplayName`) | **HFR β** | **HFR β** |
| Bundle id | `com.francois-g.hfrbeta` | `com.francois-g.hfr` |
| Test target bundle id | `com.francois-g.hfr.tests` (every configuration) | `com.francois-g.hfr.tests` |
| Apple team | `6CG7VUW5Q9` | `6CG7VUW5Q9` |
| App Store Connect record | « HFR β », Apple ID 6846205254 | created by the operator on 2026-12-13 for `com.francois-g.hfr`; its name is the one set there |
| Xcode configuration, scheme | `Beta` (`App/Config/Beta.xcconfig`), scheme `SwiftHFR Beta` | `Release` (and `Debug` for local builds), scheme `SwiftHFR` |
| Branch that ships it | `beta`, by Xcode Cloud | `master` |
| Primary icon | `Icon-GLASS-H` (operator, 2026-12-15, [#1076](https://github.com/francoisgn/ios-app_swift_HFR/issues/1076); `Icon-BETA` from #1013 until then, still an alternate icon) | `Icon-GLASS-H` until the fork's own icon is decided |

- « HFR β » is the name shown wherever the app's name can be set: home screen, Settings, TestFlight, the store page where App Store Connect accepts it: « You can use an app name for one app per localization » ([App Store Connect Help, Add a new app](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app), FAQ), so the two records of one account cannot both be named « HFR β ». The test of « where possible » is the field's own rule, nothing else.
- The reverse-DNS prefix `com.francois-g` comes from the operator's domain `francois-g.com`.
- The two records are separate: a TestFlight build never replaces the App Store app and they share no data container or Keychain. Each record has its own build numbers.
- `hfrplus.red.super`, `hfrplus.red.super.tests` and team `QMG83DG7YP` are the legacy app's (ezzz's). They may appear only where they name the legacy app: legacy data import, the legacy oracle, fixtures, HFR-PROTOCOL, dated audits, research and lot history. Never as this app's own identity.

### Fork base

- The fork starts from ezzz/HFRnow `dev-swift` @ `b1655a1df48bbe026555ae69cecd612e5bb51b0d` (2026-12-11), tagged `fork-base` in this repository. Commits up to that tag are shared with ezzz/HFRnow, so a change can be carried either way with `git cherry-pick`.
- Nothing is synced from ezzz/HFRnow after that point (ADR 0016).

### Product direction (stream C)

The fork is its own app, not a 1:1 port of the legacy look. Decided theme changes, each in its own issue:

- **C1** — the « Legacy » theme (ezzz's look) is removed from the fork ([#1026](https://github.com/francoisgn/ios-app_swift_HFR/issues/1026)). Until that issue lands, AGENTS.md §4 « The Legacy theme is legacy's look » and [THEMES](../THEMES.md) §3 still apply.
- **C2** — the « Swift » theme comes in four fixed accent tints: soft violet (today's), soft navy blue, soft cyan blue and soft green (operator, 2026-12-11; [#1027](https://github.com/francoisgn/ios-app_swift_HFR/issues/1027)).
- **C3** — the « OG » theme becomes one theme with Light, Dark and System appearances (today two themes; [#1028](https://github.com/francoisgn/ios-app_swift_HFR/issues/1028)). *Note (operator, 2026-12-14, #1028): the two OG themes stay; a stored legacy/unknown theme reads as og-gris when dark, og-clair otherwise.* (OG gris fails THEMES.md §3's dark contrast rules, so it is not offered as a dark mode.)
- **C4** — the theme gallery drops the note « Envie de proposer un thème ? … » and keeps the link to [THEMES.md](../THEMES.md) ([#1029](https://github.com/francoisgn/ios-app_swift_HFR/issues/1029)).

## Consequences

- #1020 applies the identity to `project.pbxproj`, `Beta.xcconfig`, the app's bundle-id fallbacks, `scripts/release-testflight.sh`, `release.env.example`, [DELIVERY](../DELIVERY.md) and [App/README](../../App/README.md); its guard test fails on the legacy identity used as this app's own. *Note (2026-12-29, operator, [#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216)): the script and its `release.env.example` are removed; the guard test stays.*
- The legacy app's data container and Keychain belong to `hfrplus.red.super`: under these identities the legacy import (ADR 0013) finds nothing to read; legacy data does not carry over.
- The iCloud capability of [ADR 0013](0013-storage-tiers.md) §9 (*Key-value storage* only, entitlement `$(TeamIdentifierPrefix)$(CFBundleIdentifier)`) is enabled on both App IDs, `com.francois-g.hfrbeta` and `com.francois-g.hfr`, on team `6CG7VUW5Q9`, not on `hfrplus.red.super`. The two apps keep separate iCloud stores, as their records are separate.
- Xcode Cloud gets one workflow per record: TestFlight from `beta` (scheme `SwiftHFR Beta`, record « HFR β ») and App Store from `master` (scheme `SwiftHFR`, record of `com.francois-g.hfr`).
- A session that needs a name, a bundle id, a team, a record, a channel or the theme direction reads it here. Changing one of them takes a new ADR that supersedes this one, not a comment.

## Amendment 1 — 2026-12-23: HFR β starts at 1.0.0 ([#1116](https://github.com/francoisgn/ios-app_swift_HFR/issues/1116))

Decided by the operator (2026-12-23): **HFR β starts at version 1.0.0.** It is a fresh start on the app's own identity ([ADR 0018](0018-one-app-identity.md)), no longer tied to ezzz's app or to its version numbers (4.x, then the 5.0 planned to follow them). The project carries it since [#1093](https://github.com/francoisgn/ios-app_swift_HFR/pull/1093) (`MARKETING_VERSION = 1.0.0`); 5.0 is not this app's version.
