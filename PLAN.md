# Plan: parity reset of ezzz/HFRnow, and HFR β

The operator's global plan. It lives here, on the `plan` branch of `francoisgn/ios-app_swift_HFR`, and is tracked by
issue [#1032](https://github.com/francoisgn/ios-app_swift_HFR/issues/1032) (checklist). The app's own decisions (name, ids, records, channels,
stream C) are in [ADR 0017](https://github.com/francoisgn/ios-app_swift_HFR/blob/dev-swift/docs/adr/0017-app-identity-and-direction.md).
**Decided items are applied as written: never ask for them again.** Last update: 2026-12-13.

## Rule for ezzz/HFRnow (operator, 2026-12-13)

Only what concerns ezzz/HFRnow goes there: issues for code meant for that repository, their PRs and commits. **No
mention of the fork, of this plan or of plan ids (« B3 », « B97 »…)**, in titles, bodies, comments, commit messages,
claim ids or manifest fields. Plan ids live only here; on ezzz/HFRnow a task is its issue number.

## Repositories

| Repository | Role |
|---|---|
| `ezzz/HFRnow` | ezzz's repository: legacy app on `master`, SwiftHFR on `dev-swift`. Step B happens there; then the operator stops active work on it. |
| `francoisgn/ios-app_swift_HFR` (this one, public) | HFR β. Independent since 2026-12-11 (ADR 0016), base tag `fork-base` = ezzz `dev-swift` @ `b1655a1`. Stream C, this plan. |
| `francoisgn/ios-app_HFRNow_Cloned` (private) | Backup of ezzz/HFRnow: `sync` (default branch) runs the hourly mirror (`master` ← ezzz `dev-swift`, every ezzz branch and tag under `refs/ezzz/*`, never pruned) and the daily tracker archive (`tracker-archive`). |

## Step A — secure the exit

| Id | Status | What |
|---|---|---|
| A1 | ✅ 2026-12-11 | Clone synced automatically from its `sync` branch. |
| A2 | ✅ 2026-12-11 | This repository: `dev-swift` from ezzz `b1655a1`, tag `fork-base`, sync with ezzz cut (#1008). |
| A3 | 🟠 | Branches `dev-swift` → `beta` (TestFlight) → `master` (App Store) done (#1008). Identity: ADR 0017, applied by #1020 (Mac agent `mac/orch-hfr`). Xcode Cloud workflows: Mac agent. Operator: iCloud key-value capability on `com.francois-g.hfr` in the developer portal. |
| A4 | ✅ | HFR β is its own app; ezzz may cherry-pick from it (shared history up to `fork-base`). |

## Step B — parity reset of ezzz/HFRnow `dev-swift`

G2 ✅ 2026-12-13: ezzz agreed to remove every UI/UX gap, Expérimental included. Umbrella on ezzz/HFRnow: #1911.
Order: B1 → B3, B5, B4, B6, B8, B7, B9, B13 → B10, B11 → B98 → B97.

| Id | ezzz/HFRnow | Status | Decision |
|---|---|---|---|
| B99 | — | ✅ | Message to ezzz on the HFR forum, posted by the operator; ezzz agreed (G2). |
| B1 | #1897, PR #1912 | ✅ 2026-12-13 (merged as `31202d9`) | One issue and one PR per task. The parity guard (`scripts/parity_guard.py` + `.json`, run by a required CI job) fails when removed code comes back. Labels `parity-reset`, `parity-reset: removal`, `parity-reset: rollback`, `closed: out-of-parity`. |
| B2 | — | ✅ decided | No history rewrite: removal by PR, the guard prevents restoration. |
| B3 | #1898 | ⏳ blocked by #1806 | Remove the Expérimental menu and every feature behind it. First #1806 moves the default ⚑ behaviour out of `Experimental/` (operator, 2026-12-13). |
| B5 | #1899 | ⏳ | Remove seasonal themes: CSS, stylesheets, gfx, sprites, animations, menus. |
| B4 | #1900 | ⏳ after B5 | Remove the theme picker and every theme but ezzz's Legacy (Swift theme included). |
| B6 | #1901 | ⏳ | Remove additional icons, gfx, previews; back to legacy's icon picker (parity check, text drop-down). |
| B8 | #1902 | ⏳ after B4–B6 | One stylesheet, Legacy's; remove the custom-theme contribution rules. |
| B7 | #1903 | ⏳ | Remove every setting absent from legacy's Réglages. Analysis for HFR β: this repository #1031. |
| B9 | #1904 | ⏳ | Remove gestures added on top of legacy (pull to refresh, topic swipe actions…), each checked against legacy @ `87fe0d1c`. |
| B13 | #1905 | ⏳ | Remove the README header and publication images. |
| B10 | #1906 | 🟠 review done ([TRIAGE-ezzz-issues.md](TRIAGE-ezzz-issues.md)), operator's decisions in the « Tri des issues ezzz/HFRnow » form; #251 closed, not planned (ezzz handles releases) | **Review, close and triage the open issues of ezzz/HFRnow**: close what is no longer 1:1 parity (`closed: out-of-parity`, one comment each, no mention of the fork); closing what someone else wrote waits for the operator's go. |
| B11 | #1907 | 🟠 23 issues proposed ([ROLLBACKS-ezzz.md](ROLLBACKS-ezzz.md)) | Rollback-to-parity issues from the gap registers (GAP, CHANGELOG-LEGACY) and the operator's PDF « Écarts legacy → SwiftHFR »: difficulty, priority, UI/UX impact. |
| B12 | this repository #1030 | ⏳ after B3–B11 | Changelog HFR β vs legacy, **only here** (ezzz #1908 closed, not planned). |
| B98 | #1909 | ⏳ after B11, B13 | Docs after the reset: no reference to removed features; diagrams updated (SVG, small `github.com/francoisgn` mark), `.excalidraw` sources removed; engine docs kept (ARCHITECTURE, HFR-PROTOCOL, FIXTURES, ADRs), links fixed; ledger, mirror, Mac/release scripts and `ios26-smoke.yml` removed. |
| B97 | #1910 | ⏳ last | SPDX + copyright headers (`github.com/francoisgn`, consistent with the PolyForm required notice; « and contributors » where others wrote). Here: signed tag + SHA-256 manifest + OpenTimestamps, one issue per layer. No steganography. |
| B14 | — | ✅ decided, not a task | Kept on ezzz/HFRnow: harness (+ author, origin, issues reported upstream), AGENTS.md/CLAUDE.md (+ copyright for the operator, titles of removed features), merge gate, claims, labels, CodeQL/dependency review/gitleaks/Dependabot, FUNDING.yml. Removed (inside B4–B13, B98): ledger and its Docs consistency check, mirror/archive workflows, Mac/release/cloud scripts, `ios26-smoke.yml`, docs other than the engine's, `tooling/` other than `legacy-oracle`, `fixtures`, `capture-mode`, `ux-survey` (and `common` if they import it). The UX survey (#628, #635, #1430–#1433 and `tooling/ux-survey`) stays: it is ezzz's project (operator, 2026-12-13). |

### Order of step B (operator, 2026-12-13)

Parity work goes first: removals of code, themes, gfx, back to legacy's stylesheet, then the rollbacks. On ezzz/HFRnow
they carry the label `parity-reset: critical-path`, and the graph and waves are in umbrella #1911:

```
#1806 → #1898 ─┐
#1899 → #1900 ─┼→ #1903 ─┐
          └────┼→ #1902 ─┼→ #1909 → #1910
#1901 ─────────┘         │
#1904, #1905 ────────────┘     rollbacks (#1907) after the removals of their screens
```

Longest chain: #1899 → #1900 → #1903 → #1909 → #1910. Everything else that stays open on ezzz/HFRnow (engine,
performance, captures, legacy app) is ezzz's work on his repository; engine fixes made here are offered later as
merges from this repository, on the operator's call.

## Stream C — HFR β

| Id | Issue | Status | What |
|---|---|---|---|
| Identity | ADR 0017, #1020 | 🟠 | « HFR β » wherever it can be set; `com.francois-g.hfrbeta` (TestFlight, from `beta`), `com.francois-g.hfr` (App Store, from `master`), team `6CG7VUW5Q9`. |
| C1 | #1026 | ⏳ | Remove the Legacy theme. |
| C2 | #1027 | ⏳ | Swift theme in four fixed tints: soft violet, soft navy blue, soft cyan blue, soft green. |
| C3 | #1028 | ⏳ | OG theme: Light, Dark and System in one theme. |
| C4 | #1029 | ⏳ | No « Envie de proposer un thème ? » note, keep the THEMES.md link. |
| Unlock | #1037 | ⏳ | First goal of HFR β: free it from the legacy-parity constraints. Labels `hfr-beta: unlock` and `hfr-beta: critical-path`; rules #1035, M5 decision #1036 (needs-decision). |
| Icon | — | ⏳ | HFR β's own release icon, to decide. |
| Composer | #1034 | ⏳ | The modern composer only (out of Expérimental, legacy cover path removed), with « Ouvrir en plein écran par défaut » (operator, 2026-12-13). |
| Triage | [TRIAGE-fork-issues.md](TRIAGE-fork-issues.md) | ✅ 2026-12-13: 14 closed, 7 rescoped | Close the open issues here that come from ezzz and bring UX/UI back to legacy (operator, 2026-12-13); decisions in a form, as for ezzz/HFRnow. |
