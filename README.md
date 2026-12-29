<p align="center">
  <img src="docs/assets/banner.jpg" alt="HFR β: on the forum's orange, the app's H icon next to « HFR β » and the caption « Un forum de 1997. Une app prête pour 2027. », with the forum's redface smiley on the left and a tilted printed page of the forum's categories on the right." width="100%">
</p>

<h1 align="center">HFR β</h1>

<p align="center">
  <strong>The <a href="https://forum.hardware.fr">forum.hardware.fr</a> community, as its own modern native iOS app in Swift &amp; SwiftUI.</strong><br>
  <sub>native SwiftUI · modular tested engine · its own themes and navigation · secure by default</sub><br>
  <sub>HFR β is the app; <code>SwiftHFR</code> is the name of this repository and of its code.</sub>
</p>

<p align="center">
  <a href="https://buymeacoffee.com/francoisgn"><img alt="Buy me a coffee" src="https://img.shields.io/badge/Buy%20me%20a%20coffee-%E2%98%95-FFDD00?logo=buymeacoffee&amp;logoColor=black"></a>
</p>

<p align="center"><sub>English &nbsp;|&nbsp; license <a href="LICENSE">PolyForm Noncommercial 1.0.0</a></sub></p>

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

> [!WARNING]
> **HFR β is a beta app**, made to try different UI and UX directions on the forum. It can be unstable: expect rough edges and changes between builds.
>
> 📲 App Store: *link coming* · 🧪 TestFlight: *link coming*

> [!NOTE]
> **HFR β is free, noncommercial and built by volunteers. It has real costs, for the developer and for the operator, and your support helps cover them** (see [Support](#support)).
>
> Code, reviews and captures are just as welcome: see [Contributing](#contributing).

**TL;DR**

- 🟢 A native iOS app for the [forum.hardware.fr](https://forum.hardware.fr) community, in Swift 6.2 and SwiftUI (iOS 26+), with its own themes and column-based navigation.
- 🟢 A UI-free engine, `HFRKit`, split into five modules with enforced boundaries and checked against the legacy app by differential tests.
- 🟢 Secure by default: SAST, SCA, secret scanning and AI code review on every change.
- 🟠 A beta: expect rough edges; no App Store or TestFlight link yet.
- 🔴 Not affiliated with Hardware.fr; the code is noncommercial (PolyForm Noncommercial 1.0.0), no commercial use.

<p align="center">
  <a href="#why">Why</a> ·
  <a href="#where-we-are">Where we are</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#how-it-is-built">How it is built</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#source-map">Source map</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="#license">License</a> ·
  <a href="#support">Support</a>
</p>

---

## Why

HFR has had a community iOS app for more than a decade: **HFR+ → SuperHFR+ → HFRnow** (HFRnow is published on the App Store as Super HFR+). Each time maintainers moved on, someone forked it and carried on.
The result works, but it mixes Objective-C, abandoned vendor libraries and newer SwiftUI screens.

**HFR β does not compete with Super HFR+.** The maintainer of this repository writes the native Swift engine, `HFRKit`, and the native SwiftUI interface, and offers them to Super HFR+ ([App Store](https://apps.apple.com/fr/app/super-hfr/id1303081080) · [code](https://github.com/ezzz/HFRnow) · [topic on HFR](https://forum.hardware.fr/forum2.php?config=hfr.inc&cat=25&post=1711&page=1)): its next, native Swift version builds on them. HFR β is where the maintainer then carries on, trying new UI and UX directions. The Super HFR+ build on the App Store today is still the legacy app, the reference `HFRKit` is tested against.

HFR β keeps the spirit and restarts on a clean foundation: **100 % Swift, modular, tested, secure by default**, ready for the next generation of iPhones. It is its own app, not a 1:1 port: the legacy app stays the functional oracle of the engine (parsing, protocol, flows), but the interface no longer has to look like it ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)).

| Principle | In practice |
|---|---|
| **Native** | Swift 6.2 and SwiftUI, iOS 26+ (built with the iOS 27 SDK), strict concurrency. No Objective-C, no legacy vendor libraries. |
| **Modular** | A UI-free engine, `HFRKit`, split into five modules with enforced boundaries. |
| **Reliable engine** | Parsing and protocol behaviour checked against the legacy app, proven by differential tests against its parsers. |
| **Its own modern UI** | Built for today's devices, including column-based navigation (forums → topics → messages), its own themes (Swift in four tints, OG light and grey) and the modern composer. Free of the legacy look: the Legacy theme was removed on 2026-12-14 ([#1026](https://github.com/francoisgn/ios-app_swift_HFR/issues/1026)). |
| **Secure** | SAST, SCA, secret scanning and AI code review on every change. |

## Where we are

Progress on **2026-12-15**. Phases 0 to 2 prepared the port; the milestones M1 to M5 carry the engine (M3) and the app (M1, M2, M4) and what comes next (M5). A milestone's progress counts its lot issues: a lot is done when its issue is closed as completed, grouped as in [`tooling/roadmap/`](tooling/roadmap/README.md). Details and exit criteria: [roadmap](docs/ROADMAP.md).

| | Step | Scope | Progress | Lots done |
|---|---|---|---|---|
| 🟢 | 🧱 **0** · Foundations | Repository, CI, security tooling, agent rules | `██████████ done` | — |
| 🟢 | 🔍 **1** · Audit | Legacy engine mapped into [migration lots](docs/LOTS.md) ([audit](docs/audit/README.md)) | `██████████ done` | — |
| 🟢 | 📸 **2** · Fixtures | Real HFR pages + legacy parser output as test oracle | `██████████ done` | LOT-001 to 005 |
| 🟢 | 🚀 **M1** · MVP | Log in, browse, read, reply, first TestFlight build | `██████████ 100 %` | 40 of 40 |
| 🟢 | 📖 **M2** · Read & reply | Every reading and answering feature, topics and MPs, offline reading included | `██████████ 100 %` | 28 of 28 |
| 🟢 | ⚙️ **M3** · Engine | Every `HFRKit` lot: models, parsing, network, storage, flows; parity gates green | `██████████ 100 %` | 43 of 43 |
| 🟠 | 🏁 **M4** · Final version | MPStorage sync, notifications, compliance, accessibility, App Store | `█████████░ 95 %` | 35 of 37 |
| 🟠 | 🧪 **M5** · UX evolutions | The options and features not taken yet | `░░░░░░░░░░ 4 %` | 1 of 26 (LOT-176 dropped) |

🟢 done · 🟠 in progress (M5 is open since 2026-12-29). What is left of M4: closing the release pipeline, LOT-161 ([#216](https://github.com/francoisgn/ios-app_swift_HFR/issues/216)), and the App Store release, LOT-165 ([#220](https://github.com/francoisgn/ios-app_swift_HFR/issues/220)): 1.0.0 was submitted to App Review on 2026-12-24. M1 and M2 also have exit checks (the first TestFlight build, out since 2026-12-23, and hand checks) that are not lots. The former boards [#132](https://github.com/francoisgn/ios-app_swift_HFR/issues/132) (M1) and [#261](https://github.com/francoisgn/ios-app_swift_HFR/issues/261) (M2 to M5) are snapshots (#132 on 2026-12-01, #261 on 2026-12-09), not rebuilt since.

<p align="center">
  <img src="docs/assets/roadmap-milestones.svg" alt="HFR β milestones: M1 MVP, then M2 read and reply complete on the Mac lane and M3 engine complete on the cloud lane, both leading to M4 final version, then M5 UX evolutions, open since 2026-12-29; below, the life of a lot from todo (ready, blocked, triage) through ongoing (claimed, draft PR, review wanted, changes requested, approved) to done (merged, issue closed, docs up to date)" width="100%">
</p>

The boards are kanbans: each lot is one issue with its own definition of done, shown as 🔜 todo, 🔄 ongoing or ✅ done.

**🧪 M5 · UX evolutions** gathers the evolutions that were never part of the legacy parity. M5 is open since 2026-12-29 (operator, [#1036](https://github.com/francoisgn/ios-app_swift_HFR/issues/1036)): its lots are claimed like any other, except those whose issue is `status: on-hold`, which the operator still keeps back. The old rule « M1 to M4 ship the legacy UX, M5 opens after the parity is validated » ended on 2026-12-13, since the UI no longer has to match legacy ([ADR 0017](docs/adr/0017-app-identity-and-direction.md)).

## How it works

### From the forum to the reader, and back

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/diagrams/functional-dark.svg">
    <img src="docs/diagrams/functional.svg" alt="How the forum reaches a member's iPhone: sign in, browse, a check against the member's lists, then the reader, whose images load without the forum cookies; a reply is written in the composer, checked and sent once to forum.hardware.fr, and ends confirmed, or refused or not confirmed with the text kept; a background check notifies of new private messages" width="100%">
  </picture>
</p>

1. **Sign in**, or read without an account. A login is tried in a separate session and kept only once the forum has accepted it; the password is never stored.
2. **Browse** the categories, favourites and private messages: the engine reads the forum's HTML pages and turns them into native lists.
3. **Open a topic**: the member's lists are applied first, so the posts of blocked members are folded.
4. **Read** in the reader, where no script of the page runs. Its images are loaded apart, without the account's forum cookies.
5. **Reply** in the composer, which keeps the text as a draft. The app checks that the same account is still signed in, then sends once and never sends again by itself.
6. **The forum's answer decides**: confirmed, the draft is removed; refused or not confirmed, the app says so and keeps the text.

In the background, the app also reads the unread count and notifies of new private messages, if notifications are allowed.

### What it is made of

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/diagrams/architecture-dark.svg">
    <img src="docs/diagrams/architecture.svg" alt="What HFR β is made of: the SwiftUI app in App/ on top of the HFRKit engine (HFRClient over HFRParsing and HFRNetwork, HFRStorage beside them, all on HFRModels), checked by tests and tooling that the GitHub workflows run; outside the repository, forum.hardware.fr, community and media services, Xcode Cloud and the legacy app Super HFR+" width="100%">
  </picture>
</p>

<sub>Sources of both diagrams: <a href="docs/diagrams/README.md">docs/diagrams</a>.</sub>

- **`App/`**, the SwiftUI app (screens, reader, composer, themes), uses **`Packages/HFRKit`**, the engine, which holds no interface code. Its modules:

| Module | Role | Depends on |
|---|---|---|
| `HFRModels` | Value types shared by every module | — |
| `HFRParsing` | HFR HTML → models, pure functions (SwiftSoup) | Models |
| `HFRNetwork` | URLSession transport, endpoints, per-account sessions and cookies | Models |
| `HFRStorage` | Settings, drafts, lists, reading positions, Keychain | Models |
| `HFRClient` | Multi-step flows: login, posting, search, MPStorage, alerts | Models, Parsing, Network |

- **Tests, `tooling/` and `scripts/`** check the engine: the parsers run on real, anonymized forum pages and are compared with the reference results of the legacy app, Super HFR+, which lives in another repository.
- **`.github/workflows/`** runs lint, tests and security scans once a pull request is ready.
- **Outside the repository**: `HFRNetwork` talks over HTTPS to forum.hardware.fr and to community and media services (quality alerts, image hosting, GIF search); Xcode Cloud builds the `beta` branch for TestFlight and `master` for the App Store ([DELIVERY](docs/DELIVERY.md)).

Boundaries are enforced by `Package.swift` and checked in CI. Details: [ARCHITECTURE.md](docs/ARCHITECTURE.md) and the [decision records](docs/adr/).

## How it is built

HFR β is developed by people **and AI agents** working in parallel, under rules written for both: **[AGENTS.md](AGENTS.md)**.
Every piece of the migration follows the same loop:

<p align="center">
  <a href="docs/assets/build-loop.svg"><img src="docs/assets/build-loop.svg" alt="How each piece of HFR β is built: 1 claim an issue, 2 spec from legacy code, 3 real pages as fixtures, 4 port in Swift, 5 differential tests against the legacy oracle, 6 CI, CodeQL and secret scan, 7 review by another model and CodeRabbit, 8 merge through the merge gate; every lesson becomes a rule" width="100%"></a>
</p>

<sub>Full size: <a href="docs/assets/build-loop.svg">build-loop.svg</a>. Source: <a href="docs/assets/source/build-loop/">elements.json</a>, from which <a href="docs/assets/build-loop.excalidraw">build-loop.excalidraw</a> is regenerated (edit the source, not the export).</sub>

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
| [Packages/HFRKit/ENGINE.md](Packages/HFRKit/ENGINE.md) · [CHANGELOG](Packages/HFRKit/CHANGELOG.md) | The engine's version, its versioned core, and the drift and backports with Super HFR+ |
| [docs/CHANGELOG-LEGACY.md](docs/CHANGELOG-LEGACY.md) | Legacy-app problems fixed by HFR β (FR), base of the v1 changelog |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Phases and their exit criteria |
| [docs/LOTS.md](docs/LOTS.md) | The migration plan: lots, dependencies, model routing, one issue each |
| [Issues](https://github.com/francoisgn/ios-app_swift_HFR/issues) | The tracker: one issue per lot, capture, bug, chore or feature, claimed with `/claim`; MVP roadmap [#132](https://github.com/francoisgn/ios-app_swift_HFR/issues/132) |
| [docs/lots/](docs/lots/) | One spec per engine lot — the file a lot is built from |
| [docs/FEATURES.md](docs/FEATURES.md) | The app feature backlog (FEAT-XXX): proposals with credit, status; the operator's UX principles |
| [docs/features/](docs/features/) | One spec per app feature (`FEAT-XXX.md`) |
| [docs/THEMES.md](docs/THEMES.md) · [docs/ICONS.md](docs/ICONS.md) | How themes and app icons are built, and how to propose one by PR |
| [docs/assets/appstore/README.md](docs/assets/appstore/README.md) | App Store screenshots: art direction, captions, Apple's sizes, how to capture and render them |
| [docs/app-store/README.md](docs/app-store/README.md) | App Store listing texts (`fiche.json`), App Review notes, App Privacy and age rating answers, TestFlight notes |
| [docs/HFR-PROTOCOL.md](docs/HFR-PROTOCOL.md) | How forum.hardware.fr works, every fact with its source |
| [docs/FIXTURES.md](docs/FIXTURES.md) | How pages are captured and anonymized |
| [docs/adr/](docs/adr/) | Architecture decisions |
| [docs/agents/](docs/agents/) | Agent process: parallel sessions, review rounds, lessons |
| [docs/audit/](docs/audit/README.md) · [docs/research/](docs/research/) | Reference material: the legacy audit and its open questions, external comparisons |
| [docs/migration/GAP-LEGACY-VS-SWIFT.md](docs/migration/GAP-LEGACY-VS-SWIFT.md) | Gap report legacy app vs HFR β (M1–M4), one row per feature: the record of the parity work, no longer a target for the UI; images in `docs/assets/gap-legacy-vs-swift-*.png` |
| [docs/DELIVERY.md](docs/DELIVERY.md) | Branch model A (`dev-swift` → `beta` → `master`), promotions, TestFlight and App Store builds through Xcode Cloud, secrets, the `app-publish` skill of each step |
| [docs/migration/EZZZ-CUTOVER.md](docs/migration/EZZZ-CUTOVER.md) | Historical runbook of the 2026-10-27 move to `ezzz/HFRnow`, left on 2026-12-11 ([ADR 0016](docs/adr/0016-independent-repository-branch-model-a.md)) |

## Quick start

The engine builds and tests on macOS or Linux with Swift 6.2+:

```sh
git clone https://github.com/francoisgn/ios-app_swift_HFR.git SwiftHFR
cd SwiftHFR
swift test --package-path Packages/HFRKit
python3 scripts/check-lot-deps.py   # migration plan respects module boundaries
```

The iOS app (Xcode 27) is in `App/`: see [App/README](App/README.md). Work to pick up is on the [issues](https://github.com/francoisgn/ios-app_swift_HFR/issues) (`status: ready`); the plan of the lots is [LOTS.md](docs/LOTS.md).

## Source map

<!-- readme:begin sitemap -->
```text
README.md        — this page
AGENTS.md        — rules for humans and AI agents; start here before changing anything
CLAUDE.md        — the guardrails a Claude session must never break (imports AGENTS.md)
CONTRIBUTING.md  — from a task to a merged PR, merge criteria
SECURITY.md      — how to report a vulnerability
CREDITS.md       — the previous apps and their authors
LICENSE          — PolyForm Noncommercial 1.0.0 (code)
LICENSE-docs.md  — CC BY 4.0 (protocol documentation and fixtures)
Packages/        — HFRKit, the UI-free Swift engine (Models, Parsing, Network, Storage, Client) and its tests
App/             — the iOS app (Xcode project, SwiftUI sources, tests); see App/README.md
docs/            — architecture, roadmap, lots, ADRs, HFR protocol, agent process, assets and diagrams
scripts/         — CI, release and repository scripts; run by CI and by hand
tooling/         — fixture capture and anonymizing, legacy oracle, roadmap board, icons, art
```
<!-- readme:end sitemap -->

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

## License

Code is licensed under [PolyForm Noncommercial 1.0.0](LICENSE): free to use, modify and share for any noncommercial purpose. Commercial use is not allowed, and the copyright notice must be kept.
The [HFR protocol documentation](docs/HFR-PROTOCOL.md) and the fixtures under `Packages/HFRKit/Tests/**/Fixtures/` are open under [CC BY 4.0](LICENSE-docs.md), so other community clients can reuse them.

HFR β stands on the shoulders of the previous apps and their authors: see [CREDITS.md](CREDITS.md).
It is an independent community project, not affiliated with Hardware.fr.

## Support

HFR β runs on volunteer time, and it has real costs, for the developer and for the operator. Support helps cover them:

<p align="center">
  <a href="https://buymeacoffee.com/francoisgn"><img alt="Buy me a coffee" src="https://img.shields.io/badge/Buy%20me%20a%20coffee-%E2%98%95-FFDD00?logo=buymeacoffee&amp;logoColor=black"></a>
</p>

Starring the repository helps people find it.
