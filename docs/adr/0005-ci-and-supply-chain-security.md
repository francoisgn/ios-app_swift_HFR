# 0005 — CI and supply-chain security baseline

**Status:** Accepted — 2026-10-24

## Decision
| Concern | Tool |
|---|---|
| Build & tests | GitHub Actions: Linux (`swift:6.2` container) + macOS runners: `xcode-27` for the app, `macos-26-intel` for HFRKit and CodeQL (Amendment 2026-12-26) |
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

## Amendment — 2026-12-26 (#954, operator decision)
On a PR, the job `HFRKit tests (macOS) + iOS 27 build` and CodeQL's `Analyze (swift)`, both required, run on `macos-26-intel` with Xcode 26. The app jobs stay on `xcode-27`.
- **Why.** GitHub is short of arm64 machines, and both jobs were cancelled without one. HFRKit has no code for one Xcode or one iOS version, and its minimum is iOS 26. CodeQL supports x86-64 fully, while arm64 is a beta that needs Rosetta to trace a build.
- **Why not the app.** Tried in #1187: its tests were red more often than green on that image, on different tests each time, and the cause is not established.
- **What a PR loses.** HFRKit's tests no longer run with Xcode 27 and its Swift, nor is the package built alone with the iOS 27 SDK: `nightly-ios27.yml` does both, every night on `dev-swift`. A PR that changes HFRKit's sources still builds them with Xcode 27 through the app job.
- **Unchanged.** The names of the required checks (« iOS 27 » in the first is no longer true on a PR), the draft gate, the path rule, the Mac CI flag.
