# 0019 — Engine exchange with Super HFR+: backports and forward-ports, no automatic sync

**Status:** Accepted — 2026-12-23 (operator's decisions of 2026-12-19 and 2026-12-21, [#1097](https://github.com/francoisgn/ios-app_swift_HFR/issues/1097) and [its decision table](https://github.com/francoisgn/ios-app_swift_HFR/issues/1097#issuecomment-7914207219)); licence rule added on 2026-12-24 ([operator's decision](https://github.com/francoisgn/ios-app_swift_HFR/issues/1097#issuecomment-8030449402), §Licence below). Supersedes [ADR 0016](0016-independent-repository-branch-model-a.md) only on « Nothing is synced from or to ezzz/HFRnow », and [ADR 0017](0017-app-identity-and-direction.md) §Fork base only on « Nothing is synced from ezzz/HFRnow after that point », which repeats it, and « so a change can be carried either way with `git cherry-pick` ». The rest of both stays as it was, the fork commit and its tag included.

## Context

HFR β (this repository) and Super HFR+ ([ezzz/HFRnow](https://github.com/ezzz/HFRnow) `dev-swift`) share the engine, `HFRKit`, up to the tag `fork-base`. ADR 0016 made this repository independent and ruled out any sync. Read literally, that also rules out offering an engine fix to the other app or taking one from it, so each fix would be written twice and the two engines would drift apart with nothing to measure it.

The operator kept « no automatic sync » (2026-12-19) and decided what may cross, in which direction and how (2026-12-21). [`Packages/HFRKit/ENGINE.md`](../../Packages/HFRKit/ENGINE.md) holds the working rules (#1101, #1104). This ADR records the policy behind them.

## Decision

1. **No automatic sync, either way**: no mirror merge, no scheduled cherry-pick. Every exchange is a deliberate, reviewed PR.
2. **HFR β is the upstream**, the source of truth of the engine; Super HFR+ is the downstream. These words name the engine's flow only: ezzz/HFRnow remains the historical origin of the code and the legacy reference (ADR 0016).
   - **Backport**: HFR β → Super HFR+, one downstream PR per tagged version `hfrkit-vX.Y.Z`.
   - **Forward-port**: Super HFR+ → HFR β. An engine fix born downstream gets an issue here, enters an upstream version, then goes back by backport.
3. **Only the versioned core of `HFRKit` crosses.** `HFRStorage`, `Theme` and `Settings` stay local to each app.
4. **A backport is the core's difference between two versions**, minus the deviations the downstream declares. It touches `App/` or local files only for the adaptation a MAJOR change forces.
5. **Traceability uses no label**: the engine's version, changelog and declared deviations, the drift report, and one umbrella issue on each side.

[ENGINE.md](../../Packages/HFRKit/ENGINE.md) is the operational reference: exact scope (with [`engine.json`](../../Packages/HFRKit/engine.json)), version rules, flows, tracking and routine. Changing one of the five points above takes a new ADR.

### Licence (operator, 2026-12-24)

Ports are allowed both ways as long as both repositories keep the same licence. Each port keeps the copyright notices and cites its source PR. Any third-party code is checked separately.

Checked on 2026-12-24, on the `dev-swift` branches of the two repositories: `LICENSE` (PolyForm Noncommercial 1.0.0, [ADR 0003](0003-polyform-noncommercial-license.md)) and `LICENSE-docs.md` (CC BY 4.0, which covers the test fixtures, [ADR 0009](0009-open-protocol-docs-license.md)) are identical, and each `CONTRIBUTING.md` licenses contributions under them. This is a check of the repositories, not legal advice.

## Consequences

- ADR 0016 stays in force on everything else: independent repository, tracker, branch model A, releases. Its sync workflows stay out of this repository.
- An engine change is made here first. A fix born downstream goes through an upstream version, so two different cores never carry one version number.
- The drift is accepted between two versions and measured by `scripts/hfrkit-drift.py report`; nothing closes it by itself. Someone has to open each backport.
- This ADR binds this repository only. A PR, issue or comment on ezzz/HFRnow is still confirmed by the operator first ([AGENTS.md](../../AGENTS.md) §0).
