"""Pages with an operator account's message (`own_message_topics`): cut to one shape, whatever the real page.

Synthetic pages (topic 123456, messages 7000001+). Two layers, each tested on its own: the cut gives the same bytes for
different real pages, and `verify_own_message` reports a page where any single position is not fixed.
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import anonymize as A  # noqa: E402

TOPIC = "123456"
OWN = "Operatorname"
PSEUDOS = [OWN, "Secondoperator"]  # user1 and user2; other members start at user3
CONFIG = A.Config(pseudos=PSEUDOS, own_message_topics=[int(TOPIC)])
AUTHOR_EXTRA = ('<span class="MoodStatus">Qzwx mood</span><div class="avatar_center" style="clear:both">'
                '<img src="https://forum-images.hardware.fr/images/mesdiscussions-777777.jpg" alt="" /></div>')


def crypt(url):
    return "md_noclass_cryptlink" + A.encode_payload(url)


def message(number, author, page, index, last):
    own = author == OWN
    edit = "/hfr/apple/editer-%s-%d-%d.htm#formulaire" % (TOPIC, number, page)
    quote = "/hfr/apple/citer-%s-%d-%d-%d.htm#formulaire" % (TOPIC, number, page, index)
    return (
        '<table cellspacing="0" class="messagetable"><tr class="message cBackCouleurTab%d"><td class="messCase1" width="180">'
        '<a name="t%d"></a>%s<div class="right"><a href="#t%d"><img src="https://forum-images.hardware.fr/icones/message/'
        'icon1.gif" title="n°%d" alt="n°%d" /></a></div><div><b class="s2">%s</b></div>%s</td>'
        '<td class="messCase2" valign="top" ><div class="toolbar"><div class="left">Posté le 02-03-2024&nbsp;à&nbsp;21:21:09'
        '%s%s<span class="%s"><img alt="answer" /></span><a href="%s"><img alt="answer +" /></a>'
        '<a href="/user/addflag.php?config=hfr.inc&amp;cat=25&amp;post=%s&amp;numreponse=%d&amp;page=%d&amp;ref=%d&amp;p=1">'
        '<img alt="Favoris" /></a></div></div><div id="para%d"><p>Qzwx text</p></div></td></tr></table>'
        % (2 - index % 2, number, '<a name="bas"></a>' if last else "", number, number, number, author, AUTHOR_EXTRA,
           "" if own else '<a href="/configuration.php?config=hfr.inc&amp;pseudo=%s"><img alt="config" /></a>' % author,
           '<span class="%s"><img alt="edit" /></span><a href="%s" onclick="edit_in(\'hfr.inc\',\'25\',%s,%d,\'\')">'
           '<img alt="Edition rapide" /></a>' % (crypt(edit), edit, TOPIC, number) if own else "",
           crypt(quote), quote, TOPIC, number, page, index, number))


def topic_page(page=5, authors=("Alice Qa", OWN, "Bob Qb"), last_page=14, related=3):
    last_page = last_page or page
    first = 7000001
    link = '<a href="/hfr/apple/velo-qzwx-sujet_%s_%%d.htm" class="cHeader"%%s>%%s</a>' % TOPIC
    numbers = "".join("&nbsp;&nbsp;" + ("<b>%d</b>" % n if n == page else link % (n, "", n)) for n in range(1, last_page + 1))
    following = '<span class="cFondu">Page Suivante</span>' if page == last_page else link % (page + 1, "", "Page Suivante")
    pager = ('<td class="padding"><div class="left"><b>&nbsp;Page&nbsp;: </b>%s</div><div class="pagepresuiv">%s</div>'
             '<div class="pagepresuiv">%s</div></td>' % (numbers, following, link % (page - 1, ' accesskey="w"', "Page Précédente")))
    ids = [first + i for i in range(len(authors))]
    return (
        '<html><head><title>Velo Qzwx - Page : %d - Apple - FORUM HardWare.fr</title></head><body>'
        '<input type="hidden" value="%d" name="firstnum" /><table><tr class="cBackHeader fondForum2PagesHaut">%s</tr></table>'
        '%s<table><tr class="cBackHeader fondForum2PagesBas">%s</tr></table>'
        '<script>var listenumreponse=new Array(%s)</script>'
        '<a href="/hfr/apple/repondre-%s-%d.htm#formulaire">r</a><input type="hidden" name="post" value="%s" />'
        '<input type="hidden" name="numrep" value="%d" /><input type="hidden" name="page" value="%d" />'
        '<input type="hidden" name="sujet" value="Velo Qzwx" />'
        '<table class="main" id="sujetrelatif"><tr class="cBackHeader"><th>Sujets relatifs</th></tr>%s</table></body></html>'
        % (page, ids[0], pager,
           "".join(message(n, a, page, i, n == ids[-1]) for i, (n, a) in enumerate(zip(ids, authors))), pager,
           ",".join('"%d"' % n for n in ids), TOPIC, page, TOPIC, ids[-1], page,
           '<tr class="cBackTab1 s2"><td><a class="cLink" href="/hfr/apple/x-sujet_123450_1.htm">Velo</a></td>'
           '<td><a class="cLink" href="/hfr/apple/y-sujet_123451_1.htm">Velo</a></td></tr>' * related))


def edit_form(page=5, reviewed=("Bob Qb", OWN, "Alice Qa"), parents="6999990", text="[quotemsg=6999990,3,4]a[/quotemsg]\r\n\r\nQzwx"):
    quick = "".join('<table width="100%%"><tr class="message" style="background-color:#%s"><td class="messCase1bis">%s</td>'
                    '<td>Qzwx <table class="citation"><tr><td>q</td></tr></table></td></tr></table>'
                    % (("BBBBBB", "aaaaaa")[i % 2], a) for i, a in enumerate(reviewed))
    return (
        '<html><head><title>FORUM HardWare.fr - Répondre / éditer un message</title></head><body><table>'
        '<tr class="reponse"><td class="messCase1bis">%s</td><td>Qzwx</td></tr></table>'
        '<form name="hop" id="hop" action="/bdd.php?config=hfr.inc" method="post">'
        '<input type="hidden" name="parents" value="%s" /><input type="hidden" name="post" value="%s" />'
        '<input type="hidden" name="cat" id="catid" value="25" /><input type="hidden" name="numreponse" value="7000002" />'
        '<input type="hidden" name="page" value="%d" /><input type="hidden" name="sujet" value="Velo Qzwx" />'
        '<input id="icone1" type="radio" value="1" name="MsgIcon" checked="checked" />'
        '<textarea name="content_form">%s</textarea><input type="checkbox" value="1" name="delete" /></form>%s</body></html>'
        % (reviewed[0], parents, TOPIC, page, text, quick))


def anonymize(raw):
    return A.Anonymizer(CONFIG).anonymize(raw)


class CutTests(unittest.TestCase):
    def test_topic_page_does_not_depend_on_the_real_one(self):
        expected = anonymize(topic_page())
        others = {
            "page": topic_page(page=11),
            "last_page": topic_page(page=14),
            "more_messages": topic_page(authors=("Alice Qa", "Bob Qb", "Carol Qc", "Dave Qd", OWN)),
            "own_message_last": topic_page(authors=("Alice Qa", "Bob Qb", OWN)),
            "own_message_first": topic_page(authors=(OWN, "Alice Qa", "Bob Qb")),
            "related_topics": topic_page(related=5),
        }
        for name, raw in others.items():
            with self.subTest(name):
                self.assertEqual(anonymize(raw), expected)
        self.assertEqual(A.Anonymizer(CONFIG).findings(expected, account="user1"), [])

    def test_edit_form_does_not_depend_on_the_real_one(self):
        expected = anonymize(edit_form())
        others = {
            "page": edit_form(page=12),
            "own_message_first_reviewed": edit_form(reviewed=(OWN, "Bob Qb", "Alice Qa")),
            "own_message_not_reviewed": edit_form(reviewed=("Bob Qb", "Alice Qa")),
            "no_quote": edit_form(parents="", text="Qzwx"),
        }
        for name, raw in others.items():
            with self.subTest(name):
                self.assertEqual(anonymize(raw), expected)
        self.assertEqual(A.Anonymizer(CONFIG).findings(expected, account="user1"), [])

    def test_relations_the_parser_reads(self):
        page, form = anonymize(topic_page()), anonymize(edit_form())
        edit = "/hfr/apple/editer-9900101-9919000002-3.htm#formulaire"
        self.assertIn('href="%s"' % edit, page)
        self.assertIn(crypt(edit), page)
        self.assertIn(crypt("/hfr/apple/citer-9900101-9919000001-3-0.htm#formulaire"), page)
        for field in ('name="post" value="9900101"', 'name="numreponse" value="9919000002"', 'name="page" value="3"'):
            self.assertIn(field, form)
        self.assertIn('name="numrep" value="9919000002"', page)

    def test_meta_follows_the_page(self):
        anon = A.Anonymizer(CONFIG)
        anon.anonymize(edit_form())
        url = "https://forum.hardware.fr/hfr/apple/editer-%s-7000002-5.htm" % TOPIC
        meta = anon.anonymize_meta({"final_url": url})
        self.assertEqual(meta["final_url"], "https://forum.hardware.fr/hfr/apple/editer-9900101-9919000002-3.htm")

    def test_unknown_shapes_stop(self):
        for name, raw in {
            "page_1": topic_page(page=1, last_page=1),
            "no_own_message": topic_page(authors=("Alice Qa", "Bob Qb")),
            "own_messages_only": topic_page(authors=(OWN,)),
            "message_icon": topic_page().replace("icon1.gif", "icon4.gif"),
            "no_pager": topic_page().replace("Page Suivante", "Suite"),
            "other_page": '<html><body><input type="hidden" name="post" value="%s" /></body></html>' % TOPIC,
        }.items():
            with self.subTest(name), self.assertRaises(A.AnonymizeError):
                anonymize(raw)

    def test_topic_in_both_lists_refused(self):
        with self.assertRaises(ValueError):
            A.Config(own_topics=[1], own_message_topics=[1])


class VerifierTests(unittest.TestCase):
    """Each edit puts one position back to a value of a real page: the check must fail, and only then."""

    def assert_refused(self, good, edits):
        self.assertEqual(A.verify_own_message(good), [])
        for name, (label, old, new) in edits.items():
            with self.subTest(name):
                self.assertIn(old, good)
                reasons = [r for _l, _c, r in A.verify_own_message(good.replace(old, new, 1))]
                self.assertTrue(any(label in r for r in reasons), (name, reasons))

    def test_topic_page(self):
        good = anonymize(topic_page())
        row = good[good.index('<table cellspacing="0" class="messagetable">'):]
        row = row[:row.index("</table>") + 8]
        self.assert_refused(good, {
            "title": ("title", "Page : 3", "Page : 12"),
            "page_field": ("page field", 'name="page" value="3"', 'name="page" value="12"'),
            "topic_link": ("topic link", "sujet_9900101_2", "sujet_9900101_11"),
            "pager": ("pager", "<b>3</b>", "<b>12</b>"),
            "pager_next": ("pager", '<span class="cFondu">Page Suivante</span>', "<a>Page Suivante</a>"),
            "edit_link": ("action link", "editer-9900101-9919000002-3", "editer-9900101-9919000002-12"),
            "crypt_edit_link": ("action link", crypt("/hfr/apple/editer-9900101-9919000002-3.htm#formulaire"),
                                crypt("/hfr/apple/editer-9900101-9919000002-12.htm#formulaire")),
            "quote_index": ("quote link", "citer-9900101-9919000002-3-1", "citer-9900101-9919000002-3-5"),
            "answer_link": ("answer link", "repondre-9900101-3", "repondre-9900101-12"),
            "query_page": ("query", "numreponse=9919000002&amp;page=3", "numreponse=9919000002&amp;page=12"),
            "query_ref": ("query", "&amp;ref=1", "&amp;ref=5"),
            "message_rank": ("message id", "#t9919000002", "#t9910000009"),
            "message_list": ("message list", '"9919000001","9919000002"', '"9919000001","9919000002","9919000002"'),
            "third_message": ("messages not cut", row, row + row),
            "own_message_first": ("messages not cut", '<b class="s2">user3', '<b class="s2">user1'),
            "row_class": ("row classes", "cBackCouleurTab1", "cBackCouleurTab2"),
            "end_anchor": ("end anchor", '<a name="bas"></a>', ""),
            "avatar": ("optional block", '<b class="s2">user1</b></div>', '<b class="s2">user1</b></div><div class="avatar_center"></div>'),
            "icon": ("message icon", "icon1.gif", "icon4.gif"),
            "toolbar": ("toolbar", 'alt="Favoris"', 'alt="Site web"'),
            "related": ("related", "</td></tr></table></body>", "</td></tr><tr><td></td><td></td></tr></table></body>"),
            "first_number": ("not an alias", 'value="9919000001" name="firstnum"', 'value="7000001" name="firstnum"'),
        })

    def test_edit_form(self):
        good = anonymize(edit_form())
        self.assert_refused(good, {
            "page_field": ("page field", 'name="page" value="3"', 'name="page" value="12"'),
            "parents": ("parents", "9919000000", ""),
            "text_lines": ("text area", ">Text removed.<", ">Text removed.\r\n\r\nText removed.<"),
            "last_reply": ("reviewed replies", '<td class="messCase1bis">user3', '<td class="messCase1bis">user1'),
            "third_reply": ("reviewed replies", "</body>", '<td class="messCase1bis">user4</td></body>'),
        })

    def test_meta(self):
        good = '{"url": "https://forum.hardware.fr/hfr/apple/editer-9900101-9919000002-3.htm"}'
        self.assert_refused(good, {"page": ("action link", "-3.htm", "-12.htm")})

    def test_untreated_own_message_refused(self):
        """An own message on a page outside the cut range, with a real topic id or as an account's own topic past page 1."""
        started = A.Config(pseudos=PSEUDOS, own_topics=[int(TOPIC)])
        for name, config in (("not_configured", A.Config(pseudos=PSEUDOS)), ("as_own_topic", started)):
            for raw in (topic_page(), edit_form()):
                with self.subTest(name, form="bdd.php" in raw):
                    anon = A.Anonymizer(config)
                    reasons = [r for _l, _c, r in anon.findings(anon.anonymize(raw))]
                    self.assertTrue(any("not in own_message_topics" in r for r in reasons), reasons)

    def test_other_pages_accepted(self):
        first = topic_page().replace('name="page" value="5"', 'name="page" value="1"')
        started = A.Anonymizer(A.Config(pseudos=PSEUDOS, own_topics=[int(TOPIC)]))
        self.assertEqual(A.verify_own_message(started.anonymize(first)), [])
        nobody = A.Anonymizer(CONFIG).anonymize(topic_page(authors=("Alice Qa", "Bob Qb")).replace(TOPIC, "654321"))
        self.assertEqual(A.verify_own_message(nobody), [])
        cell = '<td class="messCase1"><div><b class="s2">user1</b></div></td><td class="messCase2"></td>'
        self.assertEqual(A.verify_own_message(cell), [])
        for named in ('<input name="post" value="654321" />', '<a href="/hfr/x/y-sujet_654321_4.htm">p</a>',
                      '<a href="/hfr/x/repondre-654321-4.htm">r</a>'):
            self.assertNotEqual(A.verify_own_message(cell + named), [], named)
        private = '<form action="/bdd.php?config=hfr.inc"><input name="cat" value="prive" /></form>'
        self.assertEqual(A.verify_own_message(private), [])


if __name__ == "__main__":
    unittest.main()
