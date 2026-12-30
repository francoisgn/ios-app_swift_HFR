"""Tests for tooling/roadmap: LOTS.md -> lots.json, tracker JSON -> state, hygiene sweep (no network)."""
import contextlib
import io
import json
import re
import subprocess
import sys
import unittest
from unittest import mock
from datetime import date, datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROADMAP = ROOT / "tooling" / "roadmap"
sys.path.insert(0, str(ROADMAP))
sys.path.insert(0, str(ROADMAP / "weekly"))

import generate  # noqa: E402
import hygiene  # noqa: E402
import issue_refs  # noqa: E402
import m5  # noqa: E402
import lot_issues  # noqa: E402
import lots_from_md  # noqa: E402
import sync_state  # noqa: E402
import progress  # noqa: E402
import counts  # noqa: E402

HEAD = "| Lot | Scope | Module | Difficulty | Model | Depends on | Audit | Priority | Issue |\n|---|---|---|---|---|---|---|---|---|\n"
NOW = datetime(2026, 11, 1, tzinfo=timezone.utc)


def md_row(lot, issue, deps="—", module="HFRParsing", model="Sonnet → Opus", scope="Scope", star=""):
    return f"| LOT-{lot}{star} | {scope} | {module} | easy | {model} | {deps} | — | high | [#{issue}](https://github.com/{sync_state.REPO}/issues/{issue}) |\n"


def lots_of(*rows):
    return lots_from_md.parse("## Phase 3 — engine\n\n### Parsing\n\n" + HEAD + "".join(rows))


def issue(n, state="open", labels=(), body="", created="2026-10-01T00:00:00Z"):
    return {"number": n, "state": state, "labels": [{"name": x} for x in labels], "body": body, "title": f"t{n}", "created_at": created}


def pr(n, body="", title="", merged_at=None, base="dev-swift", draft=False, state="closed", sha="abcdef1234567"):
    return {"number": n, "body": body, "title": title, "merged_at": merged_at, "merged": bool(merged_at), "base": {"ref": base},
            "draft": draft, "state": state, "merge_commit_sha": sha}


class LotsFromMd(unittest.TestCase):
    def test_row_fields_section_and_star(self):
        r = lots_of(md_row("001", 38, star=" ★", scope="Anonymizer `a|b` kit"))[0]
        self.assertEqual((r["lot"], r["star"], r["issue"], r["sec"], r["sub"]), ("LOT-001", True, 38, "Phase 3 — engine", "Parsing"))
        self.assertEqual(r["scope"], "Anonymizer `a|b` kit")  # a pipe inside backticks is not a cell separator

    def test_bad_rows_are_refused(self):
        with self.assertRaises(ValueError):
            lots_from_md.parse("| LOT-001 | only | three |\n")
        with self.assertRaises(ValueError):
            lots_of(md_row("001", 1), md_row("001", 2))

    def test_real_plan_parses_and_ids_are_unique(self):
        rows = lots_from_md.parse((ROADMAP.parent.parent / "docs" / "LOTS.md").read_text(encoding="utf-8"))
        self.assertGreater(len(rows), 100)
        self.assertEqual(len({r["lot"] for r in rows}), len(rows))
        self.assertTrue(all(isinstance(r["issue"], int) for r in rows))


class SyncState(unittest.TestCase):
    def test_labels_prs_and_captures(self):
        lots = lots_of(md_row("001", 1), md_row("002", 2, model="Opus → Fable"), md_row("003", 3), md_row("004", 4))
        issues = [
            issue(1, "closed"),
            issue(2, labels=["status: ready", "external: ready"]),
            issue(3, labels=["status: claimed"], body="### Captures needed\n\n- #50\n- #51\n"),
            issue(4, labels=["status: blocked"]),
            issue(50, labels=["host: mac", "type: chore"]),
            issue(51, "closed", labels=["host: mac"]),
            issue(52, labels=["host: mac"], body="### Wanted by\n\nLOT-004 (#4)\n"),
            {**issue(99), "pull_request": {}},
        ]
        pulls = [pr(10, title="LOT-001: done", merged_at="2026-10-30T00:00:00Z"),
                 pr(11, title="LOT-002: wip", state="open", draft=True),
                 pr(12, body="LOT-003 too", state="open"),
                 pr(13, title="LOT-004: other base", merged_at="2026-10-30T00:00:00Z", base="master")]
        st = sync_state.build(issues, pulls, lots)
        self.assertEqual(st["closed"], [1, 51])
        self.assertEqual((st["ready"], st["claimed"], st["external"]), ([2], [3], [2]))
        self.assertEqual(st["prs"], {"LOT-002": [11, "draft", "Fable"], "LOT-003": [12, "review", "Opus"]})
        self.assertEqual(st["merged_pr"], {"LOT-001": 10})
        self.assertEqual(st["capture"], {"3": "#50", "4": "#52"})  # #51 is closed: no longer a blocker


    def test_capture_references_to_prs_or_unknown_numbers_do_not_block(self):
        lots = lots_of(md_row("001", 1))
        issues = [issue(1, labels=["status: ready"], body="### Captures needed\n\n- #77 (a PR)\n- #999\n")]
        st = sync_state.build(issues, [], lots)
        self.assertEqual((st["ready"], st["capture"]), ([1], {}))

    def test_capture_closed_not_planned_or_duplicate_still_blocks_for_triage(self):
        lots = lots_of(md_row("001", 1))
        for reason in ("not_planned", "duplicate"):
            cap = issue(50, "closed", labels=["host: mac"])
            cap["state_reason"] = reason
            issues = [issue(1, labels=["status: ready"], body="### Captures needed\n\n- #50\n"), cap]
            self.assertEqual(sync_state.build(issues, [], lots)["capture"], {"1": "#50"}, reason)

    def test_capture_blocked_lot_is_not_ready_and_state_has_a_snapshot_time(self):
        lots = lots_of(md_row("001", 1))
        issues = [issue(1, labels=["status: ready"], body="### Captures needed\n\n- #50\n"), issue(50, labels=["host: mac"])]
        st = sync_state.build(issues, [], lots)
        self.assertEqual((st["ready"], st["capture"]), ([], {"1": "#50"}))
        self.assertRegex(st["generated_at"], r"^\d{4}-\d\d-\d\d \d\d:\d\d UTC$")


    def test_on_hold_and_needs_decision_are_states_of_their_own(self):
        lots = lots_of(md_row("001", 1), md_row("002", 2), md_row("003", 3))
        issues = [issue(1, labels=["status: on-hold"]), issue(2, labels=["status: needs-decision"]), issue(3, labels=["status: blocked"]),
                  issue(4, "closed", labels=["status: on-hold"])]
        st = sync_state.build(issues, [], lots)
        self.assertEqual((st["on_hold"], st["needs_decision"], st["ready"]), ([1], [2], []))


class Milestones(unittest.TestCase):
    def test_m5_membership_is_disjoint_and_complete(self):
        m = {"M1": generate.M1, "M2": generate.M2, "M3": generate.M3, "M4": generate.M4}
        for name, ids in m.items():
            self.assertFalse(ids & generate.M5, name)
        self.assertIn("LOT-110", generate.M5)  # a whole lot moved out of M2
        self.assertIn("LOT-145", generate.M5)  # a whole lot moved out of M4
        self.assertTrue(any(l in generate.M5 for l in ("LOT-174", "LOT-182")))  # the (b) halves of the splits
        self.assertIn("LOT-187", generate.M5)  # cache clearing, the M5 half left when LOT-179 went to M4
        self.assertEqual(len(generate.M1 | generate.M2 | generate.M3 | generate.M4 | generate.M5), len(generate.rows))

    def test_legacy_evolution_backports_are_in_m4(self):
        # Operator, 2026-11-09 on #655: in the legacy reference 2fe43da3, so parity (M4), not evolutions (M5).
        for lot in ("LOT-100", "LOT-101", "LOT-146", "LOT-147", "LOT-179"):
            self.assertIn(lot, generate.M4, lot)

    def test_no_lot_of_m1_to_m4_depends_on_an_m5_lot(self):
        outside = generate.M1 | generate.M2 | generate.M3 | generate.M4
        bad = [(l, d) for l in outside for d in generate.deps(generate.rows[l]) if d in generate.M5]
        self.assertEqual(bad, [])


class Boards(unittest.TestCase):
    def test_closed_m5_lots_show_as_not_opened_and_followups_belong_to_a_milestone(self):
        with mock.patch.object(m5, "M5_OPEN", False):
            self._closed_m5_assertions()

    def test_an_open_m5_lot_with_dependencies_done_goes_to_triage_like_any_lot(self):
        # ON_HOLD emptied: the committed state.json holds lots on hold by their label, which is not what this checks
        with mock.patch.object(m5, "M5_OPEN", True), mock.patch.object(generate, "ON_HOLD", set()):
            states = [generate.state(l)[1] for l in generate.M5 if not generate.done(l)]
        self.assertFalse(any(x.startswith("⏸️") for x in states))

    def test_a_lot_closed_not_planned_is_never_offered_for_triage(self):
        lot = sorted(generate.M5)[0]
        n = generate.rows[lot]["issue"]
        st = sync_state.build([issue(n, "closed") | {"state_reason": "not_planned"}], [], [])
        self.assertEqual((st["dropped"], st["closed"]), ([n], []))
        with mock.patch.multiple(generate, PRS={}, CLAIMED=set(), CLOSED=set(), CAPTURE={}, ON_HOLD=set(), READY=set(), DROPPED={n}):
            self.assertEqual(generate.state(lot), ("todo", "🚫 closed, not planned"))

    def test_closed_m5_lot_labelled_ready_is_not_advertised_as_ready(self):
        lot = "LOT-175"
        issue = generate.rows[lot]["issue"]
        closed = {generate.rows[d]["issue"] for d in generate.deps(generate.rows[lot]) if d in generate.rows}
        with mock.patch.object(m5, "M5_OPEN", False), mock.patch.object(generate, "READY", {issue}), \
                mock.patch.object(generate, "PRS", {}), mock.patch.object(generate, "CLAIMED", set()), \
                mock.patch.object(generate, "CLOSED", closed):
            self.assertTrue(generate.state(lot)[1].startswith("⏸️"))

    def test_an_on_hold_lot_is_its_own_state_neither_blocked_nor_ready(self):
        lot = next(l for l in sorted(generate.M4) if generate.deps(generate.rows[l]))
        n = generate.rows[lot]["issue"]
        quiet = dict(PRS={}, CLAIMED=set(), CLOSED=set(), CAPTURE={})
        with mock.patch.multiple(generate, **quiet), mock.patch.object(generate, "ON_HOLD", {n}), mock.patch.object(generate, "READY", {n}):
            self.assertEqual(generate.state(lot), ("todo", "⏸️ on hold (decision)"))
        with mock.patch.multiple(generate, **quiet), mock.patch.object(generate, "NEEDS_DECISION", {n}):
            self.assertEqual(generate.state(lot), ("todo", "❓ needs a decision"))
        with mock.patch.multiple(generate, **quiet), mock.patch.object(generate, "ON_HOLD", {n}), mock.patch.object(generate, "CLAIMED", {n}):
            self.assertEqual(generate.state(lot)[0], "ongoing")  # a claim outranks the hold
        legend = (ROADMAP / "render.py").read_text(encoding="utf-8")  # render.py writes the boards on import: read its source
        self.assertIn("| | ⏸️ on hold |", legend)
        self.assertIn("| | ❓ needs a decision |", legend)

    def test_unblocked_helper_skips_an_on_hold_lot(self):
        import tempfile, os
        lot, dep = next((l, d) for l, r in sorted(generate.rows.items()) for d in generate.deps(r)[:1]
                        if d in generate.rows and len([x for x in generate.deps(r) if x in generate.rows]) == 1 and l not in generate.M5)
        n, dn = generate.rows[lot]["issue"], generate.rows[dep]["issue"]
        root = Path(generate.__file__).parent
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "state.json"
            base = {"closed": [dn], "ready": [], "claimed": [], "external": [], "prs": {}, "merged_pr": {}, "capture": {}}
            outs = []
            for key, hold in (("on_hold", []), ("on_hold", [n]), ("needs_decision", [n])):
                f.write_text(json.dumps({**base, key: hold}))
                r = subprocess.run([sys.executable, str(root / "unblocked.py"), dep], capture_output=True, text=True, cwd=root,
                                   env={**os.environ, "ROADMAP_STATE": str(f)})
                self.assertEqual(r.returncode, 0, r.stderr)
                outs.append(r.stdout)
        self.assertIn(f"{lot} #{n}", outs[0])
        self.assertNotIn(f"{lot} #{n}", outs[1])
        self.assertNotIn(f"{lot} #{n}", outs[2])

    def test_unblocked_helper_skips_m5_only_while_closed_and_keeps_an_on_hold_m5_lot_held(self):
        import os
        import tempfile
        lot, dep = next((l, generate.deps(generate.rows[l])[0]) for l in sorted(generate.M5) if len(generate.deps(generate.rows[l])) == 1)
        n, dn = generate.rows[lot]["issue"], generate.rows[dep]["issue"]
        root = Path(generate.__file__).parent
        base = {"closed": [dn], "ready": [], "claimed": [], "external": [], "prs": {}, "merged_pr": {}, "capture": {}}
        closed_lock = "import m5, runpy, sys; m5.M5_OPEN = False; sys.argv = ['x', sys.argv[1]]; runpy.run_path('unblocked.py')"
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "state.json"
            outs = []
            for hold, cmd in (([], ["unblocked.py"]), ([n], ["unblocked.py"]), ([], ["-c", closed_lock])):
                f.write_text(json.dumps({**base, "on_hold": hold}))
                r = subprocess.run([sys.executable, *cmd, dep], capture_output=True, text=True, cwd=root,
                                   env={**os.environ, "ROADMAP_STATE": str(f)})
                self.assertEqual(r.returncode, 0, r.stderr)
                outs.append(r.stdout)
        self.assertIn(f"{lot} #{n} [M5]", outs[0])
        self.assertNotIn(f"{lot} #{n}", outs[1])  # the operator keeps it on hold: its label, not the lock
        self.assertNotIn(f"{lot} #{n}", outs[2])

    def test_m5_is_open_and_an_on_hold_m5_lot_is_still_shown_on_hold(self):
        self.assertIs(m5.M5_OPEN, True)  # operator, 2026-12-29 (#1036)
        lot = sorted(generate.M5)[0]
        n = generate.rows[lot]["issue"]
        with mock.patch.multiple(generate, PRS={}, CLAIMED=set(), CLOSED=set(), CAPTURE={}, ON_HOLD={n}, READY=set()):
            self.assertEqual(generate.state(lot), ("todo", "⏸️ on hold (decision)"))

    def _closed_m5_assertions(self):
        self.assertTrue(all(m in ("M1", "M2", "M3", "M4") for m, _ in m5.FOLLOWUPS.values()))  # not lots: never M5-only
        self.assertEqual(m5.FOLLOWUPS[311][0], "M4")
        text = generate.followups_block("M4")
        self.assertIn("#311", text)
        self.assertNotIn("#303", text)
        waiting = [l for l in generate.M5 if generate.state(l)[1].startswith("⏸️")]
        self.assertTrue(all(not generate.done(l) for l in waiting))


class ThisRepository(unittest.TestCase):
    """#1009, #1155: the tools act on this repository and link its issues."""
    HERE, OLD = "francoisgn/ios-app_swift_HFR", "ezzz/HFRnow"

    def test_the_tracker_tools_read_and_write_here(self):
        self.assertEqual((sync_state.REPO, hygiene.REPO), (self.HERE, self.HERE))

    def test_rendered_boards_link_files_and_issues_here(self):
        import tempfile
        rows = json.loads((ROADMAP / "lots.json").read_text(encoding="utf-8"))
        lot_001 = next(r["issue"] for r in rows if r["lot"] == "LOT-001")
        with tempfile.TemporaryDirectory() as d:
            for post in ("261", "4242"):  # the post-MVP board, then another board number
                r = subprocess.run([sys.executable, str(ROADMAP / "render.py"), post, d], capture_output=True, text=True)
                self.assertEqual(r.returncode, 0, r.stderr)
                text = "".join((Path(d) / n).read_text(encoding="utf-8") for n in ("post-mvp.md", "m1-132.md"))
                self.assertIn(f"[#{post}](https://github.com/{self.HERE}/issues/{post})", text)
                self.assertIn(f"[#132](https://github.com/{self.HERE}/issues/132)", text)  # the MVP board, ezzz/HFRnow#166
                # The shared state is the open sync issue, which rotates: a search, never a closed thread (#1213).
                self.assertIn(f"(https://github.com/{self.HERE}/issues?q=is%3Aissue+is%3Aopen+%22Sessions+sync%22)", text)
                self.assertNotIn("#281", text)
                self.assertNotIn("cloud/orch", text)
                self.assertIn(f"#{lot_001}", text)
                self.assertIn(f"https://github.com/{self.HERE}/blob/dev-swift/AGENTS.md", text)
                self.assertIn(f"https://raw.githubusercontent.com/{self.HERE}/dev-swift/docs/assets/", text)
                self.assertNotRegex(text, rf"{self.OLD}/(blob/)?dev-swift")
                # An ezzz/HFRnow link left on a board is a dated citation, written as one.
                for label in re.findall(rf"\[([^\]]*)\]\(https://github\.com/{self.OLD}/", text):
                    self.assertTrue(label.startswith(f"{self.OLD}#"), label)

    def test_weekly_deck_organisation_names_the_sync_issue(self):
        import build
        cloud = next(text for _, title, text in build.ORCH if title == "Orchestrateur dans le cloud")
        self.assertIn("Sessions sync", cloud)
        self.assertNotIn("#281", cloud)

    def test_render_default_board_is_the_post_mvp_issue_of_this_repository(self):
        # render.py writes on import and takes the output directory after the board number: read the default in its source
        self.assertIn("else '261'", (ROADMAP / "render.py").read_text(encoding="utf-8"))


class LotNumbers(unittest.TestCase):
    """#1155: the lots carry this repository's issue numbers (AGENTS.md §8), checked against the issue titles."""

    def setUp(self):
        self.lots = json.loads((ROADMAP / "lots.json").read_text(encoding="utf-8"))
        self.by_lot = {r["lot"]: r for r in self.lots}

    def test_lots_json_holds_the_numbers_of_the_lot_issues_here(self):
        got = {l: self.by_lot[l]["issue"] for l in ("LOT-001", "LOT-038", "LOT-048", "LOT-052", "LOT-062")}
        self.assertEqual(got, {"LOT-001": 4, "LOT-038": 31, "LOT-048": 40, "LOT-052": 44, "LOT-062": 53})

    def sweep(self, open_dep):
        """LOT-052 (#44) depends on LOT-038 (#31), LOT-048 (#40) and LOT-062 (#53); its section names only #900."""
        issues = [issue(44, labels=["type: lot", "status: blocked"], body="### Blocked by\n\n#900\n"),
                  issue(31, "open" if open_dep else "closed"), issue(40, "closed"), issue(53, "closed"), issue(900, "closed")]
        pulls = [pr(910, body="Closes #900", merged_at="2026-10-30T00:00:00Z")]
        return hygiene.analyze(issues, pulls, self.lots, {}, NOW)

    def test_an_unblock_is_refused_while_a_plan_dependency_is_open(self):
        actions, _ = self.sweep(open_dep=True)
        self.assertEqual([a for a in actions if a["kind"] == "unblock"], [])

    def test_the_unblock_of_a_lot_names_its_lot(self):
        actions, _ = self.sweep(open_dep=False)
        self.assertEqual([(a["issue"], a["lot"]) for a in actions if a["kind"] == "unblock"], [(44, "LOT-052")])

    def test_an_unrelated_issue_is_no_lot(self):
        _, reports = hygiene.analyze([issue(78, labels=["type: chore", "status: ready"])], [], self.lots, {}, NOW)
        self.assertNotIn("LOT-052", "\n".join(reports))


class LotIssuesGuard(unittest.TestCase):
    """#1155: offline, a lot row links this repository's issue of that lot, never another repository's."""

    def problems(self, row, recorded):
        return lot_issues.problems("## Phase 3 — engine\n\n" + HEAD + row, recorded)

    def test_the_real_plan_and_record_agree(self):
        text = (ROOT / "docs" / "LOTS.md").read_text(encoding="utf-8")
        self.assertEqual(lot_issues.problems(text, lot_issues.load()), [])

    def test_another_repository_is_refused(self):
        row = md_row("001", 4).replace(sync_state.REPO, "ezzz/HFRnow")
        self.assertIn("LOT-001", "\n".join(self.problems(row, {"LOT-001": 4})))

    def test_a_label_that_differs_from_the_url_is_refused(self):
        row = md_row("001", 4).replace("[#4]", "[#38]")
        self.assertIn("LOT-001", "\n".join(self.problems(row, {"LOT-001": 4})))

    def test_a_number_that_is_not_that_lot_s_issue_is_refused(self):
        self.assertIn("LOT-001", "\n".join(self.problems(md_row("001", 38), {"LOT-001": 4})))

    def test_a_row_without_a_record_is_refused(self):
        self.assertIn("--fetch", "\n".join(self.problems(md_row("999", 5), {})))

    def test_two_lots_on_one_issue_are_refused(self):
        out = lot_issues.problems("## P\n\n" + HEAD + md_row("001", 4) + md_row("002", 4), {"LOT-001": 4, "LOT-002": 4})
        self.assertIn("#4", "\n".join(out))

    def test_the_record_is_read_from_lot_issue_titles(self):
        def lot(n, title, kind="type: lot"):
            return {**issue(n, labels=[kind]), "title": title}
        found = lot_issues.from_issues([lot(4, "LOT-001: Fixture kit"), lot(5, "[SwiftHFR] LOT-002: Oracle"),
                                        lot(6, "[SwiftHFR] LOT-001 follow-up: x"), lot(7, "LOT-001: bug", "type: bug"),
                                        {**lot(8, "LOT-003: a PR"), "pull_request": {}}])
        self.assertEqual(found, {"LOT-001": 4, "LOT-002": 5})
        with self.assertRaises(ValueError):
            lot_issues.from_issues([lot(4, "LOT-001: a"), lot(9, "LOT-001: b")])


def claim(session, verb="claim", association="OWNER"):
    return {"body": f"/{verb} {session}", "author_association": association, "created_at": "2026-10-31T00:00:00Z"}


COPY = "> Copied from ezzz/HFRnow issue 338, opened by x on 2026-10-29. References like #123 keep their ezzz/HFRnow numbers.\n\n"


class IssueBodyRefs(unittest.TestCase):
    """#1155, review of #1211: a copied description keeps ezzz/HFRnow numbers (338 is #271, 255 is #220, 326 is #262)."""

    def sweep(self, body, others, labels=("status: blocked",), n=271):
        issues = [issue(n, labels=list(labels), body=body)] + others
        pulls = [pr(1300 + i["number"], body=f"Closes #{i['number']}", merged_at="2026-10-30T00:00:00Z")
                 for i in others if i["state"] == "closed"]
        return hygiene.analyze(issues, pulls, [], {}, NOW)

    def test_old_numbers_of_a_copy_are_translated_and_it_is_never_unblocked(self):
        # #255 and #326 here are unrelated issues, closed; the blockers are LOT-165 (#220, open) and #262
        actions, reports = self.sweep(COPY + "### Blocked by\n\n- #255\n- #326\n\n---\n_Generated by [x](y)_\n",
                                      [issue(255, "closed"), issue(326, "closed"), issue(220), issue(262, "closed")])
        self.assertEqual([a for a in actions if a["kind"] == "unblock"], [])
        text = "\n".join(reports)
        self.assertIn("#220 (open)", text)
        self.assertIn("#262 (closed)", text)
        self.assertNotIn("Generated by", text)

    def test_a_copy_is_not_unblocked_even_when_every_translated_blocker_is_closed(self):
        actions, reports = self.sweep(COPY + "### Blocked by\n\n- #255\n", [issue(220, "closed")])
        self.assertEqual(actions, [])
        self.assertTrue(any("#271" in r and "#220 (closed)" in r and "by hand" in r for r in reports), reports)

    def test_a_description_rewritten_above_the_copied_one_is_still_a_copy(self):
        body = "New text.\n\n<details>\n\n" + COPY + "### Blocked by\n\n- #255\n\n</details>\n"
        actions, reports = self.sweep(body, [issue(255, "closed"), issue(220)])
        self.assertEqual(actions, [])
        self.assertTrue(any("#220 (open)" in r for r in reports), reports)

    def test_a_mapped_an_unmapped_and_an_explicit_reference(self):
        body = (COPY + "#326 ezzz/HFRnow#255 francoisgn/ios-app_swift_HFR#255 #28 [#98](https://github.com/o/r/issues/98) "
                "https://github.com/francoisgn/ios-app_swift_HFR/issues/900 [#338](https://github.com/ezzz/HFRnow/issues/338)")
        got = issue_refs.localize(body).split("\n\n", 1)[1]
        self.assertEqual(got, "#262 #220 #255 ezzz/HFRnow#28 o/r#98 #900 #271")

    def test_new_text_above_a_copy_and_an_issue_written_here_keep_their_numbers(self):
        self.assertEqual(issue_refs.localize("#255 ezzz/HFRnow#255"), "#255 #220")
        self.assertTrue(issue_refs.localize("#202\n\n" + COPY + "#255").startswith("#202\n"))

    def test_an_unmapped_number_is_reported_and_never_closed(self):
        for body in (COPY + "### Blocked by\n\n- #28\n", "### Blocked by\n\n- ezzz/HFRnow#28\n"):
            actions, reports = self.sweep(body, [issue(28, "closed")])
            self.assertEqual(actions, [], body)
            self.assertTrue(any("ezzz/HFRnow#28" in r and "not in" in r for r in reports), (body, reports))

    def test_an_explicit_reference_in_an_issue_written_here_unblocks(self):
        actions, _ = self.sweep("### Blocked by\n\n- ezzz/HFRnow#255\n", [issue(220, "closed")])
        self.assertEqual([(a["kind"], a["issue"], a["pr"]) for a in actions if a["kind"] == "unblock"], [("unblock", 271, 1520)])

    def test_captures_of_a_copy_are_translated_both_ways(self):
        lots = lots_of(md_row("001", 1), md_row("002", 2))
        issues = [issue(1, body=COPY + "### Captures needed\n\n- #326\n- #28\n"), issue(2), issue(262, labels=["host: mac"]),
                  issue(326, labels=["host: mac"]), issue(900, labels=["host: mac"], body=COPY + "### Wanted by\n\n#255\n"), issue(220)]
        self.assertEqual(sync_state.build(issues, [], lots)["capture"], {"1": "ezzz/HFRnow#28, #262"})
        lots = lots_of(md_row("001", 220))
        self.assertEqual(sync_state.build(issues, [], lots)["capture"], {"220": "#900"})

    U = "https://github.com/francoisgn/ios-app_swift_HFR/issues/1007"

    def unblocks(self, line, body_head=""):
        actions, _ = self.sweep(body_head + f"### Blocked by\n\n- {line}\n", [issue(1007, "closed")])
        return [a["issue"] for a in actions if a["kind"] == "unblock"]

    def test_a_line_that_may_say_more_than_a_reference_keeps_the_issue_blocked(self):
        u, c = self.U, self.U + "#issuecomment-1"
        for line in (f"[the operator picks the signing team]({u})", f"[#1007]({c})", f"[the operator's call]({c})",
                     f'[#1007]({u} "waits for the signing team")', f"[#1007 and the signing team]({u})", f"[1007]({u})",
                     f"![the operator picks]({u})", f"[#900]({u})", c, f"<{c}>", f"#1007 ({c})", f"#1007 ({u}/files)",
                     f"{u}/files", f"{u}?notification=1", "[#1007][team]", f"[the team][ref]\n\n[ref]: {u}", "[the team]",
                     f"[the operator\npicks]({u})", "[ezzz/HFRnow#338 comment](https://github.com/ezzz/HFRnow/issues/338#issuecomment-2)"):
            self.assertEqual(self.unblocks(line), [], line)

    def test_a_link_or_url_that_is_only_the_reference_still_counts(self):
        for line in (self.U, f"[#1007]({self.U})", f"[francoisgn/ios-app_swift_HFR#1007]({self.U}/)", f"#1007 (LOT-057)"):
            self.assertEqual(self.unblocks(line), [271], line)

    def test_a_link_kept_as_text_still_names_its_issue(self):
        self.assertEqual(issue_refs.localize(f"[the capture]({self.U})"), f"[the capture]({self.U}) #1007")
        self.assertEqual(issue_refs.localize(COPY + "[see #255](https://github.com/ezzz/HFRnow/issues/338)").split("\n\n", 1)[1],
                         "[see #220](https://github.com/ezzz/HFRnow/issues/338) #271")

    def test_classify_reports_a_needed_capture_without_a_mapped_number(self):
        import classify_blocked
        lots = lots_of(md_row("001", 2000))
        issues = [issue(2000, labels=["type: lot", "status: blocked"], body=COPY + "### Captures needed\n\n- #28\n")]
        row = classify_blocked.classify(issues, [], lots, {}, {})[0]
        self.assertEqual(row["outcome"], "blocked")
        self.assertIn("ezzz/HFRnow#28", row["blocked_by"])

    def test_classify_reads_the_same_numbers(self):
        import classify_blocked
        issues = [issue(271, labels=["status: blocked"], body=COPY + "### Blocked by\n\n- #255\n- #326\n"),
                  issue(255, "closed"), issue(326, "closed"), issue(220), issue(262, "closed")]
        row = classify_blocked.classify(issues, [], [], {}, {})[0]
        self.assertEqual(sorted(b["ref"] for b in row["blockers"]), [220, 262])


class LotsJsonCurrent(unittest.TestCase):
    def test_lots_json_is_what_the_plan_generates(self):
        rows = lots_from_md.parse((ROOT / "docs" / "LOTS.md").read_text(encoding="utf-8"))
        self.assertEqual(rows, json.loads((ROADMAP / "lots.json").read_text(encoding="utf-8")))

    def test_a_lot_issue_missing_from_the_plan_is_reported_and_never_unblocked(self):
        issues = [issue(1, "closed"), issue(2000, labels=["type: lot", "status: blocked"], body="### Blocked by\n\n#1\n")]
        actions, reports = hygiene.analyze(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")], [], {}, NOW)
        self.assertEqual(actions, [])
        self.assertTrue(any("#2000" in r and "lots.json" in r for r in reports), reports)


class Hygiene(unittest.TestCase):
    def setUp(self):
        self.lots = lots_of(md_row("001", 1), md_row("002", 2, deps="001"), md_row("003", 3, deps="001, 002"),
                            md_row("004", 4, deps="001", module="App"), md_row("005", 5, deps="all parsing lots"))

    def run_sweep(self, issues, pulls, comments=None):
        return hygiene.analyze(issues, pulls, self.lots, comments or {}, NOW)

    def test_reports_two_origin_labels_on_one_issue(self):
        issues = [issue(6, labels=["type: bug", "status: ready", "origin: parity", "origin: swift-feedback"]),
                  issue(7, labels=["type: bug", "status: ready", "origin: parity"])]
        _, reports = self.run_sweep(issues, [])
        text = "\n".join(reports)
        self.assertIn("#6: 2 labels on axis `origin` (origin: parity, origin: swift-feedback)", text)
        self.assertNotIn("#7:", text)

    def test_unblock_credits_the_merged_pr_and_flags_engine_lots_external(self):
        issues = [issue(1, "open"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n"),
                  issue(4, labels=["status: blocked", "host: mac"], body="### Blocked by\n\n#1\n")]
        issues[0]["state"] = "closed"
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        actions, reports = self.run_sweep(issues, pulls)
        self.assertEqual([(a["kind"], a["issue"], a["pr"]) for a in actions], [("unblock", 2, 10), ("unblock", 4, 10)])
        self.assertTrue(any("#2 LOT-002 unblocked engine lot" in r for r in reports))  # external: ready is the operator's call
        self.assertFalse(any("#4 LOT-004 unblocked engine lot" in r for r in reports))  # an App lot is not

    def test_no_unblock_when_a_dependency_is_open_or_a_capture_waits_or_claimed(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"]),
                  issue(3, labels=["status: blocked"]), issue(4, labels=["status: claimed"], created="2026-10-31T00:00:00Z"),
                  issue(5, labels=["status: blocked"])]
        issues.append(issue(60, labels=["host: mac"], body="### Wanted by\n\n#2\n"))
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])  # 2 waits on capture #60, 3 on open #2, 4 is claimed, 5 is a gate sentence
        self.assertTrue(any("gate sentence" in r and "#5" in r for r in reports))

    def test_blocked_lot_with_every_dependency_done_but_a_capture_open_is_reported(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"]), issue(60, labels=["host: mac"], body="### Wanted by\n\n#2\n")]
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])  # the capture still gates it, so nothing is unblocked
        self.assertTrue(any("gated only by an open capture" in r and "LOT-002 #2" in r and "#60" in r for r in reports))

    def test_a_closed_issue_loses_its_status_labels_and_an_open_one_keeps_them(self):
        issues = [issue(1, "closed", labels=["status: ready", "type: lot"]), issue(2, "closed", labels=["type: lot"]),
                  issue(3, "open", labels=["status: ready"]), issue(4, "closed", labels=["status: claimed", "status: blocked"])]
        actions, _ = self.run_sweep(issues, [])
        self.assertEqual([(a["kind"], a["issue"], a["labels"]) for a in actions if a["kind"] == "unlabel"],
                         [("unlabel", 1, ["status: ready"]), ("unlabel", 4, ["status: blocked", "status: claimed"])])  # 2 has none, 3 is open

    def _apply(self, current, actions):
        calls = []
        got = subprocess.CompletedProcess([], 0, stdout=json.dumps(current), stderr="")
        out = io.StringIO()
        with mock.patch.object(hygiene.subprocess, "run", return_value=got), \
                mock.patch.object(hygiene, "gh", lambda method, path, fields=(): calls.append((method, path))), contextlib.redirect_stdout(out):
            hygiene.apply(actions)
        return calls, out.getvalue()

    def test_apply_deletes_each_status_label_with_its_encoded_path_and_counts_them(self):
        closed = {"state": "closed", "labels": [{"name": "status: ready"}, {"name": "status: needs-triage"}, {"name": "type: lot"}]}
        act = {"kind": "unlabel", "issue": 5, "labels": ["status: ready", "status: needs-triage", "status: claimed"]}
        calls, out = self._apply(closed, [act])
        self.assertEqual(calls, [("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels/status:%20needs-triage"),
                                 ("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels/status:%20ready")])  # `claimed` is not on the issue any more: no call
        self.assertIn("status labels removed from closed issues: 2", out)

    def test_apply_leaves_an_issue_reopened_meanwhile_alone(self):
        calls, out = self._apply({"state": "open", "labels": [{"name": "status: ready"}]}, [{"kind": "unlabel", "issue": 5, "labels": ["status: ready"]}])
        self.assertEqual(calls, [])
        self.assertIn("skip (reopened meanwhile)", out)
        self.assertIn("removed from closed issues: 0", out)

    def test_an_open_pr_claims_the_issues_it_cites_and_leaves_the_rest(self):
        issues = [issue(20, labels=["type: bug", "status: ready"]), issue(21, labels=["type: bug", "status: blocked", "status: ready"]),
                  issue(22, labels=["type: bug", "status: claimed"]), issue(23, labels=["type: roadmap", "status: ready"]),
                  issue(24, labels=["type: bug"]), issue(25, "closed", labels=["type: bug"]), issue(26, labels=["type: bug", "status: ready"])]
        pulls = [pr(30, body="Closes #20\nClaim: x\n", state="open", draft=True), pr(31, body="Refs #21\nRefs #22", state="open"),
                 pr(32, body="Refs #23\nCloses #25", state="open"), pr(33, body="Refs #24", state="open", base="master"),
                 pr(34, body="Refs #26", state="closed")]  # closed unmerged: not an open PR
        actions, _ = self.run_sweep(issues, pulls, {21: [claim("cloud/a")], 22: [claim("cloud/a")]})
        self.assertEqual([(a["kind"], a["issue"], a["pr"], a["drop"]) for a in actions if a["kind"] == "claim"],
                         [("claim", 20, 30, ["status: ready"]), ("claim", 21, 31, ["status: blocked", "status: ready"])])

    def test_a_blocked_lot_with_an_open_pr_is_claimed_not_unblocked(self):
        issues = [issue(1, "closed"), issue(2, labels=["type: lot", "status: blocked"])]
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z"), pr(11, body="Refs #2", state="open")]
        actions, _ = self.run_sweep(issues, pulls, {2: [claim("cloud/a")]})
        self.assertEqual([(a["kind"], a["issue"]) for a in actions], [("claim", 2)])

    def test_a_refs_alone_is_not_a_claim(self):
        # #757: a `Refs #N` names a follow-up as often as work on #N; only `Closes` or an active `/claim` says claimed
        issues = [issue(n, labels=["type: bug", "status: ready"]) for n in (20, 21, 22, 23, 24, 25)]
        pulls = [pr(30, body="Refs #20 (the engine-side echo stays open there)", state="open"),
                 pr(31, body="Refs #21\nRefs #22\nRefs #23\nRefs #25", state="open"),
                 pr(32, body="Fixes #24\nResolves #25", state="open")]
        comments = {21: [claim("cloud/a")],
                    22: [claim("cloud/a"), claim("cloud/a", verb="unclaim")],  # given back
                    23: [claim("cloud/a", association="NONE")]}  # an outsider's claim does not count
        actions, _ = self.run_sweep(issues, pulls, comments)
        self.assertEqual([(a["kind"], a["issue"]) for a in actions], [("claim", 21), ("claim", 24), ("claim", 25)])

    def test_refs_of_a_merged_pr_never_close_an_issue(self):
        issues = [issue(1, labels=["type: bug", "status: claimed"]), issue(2, labels=["type: bug", "status: claimed"])]
        actions, _ = self.run_sweep(issues, [pr(10, body="Refs #1\nCloses #2", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual([(a["kind"], a["issue"]) for a in actions], [("close", 2)])

    def test_the_sweep_closes_what_the_claim_check_accepts(self):
        # #1198: decorated, prefixed and listed closing lines pass the claim check, so the sweep must read them too
        bodies = ["LOT-012 · Closes #1", "- Closes #1", "**Closes #1**", "Closed #1", "Fixes #1", "Refs #9 for later.\n\nCloses #1",
                  "Closes #3, #1"]
        for body in bodies:
            with self.subTest(body=body):
                issues = [issue(1, labels=["type: bug", "status: claimed"]), issue(3, labels=["type: bug", "status: claimed"])]
                actions, _ = self.run_sweep(issues, [pr(10, body=body, merged_at="2026-10-30T00:00:00Z")])
                self.assertIn(("close", 1), [(a["kind"], a["issue"]) for a in actions])

    def test_a_claim_is_reported_only_when_no_open_pr_cites_it(self):
        old = "2026-10-01T00:00:00Z"
        issues = [issue(3, labels=["type: lot", "status: claimed"], created=old), issue(4, labels=["type: bug", "status: claimed"], created=old)]
        actions, reports = self.run_sweep(issues, [pr(10, body="Refs #4", state="open")])
        text = "\n".join(reports)
        self.assertIn("#3: claimed, silent for 31 days", text)
        self.assertNotIn("#4: claimed", text)
        self.assertEqual(actions, [])  # a stale claim is never released

    def test_apply_claim_adds_the_label_first_then_drops_the_others(self):
        calls, out = self._apply({"state": "open", "labels": [{"name": "status: ready"}, {"name": "status: blocked"}]},
                                 [{"kind": "claim", "issue": 5, "pr": 9, "drop": ["status: ready", "status: blocked"]}])
        self.assertEqual(calls, [("POST", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels"),
                                 ("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels/status:%20blocked"),
                                 ("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels/status:%20ready")])
        calls, out = self._apply({"state": "closed", "labels": []}, [{"kind": "claim", "issue": 5, "pr": 9, "drop": []}])
        self.assertEqual(calls, [])  # closed meanwhile
        self.assertIn("skip (closed meanwhile)", out)

    def test_an_on_hold_issue_with_an_open_pr_is_reported_never_claimed(self):
        issues = [issue(8, labels=["type: bug", "status: on-hold"])]
        actions, reports = self.run_sweep(issues, [pr(11, body="Refs #8", state="open")])
        self.assertEqual(actions, [])
        self.assertIn("#8: `status: on-hold` but PR #11 cites it", "\n".join(reports))

    def test_needs_decision_and_m5_lots_are_reported_never_claimed(self):
        issues = [issue(9, labels=["type: bug", "status: needs-decision"]), issue(3, labels=["type: lot", "status: blocked"])]
        with mock.patch.object(hygiene, "is_m5", lambda r: r["issue"] == 3):  # LOT-003 is an M5 lot, M5 closed
            actions, reports = self.run_sweep(issues, [pr(11, body="Refs #9\nRefs #3", state="open")])
        text = "\n".join(reports)
        self.assertEqual([a for a in actions if a["kind"] == "claim"], [])
        self.assertIn("#9: `status: needs-decision` but PR #11 cites it", text)
        self.assertIn("#3: M5 lot held by the M5_OPEN decision but PR #11 cites it", text)

    def test_a_cited_roadmap_issue_is_not_shielded_from_the_unblock_rules(self):
        issues = [issue(1, "closed"), issue(2, labels=["type: roadmap", "status: blocked"], body="### Blocked by\n\n#1\n")]
        actions, _ = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z"), pr(11, body="Refs #2", state="open")])
        self.assertEqual([(a["kind"], a["issue"]) for a in actions], [("unblock", 2)])  # no claim: a roadmap tracker; so the unblock stands

    def test_apply_claim_skips_an_issue_put_on_hold_meanwhile(self):
        for held in ("status: on-hold", "status: needs-decision"):
            calls, out = self._apply({"state": "open", "labels": [{"name": held}]}, [{"kind": "claim", "issue": 5, "pr": 9, "drop": []}])
            self.assertEqual(calls, [])
            self.assertIn("skip (labels changed meanwhile)", out)

    def test_an_issue_the_sweep_closes_is_not_also_claimed(self):
        issues = [issue(7, labels=["type: bug", "status: ready"])]
        pulls = [pr(10, body="Closes #7", merged_at="2026-10-30T00:00:00Z"), pr(11, body="Refs #7", state="open")]
        actions, _ = self.run_sweep(issues, pulls)
        self.assertEqual([(a["kind"], a["issue"]) for a in actions], [("close", 7)])

    def test_apply_claim_drops_every_status_label_found_on_the_re_read(self):
        calls, _ = self._apply({"state": "open", "labels": [{"name": "status: claimed"}, {"name": "status: ready"}]},
                               [{"kind": "claim", "issue": 5, "pr": 9, "drop": []}])  # `ready` was added after the analysis
        self.assertEqual(calls, [("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/5/labels/status:%20ready")])

    def test_unblock_without_a_known_pr_is_only_reported(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n")]
        actions, reports = self.run_sweep(issues, [])
        self.assertEqual(actions, [])
        self.assertTrue(any("#2" in r and "no merged PR" in r for r in reports))

    def test_missing_done_closure_uses_closes_only_and_dev_swift_only(self):
        issues = [issue(1), issue(2), issue(3)]
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z"),
                 pr(11, body="Refs #2", merged_at="2026-10-30T00:00:00Z"),
                 pr(12, body="Closes #3", merged_at="2026-10-30T00:00:00Z", base="master"),
                 pr(13, body="Closes #2", state="closed")]  # closed unmerged
        actions, _ = self.run_sweep(issues, pulls)
        self.assertEqual([(a["kind"], a["issue"], a["pr"], a["sha"]) for a in actions], [("close", 1, 10, "abcdef1")])

    def test_reports_axis_conflicts_missing_status_ready_with_open_dep_and_stale_claim(self):
        issues = [issue(1), issue(2, labels=["type: lot", "status: ready"]),
                  issue(3, labels=["type: lot", "status: claimed", "status: ready", "priority: low", "priority: high"], created="2026-10-01T00:00:00Z"),
                  issue(4, labels=["type: bug"])]
        _, reports = self.run_sweep(issues, [], {3: [{"created_at": "2026-10-20T00:00:00Z"}]})
        text = "\n".join(reports)
        self.assertIn("#2 LOT-002 is `status: ready` but depends on open #1", text)
        self.assertIn("#3: 2 labels on axis `status`", text)
        self.assertIn("#3: 2 labels on axis `priority`", text)
        self.assertIn("#3: both `status: ready` and `status: claimed`", text)
        self.assertIn("#3: claimed, silent for 12 days", text)
        self.assertIn("#4: no `status:` label", text)

    def test_recent_comment_keeps_a_claim_fresh(self):
        issues = [issue(3, labels=["type: lot", "status: claimed"], created="2026-10-01T00:00:00Z")]
        _, reports = self.run_sweep(issues, [], {3: [{"created_at": "2026-10-31T12:00:00Z"}]})
        self.assertFalse(any("silent" in r for r in reports))

    def test_closes_keyword_only_at_line_start(self):
        issues = [issue(1), issue(2), issue(3)]
        body = "This does not close #1.\nStacked on #9, which closes #2.\nCloses #3\n"
        actions, _ = self.run_sweep(issues, [pr(10, body=body, merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual([a["issue"] for a in actions], [3])

    def test_dependency_closed_not_planned_blocks_the_unblock(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"])]
        issues[0]["state_reason"] = "not_planned"
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])
        self.assertTrue(any("not planned" in r and "#1" in r for r in reports))
        self.assertEqual(sync_state.build(issues, [], self.lots)["closed"], [])

    def test_blocked_by_naming_an_open_issue_and_needs_triage_are_left_alone(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\nADR #77\n\n### Model\n"),
                  issue(3, labels=["status: needs-triage"]), issue(77)]
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])
        self.assertTrue(any("#2 LOT-002" in r and "#77" in r for r in reports))

    def test_a_later_comment_saying_blocked_keeps_the_lot_blocked(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n")]
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        late = {2: [{"body": "Labelled `status: blocked` on the signing assets.", "created_at": "2026-10-31T00:00:00Z"}]}
        actions, reports = self.run_sweep(issues, pulls, late)
        self.assertEqual(actions, [])
        self.assertTrue(any("#2 LOT-002" in r and "says it is blocked" in r for r in reports))
        early = {2: [{"body": "blocked on the dependency", "created_at": "2026-10-29T00:00:00Z"}]}
        actions, _ = self.run_sweep(issues, pulls, early)
        self.assertEqual([a["issue"] for a in actions], [2])  # the note predates the merge: stale

    def test_our_own_unblocked_by_comment_is_not_a_block_note(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n")]
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        own = {2: [{"body": "Unblocked by #10", "created_at": "2026-10-31T00:00:00Z"}]}
        actions, _ = self.run_sweep(issues, pulls, own)
        self.assertEqual([a["issue"] for a in actions], [2])

    @mock.patch.object(m5, "M5_OPEN", True)
    def test_once_m5_is_open_its_lots_follow_the_ordinary_sweep_rules(self):
        lots = lots_from_md.parse("## M5 · UX evolutions\n\n" + HEAD + md_row("001", 1) + md_row("002", 2, deps="001", module="App"))
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n")]
        actions, _ = hygiene.analyze(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")], lots, {}, NOW)
        self.assertEqual([a["issue"] for a in actions], [2])

    @mock.patch.object(m5, "M5_OPEN", False)
    def test_an_m5_lot_is_never_unblocked_and_a_blocked_one_is_reported_for_on_hold(self):
        lots = lots_from_md.parse("## M5 · UX evolutions\n\n" + HEAD + md_row("001", 1) + md_row("002", 2, deps="001", module="App")
                                  + md_row("003", 3, deps="001", module="App"))
        issues = [issue(1), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n"), issue(3, labels=["status: on-hold"])]
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        for state in ("open", "closed"):  # with a dependency open or done: the M5_OPEN decision holds it either way
            issues[0]["state"] = state
            actions, reports = hygiene.analyze(issues, pulls, lots, {}, NOW)
            self.assertEqual([a for a in actions if a["kind"] == "unblock"], [])
            held = [r for r in reports if "M5_OPEN" in r]
            self.assertEqual(len(held), 1, reports)
            self.assertIn("`status: on-hold`", held[0])
            self.assertIn("LOT-002 #2", held[0])
            self.assertNotIn("#3", held[0])  # already on hold
            self.assertFalse(any("names no blocker" in r for r in reports))

    @mock.patch.object(m5, "M5_OPEN", False)
    def test_an_m5_lot_labelled_ready_is_reported(self):
        lots = lots_from_md.parse("## M5 · UX evolutions\n\n" + HEAD + md_row("001", 1, module="App"))
        issues = [issue(1, labels=["status: ready"])]
        _, reports = hygiene.analyze(issues, [], lots, {}, NOW)
        self.assertTrue(any("M5 lot labelled `status: ready`" in r and "#1" in r and "`status: on-hold`" in r for r in reports))

    @mock.patch.object(m5, "M5_OPEN", False)
    def test_an_m5_lot_without_a_credited_pr_is_not_offered_for_a_hand_unblock(self):
        lots = lots_from_md.parse("## Phase 3 — engine\n\n" + HEAD + md_row("001", 1) + md_row("110", 2, deps="001", module="App"))
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#1\n")]  # LOT-110 is a moved M5 lot
        _, reports = hygiene.analyze(issues, [], lots, {}, NOW)
        self.assertFalse(any("unblock by hand" in r for r in reports))
        self.assertTrue(any("M5_OPEN" in r and "LOT-110 #2" in r for r in reports))

    @mock.patch.object(m5, "M5_OPEN", True)
    def test_once_m5_is_open_its_on_hold_lots_are_listed_never_moved(self):
        lots = lots_from_md.parse("## M5 · UX evolutions\n\n" + HEAD + md_row("001", 1, module="App"))
        actions, reports = hygiene.analyze([issue(1, labels=["status: on-hold"])], [], lots, {}, NOW)
        self.assertEqual(actions, [])
        kept = next(r for r in reports if "M5 is open" in r and "LOT-001 #1" in r)
        self.assertIn("operator", kept)  # a decision holds them: the report never asks to move them
        self.assertNotIn("moves them", kept)

    def test_an_m5_lot_kept_on_hold_is_never_moved_now_that_m5_is_open(self):
        """The lock is off (the committed `m5.M5_OPEN`): the operator's `status: on-hold` alone holds the issue."""
        lots = lots_from_md.parse("## M5 · UX evolutions\n\n" + HEAD + md_row("001", 1) + md_row("002", 2, deps="001", module="App"))
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z"), pr(11, body="Closes #2", state="open")]
        for kept in (["status: on-hold"], ["status: on-hold", "status: blocked"]):
            issues = [issue(1, "closed"), issue(2, labels=kept, body="### Blocked by\n\n#1\n")]
            actions, reports = hygiene.analyze(issues, pulls, lots, {}, NOW)
            self.assertEqual(actions, [], kept)
            self.assertIn("#2: `status: on-hold` but PR #11 cites it", "\n".join(reports))

    def test_blocked_by_section_is_read_like_the_harness_check(self):
        b = hygiene.blockers_of
        self.assertEqual(b("### Summary\nx\n\n### Blocked by\n\n#12\n#14\n\n### Other\ny"), ["#12", "#14"])
        self.assertEqual(b("### Blocked by\r\n\r\n- camera access from a third party\r\n"), ["camera access from a third party"])
        self.assertEqual(b("#### blocked by\n#3"), ["#3"])
        for body in ("", None, "Summary only", "### Blocked by", "### Blocked by\n\n   \n", "### Blocked by\n\nnone",
                     "### Blocked by\n\n_No response_", "### Blocked by\n\n### Next\nx", "I am blocked by nothing",
                     "Blocked by: #3", "### Blocked by this\n#3"):
            self.assertIsNone(b(body), body)

    def test_a_blocked_issue_without_a_blocked_by_section_is_reported_never_relabelled(self):
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"]), issue(50, labels=["type: bug", "status: blocked"])]
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])  # LOT-002's dependency is done, but nothing names it as the blocker
        text = "\n".join(reports)
        self.assertIn("names no blocker", text)
        self.assertIn("#2", text)
        self.assertIn("#50", text)
        self.assertIn("`status: on-hold`", text)  # the report says what to do when a decision holds it

    def test_unblock_only_when_every_blocker_of_the_section_is_closed(self):
        body = "### Summary\nx\n\n### Blocked by\n\n#1\n- #77\n"
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z"), pr(11, body="Closes #77", merged_at="2026-10-31T00:00:00Z")]
        issues = [issue(1, "closed"), issue(77), issue(50, labels=["type: bug", "status: blocked"], body=body)]
        actions, _ = self.run_sweep(issues, pulls)
        self.assertEqual([a for a in actions if a["kind"] == "unblock"], [])  # #77 still open
        issues[1]["state"] = "closed"
        actions, _ = self.run_sweep(issues, pulls)
        self.assertEqual([(a["kind"], a["issue"], a["pr"]) for a in actions if a["kind"] == "unblock"], [("unblock", 50, 11)])  # the last merge

    def test_a_merged_pr_named_as_blocker_counts_as_closed(self):
        issues = [issue(50, labels=["type: chore", "status: blocked"], body="### Blocked by\n\n#12\n")]
        actions, _ = self.run_sweep(issues, [pr(12, title="x", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual([(a["kind"], a["issue"], a["pr"]) for a in actions], [("unblock", 50, 12)])
        actions, _ = self.run_sweep(issues, [pr(12, title="x", state="open")])
        self.assertEqual(actions, [])

    def test_a_free_text_blocker_keeps_the_issue_blocked(self):
        body = "### Blocked by\n\n#1\ncapture of the MP page on the Mac\n"
        issues = [issue(1, "closed"), issue(50, labels=["type: bug", "status: blocked"], body=body)]
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])
        self.assertFalse(any("#50" in r for r in reports))  # a real external blocker: nothing to report

    def test_a_blocker_closed_not_planned_is_reported_and_keeps_the_issue_blocked(self):
        issues = [issue(1, "closed"), issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n#1\n")]
        issues[0]["state_reason"] = "not_planned"
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")])
        self.assertEqual(actions, [])
        self.assertTrue(any("#50" in r and "#1" in r and "not planned" in r for r in reports))

    def test_every_ref_of_a_line_must_be_closed_and_any_other_text_keeps_it_blocked(self):
        pulls = [pr(10, body="Closes #2", merged_at="2026-10-30T00:00:00Z")]
        for line in ("#2, #3", "- #2 and #3", "#2; the sub-domain choice.", "#2 and the operator go for the write",
                     "#2 (merged) then capture R55 on the Mac"):
            issues = [issue(2, "closed"), issue(3), issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n" + line)]
            actions, _ = self.run_sweep(issues, pulls)
            self.assertEqual(actions, [], line)
        for line in ("#2", "#2 (LOT-002)", "- #2, #3", "#2 and #3"):  # refs, separators and a parenthesised note only
            issues = [issue(2, "closed"), issue(3, "closed"), issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n" + line)]
            actions, _ = self.run_sweep(issues, pulls)
            self.assertEqual([a["issue"] for a in actions], [50], line)

    def test_a_lot_with_an_all_closed_section_stays_blocked_while_its_plan_holds_it(self):
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        sec = "### Blocked by\n\n#1\n"
        cases = {
            "open plan dependency": (lots_of(md_row("001", 1), md_row("009", 9), md_row("002", 2, deps="001, 009")), [issue(9)]),
            "open capture": (self.lots, [issue(60, labels=["host: mac"], body="### Wanted by\n\n#2\n")]),
            "gate sentence": (lots_of(md_row("001", 1), md_row("002", 2, deps="all parsing lots")), []),
            "unknown lot": (lots_of(md_row("001", 1), md_row("002", 2, deps="001, 999")), []),
        }
        for why, (lots, extra) in cases.items():
            issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body=sec)] + extra
            actions, _ = hygiene.analyze(issues, pulls, lots, {}, NOW)
            self.assertEqual([a for a in actions if a["kind"] == "unblock"], [], why)
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"], body=sec)]
        actions, _ = self.run_sweep(issues, pulls + [pr(11, body="Closes #2", merged_at="2026-10-31T00:00:00Z")])
        self.assertEqual([a["kind"] for a in actions], ["close"])  # pending close: closed, not unblocked

    def test_a_blocker_written_in_parentheses_is_never_filler(self):
        pulls = [pr(10, body="Closes #2", merged_at="2026-10-30T00:00:00Z")]
        for line in ("#2 (waits for the operator)", "#2 (and the capture R55 on the Mac)", "(the operator's go) #2"):
            issues = [issue(2, "closed"), issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n" + line)]
            self.assertEqual(self.run_sweep(issues, pulls)[0], [], line)
        self.assertEqual(hygiene.refs_of("#2 (LOT-002)"), [2])  # a short id note, no space, stays a ref line

    def test_a_lot_whose_plan_dependency_was_dropped_is_not_unblocked_by_its_section(self):
        dep = issue(1, "closed")
        dep["state_reason"] = "not_planned"
        lots = lots_of(md_row("001", 1), md_row("002", 2, deps="001"))
        issues = [dep, issue(9, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n#9\n")]
        actions, _ = hygiene.analyze(issues, [pr(10, body="Closes #9", merged_at="2026-10-30T00:00:00Z")], lots, {}, NOW)
        self.assertEqual(actions, [])

    def test_an_open_pr_on_another_base_keeps_the_issue_blocked_without_a_report(self):
        stub = {**issue(12), "pull_request": {"merged_at": None}}
        issues = [stub, issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n#12\n")]
        actions, reports = self.run_sweep(issues, [])
        self.assertEqual(actions, [])
        self.assertFalse(any("#50" in r for r in reports), reports)

    def test_a_roadmap_tracker_may_carry_no_status(self):
        _, reports = self.run_sweep([issue(40, labels=["type: roadmap"]), issue(41, labels=["type: chore"])], [])
        self.assertFalse(any("#40" in r for r in reports))
        self.assertTrue(any("#41: no `status:` label" in r for r in reports))

    def test_apply_never_takes_ready_back_when_blocked_is_already_gone(self):
        calls = []

        def fake(method, path, fields=()):
            calls.append((method, path))
            if method == "DELETE" and path.endswith("status:%20blocked"):
                raise RuntimeError("404")
        reads = [{"state": "open", "labels": [{"name": "status: blocked"}]}, {"state": "open", "labels": [{"name": "status: ready"}]}]
        runs = [subprocess.CompletedProcess([], 0, stdout=json.dumps(x), stderr="") for x in reads]
        with mock.patch.object(hygiene.subprocess, "run", side_effect=runs), mock.patch.object(hygiene, "gh", fake), \
                contextlib.redirect_stdout(io.StringIO()):
            hygiene.apply([{"kind": "unblock", "issue": 2, "lot": "LOT-002", "pr": 10}])
        self.assertNotIn(("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/2/labels/status:%20ready"), calls)  # `ready` is its only status now

    def test_a_closed_unmerged_pr_on_another_base_is_reported(self):
        stub = {**issue(12, "closed"), "pull_request": {"merged_at": None}}
        issues = [stub, issue(50, labels=["type: bug", "status: blocked"], body="### Blocked by\n\n#12\n")]
        actions, reports = self.run_sweep(issues, [])
        self.assertEqual(actions, [])
        self.assertTrue(any("#50" in r and "#12" in r and "unmerged" in r for r in reports), reports)

    def test_a_lone_carriage_return_ends_the_section_like_the_harness(self):
        self.assertEqual(hygiene.blockers_of("### Blocked by\n#1\r### X\n#2"), ["#1"])

    def test_apply_takes_ready_back_when_blocked_cannot_be_removed(self):
        calls = []

        def fake(method, path, fields=()):
            calls.append((method, path))
            if method == "DELETE" and path.endswith("status:%20blocked"):
                raise RuntimeError("boom")
        got = subprocess.CompletedProcess([], 0, stdout=json.dumps({"state": "open", "labels": [{"name": "status: blocked"}, {"name": "status: ready"}]}), stderr="")
        first = subprocess.CompletedProcess([], 0, stdout=json.dumps({"state": "open", "labels": [{"name": "status: blocked"}]}), stderr="")
        out = io.StringIO()
        with mock.patch.object(hygiene.subprocess, "run", side_effect=[first, got]), mock.patch.object(hygiene, "gh", fake), \
                contextlib.redirect_stdout(out):
            hygiene.apply([{"kind": "unblock", "issue": 2, "lot": "LOT-002", "pr": 10}])
        self.assertEqual(calls[-1], ("DELETE", "repos/francoisgn/ios-app_swift_HFR/issues/2/labels/status:%20ready"))  # one status again
        self.assertNotIn(("POST", "repos/francoisgn/ios-app_swift_HFR/issues/2/comments"), calls)
        self.assertIn("FAILED", out.getvalue())

    def test_an_on_hold_issue_is_never_moved_by_the_sweep(self):
        pulls = [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")]
        for lb in (["status: on-hold"], ["status: on-hold", "status: blocked"], ["status: needs-decision", "status: blocked"]):
            issues = [issue(1, "closed"), issue(2, labels=lb, body="### Blocked by\n\n#1\n"),
                      issue(50, labels=["type: bug"] + lb, body="### Blocked by\n\n#1\n")]
            actions, reports = self.run_sweep(issues, pulls)
            self.assertEqual(actions, [], lb)
            if len(lb) > 1:
                self.assertTrue(any("#50: 2 labels on axis `status`" in r for r in reports), reports)

    def test_apply_never_unblocks_an_issue_that_holds_another_status_meanwhile(self):
        cur = {"state": "open", "labels": [{"name": "status: blocked"}, {"name": "status: on-hold"}]}
        calls, out = self._apply(cur, [{"kind": "unblock", "issue": 2, "lot": "LOT-002", "pr": 10}])
        self.assertEqual(calls, [])
        self.assertIn("skip (labels changed meanwhile)", out)

    def test_a_reopened_issue_is_not_closed_again(self):
        issues = [issue(1)]
        actions, reports = self.run_sweep(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")],
                                          {1: [{"body": "Done in #10 (merged as abc)", "created_at": "2026-10-30T01:00:00Z"}]})
        self.assertEqual(actions, [])
        self.assertTrue(any("reopened" in r for r in reports))

    def test_dependency_missing_from_the_plan_keeps_the_lot_blocked(self):
        lots = lots_of(md_row("001", 1), md_row("002", 2, deps="001, 999"))
        issues = [issue(1, "closed"), issue(2, labels=["status: blocked"])]
        actions, reports = hygiene.analyze(issues, [pr(10, body="Closes #1", merged_at="2026-10-30T00:00:00Z")], lots, {}, NOW)
        self.assertEqual(actions, [])
        self.assertTrue(any("LOT-999" in r for r in reports))

    def test_dependency_cell_parsing(self):
        self.assertEqual(hygiene.numeric_deps("030, ADR 0006"), None)
        self.assertEqual(hygiene.numeric_deps("#123"), None)
        self.assertEqual(hygiene.numeric_deps("—"), [])
        self.assertEqual(hygiene.numeric_deps("080, 043"), ["LOT-080", "LOT-043"])
        self.assertIsNone(hygiene.numeric_deps("all parsing lots"))


class ClassifyBlocked(unittest.TestCase):
    """#835 part 3: one proposed outcome per open `status: blocked` issue, from the tracker only."""
    def run_it(self, issues, comments=None):
        import classify_blocked
        lots = lots_of(md_row("001", 1), md_row("002", 2, deps="001"), md_row("003", 3, deps="001"))
        return {r["issue"]: r for r in classify_blocked.classify(issues, [], lots, comments or {}, {"M3": ["LOT-001", "LOT-002", "LOT-003"]})}

    def test_outcomes_from_the_blockers_found(self):
        rows = self.run_it([issue(1), issue(2, labels=["status: blocked"]), issue(3, labels=["status: blocked"]),
                            issue(50, labels=["status: blocked"], body="### Depends on\n\n- LOT-001 (#1)\n"),
                            issue(51, labels=["status: blocked"], body="nothing named"), issue(52, labels=["status: ready"])])
        self.assertEqual(rows[2]["outcome"], "blocked")
        self.assertEqual(rows[2]["blocked_by"], ["#1"])  # a bare `#n`, the only shape the sweep reads as closable
        self.assertEqual(rows[50]["outcome"], "blocked")
        self.assertEqual(rows[51]["outcome"], "needs-decision")
        self.assertNotIn(52, rows)
        rows = self.run_it([issue(1, "closed"), issue(2, labels=["status: blocked"])])
        self.assertEqual((rows[2]["outcome"], rows[2]["milestone"]), ("ready", "M3"))

    def test_a_dependency_closed_not_planned_is_a_question(self):
        dep = issue(1, "closed")
        dep["state_reason"] = "not_planned"
        rows = self.run_it([dep, issue(2, labels=["status: blocked"])])
        self.assertEqual(rows[2]["outcome"], "needs-decision")
        self.assertIn("#1 (closed not_planned)", rows[2]["question"])

    def test_a_free_text_line_of_the_section_is_never_dropped(self):
        body = "### Blocked by\n\n#1\nThe capture issue must land first.\n"
        rows = self.run_it([issue(1, "closed"), issue(70, labels=["status: blocked"], body=body)])
        self.assertEqual(rows[70]["outcome"], "needs-decision")
        self.assertIn("The capture issue must land first.", rows[70]["question"])
        rows = self.run_it([issue(1), issue(70, labels=["status: blocked"], body=body)])
        self.assertEqual(rows[70]["outcome"], "blocked")
        self.assertEqual(rows[70]["blocked_by"], ["#1", "The capture issue must land first."])  # bare `#n`: what the sweep reads

    def test_free_text_sharing_a_line_with_a_ref_is_never_dropped(self):
        for line in ("#1; the sub-domain choice.", "#1 and the operator go for the write", "- LOT-001 then the Mac capture of R55"):
            body = "### Blocked by\n\n" + line + "\n"
            rows = self.run_it([issue(1, "closed"), issue(70, labels=["status: blocked"], body=body)])
            self.assertEqual(rows[70]["outcome"], "needs-decision", line)
            rows = self.run_it([issue(1), issue(70, labels=["status: blocked"], body=body)])
            self.assertEqual(rows[70]["outcome"], "blocked", line)
            self.assertIn(line.lstrip("- "), rows[70]["blocked_by"], line)  # kept, so the sweep never unblocks on #1 alone
        for line in ("dependencies not done: LOT-001 (#1)", "none: every dependency is merged (unblocked 2026-10-29)", "#1 (LOT-001)"):
            rows = self.run_it([issue(1, "closed"), issue(2, labels=["status: blocked"], body="### Blocked by\n\n" + line + "\n")])
            self.assertEqual(rows[2]["outcome"], "ready", line)  # LOT-002 waits on LOT-001; generated lines and bare refs say nothing more

    def test_classify_never_proposes_a_status_for_an_issue_a_decision_holds(self):
        for held in ("status: on-hold", "status: needs-decision"):
            rows = self.run_it([issue(1, "closed"), issue(2, labels=["status: blocked", held], body="### Blocked by\n\n#1\n")])
            self.assertNotIn(2, rows, held)

    @mock.patch.object(m5, "M5_OPEN", False)
    def test_m5_items_are_on_hold_with_the_decision_and_the_plan_says_what_to_write(self):
        import classify_blocked
        rows = self.run_it([issue(1), issue(60, labels=["status: blocked"]) | {"title": "[SwiftHFR] M5: a new idea"}])
        self.assertEqual(rows[60]["outcome"], "on-hold")
        self.assertIn("/issues/379", rows[60]["link"])
        plan = classify_blocked.plan(list(rows.values()))
        self.assertEqual({p["issue"]: p["to"] for p in plan}, {60: "status: on-hold"})
        self.assertIn("M5_OPEN", plan[0]["decision"]["sentence"])
        md = classify_blocked.markdown(list(rows.values()))
        self.assertIn("`on-hold` 1", md)


class ClassifyKeepsEveryBlocker(unittest.TestCase):
    """#1214: the dry-run plan keeps every unresolved blocker and writes references that stay true once pasted."""

    U = "https://github.com/francoisgn/ios-app_swift_HFR/issues/1007"
    FOOTER = "\n---\n_Generated by [Claude Code](https://claude.ai/code)_\n"

    def rows(self, *issues):
        import classify_blocked
        return {r["issue"]: r for r in classify_blocked.classify(list(issues), [], [], {}, {})}

    def test_an_unmapped_number_under_depends_on_keeps_the_issue_blocked(self):
        for deps in ("- #28\n", "- #255\n- #28\n"):
            row = self.rows(issue(70, labels=["status: blocked"], body=COPY + "### Depends on\n\n" + deps), issue(220, "closed"))[70]
            self.assertEqual((row["outcome"], row.get("blocked_by")), ("blocked", ["ezzz/HFRnow#28"]), deps)

    def test_a_descriptive_link_of_an_issue_read_by_hand_is_never_dropped(self):
        line = f"[the operator picks the signing team]({self.U})"
        body = f"### Blocked by\n\n- {line}\n" + self.FOOTER
        kept = line + " #1007"
        row = self.rows(issue(74, labels=["status: blocked"], body=body), issue(1007, "closed"))[74]  # 74 is in NOTES
        self.assertEqual(row["outcome"], "needs-decision")
        self.assertIn(kept, row["question"])
        self.assertNotIn("Generated by", row["question"])
        row = self.rows(issue(74, labels=["status: blocked"], body=body), issue(1007))[74]
        self.assertEqual((row["outcome"], row["blocked_by"]), ("blocked", ["#1007", kept]))

    def test_the_question_of_an_asked_issue_keeps_the_line(self):
        line = f"[the operator's call]({self.U}#issuecomment-1)"
        for n in (227, 282, 449):  # ASK; 227 is in NOTES too
            row = self.rows(issue(n, labels=["status: blocked"], body=f"### Blocked by\n\n- {line}\n" + self.FOOTER))[n]
            self.assertEqual(row["outcome"], "needs-decision", n)
            self.assertIn(line, row["question"], n)
            self.assertNotIn("Generated by", row["question"], n)

    def test_a_plain_line_of_an_issue_read_by_hand_is_never_dropped(self):
        for line in ("The operator's go on the new process", "other/repo#3"):
            body = f"### Blocked by\n\n- #220\n- {line}\n" + self.FOOTER
            issues = [issue(271, labels=["status: blocked"], body=body), issue(220, "closed"), issue(262, "closed")]
            row = self.rows(*issues)[271]  # 271 is in EXTRA_REFS
            self.assertEqual(row["outcome"], "needs-decision", line)
            self.assertIn(line, row["question"])
            row = self.rows(issues[0], issue(220), issues[2])[271]
            self.assertEqual((row["outcome"], row["blocked_by"]), ("blocked", ["#220", line]))

    def test_a_note_that_names_a_ref_hides_no_unmapped_number_and_no_url(self):
        for line in ("#220 (LOT-057, ezzz/HFRnow#28)", "#220 (see #12, https://example.com/decision)"):
            body = f"### Blocked by\n\n- #220\n- {line}\n"
            for n in (70, 271):  # 271 is read by hand
                issues = [issue(n, labels=["status: blocked"], body=body)] + [issue(x, "closed") for x in (12, 220, 262)]
                row = self.rows(*issues)[n]
                self.assertEqual(row["outcome"], "needs-decision", (n, line))
                self.assertIn(line, row["question"], (n, line))

    def test_a_number_under_both_sections_is_written_once(self):
        body = COPY + "### Blocked by\n\n- #28\n\n### Depends on\n\n- #28\n"
        self.assertEqual(self.rows(issue(70, labels=["status: blocked"], body=body))[70]["blocked_by"], ["ezzz/HFRnow#28"])

    def test_the_depends_on_of_a_lot_is_its_row_of_lots_json(self):
        import classify_blocked
        lots = [{"lot": "LOT-900", "issue": 70, "deps": "—", "module": "HFRClient", "diff": "easy", "sec": "x", "sub": None,
                 "scope": "x", "star": False, "model": "x", "audit": "x", "prio": "—"}]
        body = "### Depends on\n\n- ezzz/HFRnow#28\n\n### Blocked by\n\n- #220\n"
        issues = [issue(70, labels=["status: blocked"], body=body), issue(220, "closed")]
        row, = classify_blocked.classify(issues, [], lots, {}, {})
        self.assertEqual(row["outcome"], "ready")

    def test_the_table_names_each_blocker_with_its_title(self):
        import classify_blocked
        rows = self.rows(issue(1), issue(70, labels=["status: blocked"], body="### Blocked by\n\n- #1\n"))
        self.assertIn(f"{issue_refs.REPO}#1 (t1)", classify_blocked.markdown(list(rows.values())))

    def test_the_sweep_does_not_read_the_attribution_footer_as_a_blocker(self):
        body = "### Blocked by\n\n- #220\n" + self.FOOTER
        self.assertEqual(hygiene.blockers_of(body), ["#220"])
        issues = [issue(70, labels=["status: blocked"], body=body), issue(220, "closed")]
        actions, _ = hygiene.analyze(issues, [pr(910, body="Closes #220", merged_at="2026-10-30T00:00:00Z")], [], {}, NOW)
        self.assertEqual([a["issue"] for a in actions if a["kind"] == "unblock"], [70])
        self.assertIsNone(hygiene.blockers_of("### Blocked by\n" + self.FOOTER))  # a footer alone names no blocker

    def test_a_copy_with_lone_carriage_returns_is_still_a_copy(self):
        body = ("New text.\n\n" + COPY + "### Blocked by\n\n- #255\n").replace("\n", "\r")
        self.assertTrue(issue_refs.copied(body))
        issues = [issue(271, labels=["status: blocked"], body=body), issue(220, "closed")]
        actions, _ = hygiene.analyze(issues, [pr(1520, body="Closes #220", merged_at="2026-10-30T00:00:00Z")], [], {}, NOW)
        self.assertEqual([a for a in actions if a["kind"] == "unblock"], [])

    def test_the_plan_and_the_table_write_qualified_references(self):
        import classify_blocked
        repo = issue_refs.REPO
        rows = self.rows(issue(1), issue(70, labels=["status: blocked"], body="### Blocked by\n\n- #1 and the operator's go\n"),
                         issue(262, labels=["status: blocked"]), issue(282, labels=["status: blocked"]))
        plan = {p["issue"]: p for p in classify_blocked.plan(list(rows.values()))}
        self.assertEqual(plan[70]["blocked_by"], [f"{repo}#1", f"{repo}#1 and the operator's go"])
        self.assertIn(f"({repo}#261)", plan[262]["decision"]["sentence"])
        self.assertIn(f"{repo}#282", plan[282]["question"])
        md = classify_blocked.markdown(list(rows.values()))
        for text in (md, json.dumps(plan)):
            self.assertIsNone(re.search(r"(?<![\w/])#\d", text), text)
        # pasted below a copy notice, the lines still name the same issues
        pasted = COPY + "### Blocked by\n\n" + "".join(f"- {x}\n" for x in plan[70]["blocked_by"])
        self.assertEqual(hygiene.blockers_of(pasted), ["#1", "#1 and the operator's go"])


class ProgressSlide(unittest.TestCase):
    def test_audit_is_lot_000_to_005_and_other_lots_take_their_milestone(self):
        self.assertEqual(progress.step_of_lot("LOT-000"), "Audit")
        self.assertEqual(progress.step_of_lot("LOT-005"), "Audit")
        self.assertEqual(progress.step_of_lot("LOT-080"), "M1")
        self.assertEqual(progress.step_of_lot(next(iter(sorted(generate.M5)))), "M5")

    def test_a_pr_goes_to_the_step_of_the_first_lot_of_its_title_then_its_body_else_infra(self):
        self.assertEqual(progress.step_of_pr({"title": "LOT-080: app target", "body": "LOT-137"}), "M1")
        self.assertEqual(progress.step_of_pr({"title": "docs: fix a typo", "body": "Refs LOT-080"}), "M1")
        self.assertEqual(progress.step_of_pr({"title": "chore: ci", "body": "Direct-PR"}), progress.OTHER)
        self.assertEqual(progress.step_of_pr({"title": "LOT-999: unknown lot", "body": ""}), progress.OTHER)

    def test_a_blocked_lot_whose_lot_dependencies_are_all_done_needs_a_human_not_other_lots(self):
        r = next(r for l, r in generate.rows.items() if generate.deps(r))
        lot = r["lot"]
        with mock.patch.object(generate, "CAPTURE", {}), mock.patch.object(generate, "CLOSED", set()):
            with mock.patch.object(generate, "miss0", lambda row: ["LOT-X"]):
                self.assertEqual(progress.bucket(lot, {"status: blocked"}), "blocked")
            with mock.patch.object(generate, "miss0", lambda row: []):
                self.assertEqual(progress.bucket(lot, {"status: blocked"}), "human")

    def test_an_on_hold_lot_counts_in_its_own_bucket_neither_blocked_nor_ready(self):
        r = next(r for l, r in generate.rows.items() if generate.deps(r))
        lot = r["lot"]
        with mock.patch.object(generate, "CAPTURE", {}), mock.patch.object(generate, "CLOSED", set()), \
                mock.patch.object(generate, "CLAIMED", set()), mock.patch.object(generate, "PRS", {}):
            for miss in (["LOT-X"], []):
                with mock.patch.object(generate, "miss0", lambda row, miss=miss: miss):
                    self.assertEqual(progress.bucket(lot, {"status: on-hold"}), "hold")
                    self.assertEqual(progress.bucket(lot, {"status: on-hold", "host: mac", "priority: low"}), "hold")
            self.assertEqual(progress.bucket(lot, {"status: needs-decision"}), "human")
        self.assertIn("hold", progress.BUCKETS)
        for table in (progress.BUCKET_COLORS, progress.BUCKET_NAMES, progress.SHORT_BUCKET):
            self.assertEqual(set(table), set(progress.BUCKETS))

    def test_a_pr_naming_an_unknown_lot_then_a_known_one_goes_to_the_known_step(self):
        self.assertEqual(progress.step_of_pr({"title": "LOT-999 / LOT-080", "body": ""}), "M1")

    def test_data_bins_by_utc_day_then_week_and_never_drops_a_late_day(self):
        pulls = [{"merged_at": "2026-11-07T01:00:00Z", "title": "LOT-080", "body": ""}, {"merged_at": "2026-11-05T10:00:00Z", "title": "ci", "body": ""}]
        d = progress.data(pulls, [], per_day={"2026-11-05": 2, "2026-11-06": 1}, today=date(2026, 11, 6))  # a PR dated after "today"
        self.assertFalse(d["weekly"])
        self.assertEqual(list(d["bins"]), ["2026-11-05", "2026-11-06", "2026-11-07"])
        self.assertEqual(d["bins"]["2026-11-07"], {"M1": 1})
        self.assertEqual(d["cum"][-1], ("2026-11-07", 3))  # cumulative up to the latest day seen
        old = [{"merged_at": "2026-09-30T10:00:00Z", "title": "ci", "body": ""}]  # a Wednesday: its bin is the Monday before
        w = progress.data(old, [], per_day={"2026-09-30": 1}, today=date(2026, 11, 6))
        self.assertTrue(w["weekly"])
        self.assertEqual(next(iter(w["bins"])), "2026-09-28")
        self.assertEqual(w["bins"]["2026-09-28"], {progress.OTHER: 1})

    def test_data_without_commits_or_prs_does_not_crash_and_the_charts_say_so(self):
        d = progress.data([], [], per_day={}, today=date(2026, 11, 6))
        self.assertEqual((d["cum"], d["bins"]), ([], {}))
        self.assertIn("Aucun commit", progress._line_chart(d["cum"]))
        self.assertIn("Aucune PR", progress._stacked(d["bins"], d["weekly"]))
        self.assertIn("0 %", progress._donut("M5", {}))  # zero lots in a step

    def test_a_lot_closed_not_planned_is_left_out_of_its_step(self):
        lot = "LOT-087"
        i = {"number": generate.rows[lot]["issue"], "state": "closed", "state_reason": "not_planned", "labels": []}
        before = sum(progress.data([], [], per_day={}, today=date(2026, 11, 6))["steps"][progress.step_of_lot(lot)].values())
        after = sum(progress.data([], [i], per_day={}, today=date(2026, 11, 6))["steps"][progress.step_of_lot(lot)].values())
        self.assertEqual(after, before - 1)

    def test_a_lot_counts_in_exactly_one_bucket_by_priority(self):
        m4_app = next(l for l in sorted(generate.M4) if generate.rows[l]["module"] == "App")  # not coded by the cloud yet
        m2_app = next(l for l in sorted(generate.M2) if generate.rows[l]["module"] == "App")  # the cloud codes these (2026-11-05)
        n4, n2 = generate.rows[m4_app]["issue"], generate.rows[m2_app]["issue"]
        quiet = (mock.patch.object(generate, "CLOSED", set()), mock.patch.object(generate, "CAPTURE", {}),
                 mock.patch.object(generate, "CLAIMED", set()), mock.patch.object(generate, "PRS", {}))
        with quiet[0], quiet[1], quiet[2], quiet[3]:
            self.assertEqual(progress.bucket(m4_app, {"host: mac"}), "mac")
            self.assertEqual(progress.bucket(m2_app, {"host: mac"}), "ready")  # a host: mac App lot of M2 the cloud can code
            self.assertEqual(progress.bucket(m4_app, set()), "ready")
            self.assertEqual(progress.bucket(m4_app, {"priority: low"}), "low")
            self.assertEqual(progress.bucket(m4_app, {"priority: low", "host: mac"}), "mac")  # mac outranks low
            self.assertEqual(progress.bucket(m4_app, {"status: needs-triage", "host: mac"}), "human")  # human outranks mac
            with mock.patch.object(generate, "CAPTURE", {n4: "#1"}):
                self.assertEqual(progress.bucket(m4_app, set()), "mac")  # a capture is Mac-only work
            with mock.patch.object(generate, "CLAIMED", {n4}):
                self.assertEqual(progress.bucket(m4_app, {"host: mac", "status: blocked"}), "progress")  # claimed: never macOS nor ready
            with mock.patch.object(generate, "PRS", {m2_app: (1, "review", "Opus")}):
                self.assertEqual(progress.bucket(m2_app, {"host: mac"}), "progress")  # an open PR names the lot
        with mock.patch.object(generate, "CLOSED", {n2}), mock.patch.object(generate, "CLAIMED", {n2}):
            self.assertEqual(progress.bucket(m2_app, {"status: blocked", "host: mac"}), "done")  # done outranks everything


class FoldFragmentsTest(unittest.TestCase):
    """hygiene.py reports pending docs fragments (dry-run) and folds them only with --apply (#612)."""

    def layout(self):
        import shutil
        import tempfile
        tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        repo = Path(__file__).resolve().parents[2]
        for rel in ("docs/CHANGELOG-LEGACY.md", "docs/migration/GAP-LEGACY-VS-SWIFT.md"):
            (tmp / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(repo / rel, tmp / rel)
        lay = hygiene.docs_fold.Layout(tmp)
        lay.changelog_dir.mkdir()
        lay.gap_dir.mkdir()
        return lay

    def test_ledger_report_is_a_dry_run(self):
        lay = self.layout()
        self.assertEqual(hygiene.ledger_pending([], lay), ["ledger: none pending"])
        ok = {"number": 5, "body": "Closes #9\n\n### Ledger\n\n```changelog\n| T | Résumé. | LOT-9 | preuve |\n```\n"}
        before = lay.changelog.read_text(encoding="utf-8")
        self.assertIn("1 pending (#5)", hygiene.ledger_pending([ok], lay)[0])
        self.assertEqual(lay.changelog.read_text(encoding="utf-8"), before)
        out = hygiene.ledger_pending([{"number": 6, "body": "### Ledger\n\nprose"}], lay)
        self.assertIn("0 foldable, 1 refused", out[0])
        self.assertIn("PR #6 refused", out[1])
        with mock.patch.object(hygiene.docs_ledger, "fetch_pending", side_effect=hygiene.docs_ledger.LedgerError("gh down")):
            self.assertEqual(hygiene.ledger_pending(None, lay), ["ledger: cannot report: gh down"])

    def test_dry_run_reports_and_apply_folds(self):
        lay = self.layout()
        self.assertEqual(hygiene.fold_fragments(False, lay), ["docs fragments: none pending"])
        (lay.changelog_dir / "9999.md").write_text("| T | Résumé. | LOT-9 | preuve |\n", encoding="utf-8")
        before = lay.changelog.read_text(encoding="utf-8")
        out = hygiene.fold_fragments(False, lay)
        self.assertIn("1 pending (9999.md)", out[0])
        self.assertEqual(lay.changelog.read_text(encoding="utf-8"), before)
        self.assertIn("folded 1", hygiene.fold_fragments(True, lay)[0])
        self.assertIn("| 9999 | T |", lay.changelog.read_text(encoding="utf-8"))
        self.assertFalse((lay.changelog_dir / "9999.md").exists())

    def test_stale_tallies_do_not_block_apply(self):
        lay = self.layout()
        hygiene.docs_fold.fold(lay)  # baseline: the committed file may itself carry stale tallies (direct edits of other PRs)
        text = lay.gap.read_text(encoding="utf-8")
        total = re.search(r"^\| \*\*Total\*\* \| \*\*\d+\*\* \|$", text, re.M).group(0)  # whatever the committed total is
        stale = "| **Total** | **1** |"
        self.assertNotEqual(total, stale)
        lay.gap.write_text(text.replace(total, stale), encoding="utf-8")
        (lay.changelog_dir / "9999.md").write_text("| T | Résumé. | LOT-9 | preuve |\n", encoding="utf-8")
        self.assertIn("folded 1", hygiene.fold_fragments(True, lay)[0])
        self.assertEqual(lay.gap.read_text(encoding="utf-8"), text)  # the fold restored the generated total

    def test_duplicate_fragment_numbers_are_reported_not_raised(self):
        lay = self.layout()
        for n in ("7.md", "007.md"):
            (lay.changelog_dir / n).write_text("| T | Résumé. | LOT-9 | preuve |\n", encoding="utf-8")
        self.assertIn("NOT foldable", hygiene.fold_fragments(True, lay)[0])

    def test_duplicate_row_in_a_shared_file_blocks_apply(self):
        lay = self.layout()
        text = lay.gap.read_text(encoding="utf-8")
        first = next(l for l in text.split("\n") if l.startswith("| GAP-001 |"))
        lay.gap.write_text(text.replace(first, first + "\n" + first), encoding="utf-8")  # GAP-001 twice
        (lay.changelog_dir / "9999.md").write_text("| T | Résumé. | LOT-9 | preuve |\n", encoding="utf-8")
        self.assertIn("NOT foldable", hygiene.fold_fragments(True, lay)[0])
        self.assertTrue((lay.changelog_dir / "9999.md").exists(), "no fragment removed while a duplicate remains")

    def test_malformed_fragment_is_reported_not_folded(self):
        lay = self.layout()
        (lay.gap_dir / "GAP-9999.md").write_text("not a fragment\n", encoding="utf-8")
        out = hygiene.fold_fragments(True, lay)
        self.assertIn("NOT foldable", out[0])
        self.assertTrue((lay.gap_dir / "GAP-9999.md").exists())


class WeeklyCounts(unittest.TestCase):
    def test_gap_total_is_read_from_the_counts_table_only(self):
        text = ("| Gap | Rows |\n|---|---|\n| **Total** | **9** |\n\n## Counts\n\n| Gap | Rows |\n|---|---|\n| same | 39 |\n"
                "| **Total** | **172** |\n\n## Convergence notes\n\n| **Total** | **1** |\n")
        self.assertEqual(counts.gap_total(text), 172)
        with self.assertRaises(ValueError):
            counts.gap_total("## Counts\n\n| same | 3 |\n")
        real = (ROADMAP.parent.parent / "docs" / "migration" / "GAP-LEGACY-VS-SWIFT.md").read_text(encoding="utf-8")
        self.assertGreater(counts.gap_total(real), 0)

    def test_changelog_counts_numbered_rows_not_header_separator_or_prose(self):
        text = "Intro | with a pipe\n\n| # | Section | Résumé |\n|---|---|---|\n| 1 | T | a |\n| 2 | UX | b |\n| 31 | T | c |\n|x| y |\n"
        self.assertEqual(counts.changelog_rows(text), 3)
        self.assertEqual(counts.changelog_rows(""), 0)

    def test_ci_count_at_the_api_cap_is_written_with_a_plus(self):
        self.assertEqual(counts.fmt_ci(216), "216")
        self.assertEqual(counts.fmt_ci(2499), "2\u202f499")
        self.assertEqual(counts.fmt_ci(2500), "2\u202f500+")
        self.assertEqual(counts.fmt_ci(10, cap=10), "10+")

    def test_state_older_than_six_hours_is_refused(self):
        now = datetime(2026, 11, 10, 12, 0, tzinfo=timezone.utc)
        self.assertLess(counts.state_age_hours("2026-11-10 07:00 UTC", now), counts.STATE_MAX_AGE_H)
        self.assertGreater(counts.state_age_hours("2026-11-02 10:05 UTC", now), counts.STATE_MAX_AGE_H)
        self.assertEqual(counts.state_age_hours("", now), float("inf"))

    def test_daily_groups_never_count_the_credit_label_as_feedback(self):
        iss = [issue(1, labels=["beta-test finding"]), issue(2, "closed", labels=["beta-test finding"]),
               issue(3, labels=["moust4ki aka bybifok finding"]), {**issue(4), "title": "[Legacy 4.0.x] fix"},
               issue(5, labels=["origin: legacy-evolution"])]
        g = counts.daily_groups(iss)
        self.assertEqual([i["number"] for i in g["feedback"]], [1, 2])
        self.assertEqual(counts.open_closed(g["feedback"]), (1, 1))
        self.assertEqual([i["number"] for i in g["current"]], [4])
        self.assertEqual([i["number"] for i in g["backport"]], [5])

    def test_titles_on_slides_never_say_legacy(self):
        t = counts.clean_title("[SwiftHFR] Poll: results with a confirmation, as legacy 4.0.x (M4)")
        self.assertEqual(t, "Poll: results with a confirmation")
        self.assertEqual(counts.clean_title("[SwiftHFR] Legacy reference is behind"), "App courante reference is behind")
        self.assertNotIn("legacy", counts.clean_title("[SwiftHFR] MP badge where legacy (correct) shows 6").lower())
        self.assertEqual(counts.clean_title("[SwiftHFR] iPad split (bug report)"), "iPad split")

    def test_marketing_version(self):
        self.assertEqual(counts.marketing_version("MARKETING_VERSION = 5.0;\n MARKETING_VERSION = 5.0;"), "5.0")
        self.assertEqual(counts.marketing_version(""), "?")

    def test_build_refuses_a_stale_saved_state(self):
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "state.json"
            f.write_text(json.dumps({"generated_at": "2026-11-02 10:05 UTC"}))
            r = subprocess.run([sys.executable, str(ROADMAP / "weekly" / "build.py"), d, "--state", str(f)], capture_output=True, text=True)
            self.assertNotEqual(r.returncode, 0)
            self.assertIn("6 h", r.stderr)

    def test_dropped_lots_are_the_not_planned_and_duplicate_closures(self):
        iss = [issue(1, "closed"), {**issue(2, "closed"), "state_reason": "not_planned"}, {**issue(3, "closed"), "state_reason": "duplicate"},
               {**issue(4, "closed"), "state_reason": "completed"}, issue(5)]
        self.assertEqual(counts.dropped_issues(iss), {2, 3})

    def test_dropped_lots_leave_the_planned_count_and_every_milestone(self):
        rows = {"LOT-001": {"issue": 1}, "LOT-002": {"issue": 2}, "LOT-003": {"issue": 3}}
        self.assertEqual(counts.live_lots(rows, rows, {2}), {"LOT-001", "LOT-003"})
        self.assertEqual(counts.live_lots({"LOT-002"}, rows, {2}), set())
        self.assertEqual(len(counts.live_lots(rows, rows, set())), 3)

    def with_dropped(self, *lots):
        """build with the real lots, nothing done, and these lots' issues dropped (issue 784: every slide must agree)."""
        import build
        stack = contextlib.ExitStack()
        stack.enter_context(mock.patch.object(build, "G", generate))
        stack.enter_context(mock.patch.object(generate, "done", return_value=False))
        stack.enter_context(mock.patch.object(build, "DROPPED", {generate.rows[l]["issue"] for l in lots}))
        self.addCleanup(stack.close)
        return build

    def test_ms_lots_filters_the_dropped_lots(self):
        build = self.with_dropped("LOT-110")
        self.assertNotIn("LOT-110", build.ms_lots()["M5"])
        self.assertEqual(len(build.ms_lots()["M5"]), len(generate.M5) - 1)

    def test_tile_status_counts_live_lots_only(self):
        build = self.with_dropped("LOT-110")
        self.assertIn("0 / 4 lots", build.tile_status([110, 112, 148, 149, 145]))
        build = self.with_dropped()
        with mock.patch.object(generate, "done", return_value=True):
            self.assertIn("✓ 5 lots", build.tile_status([110, 112, 148, 149, 145]))

    def test_m5_slide_counts_and_lists_no_dropped_lot(self):
        build = self.with_dropped()
        mk = lambda l, **kw: {"number": generate.rows[l]["issue"], "state": "open", "labels": [], "title": f"{l}: Page navigator",
                              "created_at": "2026-11-01T00:00:00Z", **kw}
        stack = contextlib.ExitStack()
        stack.enter_context(mock.patch.object(build, "progress", progress))
        self.addCleanup(stack.close)
        live = mk("LOT-110")
        dropped = mk("LOT-112", state="closed", state_reason="not_planned", closed_at="2026-11-02T00:00:00Z")
        d = build.gather_892([live, dropped], "2026-11-08T23:59:59Z")
        self.assertEqual(d["m5"]["total"], 1)
        self.assertEqual(d["m5"]["cats"], {"navigation": [(build.lot_label("LOT-110"), False)]})

    def test_m5_slide_skips_feat_intake_issues_that_their_lot_already_shows(self):
        mk = lambda n, title, **kw: {"number": n, "state": "open", "labels": [], "title": title, "created_at": "2026-11-01T00:00:00Z", **kw}
        lot = mk(generate.rows["LOT-177"]["issue"], "LOT-177: Uniform swipe set in every list (FEAT-008) (M5)")
        feat = mk(9152, "FEAT-008: Uniform swipes", state="closed", state_reason="completed", closed_at="2026-11-02T00:00:00Z")
        build, d = self.gather([lot, feat])
        self.assertEqual((d["m5"]["total"], d["m5"]["done"]), (1, 0))  # the lot only; the closed intake issue adds nothing
        self.assertEqual(sum(d["m5"]["axes"].values()), 1)
        self.assertEqual(d["outside"]["total"], 0)  # the intake issue still has a milestone (M5): not outside


    def test_generate_reads_the_state_named_by_roadmap_state(self):
        import tempfile
        lot = next(iter(sorted(generate.rows)))
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "state.json"
            f.write_text(json.dumps({"closed": [generate.rows[lot]["issue"]], "ready": [], "claimed": [], "external": [], "prs": {},
                                     "merged_pr": {}, "capture": {}, "generated_at": "2026-11-10 22:00 UTC"}))
            code = f"import generate as G; print(G.GENERATED_AT, G.done({lot!r}), len(G.CLOSED))"
            r = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=ROADMAP,
                               env={**__import__("os").environ, "ROADMAP_STATE": str(f)})
            self.assertEqual(r.stdout.split(), ["2026-11-10", "22:00", "UTC", "True", "1"], r.stderr)

    def test_done_counts_agree_in_number(self):
        import build
        self.assertEqual([build.faites(n) for n in (0, 1, 2)], ["faite", "faite", "faites"])
        D = {"m5": {"cats": {"MP": [("MP à plusieurs", True)]}, "axes": {a: 0 for a in counts.AXES} | {"MP": 1}, "total": 37, "done": 1},
             "outside": {"open": [], "kinds": {}}}
        self.assertIn("1 faite sur 37", build.slide_m5(D))

    def test_m5_band_is_hidden_without_an_open_issue_outside_every_milestone(self):
        import build
        D = {"m5": {"cats": {"MP": [("MP à plusieurs", False)]}, "axes": {a: 0 for a in counts.AXES} | {"MP": 1}, "total": 1, "done": 0},
             "outside": {"open": [], "kinds": {}}}
        self.assertNotIn("Issues hors jalon", build.slide_m5(D))
        D["outside"] = {"open": [(907, "Backup restore test")], "kinds": {"chore": 1}}
        out = build.slide_m5(D)
        self.assertIn("Issues hors jalon", out)
        self.assertIn("#907", out)

    def test_closing_reason_maps_comments_to_short_french_categories(self):
        r = counts.closing_reason
        self.assertEqual(r(["Not planned: superseded by #1834 (operator decision)"]), "remplacé par #1834")
        self.assertEqual(r(["Not a regression. The snow falls only"]), "pas une régression")
        self.assertEqual(r(["Closed as not reproduced"]), "non reproduit")
        self.assertEqual(r(["SDK investigation: Apple offers no API"]), "limite du système")
        self.assertEqual(r(["Operator decision: keep"]), "décision de l'opérateur")
        self.assertEqual(r([]), "décision de l'opérateur")

    def test_closing_reason_reads_the_follow_up_of_a_reversed_cancellation(self):
        last = "**Operator decision, 2026-12-09:** the 2026-12-07 cancellation is reversed. Follow-up: #1830."
        self.assertEqual(counts.closing_reason(["older", last]), "remplacé par #1830")
        self.assertEqual(counts.closing_reason(["Reopened as #12"]), "remplacé par #12")
        self.assertEqual(counts.closing_reason(["Moved to #7"]), "remplacé par #7")

    def test_feedback_data_baseline_arithmetic_set_aside_rule_and_failing_comments(self):
        import build
        mk = lambda n, created, state="open", reason=None, closed=None: {
            "number": n, "title": f"[SwiftHFR] Thing {n}", "state": state, "state_reason": reason, "created_at": created,
            "closed_at": closed, "labels": [{"name": "beta-test finding"}]}
        end = "2026-12-07T23:59:59Z"
        iss = [mk(1, "2026-12-01T00:00:00Z"),                                                          # open then and now
               mk(2, "2026-12-01T00:00:00Z", "closed", "completed", "2026-12-09T00:00:00Z"),           # open then, done now
               mk(3, "2026-12-01T00:00:00Z", "closed", "not_planned", "2026-12-08T00:00:00Z"),         # open then, set aside now
               mk(4, "2026-12-01T00:00:00Z", "closed", "not_planned", "2026-12-02T00:00:00Z"),         # set aside before the baseline
               mk(5, "2026-12-09T00:00:00Z"),                                                          # created since
               mk(6, "2026-12-01T00:00:00Z", "closed", "duplicate", "2026-12-02T00:00:00Z")]           # not feedback, not set aside
        def boom(n):
            raise RuntimeError("network")
        d = build.feedback_data(iss, end, comments=boom)
        self.assertEqual(d["now"], {"ouvert": 2, "fait": 1, "écarté": 2})
        self.assertEqual(d["then"], {"ouvert": 3, "écarté": 1})
        self.assertEqual((d["total"], d["total_then"]), (5, 4))
        self.assertEqual([a[0] for a in d["aside"]], [4, 3])
        self.assertTrue(all(a[2] == "décision de l'opérateur" for a in d["aside"]))
        self.assertEqual([o[0] for o in d["open"]], [5, 1])

    def test_parity_work_takes_the_newest_pr_of_an_issue(self):
        import build
        issues = [{"number": 979, "title": "[SwiftHFR] Reader CSS", "state": "open", "labels": [{"name": "status: claimed"}]}]
        prs = [{"number": 10, "body": "Refs #979", "state": "closed", "merged_at": "2026-12-01T00:00:00Z"},
               {"number": 20, "body": "Closes #979", "state": "open", "merged_at": None},
               {"number": 30, "body": "mentions #9790 only", "state": "open", "merged_at": None}]
        r = build.parity_work(issues, prs)
        self.assertEqual((r[0]["n"], r[0]["status"], r[0]["pr"]), (979, "réclamé", (20, "ouverte")))

    def test_gap_classes_merge_the_engine_only_row_and_skip_the_total(self):
        txt = "## Counts\n\n| Gap | Rows |\n|---|---|\n| same | 2 |\n| ported with changes | 3 |\n| ported with changes (engine only) | 1 |\n| **Total** | **6** |\n"
        self.assertEqual(counts.gap_classes(txt), [("identique", 2), ("porté avec changements", 4)])

    def test_experimental_slide_lists_exactly_the_options_of_the_swift_enum(self):
        import build
        self.assertEqual([k for k, *_ in build.EXPERIMENTAL], [c for c, _ in build.experimental_cases()])
        self.assertTrue(all(kind for *_, kind in build.EXPERIMENTAL))
        out = build.slide_experimental({"captures": {"searchTab": "assets/x.png"}})
        for n in (531, 579, 540, 537, 919, 958):  # the enum's ezzz/HFRnow numbers, as issues of this repository
            self.assertIn(f"<u>#{n}</u>", out)
        self.assertIn('src="assets/x.png"', out)
        self.assertIn('<div class="ph cap"><img src="assets/x.png"', out)  # a capture: unframed
        self.assertIn('<div class="ph">', out)  # a screen plan keeps the phone frame
        # a capture may be a crop zoomed on the feature: drawn whole, never cut to the phone shape or its corners
        self.assertRegex(build.CSS, r'\.ph\.cap\{[^}]*border-radius:0;overflow:visible')
        self.assertIn('.ph.cap img{object-fit:contain', build.CSS)
        self.assertIn("plan d'écran", out)
        self.assertIn("bientôt", out)
        self.assertNotIn("bientôt", build.slide_experimental({"captures": {}, "thumb_tap_done": True}))
        self.assertNotIn("{soon}", out)

    def test_themes_slide_reads_the_theme_files(self):
        import build
        for tid in build.THEME_SHOW:
            name, variants = build.theme_tokens(tid)
            self.assertEqual(len(variants), 2 if tid in build.THEME_BOTH else 1)
            self.assertTrue(name and all(tok["background"].startswith("#") for _, tok in variants))

    def test_the_deck_has_the_ten_slides_of_1866(self):
        import build
        self.assertEqual(build.TOTAL, 10)
        self.assertEqual(set(build.FEATURES), {"M1", "M2", "M3"})
        self.assertEqual(tuple(r[0] for r in build.REVIEWS), counts.REVIEW_ISSUES)

    def gather(self, issues):
        build = self.with_dropped()
        stack = contextlib.ExitStack()
        stack.enter_context(mock.patch.object(build, "progress", progress))
        self.addCleanup(stack.close)
        return build, build.gather_892(issues, "2026-11-08T23:59:59Z")

    def test_outside_bar_counts_only_issues_outside_every_milestone_now_and_at_the_baseline(self):
        mk = lambda n, title, state="open", created="2026-11-01T00:00:00Z", closed=None, labels=(): {
            "number": n, "title": title, "state": state, "state_reason": "completed" if state == "closed" else None,
            "closed_at": closed, "created_at": created, "labels": [{"name": x} for x in labels]}
        iss = [mk(9001, "[SwiftHFR] Fixture kit: a chore", "closed", closed="2026-11-05T00:00:00Z"),   # done before the baseline
               mk(9002, "[SwiftHFR] Backup restore test", "closed", closed="2026-11-12T00:00:00Z"),    # done since
               mk(9003, "[SwiftHFR] Flaky app test", created="2026-11-10T00:00:00Z", labels=("type: bug",)),  # created since, open
               mk(9004, "[SwiftHFR] Poll: results (M4)"), mk(9005, "FEAT-021: iPad keyboard shortcuts"),
               mk(9006, "[SwiftHFR] Tab bar", labels=("beta-test finding",))]
        build, d = self.gather(iss)
        o = d["outside"]
        self.assertEqual((o["done"], o["total"], o["then_done"], o["then_total"]), (2, 3, 1, 2))
        self.assertEqual(o["open"], [(9003, "Flaky app test")])
        self.assertEqual(o["kinds"], {"bug": 1})

    def test_slide_5_counts_every_feedback_issue_like_slide_1_dropped_ones_as_set_aside(self):
        mk = lambda n, title, **kw: {"number": n, "title": title, "state": "open", "created_at": "2026-11-01T00:00:00Z",
                                     "labels": [{"name": "beta-test finding"}] + [{"name": x} for x in kw.pop("extra", ())], **kw}
        iss = [mk(1, "[SwiftHFR] Reader: x"), mk(2, "[SwiftHFR] Legacy reference behind", extra=("type: roadmap",)),
               mk(3, "[SwiftHFR] MP list: y", state="closed", state_reason="not_planned", closed_at="2026-11-02T00:00:00Z")]
        build, d = self.gather(iss)
        fb = d["m4"]["fb"]
        self.assertEqual(fb["total"], counts.open_closed(counts.daily_groups(iss)["feedback"])[0] + 1)
        self.assertEqual(fb["total"], 3)
        self.assertEqual(fb["status"], {"ouvert": 2, "écarté": 1})

    def test_slide_3_shows_each_bar_difference_and_the_outside_bar(self):
        import build
        ms = {m: {"done": 0, "then": 0, "total": 10} for m in build.MS}
        ms["M4"] = {"done": 6, "then": 3, "total": 10}
        z = {"done": 0, "prs": 0, "commits": 0, "tests": 0, "lines": 0, "issues": 0}
        D = {"now": z, "then": z, "since": "2026-11-08", "ms": ms,
             "outside": {"done": 104, "total": 205, "then_done": 65, "then_total": 164}}
        out = build.slide_today(D)
        self.assertIn("60 % <em", out)
        self.assertIn("+30 pts", out)
        self.assertIn("104 / 205", out)
        self.assertIn("+39 faites", out)
        self.assertIn("+41 créées", out)
        self.assertIn("Hors jalon", out)

    def test_slide_3_agrees_with_a_difference_of_one(self):
        import build
        ms = {m: {"done": 0, "then": 0, "total": 10} for m in build.MS}
        z = {"done": 0, "prs": 0, "commits": 0, "tests": 0, "lines": 0, "issues": 0}
        D = {"now": z, "then": z, "since": "2026-11-08", "ms": ms,
             "outside": {"done": 5, "total": 9, "then_done": 4, "then_total": 8}}
        out = build.slide_today(D)
        self.assertIn("+1 faite</em>", out)
        self.assertIn("+1 créée", out)
        self.assertNotIn("+1 créées", out)
        self.assertEqual([build.accord(n, "fait") for n in (0, 1, 3)], ["fait", "fait", "faits"])

    def test_m5_slide_never_drops_a_category(self):
        import build
        cats = {a: [(f"{a} {k}", False) for k in range(8 - j)] for j, a in enumerate(counts.AXES)}
        D = {"m5": {"cats": cats, "axes": {a: len(v) for a, v in cats.items()}, "total": 36, "done": 0}, "outside": {"open": [], "kinds": {}}}
        out = build.slide_m5(D)
        self.assertEqual(out.count('class="tile '), 6)
        for a in counts.AXES[5:]:
            self.assertIn(f"{a[0].upper() + a[1:]} · {len(cats[a])}", out)
        self.assertIn("Et aussi · 6", out)

    def test_a_slide_never_shows_the_word_legacy(self):
        import build
        h = build.page(1, "Legacy et legacy", "le legacy", "<p>LEGACY</p>")
        self.assertNotIn("legacy", re.sub(r"<style>.*?</style>", "", h, flags=re.S).lower())


class ReportDeck892(unittest.TestCase):
    """Slides 3, 5 and 6 of the report deck (#892): radar axes, milestone of an issue, feedback status."""

    def test_the_completion_ring_follows_the_printed_percentage(self):
        import build
        self.assertIn("#14b8a6", build.donut(179, 200))   # 89.5 % prints 90 %: done colour
        self.assertIn("90 %", build.donut(179, 200))
        self.assertIn("#f59e0b", build.donut(499, 1000))  # 49.9 % prints 50 %: amber
        self.assertIn("#dc5a4a", build.donut(1, 9))
        self.assertIn('font-size="22"', build.donut(5, 5))

    def test_the_completion_ring_draws_no_arc_for_nothing_done_or_nothing_to_do(self):
        import build
        self.assertEqual(build.donut(0, 9).count("<circle"), 1)
        self.assertIn("—", build.donut(0, 0))
        self.assertEqual(build.donut(0, 0).count("<circle"), 1)
        self.assertEqual(build.donut(3, 4).count("<circle"), 2)

    def test_feedback_titles_map_to_their_radar_axis(self):
        cases = {
            "[SwiftHFR] Reader: signatures do not show when « Afficher les signatures » is on": "lecteur",
            "[SwiftHFR] Topic lists: swipe to add or remove the favourite": "listes",
            "[SwiftHFR] Composer (iPhone): the page above the open composer no longer scrolls": "composer",
            "[SwiftHFR] GIF panel: the search field is too transparent over the GIFs": "composer",
            "[SwiftHFR] MP list: show the correspondent's avatar": "MP",
            "[SwiftHFR] MP reader: show members' signatures like in topics": "MP",
            "[SwiftHFR] Tab bar: a fifth item, Recherche, left of Plus": "navigation",
            "[SwiftHFR] iPad split: Bookmarks open their topics in the detail column": "navigation",
            "[SwiftHFR] Réglages › Stockage MP: one switch per function": "réglages et thèmes",
            "[SwiftHFR] App icon « REDFACE 3D Big »: red rim on the Home Screen": "réglages et thèmes",
            "[SwiftHFR] Changing the text size (100 → 90) stops messages loading, topics and MPs": "réglages et thèmes",
            "[SwiftHFR] Reader: messages load very slowly or get stuck": "performance",
            "[SwiftHFR] App instability on device: collect crash and hang reports": "performance",
            "[SwiftHFR] Legacy reference 2440d79 is 44 commits behind": "autre",
            "LOT-110: Page navigator": "navigation",
            "LOT-152: Preview before send": "composer",
            "[SwiftHFR] MP list: the reader's avatar in each row": "MP",  # the subject decides over later words
            "[SwiftHFR] M5: Messages split into two tabs, one-to-one MPs and group MPs": "MP",
        }
        for title, axis in cases.items():
            self.assertEqual(counts.axis_of(title), axis, title)

    def test_every_axis_is_reachable_and_counts_cover_every_axis(self):
        self.assertEqual(len(counts.AXES), 8)
        self.assertEqual({a for a, _ in counts.AXIS_RULES} | {"performance", "autre"}, set(counts.AXES))
        c = counts.axis_counts([{"title": "Reader: x"}, {"title": "Reader: y"}, {"title": "nothing here"}])
        self.assertEqual(list(c), counts.AXES)
        self.assertEqual((c["lecteur"], c["autre"], sum(c.values())), (2, 1, 3))

    def test_milestone_of_an_issue_follows_the_rules_in_order(self):
        lot_ms, fu, lots = {10: "M3", 20: "M5"}, {30: ("M2", "x")}, {97: 10}
        ms = lambda title, n=99, labels=(): counts.issue_milestone({"number": n, "title": title, "labels": [{"name": x} for x in labels]}, lot_ms, fu, lots)
        self.assertEqual(ms("LOT-097: anything (M4)", n=10), "M3")  # a lot issue keeps its lot's milestone
        self.assertEqual(ms("anything (M4)", n=30), "M2")
        self.assertEqual(ms("[SwiftHFR] M4: iPad split view"), "M4")
        self.assertEqual(ms("[SwiftHFR] Poll: results (M4)"), "M4")
        self.assertEqual(ms("[SwiftHFR] Account menu: avatar (UXD-03, M2)"), "M2")
        self.assertEqual(ms("[SwiftHFR] M5 study: native macOS version"), "M5")
        self.assertEqual(ms("[SwiftHFR] LOT-097 renderer: gaps left"), "M3")
        self.assertEqual(ms("[SwiftHFR] Report deck focused on M4 detail and M5"), None)  # a milestone named in passing is no tag
        self.assertEqual(ms("x", labels=("beta-test finding",)), "M4")
        self.assertEqual(ms("x", labels=("m4-review: performance",)), "M4")
        self.assertEqual(ms("x", labels=("experimental",)), "M5")
        self.assertEqual(ms("x", labels=("moust4ki aka bybifok finding",)), None)  # the credit label is not feedback
        self.assertEqual(ms("FEAT-021: iPad keyboard shortcuts"), "M5")  # docs/ROADMAP.md: the FEAT items are M5
        self.assertEqual(ms("FEAT-016: iPhone Duo / iPad columns"), "M4")  # … except FEAT-016 (LOT-147, M4)
        for n in counts.REVIEW_ISSUES:
            self.assertEqual(ms("[SwiftHFR] End-of-M4 review", n=n), "M4")

    def test_swift_issues_status_and_feedback(self):
        mk = lambda n, title="[SwiftHFR] x", state="open", labels=(), **kw: {"number": n, "title": title, "state": state,
                                                                            "labels": [{"name": x} for x in labels], **kw}
        self.assertFalse(counts.is_swift_issue(mk(1, "[Legacy 4.0.x] Reader")))
        self.assertTrue(counts.is_swift_issue(mk(2, "[Legacy 4.0.x + SwiftHFR] Reader")))
        self.assertFalse(counts.is_swift_issue(mk(3, labels=("type: roadmap",))))
        self.assertFalse(counts.is_swift_issue(mk(4, state="closed", state_reason="not_planned")))
        self.assertFalse(counts.is_swift_issue({**mk(5), "pull_request": {}}))
        self.assertEqual(counts.issue_status(mk(6)), "ouvert")
        self.assertEqual(counts.issue_status(mk(7, labels=("status: claimed",))), "réclamé")
        self.assertEqual(counts.issue_status(mk(8, state="closed", state_reason="completed")), "fait")
        self.assertEqual(counts.issue_status(mk(9, state="closed", state_reason="duplicate")), "écarté")
        fb = counts.feedback([mk(10, labels=("beta-test finding",)), mk(11, labels=("moust4ki aka bybifok finding",))])
        self.assertEqual([i["number"] for i in fb], [10])


class IconsSlide1874(unittest.TestCase):
    """Slide 10 draws every icon of the app's picker, grouped and ordered as the picker (#1874)."""

    def test_deck_icons_equal_the_catalogue(self):
        import build
        swift = (ROOT / "App" / "SwiftHFR" / "Settings" / "AppIconOption.swift").read_text(encoding="utf-8")
        cat = build.icon_catalogue()
        # independent read of the picker's rule (AppIconSettingsModel.sections): packs in AppIconPack order, in each the options of
        # AppIconOption in case order whose `pack` is that pack
        enum = lambda name: swift.split(f"enum {name}", 1)[1].split("\n}\n", 1)[0]
        names = lambda body: re.findall(r"^    case (\w+)", body, re.M)
        packs = names(enum("AppIconPack"))
        options = names(enum("AppIconOption"))
        pack_arm = enum("AppIconOption").split("var pack: AppIconPack", 1)[1].split("var window", 1)[0]
        pack_of = {o: m.group(2) for m in re.finditer(r"((?:\.\w+,?\s*)+):\s*\.(\w+)", pack_arm) for o in re.findall(r"\.(\w+)", m.group(1))}
        alt = enum("AppIconOption").split("var alternateIconName", 1)[1].split("var pack", 1)[0]
        bundle = dict(re.findall(r'case \.(\w+): "(Icon-[\w-]+)"', alt))
        primary = re.search(r'alternateIconName \?\? "(Icon-[\w-]+)"', swift).group(1)
        self.assertEqual(set(pack_of), set(options))  # every option has a pack
        expected = [[bundle.get(o, primary) for o in options if pack_of[o] == p] for p in packs]
        self.assertEqual([[n for _, n in opts] for _, opts in cat], expected)
        self.assertEqual(len(cat), len(packs))
        self.assertEqual(len({n for _, opts in cat for _, n in opts}), len(options))
        for _, opts in cat:
            for _, n in opts:
                self.assertTrue((ROOT / "App" / "SwiftHFR" / "Assets.xcassets" / "IconPreviews" / f"IconPreview-{n}.imageset" / "default.png").is_file(), n)

    def test_catalogue_reader_tolerates_comments_and_multi_case_lines(self):
        import build, tempfile
        src = """enum AppIconPack: String {
    case one // first
    case two = "2", three
    var id: String { rawValue }
    var title: String { switch self { case .one: "Un" // x
        case .two: "Deux"
        case .three: "Trois" } }
}
enum AppIconOption: String {
    case a, b // pair
    case c = "cc"
    var id: String { rawValue }
    var title: String { switch self {
        case .a: "A"
        case .b: "B" // note
        case .c: "C" } }
    var alternateIconName: String? { switch self {
        case .a: "Icon-A"
        case .b: nil
        case .c: "Icon-C" } }
    var pack: AppIconPack { switch self {
        case .a, .c: .two // two
        case .b: .one } }
    var window: Int? { nil }
    var iconBundleName: String { alternateIconName ?? "Icon-B" }
}
"""
        with tempfile.TemporaryDirectory() as d:
            f = Path(d) / "x.swift"
            f.write_text(src, encoding="utf-8")
            self.assertEqual(build.icon_catalogue(f), [("Un", [("B", "Icon-B")]), ("Deux", [("A", "Icon-A"), ("C", "Icon-C")])])

    def test_slide_shows_each_icon_and_swift_in_both_variants(self):
        import build, tempfile
        with tempfile.TemporaryDirectory() as d:
            html = build.slide_looks({}, d)
            self.assertFalse(isinstance(html, dict))
            body = html if isinstance(html, str) else str(html)
            for _, opts in build.icon_catalogue():
                for _, n in opts:
                    self.assertIn(f"assets/{n}.png", body)
                    self.assertTrue((Path(d) / "slides" / "assets" / f"{n}.png").is_file(), n)
            self.assertIn("Swift clair", body)
            self.assertIn("Swift sombre", body)


if __name__ == "__main__":
    unittest.main()
