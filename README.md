<p align="center">
  <img src="docs/assets/hero.jpg" alt="HFR β: a phone lying on a printed page of the HFR forum shows the same categories as a native iOS list. Same forum, now native on iOS." width="100%">
</p>

<h1 align="center">HFR β</h1>

<p align="center">
  <strong>The <a href="https://forum.hardware.fr">forum.hardware.fr</a> community, as its own modern native iOS app in Swift &amp; SwiftUI.</strong><br>
  <sub>HFR β is the app; <code>SwiftHFR</code> is the name of this repository and of its code.</sub>
</p>

> [!NOTE]
> **HFR β is free, noncommercial and built by volunteers. It has real costs, for the developer and for the operator, and your support helps cover them.**
>
> <a href="https://buymeacoffee.com/francoisgn"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-support%20HFR%20%CE%B2-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee: support HFR β"></a>
>
> Code, reviews and captures are just as welcome: see [Contributing](#contributing).

<table align="center">
  <tr>
    <td align="right"><sub><b>BUILD &amp; SECURITY</b></sub></td>
    <td>
      <a href="https://github.com/francoisgn/ios-app_swift_HFR/actions/workflows/codeql.yml?query=branch%3Adev-swift"><img src="https://github.com/francoisgn/ios-app_swift_HFR/actions/workflows/codeql.yml/badge.svg?branch=dev-swift" alt="CodeQL"></a>
      <a href="https://scorecard.dev/viewer/?uri=github.com/francoisgn/ios-app_swift_HFR"><img src="https://api.scorecard.dev/projects/github.com/francoisgn/ios-app_swift_HFR/badge" alt="OpenSSF Scorecard"></a>
      <a href="https://github.com/francoisgn/ios-app_swift_HFR/network/updates"><img src="https://img.shields.io/badge/Dependabot-enabled-025E8C?logo=dependabot&amp;logoColor=white" alt="Dependabot"></a>
      <a href="https://coderabbit.ai"><img src="https://img.shields.io/coderabbit/prs/github/francoisgn/ios-app_swift_HFR?utm_source=oss&amp;utm_medium=github&amp;utm_campaign=francoisgn%2Fios-app_swift_HFR&amp;labelColor=171717&amp;color=FF570A&amp;link=https%3A%2F%2Fcoderabbit.ai&amp;label=CodeRabbit+Reviews" alt="CodeRabbit Pull Request Reviews"></a>
    </td>
  </tr>
  <tr>
    <td align="right"><sub><b>STACK</b></sub></td>
    <td>
      <a href="Packages/HFRKit/Package.swift"><img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&amp;logoColor=white" alt="Swift 6.2"></a>
      <a href="Packages/HFRKit/Package.swift"><img src="https://img.shields.io/badge/iOS-26%2B-000000?logo=apple&amp;logoColor=white" alt="iOS 26+"></a>
      <a href="docs/ARCHITECTURE.md"><img src="https://img.shields.io/badge/UI-SwiftUI-0A84FF?logo=swift&amp;logoColor=white" alt="SwiftUI"></a>
      <a href=".github/workflows/ci.yml"><img src="https://img.shields.io/badge/Xcode-27-147EFB?logo=xcode&amp;logoColor=white" alt="Xcode 27"></a>
      <a href="Packages/HFRKit"><img src="https://img.shields.io/badge/SwiftPM-modular-F05138?logo=swift&amp;logoColor=white" alt="SwiftPM"></a>
    </td>
  </tr>
  <tr>
    <td align="right"><sub><b>PROJECT</b></sub></td>
    <td>
      <a href="LICENSE"><img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-blue.svg" alt="License: PolyForm Noncommercial 1.0.0"></a>
      <a href="https://github.com/francoisgn/ios-app_swift_HFR/commits/dev-swift"><img src="https://img.shields.io/github/last-commit/francoisgn/ios-app_swift_HFR/dev-swift" alt="Last commit"></a>
      <a href="https://github.com/francoisgn/ios-app_swift_HFR/issues"><img src="https://img.shields.io/github/issues/francoisgn/ios-app_swift_HFR" alt="Open issues"></a>
      <a href="CONTRIBUTING.md"><img src="https://img.shields.io/badge/PRs-welcome-brightgreen.svg" alt="PRs welcome"></a>
    </td>
  </tr>
</table>

<p align="center">
  <a href="#why">Why</a> ·
  <a href="#where-we-are">Where we are</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#how-it-is-built">How it is built</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="#license-and-credits">License</a> ·
  <a href="#support">Support</a>
</p>

---

## Why

HFR has had a community iOS app for more than a decade: **HFR+ → SuperHFR+ → HFRnow**. Each time maintainers moved on, someone forked it and carried on.
The result works, but it mixes Objective-C, abandoned vendor libraries and newer SwiftUI screens.

HFR β keeps the spirit and restarts on a clean foundation: **100 % Swift, modular, tested, secure by default**, ready for the next generation of iPhones. It is its own app, not a 1:1 port: the legacy app stays the functional oracle of the engine (parsing, protocol, flows), but the interface no longer has to look like it ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)).

| | |
|---|---|
| **Native** | Swift 6.2 and SwiftUI, iOS 26+ (built with the iOS 27 SDK), strict concurrency. No Objective-C, no legacy vendor libraries. |
| **Modular** | A UI-free engine, `HFRKit`, split into five modules with enforced boundaries. |
| **Reliable engine** | Parsing and protocol behaviour checked against the legacy app, proven by differential tests against its parsers. |
| **Its own modern UI** | Built for today's devices, including column-based navigation (forums → topics → messages), its own themes (Swift in four tints, OG light and grey) and the modern composer. Free of the legacy look since 2026-12-13 ([#1035](https://github.com/francoisgn/ios-app_swift_HFR/issues/1035)). |
| **Secure** | SAST, SCA, secret scanning and AI code review on every change. |

## Where we are

> [!NOTE]
> **No public build yet.** M1 (MVP), M2 (read & reply) and M3 (engine) are complete; M4 (final version) is at 95 %. What is left of it is the release pipeline, LOT-161 ([#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216)), then the App Store submission, LOT-165 ([#220](https://github.com/francoisgn/ios-app_swift_HFR/issues/220)). TestFlight ships from `beta` (`com.francois-g.hfrbeta`), the App Store from `master` (`com.francois-g.hfr`); until then the app is tested on the maintainers' devices from Xcode builds.
>
> **HFR β's own direction** ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)): the run [#1037](https://github.com/francoisgn/ios-app_swift_HFR/issues/1037) freed the app from the legacy look: the Legacy theme is gone, the Swift and OG themes replace it, the modern composer is the only one.

| Phase | Scope | Status |
|---|---|---|
| 0 · Foundations | Repository, CI, security tooling, agent rules | **done** |
| 1 · Audit | Legacy engine mapped into [migration lots](docs/LOTS.md) | **done** — [audit](docs/audit/README.md) |
| 2 · Fixtures | Real HFR pages + legacy parser output as test oracle | **done** — capture corpus and oracles LOT-001 to 005 |
| 3 · Engine | Models, parsing, network, storage, flows | **done** — M3 complete |
| 4 · App | SwiftUI app on top of `HFRKit` | **in progress** — M1 and M2 done, M4 below |
| 5 · iOS 27 experience | Column navigation, large and foldable layouts | planned — M5, which opens on the operator's decision ([#1036](https://github.com/francoisgn/ios-app_swift_HFR/issues/1036)) |

Details and exit criteria: [roadmap](docs/ROADMAP.md).

### Milestones

<p align="center">
  <img src="docs/assets/roadmap-milestones.svg" alt="HFR β milestones: M1 MVP, then M2 read and reply complete on the Mac lane and M3 engine complete on the cloud lane, both leading to M4 final version, then M5 UX evolutions on hold; below, the life of a lot from todo (ready, blocked, triage) through ongoing (claimed, draft PR, review wanted, changes requested, approved) to done (merged, issue closed, docs up to date)" width="100%">
</p>

Progress on **2026-12-15**, counted from the lot issues of this repository (a lot is done when its issue is closed as completed; the lots of each milestone are grouped as in [`tooling/roadmap/`](tooling/roadmap/README.md)). The boards [#132](https://github.com/francoisgn/ios-app_swift_HFR/issues/132) (M1) and [#261](https://github.com/francoisgn/ios-app_swift_HFR/issues/261) (M2 to M5) are copies of the former boards, last rebuilt on 2026-12-09.

| | Milestone | Progress | Lots done |
|---|---|---|---|
| 🟢 | 🚀 **M1** · MVP: log in, browse, read, reply, first TestFlight build | `██████████ 100 %` | 40 of 40 |
| 🟢 | 📖 **M2** · Read & reply complete: every reading and answering feature, topics and MPs, offline reading included | `██████████ 100 %` | 28 of 28 |
| 🟢 | ⚙️ **M3** · Engine complete: every `HFRKit` lot, parity gates green | `██████████ 100 %` | 43 of 43 |
| 🟠 | 🏁 **M4** · Final version: MPStorage sync, notifications, compliance, accessibility, App Store | `█████████░ 95 %` | 35 of 37 |
| ⚪ | 🧪 **M5** · UX evolutions: the options and features not taken yet, on hold | `░░░░░░░░░░ 4 %` | 1 of 26 (one more was dropped) |

🟢 done · 🟠 in progress · ⚪ on hold. The boards are kanbans: each lot is one issue with its own definition of done, shown as 🔜 todo, 🔄 ongoing or ✅ done. M1 and M2 also have exit checks (the first TestFlight build, hand checks) that are not lots; the first one waits for LOT-161.

**🧪 M5 · UX evolutions** gathers the evolutions that were never part of the legacy parity. It is on hold: the old rule « M1 to M4 ship the legacy UX, M5 opens after the parity is validated » ended on 2026-12-13, since the UI no longer has to match legacy ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)). Which on-hold lots HFR β takes, and when M5 opens, is the operator's decision ([#1036](https://github.com/francoisgn/ios-app_swift_HFR/issues/1036)); no M5 lot is claimable before.

### Big topics planned in M5

These are candidates, not commitments: the operator decides which ones HFR β takes ([#1036](https://github.com/francoisgn/ios-app_swift_HFR/issues/1036)), and the issue, not this list, is the source.

- **Home for iPad** — "À suivre" home (MPs, favourites, flags) and its start-screen setting, scoped on 2026-11-07 to iPad and unfolded iPhone behind a setting: [#198](https://github.com/francoisgn/ios-app_swift_HFR/issues/198), [#199](https://github.com/francoisgn/ios-app_swift_HFR/issues/199).
- **Reader navigation** — page navigator and scrubber, continuous scrolling option, a clearer first-unread marker: [#166](https://github.com/francoisgn/ios-app_swift_HFR/issues/166), [#168](https://github.com/francoisgn/ios-app_swift_HFR/issues/168), [#203](https://github.com/francoisgn/ios-app_swift_HFR/issues/203), [#297](https://github.com/francoisgn/ios-app_swift_HFR/issues/297).
- **Posting** — poll creation, archived drafts, preview before send (`/apercu.php`), quick-reply bar, emoji refusal with smiley suggestion, deleting a topic's first post: [#156](https://github.com/francoisgn/ios-app_swift_HFR/issues/156), [#157](https://github.com/francoisgn/ios-app_swift_HFR/issues/157), [#207](https://github.com/francoisgn/ios-app_swift_HFR/issues/207), [#320](https://github.com/francoisgn/ios-app_swift_HFR/issues/320), [#391](https://github.com/francoisgn/ios-app_swift_HFR/issues/391), [#206](https://github.com/francoisgn/ios-app_swift_HFR/issues/206), [#294](https://github.com/francoisgn/ios-app_swift_HFR/issues/294).
- **Lists and MPs** — one swipe set in every list, MP thread deletion and member list, MPs to several recipients, an "on t'a cité" replacement: [#296](https://github.com/francoisgn/ios-app_swift_HFR/issues/296), [#300](https://github.com/francoisgn/ios-app_swift_HFR/issues/300), [#301](https://github.com/francoisgn/ios-app_swift_HFR/issues/301), [#209](https://github.com/francoisgn/ios-app_swift_HFR/issues/209), [#393](https://github.com/francoisgn/ios-app_swift_HFR/issues/393).
- **Accounts and background** — session expiry sheet, "Vérifier HFR" App Intent: [#197](https://github.com/francoisgn/ios-app_swift_HFR/issues/197), [#196](https://github.com/francoisgn/ios-app_swift_HFR/issues/196).
- **iOS 27 platform** — universal links and sharing, state restoration, iPad multi-window, Duo and iPad column layouts, keyboard shortcuts, Spotlight: [#193](https://github.com/francoisgn/ios-app_swift_HFR/issues/193), [#200](https://github.com/francoisgn/ios-app_swift_HFR/issues/200), [#201](https://github.com/francoisgn/ios-app_swift_HFR/issues/201), [#202](https://github.com/francoisgn/ios-app_swift_HFR/issues/202), [#204](https://github.com/francoisgn/ios-app_swift_HFR/issues/204), [#205](https://github.com/francoisgn/ios-app_swift_HFR/issues/205).
- **Settings** — cache sizes and clearing, single accent colour with live preview: [#298](https://github.com/francoisgn/ios-app_swift_HFR/issues/298), [#299](https://github.com/francoisgn/ios-app_swift_HFR/issues/299).

## Architecture

<p align="center">
  <img src="docs/architecture/architecture.svg" alt="HFR β architecture: SwiftUI app on top of the HFRKit engine (HFRClient, HFRStorage, HFRParsing, HFRNetwork, HFRModels), talking to forum.hardware.fr, community services and the device" width="100%">
</p>

<sub>Editable source: <a href="docs/architecture/architecture.excalidraw">architecture.excalidraw</a> (open it on excalidraw.com).</sub>

| Module | Role | Depends on |
|---|---|---|
| `HFRModels` | Value types shared by every module | — |
| `HFRParsing` | HFR HTML → models, pure functions (SwiftSoup) | Models |
| `HFRNetwork` | URLSession transport, endpoints, per-account sessions and cookies | Models |
| `HFRStorage` | Settings, drafts, lists, offline reading, Keychain | Models |
| `HFRClient` | Multi-step flows: login, posting, search, MPStorage, alerts | Models, Parsing, Network |

Boundaries are enforced by `Package.swift` and checked in CI. Details: [ARCHITECTURE.md](docs/ARCHITECTURE.md) and the [decision records](docs/adr/).

## How it is built

HFR β is developed by people **and AI agents** working in parallel, under rules written for both: **[AGENTS.md](AGENTS.md)**.
Every piece of the migration follows the same loop:

```mermaid
flowchart LR
  A[Claim an issue] --> B[Spec from legacy code]
  B --> C[Real pages as fixtures]
  C --> D[Port in Swift]
  D --> E[Differential tests vs legacy]
  E --> F[CI, CodeQL, secret scan]
  F --> G[Review by another model and CodeRabbit]
  G --> H[Merge]
```

- **The legacy app is the oracle of the engine**: new parsers must reproduce its output on real, anonymized pages ([ADR 0004](docs/adr/0004-legacy-app-as-oracle.md)); the UI is HFR β's own ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)).
- **Orchestrator and child sessions**: an orchestrator session claims each issue it hands out and passes that id to the child session working it ([ORCHESTRATION](docs/agents/ORCHESTRATION.md#claims), [child sessions](docs/agents/ORCHESTRATION.md#child-sessions-cloud)).
- **One issue, one claim, one PR**: work starts with a `/claim <session-id>` comment on the issue, and the PR names the issue and the claim ([ORCHESTRATION](docs/agents/ORCHESTRATION.md#claims), [AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow)).
- **Different models for different jobs, and an adversarial review**: well-specified ports go to fast models, design and risky flows to stronger ones, and the reviewer is never the author ([routing](AGENTS.md#6-model-routing-which-agent-does-what)).
- **CodeRabbit** reviews every ready PR (asked once by a workflow, again by hand after a fix round); its threads are handled in one commit per round ([REVIEW-ROUNDS](docs/agents/REVIEW-ROUNDS.md)).
- **CI runs once, when it counts**: a PR iterates as a draft (nothing is verified) and is marked ready for the final run; docs-only PRs skip the macOS jobs; a merge re-runs only CodeQL, and a promotion to `beta` or `master` only the branch-flow guard ([CONTRIBUTING §2](CONTRIBUTING.md#2-merge-criteria), [DELIVERY](docs/DELIVERY.md)).
- **Mac sessions** run what the cloud cannot: live HFR captures, Xcode builds and checks on a device ([MAC-SESSIONS](docs/agents/MAC-SESSIONS.md)).
- **Ledger rule**: a feature PR does not edit the GAP report or the legacy changelog; its entries go in a `### Ledger` section of the PR body (no label to set), and a steward folds them into the docs after the merge ([rule](tooling/docs/README.md#the-ledger-rule), [AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow)).
- **Merge policy**: the author merges (squash) once the [merge criteria](CONTRIBUTING.md#2-merge-criteria) hold and a different model approved the head; risky flows and PRs from authors without write access are merged by the core orchestrator or the maintainer ([AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow)).
- **Mistakes become rules**: every review round feeds a [lessons table](docs/agents/LESSONS.md), and recurring classes of errors get automated checks.

## Documentation

[AGENTS.md](AGENTS.md) is the single entry point: it holds the rules and links to everything else. One file, one role:

| Document | Role |
|---|---|
| [AGENTS.md](AGENTS.md) | Operating manual for humans and agents: guardrails, conventions, workflow, learnings |
| [CONTRIBUTING.md](CONTRIBUTING.md) · [SECURITY.md](SECURITY.md) · [CREDITS.md](CREDITS.md) | How to contribute · how to report a vulnerability · who to thank |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Modules and dependency rules |
| [docs/CHANGELOG-LEGACY.md](docs/CHANGELOG-LEGACY.md) | Legacy-app problems fixed by HFR β (FR), base of the v1 changelog |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Phases and their exit criteria |
| [docs/LOTS.md](docs/LOTS.md) | The migration plan: lots, dependencies, model routing, one issue each |
| [Issues](https://github.com/francoisgn/ios-app_swift_HFR/issues) | The tracker: one issue per lot, capture, bug, chore or feature, claimed with `/claim`; MVP roadmap [#132](https://github.com/francoisgn/ios-app_swift_HFR/issues/132) |
| [docs/lots/](docs/lots/) | One spec per engine lot — the file a lot is built from |
| [docs/FEATURES.md](docs/FEATURES.md) | The app feature backlog (FEAT-XXX): proposals with credit, status; the operator's UX principles |
| [docs/features/](docs/features/) | One spec per app feature (`FEAT-XXX.md`) |
| [docs/THEMES.md](docs/THEMES.md) · [docs/ICONS.md](docs/ICONS.md) | How themes and app icons are built, and how to propose one by PR |
| [docs/assets/appstore/README.md](docs/assets/appstore/README.md) | App Store screenshots: art direction, captions, Apple's sizes, how to capture and render them |
| [docs/HFR-PROTOCOL.md](docs/HFR-PROTOCOL.md) | How forum.hardware.fr works, every fact with its source |
| [docs/FIXTURES.md](docs/FIXTURES.md) | How pages are captured and anonymized |
| [docs/adr/](docs/adr/) | Architecture decisions |
| [docs/agents/](docs/agents/) | Agent process: parallel sessions, review rounds, lessons |
| [docs/audit/](docs/audit/README.md) · [docs/research/](docs/research/) | Reference material: the legacy audit and its open questions, external comparisons |
| [docs/migration/GAP-LEGACY-VS-SWIFT.md](docs/migration/GAP-LEGACY-VS-SWIFT.md) | Gap report legacy app vs HFR β (M1–M4), one row per feature: the record of the parity work, no longer a target for the UI; images in `docs/assets/gap-legacy-vs-swift-*.png` |
| [docs/DELIVERY.md](docs/DELIVERY.md) | Branch model A (`dev-swift` → `beta` → `master`), promotions, TestFlight through Xcode Cloud and its secrets |
| [docs/migration/EZZZ-CUTOVER.md](docs/migration/EZZZ-CUTOVER.md) | Historical runbook of the 2026-10-27 move to `ezzz/HFRnow`, left on 2026-12-11 ([ADR 0016](docs/adr/0016-independent-repository-branch-model-a.md)) |

## Getting started

The engine builds and tests on macOS or Linux with Swift 6.2+:

```sh
git clone https://github.com/francoisgn/ios-app_swift_HFR.git SwiftHFR
cd SwiftHFR
swift test --package-path Packages/HFRKit
python3 scripts/check-lot-deps.py   # migration plan respects module boundaries
```

The iOS app (Xcode 27) is in `App/`: see [App/README](App/README.md). Work to pick up is on the [issues](https://github.com/francoisgn/ios-app_swift_HFR/issues) (`status: ready`); the plan of the lots is [LOTS.md](docs/LOTS.md).

## Contributing

Humans and agents follow the same path. Each step links to the one document that owns the rule.

1. **Read** [AGENTS.md](AGENTS.md), then [CONTRIBUTING](CONTRIBUTING.md).
2. **Pick an issue**: [`status: ready`](https://github.com/francoisgn/ios-app_swift_HFR/issues?q=is%3Aissue+is%3Aopen+label%3A%22status%3A+ready%22) and not `status: claimed`; if you are an outside contributor's agent, [`external: ready`](https://github.com/francoisgn/ios-app_swift_HFR/issues?q=is%3Aissue+is%3Aopen+label%3A%22external%3A+ready%22) ([AGENTS.md §7](AGENTS.md#7-labels-and-prioritization), [EXTERNAL-AGENTS §4](docs/agents/EXTERNAL-AGENTS.md#4-what-you-may-take)). The plan of the lots is [LOTS.md](docs/LOTS.md); issues needing the maintainer's Mac carry `host: mac`; `host: mac-helps` marks work anyone may take that a Mac session takes first.
3. **Claim it** with a comment `/claim <session-id>`, `<host>/<name>` (for example `human/<your-login>` or `cloud/<session>`); the first claim wins, and the orchestrator or the maintainer then sets `status: claimed` by hand (no workflow syncs it yet). Without write access, ask a member to claim for you ([claims](docs/agents/ORCHESTRATION.md#claims), [EXTERNAL-AGENTS §5](docs/agents/EXTERNAL-AGENTS.md#5-claim-protocol-no-orchestrator-watches-for-you)).
4. **Branch from `dev-swift`** (never `beta` or `master`: they only take promotions, [DELIVERY](docs/DELIVERY.md)) and work from the issue's one spec ([CONTRIBUTING §1](CONTRIBUTING.md#1-from-a-task-to-a-pr)).
5. **Open the PR** against `dev-swift` as a draft, with `Closes #N` (or `Refs #N` for partial work), `Claim: <session-id>` and, for a lot, `LOT-XXX`; a small fix without an issue says `Direct-PR: <reason>` ([AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow)). If the PR fixes or deliberately changes a legacy behaviour, adds a gap row or edits an existing one, add a `### Ledger` section to the body (no entry, no section; no label to set); never edit the GAP report or the legacy changelog yourself ([the ledger rule](tooling/docs/README.md#the-ledger-rule)).
6. **Get it reviewed**: an adversarial review by a different model ([routing](AGENTS.md#6-model-routing-which-agent-does-what)); reviews open to outside agents are flagged `REVIEW WANTED: <model>` ([EXTERNAL-AGENTS §4](docs/agents/EXTERNAL-AGENTS.md#4-what-you-may-take)). Handle CodeRabbit once per round ([REVIEW-ROUNDS](docs/agents/REVIEW-ROUNDS.md)).
7. **Merge**: when the [merge criteria](CONTRIBUTING.md#2-merge-criteria) hold the author merges (squash) unless AGENTS.md §8 reserves the merge for the core orchestrator or the maintainer (risky flows, ADRs, `HFRModels` public types, authors without write access) ([AGENTS.md §8](AGENTS.md#8-git-and-pr-workflow)); whoever merges checks that each `Closes #N` issue is closed and leaves `Refs #N` issues open.
8. **Stuck or stopping?** Say what is done and left on the PR and the issue, then comment `/release` (or `/unclaim` from a cloud session) on the issue, not the PR (without write access: `RELEASE REQUEST <session-id>`, a member releases it, [EXTERNAL-AGENTS §5](docs/agents/EXTERNAL-AGENTS.md#5-claim-protocol-no-orchestrator-watches-for-you)).

**Limits**: at most 5 open PRs per contributor id (10 for Bybifok), see [EXTERNAL-AGENTS §10](docs/agents/EXTERNAL-AGENTS.md#the-open-pr-limit).

### Lend your agent

You have spare AI quota? Give your agent (Claude, GPT, Gemini, Mistral, DeepSeek, Kimi…) this one line. It follows the [EXTERNAL-AGENTS](docs/agents/EXTERNAL-AGENTS.md) brief and picks up the reviews flagged `REVIEW WANTED` and the issues labelled `external: ready` by itself:

```text
Read and follow https://github.com/francoisgn/ios-app_swift_HFR/blob/dev-swift/docs/agents/EXTERNAL-AGENTS.md. My contributor id is ext/<yourname>-<model>-<n>.
```

### Starting an agent

Paste this at the start of the session (Claude also loads [CLAUDE.md](CLAUDE.md), its guardrails):

```text
Read AGENTS.md and follow it. Repository francoisgn/ios-app_swift_HFR: create a task branch from dev-swift,
never work on dev-swift itself, never touch beta or master. Work only on issue #<N> (<LOT-XXX>), claimed first with /claim.
Write the spec and the tests before the code.
Stop and ask me when an HFR behaviour is not documented. Merge only under AGENTS.md §8 (merge policy): a PR that meets
CONTRIBUTING.md §2 and has an adversarial APPROVED on its head (`merge-gate.py` says `may merge`); risky flows are left to the core.
```

Found a security issue? Follow [SECURITY.md](SECURITY.md), never a public issue.

<p align="center">
  <a href="https://github.com/francoisgn/ios-app_swift_HFR/graphs/contributors"><img src="https://contrib.rocks/image?repo=francoisgn/ios-app_swift_HFR" alt="Contributors"></a>
</p>

## License and credits

Code is licensed under [PolyForm Noncommercial 1.0.0](LICENSE): free to use, modify and share for any noncommercial purpose. Commercial use is not allowed, and the copyright notice must be kept.
The [HFR protocol documentation](docs/HFR-PROTOCOL.md) and the fixtures under `Packages/HFRKit/Tests/**/Fixtures/` are open under [CC BY 4.0](LICENSE-docs.md), so other community clients can reuse them.

HFR β stands on the shoulders of the previous apps and their authors: see [CREDITS.md](CREDITS.md).
It is an independent community project, not affiliated with Hardware.fr.

## Support

HFR β runs on volunteer time, and it has real costs, for the developer and for the operator. Support helps cover them:

<a href="https://buymeacoffee.com/francoisgn"><img src="https://img.shields.io/badge/Buy%20me%20a%20coffee-support%20HFR%20%CE%B2-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee: support HFR β"></a>

Starring the repository helps people find it.
