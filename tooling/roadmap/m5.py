"""M5 · UX evolutions membership (operator decisions 2026-11-02, ezzz/HFRnow#379): the lots moved whole out of M2 and M4.

The (b) halves of the splits are the lots of the `## M5 · UX evolutions` section of docs/LOTS.md (sec starts with 'M5').
LOT-190 (app icon art) moved to M5 on 2026-11-16 (operator, ezzz/HFRnow#731): a deliberate evolution.
LOT-100, 101, 146 and 147 came back to M4 on 2026-11-09 (operator, ezzz/HFRnow#655): the legacy reference `2fe43da3` has them,
so they are backports of legacy evolution, not evolutions. LOT-179 (cache sizes) left the M5 section for the same
reason; cache clearing, which legacy cannot reach, is LOT-187 there.
"""
MOVED = [110, 112, 138, 141, 142, 143, 144, 145, 148, 149, 150, 151, 152, 153, 154, 190]


def moved_ids():
    return {'LOT-%03d' % n for n in MOVED}


def is_m5(row):
    return row['lot'] in moved_ids() or row['sec'].startswith('M5')

# True since 2026-12-29: M5 is open (operator, #1036). M5 lots follow the ordinary rules; an evolution the operator keeps
# back (2026-12-24, #1036) is held by its own `status: on-hold` label alone, which no tool moves.
# While False, every M5 lot was held by this decision (`status: on-hold`, ezzz/HFRnow#835; ezzz/HFRnow#379): the sweep
# reported any that was not and never unblocked one, and the boards showed them as "not opened" before the label was set.
M5_OPEN = True

# Standalone (a) follow-ups of the UXD decisions: issues that are not lots, with the milestone whose completion
# they gate (ezzz/HFRnow#413). The boards list them under their milestone.
FOLLOWUPS = {
    303: ('M1', 'Reader: hide the tab bar while a topic is open (UXD-02)'),
    304: ('M2', 'Account menu: avatar in every list toolbar (UXD-03)'),
    305: ('M2', 'Reselecting a tab refreshes it, with a haptic (UXD-04)'),
    306: ('M2', 'Restore the legacy Catégories list and the Tous / Favoris / Suivis / Lus filter (UXD-05, 06)'),
    308: ('M4', 'Reader page controls: the legacy layout (UXD-10), M4, absorbed by LOT-186 (operator decision 2026-11-07, ezzz/HFRnow#545)'),
    307: ('M2', 'Composer: swipe-down saves the draft (UXD-15)'),
    309: ('M2', 'Account menu: restore "Déconnexion" (UXD-21)'),
    310: ('M2', 'Large iPhone in landscape: full-width reader (UXD-24)'),
    313: ('M2', 'Composer: block keyboard emoji while typing (UXD-16)'),
    311: ('M4', 'iPhone Duo: the cover screen is filled (UXD-25)'),
}
