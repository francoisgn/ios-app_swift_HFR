"""Pages with an operator account's message (`own_message_topics`): cut to one shape, whatever the real page.

Synthetic pages (topic 123456, messages 7000001+). Two layers, each tested on its own: the cut gives the same bytes for
different real pages, and `verify_own_message` reports a page where any single position is not fixed.
"""
import contextlib
import io
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import anonymize as A  # noqa: E402

TOPIC = "123456"
OWN = "Operatorname"
PSEUDOS = [OWN, "Secondoperator"]  # user1 and user2; other members start at user3
CONFIG = A.Config(pseudos=PSEUDOS, own_message_topics=[int(TOPIC)])
AUTHOR_EXTRA = ('<span class="MoodStatus">Qzwx mood</span><div class="avatar_center" style="clear:both">'
                '<img src="https://forum-images.hardware.fr/images/mesdiscussions-777777.jpg" alt="" /></div>')


TOPIC_LINK = "/hfr/apple/own-topic-subject-sujet_9900101_%d.htm"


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
        '%s%s<span class="%s"><img alt="answer" /></span><a href="%s"><img id="plus%d" alt="answer +" /><img id="moins%d" alt="answer -" /></a>'
        '<a href="/user/addflag.php?config=hfr.inc&amp;cat=25&amp;post=%s&amp;numreponse=%d&amp;page=%d&amp;ref=%d&amp;p=1">'
        '<img alt="Favoris" /></a></div></div><div id="para%d"><p>Qzwx text</p></div></td></tr></table>'
        % (2 - index % 2, number, '<a name="bas"></a>' if last else "", number, number, number, author, AUTHOR_EXTRA,
           "" if own else '<a href="/configuration.php?config=hfr.inc&amp;pseudo=%s"><img alt="config" /></a>' % author,
           '<span class="%s"><img alt="edit" /></span><a href="%s" onclick="edit_in(\'hfr.inc\',\'25\',%s,%d,\'\')">'
           '<img alt="Edition rapide" /></a>' % (crypt(edit), edit, TOPIC, number) if own else "",
           crypt(quote), quote, number, number, TOPIC, number, page, index, number))


def breadcrumb(place, page):
    return ('<h1 id="md_arbo_tree_%s3">&nbsp;<a href="/hfr/apple/velo-qzwx-sujet_%s_%d.htm" class="Ext">Velo Qzwx</a></h1>'
            % (place, TOPIC, page))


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
        '<html><head><title>Velo Qzwx - Page : %d - Apple - FORUM HardWare.fr</title></head><body>%s<div class="s1Ext"></div>'
        '<input type="hidden" value="%d" name="firstnum" /><table><tr class="cBackHeader fondForum2PagesHaut">%s</tr><tr class="cBackHeader fondForum2Title">'
        '<th>Auteur</th><th>&nbsp;Sujet : <h3>Velo Qzwx</h3></th></tr></table>'
        '%s<table><tr class="cBackHeader fondForum2PagesBas">%s</tr></table>'
        '<script>var listenumreponse=new Array(%s)</script>'
        '<a href="/hfr/apple/velo-qzwx-sujet_%s_%d.htm">Page Suivante</a><span class="%s">Page Suivante</span>'
        '<a href="/hfr/apple/repondre-%s-%d.htm#formulaire">Bas de page</a><input type="hidden" name="cat" value="25" />'
        '<input type="hidden" name="post" value="%s" />'
        '<input type="hidden" name="numrep" value="%d" /><input type="hidden" name="page" value="%d" />'
        '<input type="hidden" name="sujet" value="Velo Qzwx" />'
        '<table class="main" id="sujetrelatif"><tr class="cBackHeader"><th>Sujets relatifs</th></tr>%s</table>%s</body></html>'
        % (page, breadcrumb("", 1), ids[0], pager,
           "".join(message(n, a, page, i, n == ids[-1]) for i, (n, a) in enumerate(zip(ids, authors))), pager,
           ",".join('"%d"' % n for n in ids), TOPIC, page, crypt("/hfr/apple/velo-qzwx-sujet_%s_%d.htm" % (TOPIC, page)),
           TOPIC, page, TOPIC, ids[-1], page,
           '<tr class="cBackTab1 s2"><td><a class="cLink" href="/hfr/apple/x-sujet_123450_1.htm">Velo</a></td>'
           '<td><a class="cLink" href="/hfr/apple/y-sujet_123451_1.htm">Velo</a></td></tr>' * related, breadcrumb("b_", 1)))


def edit_form(page=5, reviewed=("Bob Qb", OWN, "Alice Qa"), parents="6999990", text="[quotemsg=6999990,3,4]a[/quotemsg]\r\n\r\nQzwx",
              smileys=("operatorname", "qzwx"), boxes=("signature",)):
    quick = "".join('<table width="100%%"><tr class="message" style="background-color:#%s"><td class="messCase1bis">%s</td>'
                    '<td>Qzwx <table class="citation"><tr><td>q</td></tr></table></td></tr></table>'
                    % (("BBBBBB", "aaaaaa")[i % 2], a) for i, a in enumerate(reviewed))
    return (
        '<html><head><title>FORUM HardWare.fr - Répondre / éditer un message</title></head><body>%s<table>'
        '<tr class="reponse"><th colspan="2">Sujet : Velo Qzwx</th></tr>'
        '<tr class="reponse"><td class="messCase1bis">%s</td><td>Qzwx</td></tr></table>'
        '<form name="hop" id="hop" action="/bdd.php?config=hfr.inc" method="post">'
        '<input type="hidden" name="parents" value="%s" /><input type="hidden" name="post" value="%s" />'
        '<input type="hidden" name="cat" id="catid" value="25" /><input type="hidden" name="numreponse" value="7000002" />'
        '<input type="hidden" name="page" value="%d" /><input type="hidden" name="sujet" value="Velo Qzwx" />'
        '<input id="icone1" type="radio" value="1" name="MsgIcon" checked="checked" />'
        '<div id="dynamic_smilies">%s</div><textarea name="content_form">%s</textarea>%s'
        '<input type="checkbox" value="1" name="delete" /></form>%s</body></html>'
        % (breadcrumb("", page), reviewed[0], parents, TOPIC, page,
           "".join('<img src="https://forum-images.hardware.fr/images/perso/%s.gif" alt="[:%s]" title="[:%s]" />' % (s, s, s)
                   for s in smileys), text,
           "".join('<input class="checkbox opt" type="checkbox" value="1" name="%s"%s id="%s" />'
                   % (b, ' checked="checked"' if b in boxes else "", b) for b in ("signature", "smiley", "emaill")), quick))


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
            "personal_smileys": edit_form(smileys=("a", "b", "c", "d")),
            "no_personal_smiley": edit_form(smileys=()),
            "option_boxes": edit_form(boxes=("smiley", "emaill")),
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
        anon.anonymize(topic_page())
        meta = anon.anonymize_meta({"final_url": "https://forum.hardware.fr/hfr/apple/velo-qzwx-sujet_%s_5.htm" % TOPIC})
        self.assertEqual(meta["final_url"], "https://forum.hardware.fr/hfr/apple/own-topic-subject-sujet_9900101_3.htm")

    def test_unknown_shapes_stop(self):
        for name, raw in {
            "page_1": topic_page(page=1, last_page=1),
            "no_own_message": topic_page(authors=("Alice Qa", "Bob Qb")),
            "own_messages_only": topic_page(authors=(OWN,)),
            "message_icon": topic_page().replace("icon1.gif", "icon4.gif"),
            "form_icon": edit_form().replace('value="1" name="MsgIcon"', 'value="4" name="MsgIcon"'),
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
            "topic_link_page_2": ("topic link", 'sujet_9900101_3.htm">Page', 'sujet_9900101_2.htm">Page'),
            "crypt_topic_link": ("topic link", crypt(TOPIC_LINK % 3), crypt(TOPIC_LINK % 12)),
            "crypt_topic_link_page_2": ("topic link", crypt(TOPIC_LINK % 3), crypt(TOPIC_LINK % 2)),
            # A real link in an encoded one: topic, message and page, under each of the shapes HFR writes.
            "crypt_real_topic": ("another topic", crypt(TOPIC_LINK % 3), crypt("/hfr/apple/velo-sujet_4321_12.htm")),
            "crypt_real_edit": ("another topic", crypt(TOPIC_LINK % 3), crypt("/hfr/apple/editer-4321-7001-12.htm")),
            "crypt_real_quote": ("another topic", crypt(TOPIC_LINK % 3), crypt("/hfr/apple/citer-4321-7001-12-5.htm")),
            "crypt_real_query": ("another topic", crypt(TOPIC_LINK % 3),
                                 crypt("/message.php?config=hfr.inc&cat=25&post=4321&numreponse=7001&page=12")),
            "crypt_real_query_escaped": ("another topic", crypt(TOPIC_LINK % 3),
                                         crypt("/message.php?config=hfr.inc&amp;cat=25&amp;post=4321&amp;page=12")),
            "crypt_real_topic_percent": ("another topic", crypt(TOPIC_LINK % 3), crypt("/x?u=%2Fhfr%2Fapple%2Fv-sujet%5F4321%5F12.htm")),
            "crypt_real_message": ("another message", crypt("/hfr/apple/citer-9900101-9919000001-3-0.htm#formulaire"),
                                   crypt("/hfr/apple/citer-9900101-7001-3-0.htm#formulaire")),
            "crypt_not_decoded": ("does not decode", crypt(TOPIC_LINK % 3), crypt(TOPIC_LINK % 3)[:-1]),
            "plain_real_topic": ("another topic", TOPIC_LINK % 3, "/hfr/apple/velo-sujet_4321_12.htm"),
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
            "related": ("related", "</td></tr></table><h1", "</td></tr><tr><td></td><td></td></tr></table><h1"),
            "first_number": ("not an alias", 'value="9919000001" name="firstnum"', 'value="7000001" name="firstnum"'),
        })

    def test_edit_form(self):
        good = anonymize(edit_form())
        self.assert_refused(good, {
            "page_field": ("page field", 'name="page" value="3"', 'name="page" value="12"'),
            "parents": ("parents", "9919000000", ""),
            "text_lines": ("text area", ">Text removed.<", ">Text removed.\r\n\r\nText removed.<"),
            "last_reply": ("reviewed replies", '<td class="messCase1bis">user3', '<td class="messCase1bis">user1'),
            "icon": ("checked options", 'value="1" name="MsgIcon" checked="checked"', 'value="4" name="MsgIcon" checked="checked"'),
            "no_icon": ("checked options", 'name="MsgIcon" checked="checked"', 'name="MsgIcon"'),
            "box": ("checked options", 'name="emaill"', 'name="emaill" checked="checked"'),
            "smileys": ("personal smileys", '<div id="dynamic_smilies">',
                        '<div id="dynamic_smilies"><img src="https://forum-images.hardware.fr/images/perso/user4.gif" />'),
            "third_reply": ("reviewed replies", "</body>", '<td class="messCase1bis">user4</td></body>'),
        })

    def test_meta(self):
        good = '{"url": "https://forum.hardware.fr/hfr/apple/editer-9900101-9919000002-3.htm"}'
        self.assert_refused(good, {"page": ("action link", "-3.htm", "-12.htm")})

    def check_meta(self, meta, page=None):
        """Reasons of the command itself (`check`), on a meta in a folder with its page or alone."""
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "X1.meta.json")
            with open(path, "w", encoding="utf-8") as fh:
                json.dump(meta, fh)
            if page is not None:
                with open(os.path.join(folder, "X1.html"), "w", encoding="utf-8") as fh:
                    fh.write(page)
            out = io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
                code = A.main(["check", path])
        self.assertEqual(code, 1 if "own-message check" in out.getvalue() else 0, out.getvalue())
        return out.getvalue()

    def test_meta_alone(self):
        host = "https://forum.hardware.fr"
        base = {"id": "X1", "account": "user1", "method": "GET", "private": False}
        topic_url, reply = host + "/hfr/apple/velo-sujet_4321_12.htm", "config=hfr.inc&cat=25&post=4321"
        refused = {
            "edit_link": {"url": host + "/hfr/apple/editer-4321-7001-12.htm"},
            "edit_link_anonymous": {"account": "anon", "url": host + "/hfr/apple/editer-4321-7001-12.htm"},
            "edit_link_marked_private": {"private": True, "url": host + "/hfr/apple/editer-4321-7001-12.htm"},
            "edit_query": {"url": host + "/message.php?" + reply + "&numreponse=7001&page=12"},
            "edit_link_redirect": {"url": host + "/x", "redirects": [{"status": 301, "location": "/hfr/apple/editer-4321-7001-12.htm"}]},
            "edit_link_note": {"url": host + "/x", "note": "from /hfr/apple/editer-4321-7001-12.htm"},
            "topic": {"url": host + "/x", "final_url": topic_url},
            "topic_query": {"url": host + "/forum2.php?" + reply + "&page=12"},
            "topic_file_missing": {"url": topic_url, "file": "X1.html"},
            "message_write": {"method": "POST", "url": host + "/bdd.php?config=hfr.inc", "request_body": "cat=25&post=4321&page=12"},
        }
        for name, fields in refused.items():
            with self.subTest(name):
                if "edit" in name or "write" in name:  # no page needed: the library's own check refuses it too
                    self.assertNotEqual(A.Anonymizer(A.Config()).findings(json.dumps(dict(base, **fields))), [])
                self.assertIn("own-message check", self.check_meta(dict(base, **fields)))
        accepted = {
            "anonymous_topic": {"account": "anon", "url": topic_url},
            "cut_edit_link": {"url": host + "/hfr/apple/editer-9900101-9919000002-3.htm"},
            "private_edit": {"private": True, "url": host + "/message.php?config=hfr.inc&cat=prive&post=4321&numreponse=7001"},
            "quote_query": {"url": host + "/message.php?" + reply + "&numrep=7001&page=12"},
        }
        for name, fields in accepted.items():
            with self.subTest(name):
                self.assertNotIn("own-message check", self.check_meta(dict(base, **fields)))

    def test_meta_with_its_page(self):
        meta = {"id": "X1", "account": "user1", "method": "GET", "private": False, "file": "X1.html",
                "url": "https://forum.hardware.fr/hfr/apple/own-topic-subject-sujet_9900101_3.htm"}
        real = dict(meta, url="https://forum.hardware.fr/hfr/apple/velo-sujet_4321_12.htm")
        cut = anonymize(topic_page())
        nobody = '<td class="messCase1"><b class="s2">user3</b></td><td class="messCase2"></td><input name="post" value="4321" />'
        self.assertNotIn("own-message check", self.check_meta(meta, cut))
        self.assertIn("own-message check", self.check_meta(real, cut))
        self.assertIn("not the one of its page", self.check_meta(dict(meta, url=meta["url"].replace("9900101", "9900102")), cut))
        self.assertNotIn("own-message check", self.check_meta(real, nobody))
        self.assertIn("own-message check", self.check_meta(real, nobody + '<img src="e.gif" alt="edit" />'))

    def test_edit_toolbar_is_the_signal(self):
        """The author may be printed under any name: the edit toolbar alone tells whose message it is."""
        page = ('<input name="cat" value="25" /><input name="post" value="4321" /><input name="page" value="12" />'
                '<td class="messCase1"><b class="s2">user7</b></td><td class="messCase2">%s</td>')
        edit, query = "/hfr/apple/editer-4321-7001-12.htm", "/message.php?config=hfr.inc&cat=25&post=4321&numreponse=7001&page=12"
        for name, toolbar in {
            "image": '<img src="e.gif" alt="edit" />',
            "quick_edit_image": '<img src="e.gif" alt="Edition rapide" />',
            "call": "<a onclick=\"edit_in('hfr.inc','25',4321,7001,'')\">e</a>",
            "link": '<a href="%s">e</a>' % edit,
            "crypt_link": '<span class="%s">e</span>' % crypt(edit),
            "query": '<a href="%s">e</a>' % query.replace("&", "&amp;"),
            "crypt_query": '<span class="%s">e</span>' % crypt(query),
        }.items():
            with self.subTest(name):
                self.assertNotEqual(A.verify_own_message(page % toolbar), [])
                if "link" in name or "query" in name or name == "call":  # a link tells even without the page's fields
                    self.assertNotEqual(A.verify_own_message(toolbar), [])
        self.assertEqual(A.verify_own_message(page % '<img src="q.gif" alt="answer" />'), [])
        private = page.replace('value="25"', 'value="prive"')
        self.assertEqual(A.verify_own_message(private % '<img src="e.gif" alt="edit" />'), [])
        self.assertNotEqual(A.verify_own_message(private % ('<a href="%s">e</a>' % edit)), [])

    def test_test_topic_in_its_category_only(self):
        page = ('<input name="cat" value="%s" /><input name="post" value="6510" /><input name="page" value="30" />'
                '<img src="e.gif" alt="edit" /><span class="%s">e</span>')
        query = "/message.php?config=hfr.inc&cat=%s&post=6510&numreponse=7001&page=30"
        self.assertEqual(A.verify_own_message(page % ("13", crypt(query % "13"))), [])
        self.assertNotEqual(A.verify_own_message(page % ("25", crypt(query % "13"))), [])
        self.assertNotEqual(A.verify_own_message(page % ("13", crypt(query % "25"))), [])
        self.assertNotEqual(A.verify_own_message(page % ("25", "")), [])
        meta = {"id": "X1", "account": "user2", "private": False}
        for cat, slug, ok in (("13", "Discussions/Sports", True), ("25", "apple", False)):
            for url in (query % cat, "/hfr/%s/a-sujet_6510_30.htm" % slug):
                with self.subTest(url):
                    self.assertEqual("own-message check" not in self.check_meta(dict(meta, url="https://forum.hardware.fr" + url)), ok)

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
        first = topic_page(page=1)
        started = A.Anonymizer(A.Config(pseudos=PSEUDOS, own_topics=[int(TOPIC)]))
        self.assertEqual(A.verify_own_message(started.anonymize(first)), [])
        nobody = A.Anonymizer(CONFIG).anonymize(topic_page(authors=("Alice Qa", "Bob Qb")).replace(TOPIC, "654321").replace(
            A.encode_payload(TOPIC), A.encode_payload("654321")))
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
