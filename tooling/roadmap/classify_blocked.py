"""Dry-run classification of every open `status: blocked` issue (ezzz/HFRnow#835 part 3). Reads the tracker, writes nothing to it.

  python3 tooling/roadmap/classify_blocked.py --fetch [--json PLAN.json] [--md TABLE.md]
  python3 tooling/roadmap/classify_blocked.py ISSUES.json PULLS.json COMMENTS.json [--json …] [--md …]
      (offline: `gh api` or `list_issues` dumps; COMMENTS.json maps an issue number to its comments)

One outcome per issue (AGENTS.md §7, harness METHODOLOGY §4):
  on-hold         held by a decision: an M5 lot (or M5 item) while m5.M5_OPEN is False (M5 is open since 2026-12-29), or an operator's call cited on
                  the issue (HOLD below); the plan carries the decision sentence and its link
  blocked         a blocker is still open: the plan carries the exact `### Blocked by` lines (`#n …` or free text)
  ready           every blocker found is closed, no decision holds it
  needs-decision  cannot tell: the plan carries the question for the operator
An issue that already carries `status: on-hold` or `status: needs-decision` beside `blocked` gets no outcome.
Blockers are read from the issue's own `### Blocked by` and `### Depends on` sections, its "Blocked by" sentences, its
lot's `Depends on` cell (lots.json) and the open captures that want it; FREE lists the external blockers read by hand.
A line of a `### Blocked by` section that says more than its refs is written in the `blocked` lines, or quoted (cut at 160
characters) in the question when every issue named is closed, issues read by hand included; an `on-hold` outcome writes its
decision only, and the question about a blocker closed without being done does not quote it.
Not counted as saying more, unless the line holds a URL or an unmapped `ezzz/HFRnow#N`: refs and `LOT-N`, separators and
`and`/`et`, every word of a parenthesised note that names a `#N` or `LOT-N`, a note of one word with no `/` or `:`, a
`dependencies not done:` prefix, and the whole of a line that starts with `none`.
The table and the plan write `francoisgn/ios-app_swift_HFR#N`: below a copy notice, a bare `#N` would be read as an ezzz/HFRnow number.
The JSON plan is what the apply step (ezzz/HFRnow#835 part 4) runs after the operator's go; it is never committed.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent.parent / 'scripts'))
import issue_refs  # noqa: E402
import m5  # noqa: E402
from hygiene import FILLER, HELD, blockers_of, numeric_deps  # noqa: E402
from sync_state import REPO, build, gh_pages, labels  # noqa: E402
import issue_claims  # noqa: E402

BLOCKED = 'status: blocked'
URL = f'https://github.com/{REPO}/issues/'
M5_DECISION = ('Held by the M5_OPEN decision: M5 opens after the M4 parity is validated, and the orchestrator opens it '
               '(operator decisions of 2026-11-02 on ezzz/HFRnow#379).', 'https://github.com/ezzz/HFRnow/issues/379#issuecomment-6573879240')
# Decisions cited on the issue itself (read by hand on 2026-11-11): the issue waits on a call, not on a dependency.
HOLD = {
    216: ('Held by the operator\'s decision of 2026-11-11: LOT-161 is launched when the M4 lots are at 100 %; the '
          'version/build and signing questions stay with the operator (comment of 2026-11-09).',
          'https://github.com/ezzz/HFRnow/issues/251#issuecomment-6806628944'),
    262: ('Held by the operator\'s schedule (decision of 2026-10-29, this issue\'s "When"): the audit runs after every '
          'other lot of the M4 board (#261) and before LOT-164 (#219).', URL + '262'),
    471: ('Held by the operator\'s schedule (request of 2026-11-10, this issue\'s "When"): the review starts when the M4 '
          'lots are merged; the orchestrator starts it.', URL + '471'),
}
# External blockers (not an issue of this tracker), read by hand; each line goes to `### Blocked by` as written.
FREE = {
    109: ['ezzz\'s owner actions of EZZZ-CUTOVER step 9 (ADR 0010)'],
    110: ['A CodeQL-compatible Xcode 27 runner on GitHub Actions (ADR 0012)'],
    255: ['Contact with the Android app\'s maintainer: a message outside GitHub, on the operator\'s go (AGENTS.md §0)'],
    318: ['The iCloud key-value storage capability on the App ID and the `com.apple.developer.ubiquity-kvstore-identifier` '
          'entitlement in the app (ADR 0013 §9: a developer-portal action by the maintainer; no `.entitlements` file in `App/` yet)'],
    401: ['The sub-domain choice of the PO'],
    438: ['The in-place update shipped on the App Store, plus the delay the operator sets (users who skip versions must still be imported)'],
}
# Issue numbers named in prose rather than as `#n` (read by hand): number -> blockers to add.
EXTRA_REFS = {126: [202], 239: [238], 255: [227], 359: [355], 398: [397], 438: [220], 271: [220, 262], 472: [471]}
# Numbers an issue names that are not its blockers (read by hand): number -> refs to leave out, with the reason in NOTES.
EXCLUDE = {60: {238, 239, 320, 341}}
# Cannot tell from the tracker: the exact question for the operator.
ASK = {
    227: ('#227 (capture of a non-empty MPStorage document) needs a **write** to an MPStorage document shared with the '
          'user\'s other clients (its own note: "only with the operator\'s go"). Do you give that go, and on which account '
          '(→ `ready`), or do you hold it (→ `on-hold`, with your decision sentence)? #255 waits on it.'),
    282: ('#282 (the M5 roadmap) waits on "the contributors\' agreement on M5 (ezzz, moust4ki aka Bybifok, the operator)". '
          'The UXD decisions are recorded (2026-11-02). Is that agreement recorded? If yes, #282 is held by the M5_OPEN '
          'decision like its lots (→ `on-hold`); if not, it stays `blocked` on that agreement (a free-text line).'),
    449: ('#449 (LOT-190, icon art) has an active `/claim mac/i731` (2026-11-11, art phase "parallel to #448") while its '
          'dependency LOT-189 (#448) is open. Does the art start now (→ `status: claimed`, the dependency is soft) or does '
          'it wait for #448 (→ `blocked` by #448, and the claim is released)?'),
}
NOTES = {
    60: 'Operator decision of 2026-11-12 (ezzz/HFRnow#94): LOT-168 (#239) and LOT-184 (#320) do not gate the engine parity; '
        'LOT-070 depends on LOT-055 (#47) and LOT-057 (#49) only.',
    219: 'Its body\'s old `Depends on` list still names LOT-110 (#166), which left LOT-164 for M5 (LOTS.md); the plan is used.',
    71: 'LOT-028 (#22) and the AQ capture #99 are closed: the check can run.',
    74: 'LOT-083 (#67) is closed, and the verification comment of 2026-10-28 says the bug is already fixed in SwiftHFR: '
         'the next step is that check and the closure.',
    318: 'LOT-172 (#256) and LOT-160 (#215) are closed, but the iCloud entitlement LOT-160 was to carry is not in `App/` '
         '(ADR 0013 §9): the portal action is the real blocker.',
    227: 'Its prerequisite #98 is closed; what holds it is the go for a write.',
}
REF = re.compile(r'(?<![\w/])#(\d+)\b')
LOT = re.compile(r'\bLOT-(\d{3})\b')


# The lines earlier steward runs generated: their refs and lots say everything they hold.
GENERATED = re.compile(r'^(?:dependencies not done(?: \(\d+\))?:|none\b.*$)', re.I)


def says_more(line):
    """True when a blocker line holds text beyond refs, lots, id notes and a generated prefix: a blocker of its own."""
    rest = re.sub(r'\([^()]*\)', lambda m: '' if REF.search(m.group(0)) or LOT.search(m.group(0)) else m.group(0),
                  GENERATED.sub('', line))  # a note that names the ref, such as `(#47, blocked)`, says nothing more
    return bool(FILLER.sub('', REF.sub('', LOT.sub('', rest))))


def qualified(text):
    """`text`, its references localized, with this repository's `#N` written in full."""
    return REF.sub(rf'{REPO}#\1', text)


def written(row):
    """A row as the plan and the table write it: titles are left as they are."""
    out = dict(row)
    for k in ('question', 'decision', 'note'):
        if out.get(k):
            out[k] = qualified(out[k])
    if 'blocked_by' in out:
        out['blocked_by'] = [qualified(x) for x in out['blocked_by']]
    return out


def section(body, name):
    m = re.search(r'(?ims)^#{2,4}[ \t]*' + name + r'[ \t]*\n(.*?)(?=^#{1,6}[ \t]|\Z)', re.sub(r'\r\n?', '\n', body or ''))
    return m.group(1) if m else ''


def milestone(lot, ms):
    if lot is None:
        return None
    for k, v in ms.items():
        if lot in v:
            return k
    import generate  # noqa: E402  (a lot added after milestones.json was written)
    for k in ('M1', 'M2', 'M3', 'M4', 'M5'):
        if lot in getattr(generate, k):
            return k
    return None


def classify(issues, pulls, lots, comments, ms):
    real = {i['number']: i for i in issues if 'pull_request' not in i}
    prs = {i['number']: i for i in issues if 'pull_request' in i}
    by_lot = {r['lot']: r for r in lots}
    lot_of = {r['issue']: r for r in lots}
    st = build(issues, pulls, lots)
    capture = {int(k): [int(x[1:]) for x in v.split(', ') if x.startswith('#')] for k, v in st['capture'].items()}
    # a needed capture the map lacks (`ezzz/HFRnow#N`): a blocker of its own, never closed
    lost = {int(k): issue_refs.unmapped(v) for k, v in st['capture'].items()}

    def state(n):
        if n in real:
            i = real[n]
            if i['state'].lower() == 'open':
                return 'open'
            return 'closed' if i.get('state_reason') in (None, 'completed') else f"closed {i['state_reason']}"
        if n in prs:
            if (prs[n].get('pull_request') or {}).get('merged_at'):
                return 'merged'
            return 'open' if prs[n]['state'].lower() == 'open' else 'closed unmerged'
        return 'unknown'

    def title(n):
        i = real.get(n) or prs.get(n) or {}
        r = lot_of.get(n)
        t = re.sub(r'^\[SwiftHFR\]\s*', '', i.get('title') or '')
        return (t if not r or t.startswith(r['lot']) else f"{r['lot']}: {t}")[:70]

    rows = []
    for n, i in sorted(real.items()):
        if i['state'].lower() != 'open' or BLOCKED not in labels(i):
            continue
        if labels(i) & set(HELD):  # a decision holds it beside `blocked`: never proposed another status (hygiene.py reports the two labels)
            continue
        raw = i.get('body') or ''
        body = issue_refs.localize(raw)  # this repository's numbers, as the hand-kept tables above
        r = lot_of.get(n)
        lot = r['lot'] if r else None
        mile = milestone(lot, ms) or ((i.get('milestone') or {}).get('title'))
        m5_item = (r is not None and m5.is_m5(r)) or (r is None and re.search(r'\bM5\b', i['title']) is not None)
        if m5_item:
            mile = 'M5'
        found, sources = [], {}

        def add(x, src):
            if x != n and x not in found and x not in EXCLUDE.get(n, ()):
                found.append(x)
                sources[x] = src
        for name in ('Blocked by',) if r is not None else ('Blocked by', 'Depends on'):  # a lot's plan is lots.json
            text = LOT.sub(lambda m: f"#{by_lot['LOT-' + m.group(1)]['issue']}" if 'LOT-' + m.group(1) in by_lot else m.group(0),
                           section(body, name))
            for x in REF.findall(text):
                add(int(x), name)
        for x in re.findall(r'(?im)^\s*blocked (?:by|on)[: ]+#?(\d+)', body):
            add(int(x), 'sentence')
        if r is not None:
            for d in numeric_deps(r['deps']) or []:
                if d in by_lot:
                    add(by_lot[d]['issue'], 'lot deps')
        for x in capture.get(n, []):
            add(x, 'capture')
        for x in EXTRA_REFS.get(n, []):
            add(x, 'read by hand')
        blockers = [{'ref': x, 'state': state(x), 'title': title(x), 'from': sources[x]} for x in found]
        open_b = [b for b in blockers if b['state'] in ('open', 'unknown')]
        dropped = [b for b in blockers if b['state'].startswith('closed ') and b['state'] != 'closed']
        # a lot's plan is lots.json; elsewhere an unmapped dependency is a blocker of its own, as an unmapped capture is
        deps_lost = issue_refs.unmapped(section(body, 'Depends on')) if r is None else []
        free = list(dict.fromkeys(FREE.get(n, []) + lost.get(n, []) + deps_lost))
        # a line of the section that says more than its refs is a blocker of its own, an issue read by hand included:
        # the hand tables cannot vouch for a line written after they were read
        unread = [x for x in blockers_of(raw) or []
                  if (says_more(x) or issue_refs.unmapped(x) or '://' in x) and x not in free]
        holder = issue_claims.replay(comments.get(n, comments.get(str(n), []))).holder
        row = {'issue': n, 'title': title(n), 'lot': lot, 'milestone': mile, 'blockers': blockers, 'free': free,
               'claim': holder, 'note': NOTES.get(n)}
        if n in ASK:
            also = '; '.join(f'"{x}"' for x in free + unread)
            row.update(outcome='needs-decision', question=ASK[n] + (f' The issue also names: {also}.' if also else ''))
        elif m5_item and not m5.M5_OPEN:
            row.update(outcome='on-hold', decision=M5_DECISION[0], link=M5_DECISION[1])
        elif n in HOLD:
            row.update(outcome='on-hold', decision=HOLD[n][0], link=HOLD[n][1])
        elif dropped:
            row.update(outcome='needs-decision', question=f"#{n}: its blocker(s) " + ', '.join(f"#{b['ref']} ({b['state']})" for b in dropped)
                       + ' were closed without being done. Is the work still wanted (→ say what it waits on now) or is it dropped too?')
        elif open_b or free:  # bare `#n` lines: the only shape hygiene.py reads as closable
            row.update(outcome='blocked', blocked_by=[f"#{b['ref']}" for b in open_b] + free + unread)
        elif unread:
            row.update(outcome='needs-decision', question=f"#{n}: every issue it names is closed, but its `### Blocked by` "
                       'section also says: ' + '; '.join(f'"{x[:160]}"' for x in unread) + '. Is that still pending (→ `blocked`, '
                       'the line kept) or done (→ `ready`)?')
        elif blockers:
            row.update(outcome='ready')
        else:
            row.update(outcome='needs-decision', question=f'#{n} names no blocker and no decision: what does it wait on?')
        rows.append(row)
    return rows


ORDER = ('needs-decision', 'on-hold', 'blocked', 'ready')


def markdown(rows):
    rows = [written(r) for r in rows]
    count = {o: sum(1 for r in rows if r['outcome'] == o) for o in ORDER}
    out = [f"**{len(rows)} open `status: blocked` issues**, counted live. Proposed: " +
           ' · '.join(f"`{o}` {count[o]}" for o in ORDER) + '. Dry run: nothing was relabelled or edited.', '']
    asks = [r for r in rows if r['outcome'] == 'needs-decision']
    if asks:
        out += ['### Questions for the operator (cannot tell)', '']
        out += [f"{k}. {r['question']}" for k, r in enumerate(asks, 1)] + ['']
    out += ['### Table', '', '| # | Issue | M | Blockers found (state) | Proposed | To write |', '|---|---|---|---|---|---|']
    for r in sorted(rows, key=lambda r: (ORDER.index(r['outcome']), r['issue'])):
        shut = [b for b in r['blockers'] if b['state'] in ('closed', 'merged')]
        found = [f"{REPO}#{b['ref']} {b['state']}" for b in r['blockers'] if b not in shut]
        found += [f"{REPO}#{b['ref']} {b['state']}" for b in shut] if len(shut) <= 4 else [f"{len(shut)} more closed"]
        found = '<br>'.join(found) or '—'
        if r['outcome'] == 'blocked':
            names = {f"{REPO}#{b['ref']}": f"{REPO}#{b['ref']} ({b['title']})" for b in r['blockers']}
            todo = '`### Blocked by`<br>' + '<br>'.join(names.get(x, x).replace('|', '/') for x in r['blocked_by'])
        elif r['outcome'] == 'on-hold' and (r['decision'], r['link']) == M5_DECISION:
            todo = 'the M5_OPEN decision sentence (below)'
        elif r['outcome'] == 'on-hold':
            todo = f"{r['decision']} ([decision]({r['link']}))"
        elif r['outcome'] == 'ready':
            todo = 'every blocker closed, no decision on the issue'
        else:
            todo = 'see the question above'
        extra = []
        if r['claim']:
            extra.append(f"active claim `{r['claim']}`")
        if r['note']:
            extra.append(r['note'])
        if extra:
            todo += '<br>_' + ' '.join(extra) + '_'
        out.append(f"| {REPO}#{r['issue']} | {r['title'].replace('|', '/')} | {r['milestone'] or '—'} | {found} | **{r['outcome']}** | {todo} |")
    if any(r.get('link') == M5_DECISION[1] for r in rows):
        out += ['', f"**M5_OPEN decision sentence**, written on each M5 item set `on-hold`: {qualified(M5_DECISION[0])} ([decision]({M5_DECISION[1]}))"]
    return '\n'.join(out) + '\n'


def plan(rows):
    """What ezzz/HFRnow#835 part 4 applies after the operator's go: one status per issue, the section or sentence to write."""
    out = []
    for r in map(written, rows):
        p = {'issue': r['issue'], 'from': BLOCKED, 'to': 'status: ' + r['outcome']}
        if r['outcome'] == 'blocked':
            p['blocked_by'] = r['blocked_by']
        elif r['outcome'] == 'on-hold':
            p['decision'] = {'sentence': r['decision'], 'link': r['link']}
        elif r['outcome'] == 'needs-decision':
            p['question'] = r['question']
        out.append(p)
    return out


def main(argv):
    args, opts = [], {}
    it = iter(argv)
    for a in it:
        if a in ('--json', '--md'):
            opts[a] = next(it)
        else:
            args.append(a)
    lots = json.loads((HERE / 'lots.json').read_text(encoding='utf-8'))
    ms = json.loads((HERE / 'milestones.json').read_text(encoding='utf-8'))
    if args == ['--fetch']:
        issues = gh_pages(f'repos/{REPO}/issues?state=all')
        pulls = gh_pages(f'repos/{REPO}/pulls?state=all&base=dev-swift')
        blocked = [i['number'] for i in issues if 'pull_request' not in i and i['state'] == 'open' and BLOCKED in labels(i)]
        comments = {n: gh_pages(f'repos/{REPO}/issues/{n}/comments') for n in blocked}
    elif len(args) == 3:
        issues, pulls, comments = (json.loads(Path(p).read_text(encoding='utf-8')) for p in args)
    else:
        raise SystemExit(__doc__)
    rows = classify(issues, pulls, lots, comments, ms)
    md = markdown(rows)
    if '--md' in opts:
        Path(opts['--md']).write_text(md, encoding='utf-8')
    else:
        print(md)
    if '--json' in opts:
        Path(opts['--json']).write_text(json.dumps(plan(rows), indent=1, ensure_ascii=False) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main(sys.argv[1:])
