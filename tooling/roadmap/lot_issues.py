"""Guard (#1155): every lot row of docs/LOTS.md links this repository's issue of that lot.

  python3 tooling/roadmap/lot_issues.py           # offline: LOTS.md against lot_issues.json
  python3 tooling/roadmap/lot_issues.py --fetch   # after a new lot row: rebuild lot_issues.json from the issue titles (`gh`), then check

A lot issue is one labelled `type: lot` whose title starts with `LOT-XXX:` (an optional `[SwiftHFR]` before it).
CI has no tracker, so lot_issues.json records that title check; `scripts/tests/test_roadmap.py` runs the offline one.
"""
import json
import re
import sys
from pathlib import Path

import lots_from_md
from sync_state import REPO, gh_pages, labels

HERE = Path(__file__).resolve().parent
RECORD = HERE / 'lot_issues.json'
PLAN = HERE.parents[1] / 'docs' / 'LOTS.md'
TITLE = re.compile(r'(?:\[SwiftHFR\]\s*)?(LOT-\d{3}):')


def from_issues(issues):
    """{lot: issue number} from the tracker's lot issues; two lot issues for one lot are refused."""
    out = {}
    for i in issues:
        m = TITLE.match(i.get('title') or '')
        if not m or 'pull_request' in i or 'type: lot' not in labels(i):
            continue
        if m[1] in out:
            raise ValueError(f'two lot issues for {m[1]}: #{out[m[1]]} and #{i["number"]}')
        out[m[1]] = i['number']
    return out


def load():
    return json.loads(RECORD.read_text(encoding='utf-8'))


def problems(text, recorded):
    """What is wrong with the lot rows of a plan, as sentences; empty when every row links its own lot's issue."""
    try:
        rows = lots_from_md.parse(text)
    except ValueError as e:
        return [str(e)]
    out, seen = [], {}
    for r in rows:
        lot, n = r['lot'], r['issue']
        if lot not in recorded:
            out.append(f'{lot}: no recorded issue, run `python3 tooling/roadmap/lot_issues.py --fetch`')
        elif recorded[lot] != n:
            out.append(f'{lot}: links #{n}, its issue is #{recorded[lot]}')
        if n in seen:
            out.append(f'{lot}: #{n} is already the issue of {seen[n]}')
        seen[n] = lot
    return out


if __name__ == '__main__':
    if sys.argv[1:] == ['--fetch']:
        found = from_issues(gh_pages(f'repos/{REPO}/issues?state=all&labels=type:%20lot'))
        RECORD.write_text(json.dumps(found, indent=0, sort_keys=True) + '\n', encoding='utf-8')
    elif sys.argv[1:]:
        raise SystemExit(__doc__)
    bad = problems(PLAN.read_text(encoding='utf-8'), load())
    print('\n'.join(bad) if bad else 'lot issues: every row links its lot issue')
    sys.exit(1 if bad else 0)
