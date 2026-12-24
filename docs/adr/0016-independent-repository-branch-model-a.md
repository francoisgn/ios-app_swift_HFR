# 0016 — Independent repository, branch model A

**Status:** Accepted — 2026-12-11 (operator's decision: « independent fork, model A », [#1007](https://github.com/francoisgn/ios-app_swift_HFR/issues/1007)). Supersedes [ADR 0010](0010-hosting-on-ezzz-hfrnow-dev-swift.md).

> Superseded in part by [ADR 0019](0019-engine-exchange-with-super-hfr.md) (2026-12-23), only on « Nothing is synced from or to ezzz/HFRnow »: the versioned core of `HFRKit` may cross by reviewed backports and forward-ports; there is still no automatic sync. Everything else below stays in force.

## Context

From 2026-10-27 SwiftHFR lived on the `dev-swift` branch of ezzz/HFRnow, a repository whose default branch is the legacy app (ADR 0010): issue forms, claims, Dependabot, scheduled workflows and closing keywords did not work there, and every release step (TestFlight, App Store) depended on a repository the maintainer does not own. In December 2026 the operator copied the project to `francoisgn/ios-app_swift_HFR` with its tracker (issues renumbered, `issue-map.json` on the `tracker-archive` branch), and moved the sync from ezzz/HFRnow to the private `francoisgn/ios-app_HFRNow_Cloned` (formerly the public mirror `francoisgn/ios-app_SwiftHFR`).

## Decision

- SwiftHFR is an **independent project** on `francoisgn/ios-app_swift_HFR`: issues, PRs, rulesets and releases live there. Nothing is synced from or to ezzz/HFRnow; the sync workflows (`mirror-from-ezzz.yml`, `archive-tracker.yml`) belong to `ios-app_HFRNow_Cloned` only. ezzz/HFRnow stays the upstream origin of the code and the legacy reference (AGENTS.md §2, ADR 0004).
- Branches follow **model A** of the Belayline harness (`.harness/docs/BRANCHING-RELEASE.md`): `dev-swift` (integration, default branch, squash) → `beta` (TestFlight, merge commit) → `master` (App Store, merge commit); `hotfix/*` from `master`. The guard is `branch-flow.yml` (flow `beta:dev-swift beta:hotfix/* master:beta master:hotfix/*`), the rules are `.github/rulesets/{dev-swift,beta,master}.json` applied by `scripts/configure-repo.sh`.
- `beta` is built and sent to TestFlight by an Xcode Cloud workflow; its keys come from Xcode Cloud secret variables, written into `App/Config/Secrets.xcconfig` by `App/ci_scripts/ci_post_clone.sh` ([DELIVERY](../DELIVERY.md)).
- CodeQL runs on this repository (public: code scanning is free).

## Consequences

- Everything ADR 0010 listed as inert on a non-default branch works again from `dev-swift`: issue forms, closing keywords, Dependabot version updates and alerts, `issues` / `issue_comment` / `pull_request_target` / `schedule` workflows, the CodeQL schedule. The workflows need GitHub Actions enabled on the repository (off on 2026-12-11): until then claims and labels stay manual and the rulesets are applied without required checks.
- `master` is no longer the legacy app: docs that said « never touch `master`, it is the legacy app » now say that `beta` and `master` only take promotions and hotfixes, the operator's call.
- A `#N` written before 2026-12-11 is an ezzz/HFRnow number; old discussions stay readable there and in the copies here.
- `beta` and `master` were started as orphan branches: the first promotion of each is a one-off merge with `--allow-unrelated-histories`, merged by the operator (DELIVERY §1).
- Tooling that still names ezzz/HFRnow as its target repository (the tracker sweep, the Mac CI status poster) moves in a follow-up.
