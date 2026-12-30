# 0018 — One app identity: `com.francois-g.hfrbeta` for TestFlight and the App Store

**Status:** Accepted — 2026-12-22 (operator's decision of 2026-12-21, recorded on [francois-g.com#50](https://github.com/francoisgn/francois-g.com/issues/50#issuecomment-7914725585) and [#1102](https://github.com/francoisgn/ios-app_swift_HFR/issues/1102), with the operator's answers of 2026-12-22: [Debug and the name](https://github.com/francoisgn/ios-app_swift_HFR/issues/1102#issuecomment-7941646316), [the unused record](https://github.com/francoisgn/ios-app_swift_HFR/issues/1102#issuecomment-7941817557)). Supersedes [ADR 0017](0017-app-identity-and-direction.md) on the app's identity: the bundle ids, records and channels of its §Identity, and the consequences drawn from two records. What stays in force from ADR 0017: the fork base, the product direction, and in §Identity the origin of the prefix `com.francois-g`, the rule on the legacy app's ids and the primary icon row (which [#1078](https://github.com/francoisgn/ios-app_swift_HFR/pull/1078) amends for Beta). ADR 0017 had already replaced the signing identity of [ADR 0012](0012-app-project-file-strategy.md) (team `QMG83DG7YP`, bundle id `hfrplus.red.super`); this ADR sets its present values, and the rest of ADR 0012 stays.

## Context

The identity was decided three times: one identity in every configuration (2026-12-12, [#1019](https://github.com/francoisgn/ios-app_swift_HFR/issues/1019)), then two (2026-12-13, ADR 0017: `com.francois-g.hfrbeta` for TestFlight, `com.francois-g.hfr` for the App Store). With two records, a tester would have to install a second app to move to the store version and lose their local data on the way, two listings would have to be maintained, and App Store Connect would refuse the name « HFR β » on the second one. The record « HFR β » has no build yet (App Store Connect API, 2026-12-22) and nothing is on the App Store, so the choice is still free.

## Decision

One app, one App Store Connect record, from the first TestFlight build to the App Store.

| | Debug (local builds) | Beta (TestFlight) | Release (App Store) |
|---|---|---|---|
| Display name (`CFBundleDisplayName`) | **HFR β** | **HFR β** | **HFR β** |
| Bundle id | `com.francois-g.hfrbeta` | `com.francois-g.hfrbeta` | `com.francois-g.hfrbeta` |
| Test target bundle id | `com.francois-g.hfrbeta.tests` | `com.francois-g.hfrbeta.tests` | `com.francois-g.hfrbeta.tests` |
| Apple team | `6CG7VUW5Q9` | `6CG7VUW5Q9` | `6CG7VUW5Q9` |
| App Store Connect record | — | « HFR β », Apple ID 6846205254 | « HFR β », Apple ID 6846205254 |
| Scheme | `SwiftHFR` | `SwiftHFR Beta` (`App/Config/Beta.xcconfig`) | `SwiftHFR` |
| Branch that ships it | — | `beta`, by Xcode Cloud | `master`, by Xcode Cloud (workflow to be created) |

- **« HFR β » is the app's name**, in TestFlight and on the App Store alike. The « β » is part of the name, not the mark of a test version: the store release is not a beta, and nothing is renamed at release.
- **Debug has no separate development id** (operator, 2026-12-22): a local build replaces the installed app and opens its data.
- **`com.francois-g.hfr` is the target of nothing.** The operator will delete the App Store Connect record « HFR » created for it on 2026-12-13; nothing may point to it.
- `hfrplus.red.super`, `hfrplus.red.super.tests` and team `QMG83DG7YP` remain the legacy app's (ezzz's), as ADR 0017 says: they appear only where they name the legacy app, never as this app's own identity.

## Consequences

- **Final once on the store**: a bundle id cannot be changed after the app is published. Moving to `com.francois-g.hfr` later would mean a new app, without the reviews, the ratings or the users' local data.
- **One sequence of build numbers**: TestFlight and App Store builds are builds of one record. A number used by one channel is not free for the other. Xcode Cloud numbers its builds itself; for an upload from the Mac with `scripts/release-testflight.sh`, `--build` stays above every build already in the record, whatever its channel ([LOT-161](../lots/LOT-161-release-pipeline.md)). *Note (2026-12-29, operator, [#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216)): that script is removed, Xcode Cloud numbers every build.*
- **One app on the device**: the TestFlight build and the store version replace each other and share the data container and the Keychain. A tester moves to the store version without losing anything; the two cannot be installed side by side.
- **The channel can no longer be read from the bundle id**: whatever needs it must take it from the build configuration. One place does, the User-Agent sent to the forum ([HFR-PROTOCOL](../HFR-PROTOCOL.md) §5.1): `ForumUserAgent` reads the Info.plist key `AppChannel`, set per configuration by `APP_CHANNEL`, so no store build announces `beta`. The product token `HFRBeta` of that User-Agent is the app's name and stays.
- The iCloud capability of [ADR 0013](0013-storage-tiers.md) §9 (*Key-value storage* only) goes on the App ID `com.francois-g.hfrbeta` alone; TestFlight and store builds share one iCloud store.
- Both Xcode Cloud workflows target the record « HFR β »: TestFlight from `beta` (scheme `SwiftHFR Beta`), App Store from `master` (scheme `SwiftHFR`).
- [#1020](https://github.com/francoisgn/ios-app_swift_HFR/pull/1020) applies this identity to the project file, the configurations, the release script and the User-Agent.
- A session that needs a name, a bundle id, a team, a record or a channel reads it here. Changing one of them takes a new ADR that supersedes this one, not a comment.
