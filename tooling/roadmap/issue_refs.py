"""The issue references of an issue description, as numbers of this repository (#1155).

The issues copied from ezzz/HFRnow on 2026-12-10 say in their description that `#N` keeps its ezzz/HFRnow number. Every
tool that reads references from a description goes through `localize`, so that old and new numbers are never mixed.

`issue_map.json` (ezzz/HFRnow issue number -> number here) is a verbatim copy of `issue-map.json` of the `tracker-archive`
branch, vendored so that the tools and CI need neither the branch nor the network. The archive is frozen: it never changes.
"""
import json
import re
from pathlib import Path

REPO = 'francoisgn/ios-app_swift_HFR'
OLD = 'ezzz/HFRnow'
MAP = {int(k): v for k, v in json.loads((Path(__file__).resolve().parent / 'issue_map.json').read_text(encoding='utf-8')).items()}
# The notice the copy put at the top of a description; a later rewrite may have moved it under new text (a <details> block)
COPY = re.compile(r'(?m)^> Copied from ezzz/HFRnow issue \d')
NAME = r'[\w.-]+/[\w.-]+'
TOKEN = re.compile(
    rf'\[[^\]\n]*\]\(https://github\.com/({NAME})/(?:issues|pull)/(\d+)[^)\s]*\)'  # 1-2: a markdown link, its URL counts
    rf'|https://github\.com/({NAME})/(?:issues|pull)/(\d+)(?:#[\w-]+)?'              # 3-4: a bare URL
    rf'|(?<![\w/.-])({NAME})#(\d+)\b'                                                # 5-6: owner/repo#N
    r'|(?<![\w/&])#(\d+)\b')                                                         # 7: a bare #N


def here(n):
    """An ezzz/HFRnow number as a reference of this repository; one the map lacks stays `ezzz/HFRnow#N`."""
    return f'#{MAP[n]}' if n in MAP else f'{OLD}#{n}'


def copied(body):
    """True for a description copied from ezzz/HFRnow, wherever its notice now sits."""
    return bool(COPY.search(body or ''))


def localize(body):
    """`body` with every reference to this repository as `#N`, to ezzz/HFRnow as `#M` (mapped) or `ezzz/HFRnow#N`, and to
    another repository as `owner/repo#N`. A bare `#N` is an ezzz/HFRnow number from the copy notice on. Apply it once."""
    text = re.sub(r'\r\n?', '\n', body or '')
    notice = COPY.search(text)

    def ref(m):
        if m[7]:
            return here(int(m[7])) if notice and m.start() >= notice.start() else m[0]
        repo, n = m[1] or m[3] or m[5], int(m[2] or m[4] or m[6])
        if repo == REPO:
            return f'#{n}'
        return here(n) if repo == OLD else f'{repo}#{n}'
    return TOKEN.sub(ref, text)


def unmapped(text):
    """The `ezzz/HFRnow#N` left in a localized text: numbers the map lacks, never to be counted as closed."""
    return re.findall(rf'{OLD}#\d+\b', text)
