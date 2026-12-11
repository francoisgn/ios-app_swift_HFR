# Delivery: from GitHub to TestFlight and the App Store

**TL;DR**
- Work goes to `dev-swift` by PR (squash). A build from Xcode on `dev-swift` is the quick check.
- A PR `dev-swift → beta`, merged with a merge commit, delivers a TestFlight build « SwiftHFR β » through Xcode Cloud.
- A PR `beta → master`, merged with a merge commit, is the App Store release (later: the App Store pipeline is not set up yet).

Branch model A of the Belayline harness (`.harness/docs/BRANCHING-RELEASE.md` §Model A), adopted by the operator on 2026-12-11 (#1007), when this repository became an independent project.

## 1. Branches

```text
lot/*, fix/*, feat/*, chore/*, docs/*, dependabot/*  ──PR (squash)──▶  dev-swift  ──PR (merge commit)──▶  beta  ──PR (merge commit)──▶  master
                                                                      integration        TestFlight «SwiftHFR β»      App Store (later)
hotfix/* (from master) ──PR──▶ master, then carried over master → beta → dev-swift
```

| Branch | Role | Receives | Ruleset (`.github/rulesets/`) |
|---|---|---|---|
| `dev-swift` | Integration, default branch: PRs, Dependabot, scheduled workflows | work branches, by PR, squash only | `dev-swift.json`: PR, required CI checks, conversations resolved, linear history, no force-push or deletion |
| `beta` | TestFlight candidate | `dev-swift` (promotion) or `hotfix/*`, merge commit only | `beta.json`: PR, check « Allowed source branch », no force-push or deletion |
| `master` | App Store production | `beta` (promotion) or `hotfix/*`, merge commit only | `master.json`: same as `beta` |

- **Promotion** = a PR whose head is the branch itself (`dev-swift` into `beta`, `beta` into `master`), merged with a **merge commit**, never a squash: the histories stay identical from one branch to the next.
- `branch-flow.yml` (check « Allowed source branch ») refuses any other pair: flow `beta:dev-swift beta:hotfix/* master:beta master:hotfix/*`. Towards `dev-swift`, nothing is enforced by that check.
- **Hotfix**: `hotfix/<subject>` from `master`, PR to `master` (merge commit); then the same `hotfix/<subject>` branch in a PR to `beta` (the flow allows `beta:hotfix/*`, not `beta:master`) and one to `dev-swift` (squash, or a cherry-pick), so the fix is not lost.
- `scripts/configure-repo.sh` applies the three rulesets (admin). While GitHub Actions are disabled on the repository, no check reports, so the rulesets are applied without their required checks; re-run the script once Actions are enabled.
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
| Post-Actions › TestFlight Internal Testing | the internal group of the « SwiftHFR β » app |

The App ID, team and App Store Connect record of the beta are those of `App/Config/Beta.xcconfig` (LOT-161; #1005 moves them). The first screen of the assistant offers `dev-swift` and a « Default » workflow: close it and create the workflow above.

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

Not set up yet: no Xcode Cloud workflow on `master` and no submission pipeline. Until then a merge into `master` delivers nothing by itself. When it is set up, this section gets the same table as §2.1 (workflow on `master`, scheme `SwiftHFR`, configuration Release) and the submission steps; the tag `vX.Y.Z` is set by the operator after the merge.
