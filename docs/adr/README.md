# Architecture Decision Records

One file per decision: `NNNN-short-title.md`. Status: Proposed · Accepted · Superseded by NNNN.
Format: Context → Decision → Consequences. Never rewrite an accepted ADR; supersede it.

| ADR | Title | Status |
|---|---|---|
| [0001](0001-modular-swift-packages.md) | Modular engine as local Swift packages | Accepted |
| [0002](0002-swiftsoup-html-parser.md) | SwiftSoup as the HTML parser | Accepted |
| [0003](0003-polyform-noncommercial-license.md) | PolyForm Noncommercial license | Accepted |
| [0004](0004-legacy-app-as-oracle.md) | Legacy app as oracle, differential testing | Accepted |
| [0005](0005-ci-and-supply-chain-security.md) | CI and supply-chain security baseline | Accepted |
| [0006](0006-content-normalization-in-parsing.md) | Message content normalization lives in HFRParsing, display-independent | Accepted |
| [0007](0007-third-party-api-keys.md) | Third-party API keys are injected, never committed | Accepted |
| [0008](0008-hfrclient-orchestration-module.md) | HFRClient: a module for multi-step forum flows | Accepted |
| [0009](0009-open-protocol-docs-license.md) | Protocol documentation and fixtures under CC BY 4.0 | Accepted |
| [0010](0010-hosting-on-ezzz-hfrnow-dev-swift.md) | Hosting on ezzz/HFRnow, branch `dev-swift` | Superseded by 0016 |
| [0011](0011-contribution-model-and-feature-intake.md) | Contribution model, feature intake and legacy archive | Proposed; superseded in part by 0017 and 0018 |
| [0012](0012-app-project-file-strategy.md) | App project file: plain Xcode project with folder-synchronized groups | Accepted; superseded in part by 0017, then 0018 (signing identity) |
| [0013](0013-storage-tiers.md) | Where persisted data lives: MPStorage, iCloud key-value store, or the device (with the matrix of persisted items) | Accepted; superseded in part by 0017 and 0018 |
| [0014](0014-bbcode-preview-renderer.md) | BBCode preview renderer: HFR's own rendering model in `HFRParsing`, output through the LOT-034 normalizer; O-1 = (b): plus an on-demand `/apercu.php` preview (LOT-184) | Accepted |
| [0015](0015-third-party-source-as-protocol-source.md) | Third-party open-source code as a protocol source: a secondary source, facts only, captures stay the oracle | Accepted |
| [0016](0016-independent-repository-branch-model-a.md) | Independent repository `francoisgn/ios-app_swift_HFR`, branch model A (`dev-swift` → `beta` → `master`) | Accepted; superseded in part by 0019 (engine exchange) |
| [0017](0017-app-identity-and-direction.md) | App identity (two records), fork base and product direction of the fork | Accepted; superseded in part by 0018 (identity) and 0019 (engine exchange) |
| [0018](0018-one-app-identity.md) | One app identity: « HFR β », `com.francois-g.hfrbeta`, team `6CG7VUW5Q9`, for TestFlight and the App Store | Accepted |
| [0019](0019-engine-exchange-with-super-hfr.md) | Engine exchange with Super HFR+: backports and forward-ports of the `HFRKit` core, no automatic sync | Accepted; licence check open |
