# Delivery: from GitHub to TestFlight and the App Store

**TL;DR**
- Work goes to `dev-swift` by PR (squash). A build from Xcode on `dev-swift` is the quick check.
- A PR `dev-swift → beta`, merged with a merge commit, delivers a TestFlight build of « HFR β » through Xcode Cloud.
- A PR `beta → master`, merged with a merge commit, delivers the App Store build of the same record « HFR β » through Xcode Cloud. It submits nothing: the submission, then the release after approval, are the operator's, by hand (§3).
- Which skill of the `app-publish` plugin serves each step, and where this project differs: §5.
- One app identity in every configuration ([ADR 0018](adr/0018-one-app-identity.md)): bundle id `com.francois-g.hfrbeta`, team `6CG7VUW5Q9`, display name « HFR β », App Store Connect record « HFR β » (id 6846205254).

Branch model A of the Belayline harness (`.harness/docs/BRANCHING-RELEASE.md` §Model A), adopted by the operator on 2026-12-11 (#1007), when this repository became an independent project.

## 1. Branches

```text
lot/*, fix/*, feat/*, chore/*, docs/*, dependabot/*  ──PR (squash)──▶  dev-swift  ──PR (merge commit)──▶  beta  ──PR (merge commit)──▶  master
                                                                      integration        TestFlight «HFR β»           App Store «HFR β»
hotfix/* (from master) ──PR──▶ master, then carried over master → beta → dev-swift
```

| Branch | Role | Receives | Ruleset (`.github/rulesets/`) |
|---|---|---|---|
| `dev-swift` | Integration, default branch: PRs, Dependabot, scheduled workflows | work branches, by PR, squash only | `dev-swift.json`: PR, required CI checks, conversations resolved, linear history, no force-push or deletion |
| `beta` | TestFlight candidate | `dev-swift` (promotion) or `hotfix/*`, merge commit only | `beta.json`: PR, checks « Allowed source branch », « CI verdict », « CodeQL verdict » (a promotion passes them without re-running, a hotfix must pass the full run), no force-push or deletion |
| `master` | App Store production | `beta` (promotion) or `hotfix/*`, merge commit only | `master.json`: same as `beta` |

- **Promotion** = a PR whose head is the branch itself (`dev-swift` into `beta`, `beta` into `master`), merged with a **merge commit**, never a squash: the histories stay identical from one branch to the next.
- `branch-flow.yml` (check « Allowed source branch ») refuses any other pair: flow `beta:dev-swift beta:hotfix/* master:beta master:hotfix/*`. Towards `dev-swift`, nothing is enforced by that check.
- **Hotfix**: `hotfix/<subject>` from `master`, PR to `master` (merge commit); then the same `hotfix/<subject>` branch in a PR to `beta` (the flow allows `beta:hotfix/*`, not `beta:master`) and one to `dev-swift` (squash, or a cherry-pick), so the fix is not lost.
- `scripts/configure-repo.sh` applies the rulesets (admin): the three branches and the immutable `v*` tags (`tags.json`: no bypass, so a mistaken `v*` tag, `vendor` included, can only go by disabling that ruleset first); admins bypass a branch ruleset only through a PR, never by a direct push. `--repo-wide` sets the security, merge and Actions settings (§4). The three branch rulesets are active with their required checks, and so is the tag ruleset, which has none (read through the API on 2026-12-29).
- The version (`MARKETING_VERSION`) and the release notes are not changed by work PRs: a « Version » PR on `dev-swift` sets them before a promotion (BRANCHING-RELEASE §Versions and tags). The build number comes from Xcode Cloud: one sequence for both workflows ([ADR 0018](adr/0018-one-app-identity.md)).
- **A version is used once.** Once 1.0.0 is approved, App Store Connect refuses any new build of 1.0.0, TestFlight included (« The train version … is closed for new build submissions », [reported on Apple's developer forums](https://developer.apple.com/forums/thread/39028); not found in its help pages). So the « Version » PR comes before the first promotion that follows an approval. A build of a version that only waits for review is still accepted (seen on 2026-12-28).

### Builds so far

As of 2026-12-29. This is the only list of builds: other documents and issues link here. The agent that follows a promotion adds its row (§2.1).

| Build | Promotion | Merge commit | What it became |
|---|---|---|---|
| 1.0.0 (1) | [#1115](https://github.com/francoisgn/ios-app_swift_HFR/pull/1115), 2026-12-23, first `dev-swift → beta` | `753ca209` | first TestFlight build |
| 1.0.0 (2) | [#1156](https://github.com/francoisgn/ios-app_swift_HFR/pull/1156), 2026-12-24, `dev-swift → beta` | `3248b988` | TestFlight |
| 1.0.0 (3) | [#1165](https://github.com/francoisgn/ios-app_swift_HFR/pull/1165), 2026-12-24, first `beta → master` | `b759ec1a` | submitted to App Review on 2026-12-24 ([#622](https://github.com/francoisgn/ios-app_swift_HFR/issues/622)) |
| 1.0.0 (4) | [#1208](https://github.com/francoisgn/ios-app_swift_HFR/pull/1208), 2026-12-28, `dev-swift → beta` | `23be32f7` | TestFlight; not in the internal group on 2026-12-29 ([#1023](https://github.com/francoisgn/ios-app_swift_HFR/issues/1023)) |

`beta` and `master` were started as orphan branches, so the first promotion of each needed `--allow-unrelated-histories` and one admin bypass of « Allowed source branch ». That is done for both: every promotion is now a plain PR whose head is the branch itself.

## 2. TestFlight through Xcode Cloud (set up once, by the owner)

Xcode Cloud builds, signs and uploads; nothing of the signing lives in GitHub. Every build came this way, and it is the only way: the upload script for the Mac never sent a build and was removed on 2026-12-29 ([LOT-161](lots/LOT-161-release-pipeline.md#the-mac-upload-script-removed-on-2026-12-29)).

### 2.1 Workflow « TestFlight (beta) »

Created from Xcode: Report Navigator (⌘9) → **Cloud** → Xcode Cloud assistant (authorise the GitHub repository), then **Edit Workflow**:

| Section | Setting |
|---|---|
| General | Name `TestFlight (beta)`, repository `francoisgn/ios-app_swift_HFR`, project `App/SwiftHFR.xcodeproj` |
| Environment | Xcode and macOS: the release that builds the iOS 27 SDK; the secret variables of §2.2 |
| Start Conditions › Branch Changes | Custom branches: `beta` only; auto-cancel builds |
| Actions › Archive – iOS | Scheme `SwiftHFR Beta`, distribution preparation **App Store Connect** |
| Post-Actions › TestFlight Internal Testing | the internal group of the « HFR β » app |

The App ID, team and App Store Connect record are the app's one identity (#1019), set for this configuration by `App/Config/Beta.xcconfig` (LOT-161). The first screen of the assistant offers `dev-swift` and a « Default » workflow: close it and create the workflow above.

**After each promotion**, three steps, because the workflow alone does not do them:

- **The run started.** The first run of each workflow did not start at once: on `beta` it was started by hand ([#1023](https://github.com/francoisgn/ios-app_swift_HFR/issues/1023)), on `master` it started 23 minutes after the merge, how is not recorded. The later ones started within a minute. Xcode Cloud reports on the merge commit, so any session can read it:
  `gh api repos/francoisgn/ios-app_swift_HFR/commits/<merge sha>/check-runs --jq '.check_runs[] | select(.app.slug == "xcode-cloud") | [.name, .status, .conclusion]'`. The first four archives took from 10 min 48 s to 13 min 53 s; Apple's processing comes after and does not show there.
- **The internal group has the build.** It does not always get there by itself: the first build had to be attached through the App Store Connect API ([#1023](https://github.com/francoisgn/ios-app_swift_HFR/issues/1023#issuecomment-8008009678)). A build nobody can install is not delivered. (A `master` build goes to App Review instead, §3.2.) Then « What to Test », from [app-store/README](app-store/README.md#testflight-notes).
- **The build is listed.** Add its row to [Builds so far](#builds-so-far), with its date, in a documentation PR; update the row when its state changes.

### 2.2 Secrets of both workflows: `App/ci_scripts/ci_post_clone.sh`

A Beta or Release build fails without the image-upload and GIF keys (#1581, `scripts/check-secrets.sh`), and a fresh clone has no `App/Config/Secrets.xcconfig` (git-ignored, ADR 0007). Xcode Cloud runs `App/ci_scripts/ci_post_clone.sh` (the `ci_scripts` folder must sit next to the project) right after the clone: it writes that file from the workflow's environment variables, prints their names only, never a value, and fails with the list of the missing ones.

Add them under **Environment › Environment Variables** of each workflow (« TestFlight (beta) » and « Public Release »), each marked **Secret**:

| Variable | Required | Value |
|---|---|---|
| `REHOST_BASE_URL` | yes | the image-rehost base URL, as in your local `Secrets.xcconfig` but with a plain `https://` (the script writes it in xcconfig form) |
| `REHOST_API_KEY` | yes | the image-rehost key |
| `GIPHY_BASE_URL` | yes | `https://api.giphy.com` |
| `GIPHY_API_KEY` | yes | the Giphy key |
| `MODERATOR_ALERT_MAIL_ADDRESS` | no | only to override the address committed in `Shared.xcconfig` |

**Never add the opt-out of the missing-keys check** (the variable `scripts/check-secrets.sh` reads) to a workflow: it is for unsigned test builds only, and nothing in the repository can see a workflow's variables.

The names are the keys of [`App/Config/Secrets.xcconfig.example`](../App/Config/Secrets.xcconfig.example): a key added there becomes a required variable (a commented `// KEY =` line, an optional one). Outside Xcode Cloud (`CI_XCODE_CLOUD` unset) the script does nothing. Tests: `scripts/tests/test_branch_model.py`.

## 3. App Store (`master`)

`master` publishes the same App Store Connect record as `beta`, « HFR β » (`com.francois-g.hfrbeta`, team `6CG7VUW5Q9`, [ADR 0018](adr/0018-one-app-identity.md)): a TestFlight build and an App Store release are the same app.

### 3.1 Workflow « Public Release »

Created on 2026-12-23, first run on 2026-12-24. The settings are those recorded on [#1023](https://github.com/francoisgn/ios-app_swift_HFR/issues/1023) at its creation; the start condition and the scheme were read again through the App Store Connect API on 2026-12-25. A cloud session cannot see them:

| Section | Setting |
|---|---|
| General | Name `Public Release`, repository `francoisgn/ios-app_swift_HFR`, project `App/SwiftHFR.xcodeproj` |
| Environment | Xcode and macOS: latest release; the secret variables of §2.2 |
| Start Conditions › Branch Changes | `master` only (it can also be started by hand on `master`) |
| Actions › Archive – iOS | Scheme `SwiftHFR` (configuration Release), distribution preparation **App Store Connect** |

A merge into `master` uploads a build and stops there: nothing is attached to a version, submitted or released by it.

### 3.2 From the promotion to the store

| # | Step | Who |
|---|---|---|
| 1 | The `beta` build of the commit to promote was tried from TestFlight; the listing, review notes and App Privacy answers match it ([app-store/README](app-store/README.md)) | agent prepares, operator confirms |
| 2 | Promotion PR `beta → master`, merge commit | asked for and decided by the operator |
| 3 | Follow the run on the merge commit, then Apple's processing, and add the build's row (§2.1). It is another binary than the one tried in step 1 (scheme `SwiftHFR`, Release, channel `appstore`): it can be tried from TestFlight too before step 5 | agent |
| 4 | In App Store Connect, the version exists (from the second one on, create it) and its number equals the build's `MARKETING_VERSION`: they differed once, 5.0 against 1.0 (#622). Attach the build; « Nouveautés » from the second version on | operator, or the Mac agent on the operator's go |
| 5 | Submit to App Review, release type **manual** | operator |
| 6 | Refused: read the reason in App Store Connect, fix on `dev-swift`, then `beta`, then `master` (a new build of the same version). After three failed attempts for one version, a failed run or a refusal alike, stop and report before a fourth | operator reads, agent fixes |
| 7 | Approved (« Pending Developer Release »): look at Pricing and Availability and at the agreements, then release by hand | operator |
| 8 | After the release: tag `vX.Y.Z` on the `master` merge commit (immutable, §1), GitHub release, store links in the README and on the site, then the « Version » PR (§1) | operator confirms, agent prepares |

What was sent and what App Store Connect holds is written in one place, [app-store/README](app-store/README.md); the lot is [LOT-165](lots/LOT-165-app-store-submission.md).

## 4. CI, reviews and scanning (model A: verified once, promoted without re-running)

| Event | What runs on GitHub |
|---|---|
| Push to a work branch, draft PR | nothing verified: on a draft only the two scope jobs and the verdicts, which fail (a draft may opt in to the macOS compile check with the `compile-check` label, or the iOS 26 smoke with `ios26`) |
| Ready PR into `dev-swift` (opened, ready for review, new push, reopened) | `ci.yml` (lint, pre-commit, docs, tooling and engine tests, macOS engine and app builds and tests, gitleaks, dependency review), `codeql.yml` (actions, Swift), « CI verdict » and « CodeQL verdict », « Issue and claim », the CodeRabbit request (not on a new push); the macOS jobs and the Swift analysis skip a change that does not need them |
| Merge into `dev-swift` | CodeQL only (the baseline PR alerts are compared with), Swift only if Swift changed; « Sync labels » when `.github/labels.yml` changed |
| PR `dev-swift` → `beta`, `beta` → `master` (promotion) | « Allowed source branch »; the verdicts pass without running anything |
| PR `hotfix/*` → `master` or `beta` | everything a ready PR into `dev-swift` gets, plus « Allowed source branch » |
| Push to `beta`, `master` | no GitHub Actions run; Xcode Cloud builds both, `beta` for TestFlight (§2) and `master` for the App Store (§3), and reports a check on the merge commit |
| Every night (03:17 UTC) | `nightly-ios27.yml`: the app and engine tests on iOS 27, on the `dev-swift` tip, unless that commit already has a result. Not a required check, but it lands on the tip a promotion to `beta` has as its head: `merge-gate.py` says `not ready` there after a red or lost night, or while the run is not finished. A red night stays visible on purpose; a lost one, or a red one the machine caused, is cleared by re-running the scheduled run, not by a manual run ([ORCHESTRATION](agents/ORCHESTRATION.md#nightly-ios-27-run)) |
| Every night (23:17 UTC) | `nightly-ios26.yml`: the app tests with Xcode 26 on iOS 26 (#1172), on the `dev-swift` tip, unless that commit already has a result. Not a required check; `merge-gate.py` counts it on a promotion as it does the iOS 27 night, and it is cleared the same way ([ORCHESTRATION](agents/ORCHESTRATION.md#nightly-ios-26-run)) |
| Weekly | CodeQL, OpenSSF Scorecard, Dependabot |

The rule lives in `scripts/ci_scope.py` (tests: `scripts/tests/test_ci_scope.py`), called by `ci-scope.yml` from `ci.yml` and `codeql.yml`. A job the scope skips reports « skipped », which a ruleset counts as passed; so the verdict jobs (`CI verdict`, `CodeQL verdict`), required on every protected branch and never skipped, decide: they fail on any job result other than success or skipped (a failed scope excepted: it runs everything; #1072), on a draft and on a wrong pair, and pass a run where nothing ran only for a promotion. A failed scope runs everything. Retargeting a PR runs nothing: push or close and reopen it (a `hotfix/*` PR retargeted from `dev-swift` to `master` keeps its verdicts from the `dev-swift` run: push or reopen it so it runs against `master`). A draft or wrong-pair PR on the same commit as a ready PR fails that commit's verdicts too (fail-safe): re-run the ready PR's workflows once it is closed or ready.

**CodeRabbit.** The app is installed, but its free tier does not review this repository automatically (fewer than 10 stars). `coderabbit-trigger.yml` posts `@coderabbitai review` once per PR, when it becomes reviewable: a ready PR into `dev-swift` or a `hotfix/*` PR into `beta`/`master`, opened ready, marked ready for review or reopened; not on each push (the free tier's quota: ask again by hand with the same comment after a fix round), never on a draft, a promotion, a Dependabot or fork PR. CodeRabbit ignores comments from `github-actions[bot]`, so the workflow posts with the repository secret `CODERABBIT_TRIGGER_TOKEN` (one fine-grained token of the owner, shared by the owner's public repositories that use the trigger, permission Pull requests: read and write only, created by the owner and kept in their keychain, service `github-coderabbit-trigger`, and KeePass); without it the job only leaves a notice. The free tier allows about 1 review per hour (CodeRabbit's review footer): the allowance, like the chat-message limit, is shared by all the owner's repositories, and a request over it is dropped, not queued; ask again with `@coderabbitai review` after the time CodeRabbit gives. The workflow runs on `pull_request_target` (from the default branch, nothing of the PR checked out), so a PR cannot edit it to read the token; GitHub blocks that event in public repositories unless an Actions event policy allows it (`.github/actions-policies/pull-request-target.json`, for this workflow and `pr-issue.yml` only, applied by `configure-repo.sh --repo-wide`). `.coderabbit.yaml` sets the review itself (no drafts, `dev-swift`, path filters).

**Repository settings** (`scripts/configure-repo.sh --repo-wide`, admin): Dependabot alerts and security updates, private vulnerability reporting, secret scanning with push protection, code scanning default setup off (advanced `codeql.yml`), immutable releases, Discussions on, squash and merge commits (no rebase), auto-merge, head branches deleted after merge, update-branch suggested, no wiki, workflow token read-only and unable to approve PRs, actions pinned by SHA, first-time contributors' PRs approved before their workflows run.

## 5. The `app-publish` skills

The publication chain follows the [`app-publish`](https://github.com/francoisgn/claude-skills/tree/main/plugins/app-publish) plugin of the owner's public skill library. The skills hold the method; this repository holds the facts and its own rules, which win.

| Step | Skill | Here |
|---|---|---|
| Where the app stands, order of the steps, limit on failed attempts | `app-publish`, the entry | this document |
| Plug the repository in | `app-onboard` | done: identity [ADR 0018](adr/0018-one-app-identity.md), branches §1, workflows §2 and §3 |
| Images | `appstore-visuals` | [assets/appstore](assets/appstore/README.md) |
| Texts | `appstore-listing` | [`fiche.json`](app-store/fiche.json) |
| Privacy, age rating, rights, review notes | `appstore-compliance` | [app-store/README](app-store/README.md), [LOT-159](lots/LOT-159-app-review-ugc.md), [LOT-160](lots/LOT-160-privacy-manifest.md) |
| Presentation, support and privacy pages | `app-site-pages` | in the site's repository; the three URLs are in `fiche.json` |
| Build on a device | `app-device-build` | [App/README](../App/README.md) |
| TestFlight | `testflight` | §2 |
| Submission and release | `appstore-release` | §3 |

**Loading them.** On the maintainer's Mac the plugin is installed from its marketplace. A cloud session does not load that marketplace: read the `SKILL.md` files in the public repository (link above). Its App Store Connect tools need the owner's API key, so they run on the Mac only.

**App config.** The plugin keeps one config file per app outside the app's repository; do not add one here. For its check of a built app (`build-check.py`, from plugin version 0.6.0), that file takes these values in `build_check`:

| Field | Value here |
|---|---|
| `min_sdk` | `27.0`: an older SDK compiles and leaves the iOS 27 features out (`IOS27_SDK`, `App/Config/Shared.xcconfig`) |
| `info_plist_not_empty` | `RehostBaseURL`, `RehostAPIKey`, `GiphyBaseURL`, `GiphyAPIKey` |
| `info_plist` | `AppChannel`: `beta` for `testflight`, `appstore` for `app_store` |

**Where this project differs**

| Subject | Plugin | Here, and why |
|---|---|---|
| Images | rendered by the plugin's `gfx/`, not committed by default | the project's own sources and renderer, committed with the final images: the operator chose this app's art direction ([assets/appstore](assets/appstore/README.md#art-direction-language-confirmed-by-the-operator-2026-12-09)), and the README reuses the header |
| Compliance fields | `compliance.json` and `review-notes.txt`, compared by a tool | written in [app-store/README](app-store/README.md) with their evidence; no machine-readable file yet, so they are compared by hand |
| Demo account | a dedicated account recommended | none (operator, 2026-12-22): reading needs no account, and the review notes say what does |
