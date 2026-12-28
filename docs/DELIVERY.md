# Delivery: from GitHub to TestFlight and the App Store

**TL;DR**
- Work goes to `dev-swift` by PR (squash). A build from Xcode on `dev-swift` is the quick check.
- A PR `dev-swift → beta`, merged with a merge commit, delivers a TestFlight build of « HFR β » through Xcode Cloud.
- A PR `beta → master`, merged with a merge commit, is the App Store release of the same record « HFR β » (later: the App Store pipeline is not set up yet).
- One app identity in every configuration ([ADR 0018](adr/0018-one-app-identity.md)): bundle id `com.francois-g.hfrbeta`, team `6CG7VUW5Q9`, display name « HFR β », App Store Connect record « HFR β » (id 6846205254).

Branch model A of the Belayline harness (`.harness/docs/BRANCHING-RELEASE.md` §Model A), adopted by the operator on 2026-12-11 (#1007), when this repository became an independent project.

## 1. Branches

```text
lot/*, fix/*, feat/*, chore/*, docs/*, dependabot/*  ──PR (squash)──▶  dev-swift  ──PR (merge commit)──▶  beta  ──PR (merge commit)──▶  master
                                                                      integration        TestFlight «HFR β»           App Store «HFR β» (later)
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
- `scripts/configure-repo.sh` applies the rulesets (admin): the three branches and the immutable `v*` tags (`tags.json`: no bypass, so a mistaken `v*` tag, `vendor` included, can only go by disabling that ruleset first); admins bypass a branch ruleset only through a PR, never by a direct push. `--repo-wide` sets the security, merge and Actions settings (§4). While GitHub Actions are disabled on the repository, no check reports, so the rulesets are applied without their required checks; re-run the script once Actions are enabled.
- The version (`MARKETING_VERSION`) and the release notes are not changed by work PRs: a « Version » PR on `dev-swift` sets them before a promotion (BRANCHING-RELEASE §Versions and tags). The build number comes from Xcode Cloud.

### First promotion to `beta` (orphan branch)

`beta` and `master` were started as orphan branches (one commit each, 2026-12-10): they share no history with `dev-swift`, and GitHub refuses a PR between unrelated histories. The first promotion is prepared once by the operator, never by an agent:

```sh
git fetch origin
git switch -c promote/beta-first origin/beta
git merge --allow-unrelated-histories --no-ff --no-commit origin/dev-swift
git checkout --theirs README.md && git add README.md   # add/add conflict with beta's start README: keep dev-swift's
git commit -m "Promote dev-swift to beta (first promotion)"
git push origin promote/beta-first
gh pr create --base beta --head promote/beta-first --title "Promote dev-swift to beta (first promotion)"
```

This PR's head is not `dev-swift`, so the « Allowed source branch » check refuses it: the operator merges it once with the admin bypass of the ruleset (merge commit), then deletes `promote/beta-first`. From then on `beta` contains `dev-swift`, and every later promotion is a plain PR `dev-swift → beta`. The same applies to the first `beta → master`.

## 2. TestFlight through Xcode Cloud (set up once, by the owner)

Xcode Cloud builds, signs and uploads; nothing of the signing lives in GitHub. The local alternative stays `scripts/release-testflight.sh --beta` (LOT-161, [App/README](../App/README.md)).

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

### 2.2 Secrets: `App/ci_scripts/ci_post_clone.sh`

A Beta or Release build fails without the image-upload and GIF keys (#1581, `scripts/check-secrets.sh`), and a fresh clone has no `App/Config/Secrets.xcconfig` (git-ignored, ADR 0007). Xcode Cloud runs `App/ci_scripts/ci_post_clone.sh` (the `ci_scripts` folder must sit next to the project) right after the clone: it writes that file from the workflow's environment variables, prints their names only, never a value, and fails with the list of the missing ones.

Add them under **Environment › Environment Variables** of the workflow, each marked **Secret**:

| Variable | Required | Value |
|---|---|---|
| `REHOST_BASE_URL` | yes | the image-rehost base URL, as in your local `Secrets.xcconfig` but with a plain `https://` (the script writes it in xcconfig form) |
| `REHOST_API_KEY` | yes | the image-rehost key |
| `GIPHY_BASE_URL` | yes | `https://api.giphy.com` |
| `GIPHY_API_KEY` | yes | the Giphy key |
| `MODERATOR_ALERT_MAIL_ADDRESS` | no | only to override the address committed in `Shared.xcconfig` |

The names are the keys of [`App/Config/Secrets.xcconfig.example`](../App/Config/Secrets.xcconfig.example): a key added there becomes a required variable (a commented `// KEY =` line, an optional one). Outside Xcode Cloud (`CI_XCODE_CLOUD` unset) the script does nothing. Tests: `scripts/tests/test_branch_model.py`.

## 3. App Store (`master`)

`master` publishes the same App Store Connect record as `beta`, « HFR β » (`com.francois-g.hfrbeta`, team `6CG7VUW5Q9`, #1019): a TestFlight build and an App Store release are the same app. Not set up yet: no Xcode Cloud workflow on `master` and no submission pipeline. Until then a merge into `master` delivers nothing by itself. When it is set up, this section gets the same table as §2.1 (workflow on `master`, scheme `SwiftHFR`, configuration Release) and the submission steps; the tag `vX.Y.Z` is set by the operator after the merge.

## 4. CI, reviews and scanning (model A: verified once, promoted without re-running)

| Event | What runs on GitHub |
|---|---|
| Push to a work branch, draft PR | nothing verified: on a draft only the two scope jobs and the verdicts, which fail (a draft may opt in to the macOS compile check with the `compile-check` label, or the iOS 26 smoke with `ios26`) |
| Ready PR into `dev-swift` (opened, ready for review, new push, reopened) | `ci.yml` (lint, pre-commit, docs, tooling and engine tests, macOS engine and app builds and tests, gitleaks, dependency review), `codeql.yml` (actions, Swift), « CI verdict » and « CodeQL verdict », « Issue and claim », the CodeRabbit request (not on a new push); the macOS jobs and the Swift analysis skip a change that does not need them |
| Merge into `dev-swift` | CodeQL only (the baseline PR alerts are compared with), Swift only if Swift changed; « Sync labels » when `.github/labels.yml` changed |
| PR `dev-swift` → `beta`, `beta` → `master` (promotion) | « Allowed source branch »; the verdicts pass without running anything |
| PR `hotfix/*` → `master` or `beta` | everything a ready PR into `dev-swift` gets, plus « Allowed source branch » |
| Push to `beta`, `master` | nothing on GitHub (Xcode Cloud builds `beta`, §2) |
| Every night (03:17 UTC) | `nightly-ios27.yml`: the app and engine tests on iOS 27, on the `dev-swift` tip, unless that commit already has a result. Not a required check, but it lands on the tip a promotion to `beta` has as its head: `merge-gate.py` says `not ready` there after a red or lost night, or while the run is not finished. A red night stays visible on purpose; a lost one, or a red one the machine caused, is cleared by re-running the scheduled run, not by a manual run ([ORCHESTRATION](agents/ORCHESTRATION.md#nightly-ios-27-run)) |
| Every night (23:17 UTC) | `nightly-ios26.yml`: the app tests with Xcode 26 on iOS 26 (#1172), on the `dev-swift` tip, unless that commit already has a result. Not a required check; `merge-gate.py` counts it on a promotion as it does the iOS 27 night, and it is cleared the same way ([ORCHESTRATION](agents/ORCHESTRATION.md#nightly-ios-26-run)) |
| Weekly | CodeQL, OpenSSF Scorecard, Dependabot |

The rule lives in `scripts/ci_scope.py` (tests: `scripts/tests/test_ci_scope.py`), called by `ci-scope.yml` from `ci.yml` and `codeql.yml`. A job the scope skips reports « skipped », which a ruleset counts as passed; so the verdict jobs (`CI verdict`, `CodeQL verdict`), required on every protected branch and never skipped, decide: they fail on any job result other than success or skipped (a failed scope excepted: it runs everything; #1072), on a draft and on a wrong pair, and pass a run where nothing ran only for a promotion. A failed scope runs everything. Retargeting a PR runs nothing: push or close and reopen it (a `hotfix/*` PR retargeted from `dev-swift` to `master` keeps its verdicts from the `dev-swift` run: push or reopen it so it runs against `master`). A draft or wrong-pair PR on the same commit as a ready PR fails that commit's verdicts too (fail-safe): re-run the ready PR's workflows once it is closed or ready.

**CodeRabbit.** The app is installed, but its free tier does not review this repository automatically (fewer than 10 stars). `coderabbit-trigger.yml` posts `@coderabbitai review` once per PR, when it becomes reviewable: a ready PR into `dev-swift` or a `hotfix/*` PR into `beta`/`master`, opened ready, marked ready for review or reopened; not on each push (the free tier's quota: ask again by hand with the same comment after a fix round), never on a draft, a promotion, a Dependabot or fork PR. CodeRabbit ignores comments from `github-actions[bot]`, so the workflow posts with the repository secret `CODERABBIT_TRIGGER_TOKEN` (one fine-grained token of the owner, shared by the owner's public repositories that use the trigger, permission Pull requests: read and write only, created by the owner and kept in their keychain, service `github-coderabbit-trigger`, and KeePass); without it the job only leaves a notice. The free tier allows about 1 review per hour (CodeRabbit's review footer): the allowance, like the chat-message limit, is shared by all the owner's repositories, and a request over it is dropped, not queued; ask again with `@coderabbitai review` after the time CodeRabbit gives. The workflow runs on `pull_request_target` (from the default branch, nothing of the PR checked out), so a PR cannot edit it to read the token; GitHub blocks that event in public repositories unless an Actions event policy allows it (`.github/actions-policies/pull-request-target.json`, for this workflow and `pr-issue.yml` only, applied by `configure-repo.sh --repo-wide`). `.coderabbit.yaml` sets the review itself (no drafts, `dev-swift`, path filters).

**Repository settings** (`scripts/configure-repo.sh --repo-wide`, admin): Dependabot alerts and security updates, private vulnerability reporting, secret scanning with push protection, code scanning default setup off (advanced `codeql.yml`), immutable releases, Discussions on, squash and merge commits (no rebase), auto-merge, head branches deleted after merge, update-branch suggested, no wiki, workflow token read-only and unable to approve PRs, actions pinned by SHA, first-time contributors' PRs approved before their workflows run.
