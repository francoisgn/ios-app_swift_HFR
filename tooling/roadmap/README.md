# Roadmap tooling (boards #132 and #261, weekly visual)

Imported as-is from the steward session `ext/opus-helper1` (handover of 2026-11-01), so that any session can re-render
the milestone boards without an LLM re-deriving them ([ezzz/HFRnow#368](https://github.com/ezzz/HFRnow/issues/368), D.7).

| File | Role |
|---|---|
| `issue_refs.py`, `issue_map.json` | The one reader of issue references in a description (#1155): a description copied from ezzz/HFRnow (`> Copied from ezzz/HFRnow issue`) has its `#N` translated; `issue_map.json` is a verbatim copy of `issue-map.json` on the frozen `tracker-archive` branch. A number it lacks is reported and never counts as closed |
| `lots_from_md.py` | Derives `lots.json` from [LOTS.md](../../docs/LOTS.md) (the plan): `python3 tooling/roadmap/lots_from_md.py` |
| `lots.json` | Generated: the lots as data (scope, module, deps, routing, issue). Never edited by hand |
| `lot_issues.py`, `lot_issues.json` | Guard (#1155): every lot row links this repository's issue of that lot. `lot_issues.json` records the check against the issue titles (`type: lot`, `LOT-XXX: …`); `scripts/tests` compares LOTS.md with it in CI. After adding a lot row: `python3 tooling/roadmap/lot_issues.py --fetch` |
| `sync_state.py` | Builds `state.json` from the tracker (`--fetch` uses `gh api`, or give it the saved JSON of `list_issues` and `list_pull_requests`) |
| `state.json` | Generated: closed, ready, claimed, external, on-hold and needs-decision issues, open and merged lot PRs, capture blockers |
| `generate.py` | Milestone membership (M1–M4) and the state of each lot; writes `milestones.json` |
| `render.py` | Renders the board comments for #132 and #261 |
| `unblocked.py` | After a merge: the lots whose dependencies are now all done (a `status: on-hold` lot is skipped, as is every M5 lot should M5 be closed again) |
| `hygiene.py` | Tracker sweep, dry-run by default (`--apply` does the routine part): unblocks (an issue whose single status is `status: blocked` and whose every `### Blocked by` line holds only `#n` (separators and a short id note such as `(LOT-057)` allowed), all closed; a line with other text keeps it blocked; never `status: on-hold`; never a description copied from ezzz/HFRnow, whose translated blockers are reported for a hand decision, nor a `type: lot` issue absent from `lots.json`), `status: claimed` (and the other `status:` labels dropped) on an open issue an open PR closes (`Closes`), or names with `Refs` while the issue holds an active `/claim` (ezzz/HFRnow#826, ezzz/HFRnow#757: a `Refs` alone is no claim; `type: roadmap` trackers, held M5 lots and `status: on-hold`/`needs-decision` issues excepted: reported only), missing "Done in" closures, `status:*` labels left on closed issues (removed, counted), reports (claims with no open PR and no comment for 72 h are listed, never released; including the blocked lots gated only by an open capture, every lot dependency done; the `status: blocked` issues without a `### Blocked by` section; the M5 lots to relabel `status: on-hold`) |
| `classify_blocked.py` | Dry run of ezzz/HFRnow#835 part 3: one outcome per open `status: blocked` issue (`on-hold`, `blocked` with its `### Blocked by` lines, `ready`, `needs-decision`), as a Markdown table and a JSON plan; an issue also labelled `status: on-hold` or `needs-decision` gets none; keeps a `### Blocked by` line that says more than its refs in the `blocked` lines, or quotes it in the question when every issue named is closed, issues read by hand included (not with `on-hold`, nor in the question about a blocker closed without being done); unless the line holds a URL or an unmapped `ezzz/HFRnow#N`, these do not count as saying more: refs and `LOT-N`, separators and `and`/`et`, every word of a parenthesised note that names a `#N` or `LOT-N`, a one-word note with no `/` or `:`, a `dependencies not done:` prefix, the whole of a line that starts with `none`; writes `francoisgn/ios-app_swift_HFR#N`; reads the tracker, writes nothing to it |
| `../docs/fold.py` | Folds the fragments of `docs/changelog-legacy.d/` and `docs/migration/gap.d/` into `docs/CHANGELOG-LEGACY.md` and the GAP report, regenerates the H.1 lists and the Counts table (`--check` is the Docs consistency step, `--dry-run` writes nothing). Tests: `scripts/tests/test_docs_fold.py` ([ezzz/HFRnow#612](https://github.com/ezzz/HFRnow/issues/612)) |
| `weekly/build.py`, `weekly/progress.py`, `weekly/counts.py`, `weekly/shot.js` | The 10-slide report deck (French, ezzz/HFRnow#892), below: `build.py OUTDIR` fetches the tracker and writes HTML, `shot.js OUTDIR` renders 2880×1620 JPEGs with Playwright and checks them. Delivered to the maintainer, never posted |

Tests: `scripts/tests/test_roadmap.py` (run by CI with the other `scripts/tests`).

Issue numbers in `LOTS.md` and these tools are this repository's; a dated citation of the old tracker is written `ezzz/HFRnow#N` (AGENTS.md §8).

## Where to run, what it reads

All paths resolve from the script's own directory, so any working directory works; the commands below are written from the repository root.
Inputs: `docs/LOTS.md` (plan), the tracker through `gh` with `GH_TOKEN` (or the saved JSON of `list_issues` and
`list_pull_requests`), and for the deck the full git history (`git fetch --unshallow` in a shallow clone). Python 3 standard library only;
`weekly/shot.js` needs Playwright (pre-installed in cloud sessions). `render.py` takes the snapshot date from `state.json`.

## Routine

```bash
python3 tooling/roadmap/lots_from_md.py        # only when LOTS.md changed
python3 tooling/roadmap/lot_issues.py --fetch  # only when LOTS.md gained a lot row
python3 tooling/roadmap/sync_state.py --fetch  # refresh state.json from the tracker
python3 tooling/roadmap/generate.py && python3 tooling/roadmap/render.py 261 OUTDIR   # boards for #132 and #261 (OUTDIR defaults to tooling/roadmap/out, git-ignored)
python3 tooling/roadmap/hygiene.py             # daily sweep (add --apply for the routine part)
python3 tooling/docs/fold.py                   # daily: fold the GAP and changelog fragments, then open one docs-only PR (merged on green CI, no adversarial review; hygiene.py reports and, with --apply, runs it)
```

M1/M2 membership is hand-kept in `generate.py`, and the whole lots moved to M5 in `m5.py`; the (b) halves of the splits are the lots of the `## M5 · UX evolutions` section of `docs/LOTS.md`. M3 is Phase 3 minus M1, M4 the rest (M4 = validated legacy parity, M5 = evolutions, operator 2026-11-02). M5 is open since 2026-12-29 (`m5.M5_OPEN`, operator, #1036): M5 lots follow the ordinary rules, and one the operator keeps `status: on-hold` is moved by no tool; the sweep lists those still on hold. (While it was closed, the sweep never unblocked an M5 lot and reported one that was not `status: on-hold`, ezzz/HFRnow#835.)

Owner: `cloud/docs-steward` (who does what: the open `[SwiftHFR] Sessions sync` issue).

## Weekly deck

```bash
python3 tooling/roadmap/weekly/build.py OUTDIR --since <date 7 days ago>   # fetches the tracker (gh), writes OUTDIR/slides/*.html
node tooling/roadmap/weekly/shot.js OUTDIR                                  # OUTDIR/swifthfr-semaine-NN.jpg; exits 1 on a failed check
```

`build.py` fetches the issues and PRs first and writes the state to `OUTDIR/state.json` (`generate.py` reads it through
`ROADMAP_STATE`): the committed `state.json` is a stale snapshot and is never used nor rewritten by the deck. `--state FILE`
reuses a saved state, refused when its `generated_at` is older than 6 h. Never commit a regenerated `state.json` or
`milestones.json` from a deck run.

The routine runs it on Monday and Thursday at 05:30 Europe/Paris (ezzz/HFRnow#892). Slides, in order:

1. **Où en est SwiftHFR**: KPI strip (lots planned and done, merged PRs, commits, tests, issues), commits per day, three cards
   (feedback de test, fixing de l'app courante, backport dans Swift: open and closed, and a completion ring of the closed share,
   closed / (open + closed), coloured from the printed percentage: done ≥ 90 %, amber ≥ 50 %, blocked below; a dash when empty), the gap count and the changelog entries.
2. **Indicateurs**: version, days since 2026-10-24, merged PRs over 7 days and 24 h, CI runs over 7 days with failures and
   cancellations; cumulative commits, merged PRs per day by step, one donut per step.
3. **Aujourd'hui**: difference with the `--since` date; the M1 to M5 bars against it, plus a **Hors jalon** bar (SwiftHFR
   issues outside every milestone: done / total and the issues done since); the organisation of the work (`ORCH`).
4. **M1 · M2 · M3**: one pile of tiles per milestone, a head tile (done / total, closing date) and one tile per main
   feature (`FEATURES`) with its lot count computed from its lots. The title says « terminés » only when all three are.
5. **M4 en détail**: the M4 lots (done, in progress, to do) and the M4 issues outside lots; the M4 lots closed since the
   `--since` date; the test feedback (every `beta-test finding` issue, as on slide 1) by status (`counts.issue_status`: ouvert, réclamé, fait,
   écarté) and the ones added since; a radar of where it concentrates (all and open); bottom right, one tile per end-of-M4
   review (`REVIEWS`: #471, #472, #502, #262, #519) with its goal and the issues labelled with its `m4-review:` label.
6. **M5 en détail**: the M5 lots and issues as tiles by category (the radar axes; past six categories the smallest share
   the last tile, none is dropped; a `FEAT-0xx` intake issue is left out, its lot stands for it), a category radar, and a bottom band
   listing the open SwiftHFR issues outside every milestone, by kind, hidden when there is none.

7. **Écarts app courante / Swift**: the orientation in words (`docs/THEMES.md` §3: one stylesheet per theme, every theme
   free, no Legacy theme since #1026), the gap register by class (`counts.gap_classes`, the `## Counts` table) with the
   changelog count, and the live status (issue and newest PR) of `PARITY_ISSUES` (#976, #979, #980, #982, #983, #985–#988).
8. **Feedback de test**: `beta-test finding` issues only, open / done / set aside (closed `not_planned` only; a `duplicate` is left out of every count of the slide) now and at the `--since`
   date; a table of the set-aside ones with a short French reason read from the closing comments (`counts.closing_reason`: remplacé
   par #N, pas une régression, non reproduit, limite du système, fallback « décision de l'opérateur »), and the open ones.

9. **Fonctionnalités expérimentales**: one card per option of `ExperimentalFeature.swift` (`build.EXPERIMENTAL`, a test compares it with
   the enum; issue numbers are read from the enum), one French line each, and a capture from the Mac capture mode (ezzz/HFRnow#1826) read from
   `tooling/roadmap/weekly/assets/<option key>.png|jpg` (e.g. `searchTab.png`; anonymized fixtures only;
   a crop zoomed on the feature is fine, drawn whole and unframed). While a capture is missing the card draws a labelled screen plan (« plan d'écran · capture à venir »), so the routine never breaks.
10. **Nouvelles icônes et nouveaux thèmes**: App Store card look (ezzz/HFRnow#1381: paper, ink, orange, mono kicker; original art): every icon of
   the app's picker, no phone frame, one grid per pack titled with the app's pack name, packs and icons in the picker's order, read by
   `build.icon_catalogue()` from `App/SwiftHFR/Settings/AppIconOption.swift` (a new icon appears by itself; a test compares the deck's list
   with the catalogue) with the app's own renders `App/SwiftHFR/Assets.xcassets/IconPreviews/IconPreview-<name>.imageset/default.png`; and one mini phone per theme drawn from its `*.theme.json`
   tokens (`THEME_SHOW`), the Swift theme in both its light and dark variants (`THEME_BOTH`).

Tiles are solid blue → violet gradients stacked like mah-jong tiles (`.tile`, `.pile`): a visible edge drawn by offset
shadows, a slight overlap; the layout takes its feel from a keynote overview grid (large rounded tiles, one idea each, a
bold title), with no third-party artwork, icon or trademark. `shot.js` fails a tile whose text lies under another tile.

Milestone of an issue (`counts.issue_milestone`, first rule that applies): a lot issue takes its lot's milestone, a
follow-up of `m5.FOLLOWUPS` its own, an end-of-M4 review tracker (`counts.REVIEW_ISSUES`) M4, a `FEAT-0xx` intake issue M5
(FEAT-016 M4, as `docs/ROADMAP.md` says), then a tag in the title (`M4: …`, `(M4)`, `(UXD-03, M2)`), then a lot named in the
title (`LOT-097 renderer: …`), then the labels (`beta-test finding` and `m4-review: …` are M4, `experimental` is M5).
« SwiftHFR issues » (`counts.is_swift_issue`) leave out `[Legacy …]` titles without SwiftHFR, `type: roadmap` trackers and
issues closed as not planned or duplicate. Radar axes (`counts.AXES`, `counts.axis_of`): lecteur, listes, composer, MP,
navigation, réglages et thèmes, performance, autre; performance is read first, then the axis whose pattern matches
earliest in the title (so the subject before the first « : » decides when it names one). Both have tests in
`scripts/tests/test_roadmap.py` (`ReportDeck892`).

Format rules (operator, 2026-11-10):
- Keep the style: white background, Inter, blue → violet gradient accents, KPI strip, bar, line, donut and radar charts,
  footer. Rounded cards (24 px) with a very light shadow or a light grey background, one inline SVG icon per card, and the
  mah-jong tiles of slides 4 to 6.
- French; the legacy app is « l'app courante » on every slide, never « legacy » (`shot.js` fails a slide that shows the word,
  `counts.clean_title` rewrites tracker titles). No member pseudo; nothing names or ranks a person. One exception, in the operator's own wording (2026-12-10): « Le thème d'ezzz » on slide 7 names the current app's credited author (CREDITS.md).
- No text under 20 px at the 1920 base, no overflow, no overlapping blocks: `shot.js` checks all three.
- Counts: « feedback de test » = issues labelled `beta-test finding` (never the credit label `moust4ki aka bybifok finding`,
  which credits planned lots); « l'app courante » = issues whose title starts with `[Legacy`, plus open PRs with base
  `master`; « backport » = issues labelled `origin: legacy-evolution`. The gap count is the Total row of the `## Counts`
  table of `docs/migration/GAP-LEGACY-VS-SWIFT.md`, the changelog count the numbered rows of `docs/CHANGELOG-LEGACY.md`.
  The Actions API caps `total_count` of `actions/runs` at 2 500: a capped count shows « 2 500+ ».

