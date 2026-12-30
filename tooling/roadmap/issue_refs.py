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
ISSUE_URL = rf'https://github\.com/({NAME})/(?:issues|pull)/(\d+)'
TOKEN = re.compile(
    # a markdown link on one line: its label, repository, number, what follows the number in the URL, its title
    rf'\[([^\]\n]*)\]\({ISSUE_URL}([^)\s]*)([ \t]+"[^"\n]*")?\)'
    # a URL that ends at the number: with a comment anchor, a sub-page or a query it points at more, left as text
    rf'|{ISSUE_URL}/?(?![\w/?#-])'
    rf'|(?<![\w/.-])({NAME})#(\d+)\b'                                                # owner/repo#N
    r'|(?<![\w/&])#(\d+)\b')                                                         # a bare #N
# A link label that is only a reference: `#N` or `owner/repo#N`
LABEL = re.compile(rf'\s*((?:{NAME})?#\d+)\s*')


def here(n):
    """An ezzz/HFRnow number as a reference of this repository; one the map lacks stays `ezzz/HFRnow#N`."""
    return f'#{MAP[n]}' if n in MAP else f'{OLD}#{n}'


def copied(body):
    """True for a description copied from ezzz/HFRnow, wherever its notice now sits."""
    return bool(COPY.search(re.sub(r'\r\n?', '\n', body or '')))  # a lone CR is a line break, as in `localize`


def localize(body):
    """`body` with every reference to this repository as `#N`, to ezzz/HFRnow as `#M` (mapped) or `ezzz/HFRnow#N`, and to
    another repository as `owner/repo#N`. A bare `#N` is an ezzz/HFRnow number from the copy notice on. Apply it once.

    A markdown link or a URL becomes a reference only when it says nothing else. A link with words in its label, a title, a
    comment anchor (or a label that disagrees with its URL) may say what is really awaited: it stays as text, so that a
    `### Blocked by` line holding it is never closable, and the issue it links is named after it."""
    text = re.sub(r'\r\n?', '\n', body or '')
    notice = COPY.search(text)

    def name(repo, n):
        if repo == REPO:
            return f'#{n}'
        return here(n) if repo == OLD else f'{repo}#{n}'

    def ref(m, old):
        label, l_repo, l_n, tail, title, u_repo, u_n, repo, n, bare = m.groups()
        if bare:
            return here(int(bare)) if old else m[0]
        if repo:
            return name(repo, int(n))
        if u_repo:
            return name(u_repo, int(u_n))
        target = name(l_repo, int(l_n))
        label_ref = TOKEN.sub(lambda x: ref(x, old), label)
        agrees = label.strip() == f'#{l_n}' or label_ref.strip() == target  # the label names the URL's own issue
        if tail in ('', '/') and not title and LABEL.fullmatch(label) and agrees:
            return target
        kept = m[0].replace(f'[{label}]', f'[{label_ref}]', 1)
        return kept if '#' in tail else f'{kept} {target}'
    return TOKEN.sub(lambda m: ref(m, bool(notice) and m.start() >= notice.start()), text)


def unmapped(text):
    """The `ezzz/HFRnow#N` left in a localized text: numbers the map lacks, never to be counted as closed."""
    return re.findall(rf'{OLD}#\d+\b', text)
