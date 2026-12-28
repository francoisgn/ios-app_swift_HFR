# Contributing

Thanks for helping! Humans and AI agents follow the same process. The rules are in **[AGENTS.md](AGENTS.md)**; this page is the path from a task to a merged PR.

![From the issue to the merge: claim an issue or a lot, branch from dev-swift, write the spec, code and tests, second-model review, open the PR, iterate with CI and CodeRabbit, squash merge; a red check or an unresolved comment sends the work back to the code](docs/assets/work-process.png)

## 1. From a task to a PR

1. Read **[AGENTS.md](AGENTS.md)** — guardrails, conventions, migration loop, labels, definition of done.
2. **Claim** before writing anything ([ORCHESTRATION](docs/agents/ORCHESTRATION.md#claims)): pick a [`status: ready` issue](https://github.com/francoisgn/ios-app_swift_HFR/issues?q=is%3Aissue+is%3Aopen+label%3A%22status%3A+ready%22) nobody claimed and comment `/claim <your-id>` (`human/<your-login>` or `<host>/<session>`); the first claim wins. Comment `/release` (or `/unclaim` from a cloud session) if you stop. [docs/LOTS.md](docs/LOTS.md) is the plan of the lots, each linked to its issue.
   The old issues linked from the lot issues (`ezzz/HFRnow#N`, `francoisgn/ios-app_SwiftHFR#N`) are frozen history: read them, never claim or comment there.
3. Branch from **`dev-swift`** (`lot/…`, `fix/…`, `feat/…`, `chore/…`, `docs/…`); contributors without write access work from a fork. Never branch from or target `beta` or `master`: they only take promotions of `dev-swift` and hotfixes (branch model A, [DELIVERY](docs/DELIVERY.md)).
4. Work from **one description**: the spec file `docs/lots/LOT-XXX-*.md` for a lot, `docs/features/FEAT-XXX.md` for an app feature; the issue for a bug, a chore or a docs change. Never guess how HFR behaves ([AGENTS.md §3](AGENTS.md#3-ground-rules)).
5. Code with its tests; run `swift test --package-path Packages/HFRKit` and SwiftLint locally when you can; self-review against [LESSONS](docs/agents/LESSONS.md). Agent-written code is reviewed by a different model before the PR ([AGENTS.md §6](AGENTS.md#6-model-routing-which-agent-does-what)).
6. Open the PR against `dev-swift` with the template: `Closes #N` (or `Refs #N` for partial work) and `Claim: <your-id>`, the lot (`LOT-XXX`) if it is one, what changed and why, the tests. Break-glass for a small fix without an issue: `Direct-PR: <reason>`.
7. **Proposing a theme or an app icon?** Open an issue first, then follow [docs/THEMES.md](docs/THEMES.md) §8 or [docs/ICONS.md](docs/ICONS.md) §5: the checklists list what the PR must show.

Issues: on [this repository](https://github.com/francoisgn/ios-app_swift_HFR/issues) since 2026-12-11 (#1007; ezzz/HFRnow's tracker before). Every issue starts with a `### Summary` heading (a user story "As a …, I want …, so that …" or a two-line executive summary). The issue forms are live; the labelling and claim workflows wait for GitHub Actions to be enabled on the repository: until then, set one label per axis by hand ([AGENTS.md §7](AGENTS.md#7-labels-and-prioritization)), the orchestrator (or the maintainer) sets `status: claimed` by hand, and whoever merges checks that the `Closes #N` issue is closed ([ORCHESTRATION](docs/agents/ORCHESTRATION.md#still-manual-while-github-actions-are-disabled)).
Security problems go through [SECURITY.md](SECURITY.md), never a public issue.

## 2. Merge criteria

![What happens when a PR is opened: the required checks and CodeRabbit run, then the PR is merged when everything is green, conflict-free and resolved; otherwise fix, push and everything runs again](docs/assets/ci-pipeline.png)

A PR into `dev-swift` is merged only when **all** of these hold (enforced by the [`dev-swift` ruleset](.github/rulesets/dev-swift.json)):

- [ ] **The 13 required checks are green** (they run once the PR is ready for review, never on a draft):

  | Check | What it verifies |
  |---|---|
  | `SwiftLint` | Style and conventions of the Swift code |
  | `HFRKit tests (Linux)` | The engine builds and its tests pass on Linux (Swift 6.2) |
  | `HFRKit tests (macOS) + iOS 27 build` | Same on macOS (Intel, Xcode 26), plus a build for iOS with the iOS 26 SDK, whatever its name says; Xcode 27 runs the same every night (#954); skipped, and counted as passed, when the PR touches neither `Packages/` nor this job's definition in `ci.yml` (or that of a job it needs, or a workflow-level key they inherit), Markdown under `Packages/` outside a `Resources/` folder and a licence header added at the top of a Swift file not counting (`scripts/ci_changes.py`, #1106, #1111, #1173; if change detection fails, the gated checks run anyway) |
  | `App build + tests (iOS 27 simulator)` | The app builds and its tests pass on the iOS 27 simulator, plus an unsigned Release build; skipped, and counted as passed, when the PR touches neither `App/`, `Packages/` nor this job's definition in `ci.yml` (or that of a job it needs, or a workflow-level key they inherit); under `Packages/`, Markdown outside a `Resources/` folder (#1106) and what only the engine's tests read (`Packages/HFRKit/Tests/` except the captured pages of `HFRParsingTests/Fixtures/captures/`, `engine.json`, `VERSION`, #1111) do not count, nor does a licence header added at the top of a Swift file, in `App/` or `Packages/` (#1173) |
  | `App build + smoke tests (iOS 26 simulator)` (workflow `iOS 26 smoke`) | Not required: the app builds for the minimum system, iOS 26, and the suites whose values depend on the system pass there. Builds with the iOS 26 SDK (Xcode 26) on the standard `macos-26` runner. Runs only on a PR labelled `ios26` (#1688, #1740); the required app check stays on `xcode-27`, the required HFRKit one is on `macos-26-intel` (#954), and the whole app suite runs on iOS 26 every night (#1172) |
  | `Pre-commit` | `pre-commit run --all-files`: YAML/JSON syntax, private keys, ShellCheck, the licence header of every Swift file of `Packages/HFRKit`, `App` and `tooling`, with one of the legacy headers of [§3](#3-license) on a port of legacy code (`scripts/check-swift-headers.py`, #1181, #1202, #1209) (the gitleaks hook guards your commits locally) |
  | `Analyze (actions)` | CodeQL analysis of the workflows |
  | `Analyze (swift)` | CodeQL (SAST) analysis of the HFRKit engine, on macOS; skipped, and counted as passed, when the PR touches no Swift source and no package manifest |
  | `gitleaks` | No secret (password, cookie, key) in the PR's commits |
  | `Dependency review` | Dependency review (SCA): no dependency with a known vulnerability of moderate severity or more |
  | `Docs consistency` | Lot dependencies respect the module rules; markdown tables and links are valid; GAP and changelog fragments (format, unique IDs, no clash with a row; stale tallies only warn, [#612](https://github.com/ezzz/HFRnow/issues/612)); a PR does not touch `docs/CHANGELOG-LEGACY.md`, the GAP report or their fragment folders (its entries go in a `### Ledger` section of the body folded by the steward after the merge, [#620](https://github.com/ezzz/HFRnow/issues/620)); the `### Ledger` section, when there is one, parses (no entry: no section; the label is never read, [#826](https://github.com/ezzz/HFRnow/issues/826)) |
  | `CI verdict`, `CodeQL verdict` | The commit was verified: every job of `ci.yml` / `codeql.yml` passed or was skipped for a reason (no change it needs); any other result (failed, cancelled, no runner acquired) fails it (#1072). Never skipped: it fails on a draft (the one red check a draft shows) and passes a run where nothing ran only for a promotion, so a check skipped elsewhere (a draft, another PR on the same commit) never stands for "verified" |
  | `Fixture tooling tests` | The anonymizer works and the committed capture corpus holds no personal data |

  While the PR is a **draft**, nothing is verified (the `CI scope` job of `ci.yml` and `codeql.yml`, [`scripts/ci_scope.py`](scripts/ci_scope.py), skips every check; only the two scope jobs and the failing verdicts run, a few seconds on Linux): iterate as a draft, mark it ready for the final run; `ready_for_review` starts the full set, and turning the PR back into a draft cancels it. A draft that wants a real compiler verdict carries the `compile-check` label (#956). The scope reads the PR's current state, so re-running an old draft-time run after the PR is ready runs the checks for real. A promotion (`dev-swift` → `beta` → `master`) re-runs nothing: `beta` and `master` require `Allowed source branch` and the two verdicts, which pass a promotion without running anything; a `hotfix/*` PR into `beta` or `master` gets the full set ([DELIVERY](docs/DELIVERY.md)). The `codeql` label is no longer needed: `Analyze (swift)` runs on every ready PR that changes Swift ([ADR 0005](docs/adr/0005-ci-and-supply-chain-security.md)).
- [ ] **No conflict** with `dev-swift`: rebase or merge `dev-swift` into the branch; everything runs again. The branch does not have to be up to date with `dev-swift` otherwise (requirement removed by the owner on 2026-10-28).
- [ ] **Every conversation is resolved**, CodeRabbit's included: for each comment, either fix and push, or reply why not — **then resolve the conversation**. A reply alone does not unblock the merge, except where GraphQL is refused (a cloud session cannot resolve, and `merge-gate.py` reads a reply by the PR author as answered there, AGENTS.md §8).
- [ ] The latest adversarial verdict is **APPROVED on the head** (a CHANGES REQUESTED is never merged without another round or the operator's decision on the PR; merges of `dev-swift` after the APPROVED keep it, any other commit needs a new verdict), and `python3 .harness/scripts/merge-gate.py <pr> --repo francoisgn/ios-app_swift_HFR` says `may merge`: merge with the sha it prints (`--match-head-commit`, [AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow), #1813).
- [ ] The [definition of done](AGENTS.md#9-definition-of-done) is met.

No human approval is required ([ADR 0011](docs/adr/0011-contribution-model-and-feature-intake.md)): the author merges once everything above holds. Every new commit re-runs the checks; CodeRabbit is asked once when the PR becomes ready (ask again with `@coderabbitai review` after a fix round, [DELIVERY](docs/DELIVERY.md) §4). Retargeting a PR re-runs nothing: push a commit or close and reopen it (its verdicts stay red until then). The merge is a **squash** (one commit per PR). Auto-merge is enabled (2026-10-28): a PR set to auto-merge is squashed as soon as everything above holds; for an agent, turning it on is a merge decision (AGENTS.md §0). Only the repository owner can bypass these rules, for emergencies.
Dependabot PRs follow the same criteria. After the merge only CodeQL runs again on `dev-swift` (the baseline its PR alerts are compared with), and weekly; the PR's checks are not re-run. Every night the app and engine tests run on iOS 27, and the app tests on iOS 26, on the `dev-swift` tip; a red night opens an issue, one per system, read as ORCHESTRATION says ([iOS 27](docs/agents/ORCHESTRATION.md#nightly-ios-27-run), [iOS 26](docs/agents/ORCHESTRATION.md#nightly-ios-26-run)). GitHub blocks no PR for them, but `merge-gate.py` reads every check of a PR's head, and the head of a promotion `dev-swift` → `beta` is the `dev-swift` tip: it says `not ready` there after a red or lost night, or while the run is not finished. A red night stays visible on purpose; a lost one, or a red one the machine caused, is cleared by re-running the scheduled run, not by a manual run.

Tool documentation: [CodeRabbit](https://docs.coderabbit.ai/) · [CodeQL](https://docs.github.com/en/code-security/code-scanning/introduction-to-code-scanning/about-code-scanning-with-codeql) · [Dependabot](https://docs.github.com/en/code-security/dependabot) · [dependency review](https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/about-dependency-review) · [secret scanning](https://docs.github.com/en/code-security/secret-scanning/introduction/about-secret-scanning) and [push protection](https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection) · [gitleaks](https://github.com/gitleaks/gitleaks) · [SwiftLint](https://github.com/realm/SwiftLint) · [rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets).

## 3. License

By contributing you agree that your contribution is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE), except contributions to `docs/HFR-PROTOCOL.md` and to fixtures under `Packages/HFRKit/Tests/**/Fixtures/`, which are licensed under [CC BY 4.0](LICENSE-docs.md).

### Licence header of a Swift file

Every Swift file of `Packages/HFRKit`, `App` and `tooling` starts with the SPDX line and a copyright line (in a package manifest, after the `swift-tools-version` line). The default, for a file that takes nothing from the legacy app or only cites it for a behaviour:

```
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
```

A file that takes something from the legacy app says what (#1209):

1. **Legacy code reused** (lines, blocks, tables or strings of substance taken over, even adapted): the copyright line names the legacy authors.

   ```
   // Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors and the legacy authors in CREDITS.md
   ```

2. **Engine (`Packages/HFRKit`), legacy logic, code rewritten**: a note under the default line.

   ```
   // Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
   // Logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn
   ```

3. **App (`App/`), legacy UI and logic, code rewritten**: a note under the default line.

   ```
   // Copyright © 2026 github.com/francoisgn and the SwiftHFR contributors
   // UI and logic from the legacy app (authors in CREDITS.md), rewritten for SwiftHFR by github.com/francoisgn
   ```

In doubt between 1 and 2 or 3, choose 1. A legacy question, error, explanation or confirmation copied or lightly reworded counts as a reused string; a title or a button label alone does not. Test files follow the same rule. The check holds the form (a file whose comments say it is a port has one of the three, each note in its own folder); which one is right is the author's and the reviewer's call.

## 4. Pre-commit and ShellCheck

[`.pre-commit-config.yaml`](.pre-commit-config.yaml) holds the syntax, secret, shell and licence-header hooks; the **Pre-commit** CI job replays `pre-commit run --all-files` on every PR. Run it locally with `pip install pre-commit==4.7.0 && pre-commit run --all-files` (optionally `pre-commit install`).

Pinned versions (update by hand, Dependabot does not read this file; hook repos are frozen to commit SHAs with the tag in a comment, as the workflow actions are): `pre-commit` 4.7.0 (CI), [`pre-commit-hooks`](https://github.com/pre-commit/pre-commit-hooks) v6.0.0, [`shellcheck-py`](https://github.com/shellcheck-py/shellcheck-py) v0.11.0.1 (ShellCheck 0.11.0). ShellCheck covers every `*.sh` and every executable file with a sh/bash shebang; a finding is fixed, or silenced with an inline `# shellcheck disable=SCxxxx # reason`. The hooks never reformat files, so captured fixtures stay byte-exact.
