# LOT-165 — App Store submission and release of HFR β

- **Module:** none (App Store Connect, documentation); a gap found in the app is its own issue
- **Difficulty / model:** medium (Opus → Fable)
- **Issue:** [#220](https://github.com/francoisgn/ios-app_swift_HFR/issues/220)
- **Inputs:** [LOT-159](LOT-159-app-review-ugc.md) (guideline 1.2) · [LOT-160](LOT-160-privacy-manifest.md) (privacy) · [LOT-161](LOT-161-release-pipeline.md) (builds) · [ADR 0018](../adr/0018-one-app-identity.md)

## Scope

The first App Store version of « HFR β », 1.0.0, from its listing to its release: the record `com.francois-g.hfrbeta`, a new app. The original plan, an in-place update of the legacy app with a phased release, was dropped with ADR 0018. So was the phased release: App Store Connect offers it [for a version update](https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases).

Every submission and release is the operator's (AGENTS.md §0).

## Where each fact is

| Fact | Place |
|---|---|
| Steps, workflows, who does what, `app-publish` skill of each step | [DELIVERY](../DELIVERY.md) §3 and §5 |
| Listing texts and URLs | [`fiche.json`](../app-store/fiche.json) |
| Review notes, App Privacy, age rating, other fields, dated state of App Store Connect | [app-store/README](../app-store/README.md) |
| Images | [assets/appstore](../assets/appstore/README.md) |

## State (2026-12-29)

| Step | State | Proof |
|---|---|---|
| Listing texts, 33 screenshots, two creative assets | done | [#1117](https://github.com/francoisgn/ios-app_swift_HFR/pull/1117), [#1122](https://github.com/francoisgn/ios-app_swift_HFR/pull/1122), [#1130](https://github.com/francoisgn/ios-app_swift_HFR/pull/1130), read back on 2026-12-25 ([#1182](https://github.com/francoisgn/ios-app_swift_HFR/pull/1182)) |
| Gaps App Review would see | fixed, in the submitted build | [#1119](https://github.com/francoisgn/ios-app_swift_HFR/issues/1119), [#1120](https://github.com/francoisgn/ios-app_swift_HFR/issues/1120), [#1121](https://github.com/francoisgn/ios-app_swift_HFR/issues/1121), [#1123](https://github.com/francoisgn/ios-app_swift_HFR/issues/1123) |
| Build | 1.0.0 (3), `master` @ `b759ec1a` | [#1165](https://github.com/francoisgn/ios-app_swift_HFR/pull/1165), Xcode Cloud check on that commit |
| Submission | sent by the operator on 2026-12-24, 18:35 UTC | [#622](https://github.com/francoisgn/ios-app_swift_HFR/issues/622) |
| Review | waiting for Apple when last read on the Mac (2026-12-28); not visible from the cloud | — |
| Release by hand, tag `v1.0.0`, store links | to do after approval | — |

Build 3 is older than `beta`: what was merged after `b759ec1a` is not in 1.0.0, among it the MP storage fix [#1203](https://github.com/francoisgn/ios-app_swift_HFR/pull/1203) ([#1160](https://github.com/francoisgn/ios-app_swift_HFR/issues/1160), a new storage thread could empty the blacklist) and « Editer » / « Supprimer » in topics without a sub-category ([#1176](https://github.com/francoisgn/ios-app_swift_HFR/pull/1176)). They ship with the next version.

## Done when

- App Review's answer is recorded on #220, with the build it is about.
- The operator has released 1.0.0; the tag `v1.0.0` is on its `master` commit.
- The README and the site link to the store page.
- The « Version » PR has moved `dev-swift` to the next version (DELIVERY §1).

## Out of scope

The next versions follow DELIVERY §3 and need no lot. Screenshots of the iPhone Duo's inner screen go with the next version, before April 2027 (operator, 2026-12-28, #622).
