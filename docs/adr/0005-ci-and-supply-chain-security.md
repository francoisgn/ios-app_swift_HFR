# 0005 — CI and supply-chain security baseline

**Status:** Accepted — 2026-10-24

## Decision
| Concern | Tool |
|---|---|
| Build & tests | GitHub Actions: Linux (`swift:6.2` container) + macOS runner `macos-26-intel` on a PR, `xcode-27` at night (Amendment 2026-12-25) |
| Lint | SwiftLint (container image pinned by version) |
| SAST | CodeQL (Swift, Actions) |
| SCA | Dependabot (Swift, GitHub Actions) + dependency review on PRs (fails on moderate+) |
| Secrets | GitHub secret scanning + push protection, gitleaks in CI |
| Supply chain | Actions pinned by commit SHA, `permissions: read-all` by default, OpenSSF Scorecard |
| Review | CodeRabbit on every PR + branch protection |
| Triage | Issue forms + label sync + deterministic auto-labelling (`actions/github-script`) |

## Consequences
- Xcode 27 is only available on the preview `xcode-27` runner label as of 2026-10; switch to a stable label when GitHub publishes one.
- An AI triage layer (duplicates, severity suggestion) may be added later (separate ADR; needs an API key secret).

## Amendment — 2026-11-05 (#477, operator decision)
macOS runners are the scarce resource: on 2026-11-05 the required `Analyze (swift)` was cancelled for lack of a runner on every PR for hours, while the app build, the check that caught the day's bugs, was not required.
- CodeQL Swift (SAST) stays, but runs on every push to `dev-swift` and on a PR only when it carries the `codeql` label (session, cookies, tokens, posting). It is no longer a required PR check; a finding on `dev-swift` is handled like any other.
- `App build + tests (iOS 27 simulator)` becomes a required check (skipped, and passed, when the app is untouched).
- The macOS jobs of CI that a change needs do not run on draft PRs (a Linux gate fails them at once, so a draft run can never report them green) and run on `ready_for_review`; Linux jobs run on every push.

## Amendment — 2026-12-11 (#1010, operator decision: shared CI/security baseline of the public iOS apps)
The repository is independent and public since #1007 (branch model A, [DELIVERY](../DELIVERY.md)); the CI follows the owner's baseline for public iOS apps: verify once, when the PR is ready, and promote without re-running.
- **When CI runs.** A ready PR into `dev-swift` (or a `hotfix/*` PR into `beta`/`master`) gets the full set; a draft gets nothing verified (the `CI scope` job, `scripts/ci_scope.py`, skips every check, reading the PR's live state so a re-run still decides on the PR as it is now; the never-skipped `CI verdict` and `CodeQL verdict`, required, fail on it, so a skipped check never stands for "verified"); a push to `dev-swift` runs only CodeQL (the alert baseline), never the PR's tests again; a promotion runs only `Allowed source branch`; a feature-branch push runs nothing. Weekly: CodeQL and OpenSSF Scorecard.
- **CodeQL Swift is required again**, on ready PRs that change Swift (skipped, and passed, otherwise). The 2026-11-05 reason (macOS starvation) is offset by dropping the macOS run on every merge into `dev-swift`; the `codeql` label is retired. Default setup stays off (advanced setup only).
- **Secrets**: gitleaks moved into `ci.yml` (one CI pass, on the PR's commits) and added to pre-commit; GitHub secret scanning and push protection guard every push. **SCA**: dependency review moved into `ci.yml` (`Dependency review`); Dependabot alerts and security updates on, version updates grouped (Swift, Actions, Go and Docker of `tooling/ux-survey`).
- **Rulesets**: required checks pinned to the GitHub Actions app; `beta` and `master` require the branch-flow guard and the two verdicts (passed by a promotion without running anything, a full run on a hotfix); admins bypass only through a PR; `v*` tags immutable. Actions must be pinned by SHA (repository setting).
- **CodeRabbit**: its free tier does not auto-review this repository; `coderabbit-trigger.yml` asks for the review once when a PR becomes ready, with the owner's token (the Actions bot is ignored), on `pull_request_target` allowed by an Actions event policy. Not a check. GitHub Discussions are on.

## Amendment — 2026-12-25 (#954, operator decision of 2026-12-24)
The macOS build and test checks of a PR run on `macos-26-intel`, with the newest Xcode 26 of the image and an iOS 26.5 simulator, instead of `xcode-27`.
- **Why.** `xcode-27` is the only image with Xcode 27, it is arm64, and GitHub is short of arm64 machines: on 2026-12-24 and 25 many of its jobs were cancelled without a machine. The minimum system is iOS 26, so the app builds and runs there. ezzz/HFRnow made the same move (#1985 there).
- **What is lost.** No PR check compiles the code under `#if IOS27_SDK`, uses the Xcode 27 compiler that releases use, or runs a test on iOS 27 or the iPhone Duo. `nightly-ios27.yml` (#1149) does, every night on `dev-swift` and on demand on a branch; it is not a required check. Intel machines are also slower: the whole app suite took 115 minutes in one piece.
- **Shards.** So the app tests of a PR run in three shards, with the Release build and the quarantined tests in a fourth job. The required check `App build + tests (iOS 27 simulator)` is a small Linux job that gathers them and fails closed, and compares the total of tests that ran with the number the sources declare. Three, because GitHub runs at most 5 macOS jobs at a time for an account and a PR has up to two others (HFRKit, CodeQL): with a fourth shard two jobs would wait. Each shard builds for itself, since a shared build would come first and save no time.
- **Unchanged.** The required checks and their names (« iOS 27 » in two of them is no longer true: renaming them is a ruleset change, for the maintainer), the draft gate, the path rule, the quarantine, the Mac CI flag.
- **CodeQL's Swift analysis** moves to `macos-26-intel` as well: it was starved in the same way, and CodeQL supports x86-64 fully while arm64 is a beta that needs Rosetta to trace a build.
- **Removed.** The `iOS 26 smoke` workflow and its label `ios26`: every PR that touches the app runs the whole suite on iOS 26.
